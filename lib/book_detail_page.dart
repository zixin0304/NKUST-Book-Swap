import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert'; // 🟢 新增：用於 JWT 解碼 (base64)
import 'models/book_model.dart'; 
import 'services/favorite_service.dart';
import 'services/book_service.dart'; 
import 'services/chat_service.dart'; 
import 'chat_detail_page.dart';
import 'sell_book_page.dart'; // ✅ [新增] 引入編輯頁面
import 'account_page.dart';   // ✅ [新增] 引入個人頁面
import 'seller_page.dart';    // ✅ [新增] 引入賣家頁面

class BookDetailPage extends StatefulWidget {
  final Book book; // 這是從上一頁傳進來的「摘要版」資料
  final bool isSeller; 

  const BookDetailPage({
    super.key, 
    required this.book,
    this.isSeller = false, 
  });

  @override
  _BookDetailPageState createState() => _BookDetailPageState();
}

class _BookDetailPageState extends State<BookDetailPage> {
  final PageController _imagePageController = PageController();
  int _currentImageIndex = 0;

  // 用來顯示的書籍資料 (一開始是摘要版，API 回來後會變成詳細版)
  late Book _displayBook;
  bool _isLoadingDetail = true; // 載入狀態
  
  // 當前登入者的 ID (用於比對是否為賣家本人)
  int? _currentUserId;

  @override
  void initState() {
    super.initState();
    _displayBook = widget.book; 
    
    favoriteService.addListener(_onFavoritesChanged);
    
    favoriteService.fetchFavorites();
    _fetchBookDetail();
    _checkCurrentUser(); // 啟動身分檢查
  }

  // 🟢 升級版：獲取當前用戶 ID (包含 JWT 解析救援)
  Future<void> _checkCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();
    
    int? uid;
    
    // 1. 嘗試直接讀 int
    uid = prefs.getInt('userId') ?? prefs.getInt('id');
    
    // 2. 如果沒有，嘗試讀 String 並轉 int
    if (uid == null) {
      String? uidStr = prefs.getString('userId') ?? prefs.getString('id');
      if (uidStr != null) {
        uid = int.tryParse(uidStr);
      }
    }

    // 3. 🚨 救援邏輯：如果還是沒有 ID，嘗試從 authToken 解析
    if (uid == null) {
      final String? token = prefs.getString('authToken');
      if (token != null && token.isNotEmpty) {
        debugPrint("⚠️ [BookDetail] SharedPreferences 找不到 ID，嘗試從 Token 解析...");
        String uidFromToken = _parseUserIdFromJwt(token);
        if (uidFromToken.isNotEmpty) {
          uid = int.tryParse(uidFromToken);
        }
      }
    }

    if (mounted && uid != null) {
      setState(() {
        _currentUserId = uid;
      });
      debugPrint("👤 [BookDetail] 當前用戶 ID: $_currentUserId, 書籍賣家 ID: ${_displayBook.sellerId}");
    } else {
      debugPrint("❌ [BookDetail] 無法識別當前用戶身分");
    }
  }

  // 🟢 JWT 解析輔助函式
  String _parseUserIdFromJwt(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return '';

      final payload = parts[1];
      String normalized = base64Url.normalize(payload);
      String decoded = utf8.decode(base64Url.decode(normalized));
      final Map<String, dynamic> payloadMap = json.decode(decoded);

      // 嘗試讀取各種可能的 ID 欄位
      if (payloadMap.containsKey('id')) return payloadMap['id'].toString();
      if (payloadMap.containsKey('user_id')) return payloadMap['user_id'].toString();
      if (payloadMap.containsKey('userId')) return payloadMap['userId'].toString();
      if (payloadMap.containsKey('sub')) return payloadMap['sub'].toString();

      return '';
    } catch (e) {
      debugPrint("❌ [BookDetail] JWT 解析失敗: $e");
      return '';
    }
  }

  // 呼叫 API 獲取完整資料
  Future<void> _fetchBookDetail() async {
    try {
      debugPrint("🚀 [BookDetailPage] 開始獲取書籍詳情 ID: ${widget.book.id}");
      Book fullBook = await bookService.getBookDetail(widget.book.id);
      
      if (mounted) {
        setState(() {
          _displayBook = fullBook; // 更新為完整資料
          _isLoadingDetail = false;
        });
        debugPrint("✅ [BookDetailPage] 詳細資料更新成功: ${_displayBook.title}, 圖片數: ${_displayBook.images.length}");
      }
    } catch (e) {
      debugPrint("❌ [BookDetailPage] 獲取詳情失敗: $e");
      if (mounted) {
        setState(() {
          _isLoadingDetail = false;
        });
      }
    }
  }

  // 修正 Key 以匹配後端 PascalCase
  void _contactSeller() async {
    // 1. 防止自己私訊自己 (雙重保險)
    bool isMe = widget.isSeller;
    if (_currentUserId != null && _displayBook.sellerId == _currentUserId) {
      isMe = true;
    }

    if (isMe) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('這是您自己的書籍')),
      );
      return;
    }

    // 2. 顯示 Loading
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (c) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final chatService = ChatService();
      debugPrint("📡 [BookDetail] 正在獲取聊天列表以比對舊紀錄...");
      
      // 3. 獲取目前所有的聊天室
      final chatRooms = await chatService.getChatRooms();
      debugPrint("📋 [BookDetail] 取得 ${chatRooms.length} 個聊天室");

      String targetChatId = '';
      final int currentSellerId = _displayBook.sellerId; 
      debugPrint("🎯 [BookDetail] 目標賣家 ID: $currentSellerId");

      // 4. 比對是否已經跟這位賣家有聊天室
      var existingChat = chatRooms.firstWhere((chat) {
        // 優先檢查 Log 顯示的 PascalCase 'OtherUserID'
        var rawId = chat['OtherUserID'] ?? 
                    chat['other_user_id'] ?? 
                    chat['receiverId'] ?? 
                    chat['ReceiverID'];
        
        if (rawId == null) return false;

        // 轉成 String 進行比對
        return rawId.toString() == currentSellerId.toString();
      }, orElse: () => null);

      if (existingChat != null) {
        // 優先檢查 Log 顯示的 PascalCase 'ChatRoomsID'
        var rawChatId = existingChat['ChatRoomsID'] ?? 
                        existingChat['chat_id'] ?? 
                        existingChat['chatRoomId'] ??
                        existingChat['_id'];
        
        targetChatId = rawChatId?.toString() ?? '';
        debugPrint("   ✅ [BookDetail] 找到舊聊天室! ID: $targetChatId");
      } else {
        debugPrint("   ℹ️ [BookDetail] 未找到匹配的聊天室，將開啟新對話 (chatId為空)");
      }

      if (mounted) {
        Navigator.pop(context); // 關閉 Loading

        // 5. 跳轉到聊天室
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ChatDetailPage(
              sellerName: _displayBook.sellerName, 
              chatId: targetChatId, 
              receiverId: currentSellerId,
              targetAvatarUrl: _displayBook.sellerAvatarUrl, 
            ),
          ),
        ).then((_) {
            // 如果需要，可以在這裡加入刷新邏輯
        });
      }
    } catch (e) {
      debugPrint("❌ [BookDetail] 連線失敗: $e");
      if (mounted) {
        Navigator.pop(context); // 關閉 Loading
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('連線失敗: $e')),
        );
      }
    }
  }

  @override
  void dispose() {
    _imagePageController.dispose();
    favoriteService.removeListener(_onFavoritesChanged);
    super.dispose();
  }

  void _onFavoritesChanged() {
    if (mounted) setState(() {});
  }

  void _showDeleteConfirmDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('刪除書籍'),
        content: const Text('確定要刪除這本書嗎？\n刪除後不可復原。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context), 
            child: const Text('取消', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context); 
              Navigator.pop(context, 'delete'); 
            },
            child: const Text('確認', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  // ✅ [修改] 實作編輯跳轉邏輯
  Future<void> _navigateToEditPage() async {
    // 跳轉到 SellBookPage 並帶入 editBook 參數
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SellBookPage(editBook: _displayBook),
      ),
    );

    // 如果編輯成功回傳 true，刷新頁面
    if (result == true) {
      _fetchBookDetail();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true, 
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
          style: IconButton.styleFrom(
            backgroundColor: Colors.black.withOpacity(0.3),
          ),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (_isLoadingDetail)
            Container(
              margin: const EdgeInsets.only(right: 16),
              child: const SizedBox(
                width: 20, height: 20,
                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
              ),
            )
        ],
      ),
      
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildImageCarousel(),
            _buildTitlePriceSection(),
            const Divider(height: 20, thickness: 8, color: Color(0xFFF2F2F2)),
            _buildSellerInfo(),
            const Divider(height: 20, thickness: 8, color: Color(0xFFF2F2F2)),
            _buildBookDetails(),
            _buildDescription(),
          ],
        ),
      ),
      
      // 如果檢測到是本人，強制顯示賣家底部欄位 (包含編輯/刪除)
      bottomNavigationBar: (widget.isSeller || (_currentUserId != null && _displayBook.sellerId == _currentUserId))
          ? _buildSellerBottomBar() 
          : _buildBuyerBottomBar(),
    );
  }

  Widget _buildImageCarousel() {
    if (_displayBook.images.isEmpty) {
      return Container(
        height: 300,
        color: Colors.grey[200],
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.book, size: 80, color: Colors.grey[400]),
              const SizedBox(height: 10),
              Text(_isLoadingDetail ? "載入圖片中..." : "暫無圖片", style: TextStyle(color: Colors.grey[500]))
            ],
          ),
        ),
      );
    }
    return Container(
      height: 300,
      color: Colors.grey[200],
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          PageView.builder(
            controller: _imagePageController,
            itemCount: _displayBook.images.length,
            onPageChanged: (index) {
              setState(() {
                _currentImageIndex = index;
              });
            },
            itemBuilder: (context, index) {
              final imageUrl = _displayBook.images[index];
              return GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => _FullscreenImageViewer(imageUrl: imageUrl),
                      fullscreenDialog: true,
                    ),
                  );
                },
                child: Image.network(
                  imageUrl, 
                  fit: BoxFit.cover, 
                  width: double.infinity,
                  errorBuilder: (ctx, err, stack) => const Center(child: Icon(Icons.broken_image, color: Colors.grey)),
                ),
              );
            },
          ),
          if (_displayBook.images.length > 1)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.5),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '${_currentImageIndex + 1} / ${_displayBook.images.length}',
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTitlePriceSection() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('NT\$ ${_displayBook.price}', style: TextStyle(color: Colors.red[700], fontSize: 24, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(_displayBook.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSellerInfo() {
    // 判斷是否為本人
    bool isMe = widget.isSeller;
    if (_currentUserId != null && _displayBook.sellerId == _currentUserId) {
      isMe = true;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      // 🟢 [修改] 整個 Row 包裹 GestureDetector 以支援點擊跳轉
      child: GestureDetector(
        behavior: HitTestBehavior.opaque, // 確保空白處也能觸發點擊
        onTap: () {
          if (isMe) {
            // 跳轉至個人帳戶頁
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const AccountPage()),
            );
          } else {
            // 跳轉至賣家個人頁
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => SellerPage(
                  sellerId: _displayBook.sellerId,
                  sellerName: _displayBook.sellerName,
                  sellerAvatarUrl: _displayBook.sellerAvatarUrl,
                ),
              ),
            );
          }
        },
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 24, 
                  backgroundColor: const Color(0xFF364970), 
                  backgroundImage: (_displayBook.sellerAvatarUrl.isNotEmpty) 
                      ? NetworkImage(_displayBook.sellerAvatarUrl) 
                      : null,
                  child: (_displayBook.sellerAvatarUrl.isEmpty) 
                      ? const Icon(Icons.person, color: Colors.white) 
                      : null,
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_displayBook.sellerName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    const Text('查看賣場 >', style: TextStyle(fontSize: 12, color: Colors.grey)),
                  ],
                ),
              ],
            ),
            // 如果是本人，不顯示私聊按鈕 (顯示「您的書籍」標籤)
            if (!isMe)
              OutlinedButton.icon(
                icon: const Icon(Icons.chat_bubble_outline, size: 18),
                label: const Text('私聊'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF364970), 
                  side: const BorderSide(color: Color(0xFF364970)), 
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))
                ),
                onPressed: _contactSeller, 
              )
            else
              // 顯示一個簡單的標記告知是自己的書
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.grey[200],
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text('您的書籍', style: TextStyle(color: Colors.grey, fontSize: 12)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBookDetails() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('書籍資料', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          _buildInfoRow('ISBN', _displayBook.isbn),
          _buildInfoRow('書名', _displayBook.title),
          _buildInfoRow('作者', _displayBook.author),
          _buildInfoRow('出版社', _displayBook.publisher.isEmpty ? '未填寫' : _displayBook.publisher),
          _buildInfoRow('出版時間', _displayBook.publishDate.isEmpty ? '未填寫' : _displayBook.publishDate),
          _buildInfoRow('面交地點', _displayBook.meetLocation),
          _buildInfoRow('科系用書', '${_displayBook.collegeName} / ${_displayBook.departmentName}'),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 80, child: Text('$label：', style: const TextStyle(fontSize: 15, color: Colors.grey))),
          Expanded(child: Text((value.isEmpty || value == ' / ') ? '(未填寫)' : value, style: const TextStyle(fontSize: 15))),
        ],
      ),
    );
  }

  Widget _buildDescription() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('商品描述', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          Text(
             _displayBook.description.isEmpty 
                 ? (_isLoadingDetail ? "載入中..." : "暫無描述") 
                 : _displayBook.description, 
             style: const TextStyle(fontSize: 15, height: 1.5)
          ),
        ],
      ),
    );
  }

  // 顯示降價提醒彈窗並串接 API
  void _showPriceAlertModal(BuildContext context) {
    String? selectedOption;
    String? errorMessage;
    final TextEditingController priceController = TextEditingController();
    final double currentPrice = _displayBook.price.toDouble();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter modalSetState) {
            
            // 處理確認按鈕
            Future<void> handleConfirm() async {
              modalSetState(() { errorMessage = null; });
              
              if (selectedOption == null) {
                modalSetState(() { errorMessage = '請選擇一個選項'; });
                return;
              }

              String notifyType = 'ANY';
              double? targetPrice;

              if (selectedOption == 'custom') {
                notifyType = 'TARGET';
                final String priceText = priceController.text.trim();
                
                if (priceText.isEmpty) {
                  modalSetState(() { errorMessage = '請輸入目標金額'; });
                  return;
                }
                final double? parsedPrice = double.tryParse(priceText);
                if (parsedPrice == null) {
                  modalSetState(() { errorMessage = '請輸入有效的數字'; });
                  return;
                }
                if (parsedPrice >= currentPrice) {
                  modalSetState(() { errorMessage = '目標價格必須低於目前 NT\$ $currentPrice'; });
                  return;
                }
                targetPrice = parsedPrice;
              }

              try {
                // 呼叫 Service API
                Navigator.pop(context); // 先關閉彈窗，避免使用者重複點擊
                
                await favoriteService.updateNotification(
                  _displayBook.id, 
                  notifyType, 
                  targetPrice: targetPrice
                );

                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('降價提醒設定成功！'), 
                      backgroundColor: Colors.green,
                      duration: Duration(seconds: 2),
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('設定失敗: $e'), backgroundColor: Colors.red),
                  );
                }
              }
            }

            Widget buildOptionTile(String title, String value) {
              final bool isSelected = selectedOption == value;
              return ListTile(
                title: Text(title),
                trailing: isSelected ? const Icon(Icons.check, color: Color(0xFF364970)) : null,
                onTap: () {
                  modalSetState(() {
                    selectedOption = value;
                    errorMessage = null;
                  });
                },
              );
            }
            
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
                left: 16, right: 16, top: 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    '降價提醒',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  buildOptionTile('降價到任意金額', 'any'),
                  buildOptionTile('降到一定金額', 'custom'),
                  if (selectedOption == 'custom')
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                      child: TextField(
                        controller: priceController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          hintText: '請輸入金額',
                          prefixText: 'NT\$ ',
                        ),
                      ),
                    ),
                  if (errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8.0, left: 16.0),
                      child: Text(
                        errorMessage!,
                        style: const TextStyle(color: Colors.red, fontSize: 13),
                      ),
                    ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: handleConfirm,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF364970),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: const Text('確認'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('取消', style: TextStyle(color: Colors.grey)),
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // 賣家底部按鈕
  Widget _buildSellerBottomBar() {
    return Container(
      padding: const EdgeInsets.all(10).copyWith(
        bottom: MediaQuery.of(context).padding.bottom + 10,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, -5)),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.delete_outline),
              label: const Text('刪除書籍'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red,
                side: const BorderSide(color: Colors.red),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: _showDeleteConfirmDialog,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: ElevatedButton.icon(
              icon: const Icon(Icons.edit),
              label: const Text('編輯書籍'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF364970),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: _navigateToEditPage,
            ),
          ),
        ],
      ),
    );
  }

  // 買家底部按鈕 (包含收藏邏輯與通知)
  Widget _buildBuyerBottomBar() {
    // 監聽 Service 狀態
    final bool isFavorite = favoriteService.isFavorite(_displayBook.id);
    final bool isAlertActive = favoriteService.isAlertActive(_displayBook.id);

    // 🟢 如果尚未收藏，只顯示單顆「加入蒐藏」按鈕 (佔滿寬度)
    if (!isFavorite) {
      return Container(
        padding: const EdgeInsets.all(10).copyWith(
          bottom: MediaQuery.of(context).padding.bottom + 10,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, -5)),
          ],
        ),
        child: SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            icon: const Icon(Icons.favorite_border),
            label: const Text('加入蒐藏'),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF364970), 
              side: const BorderSide(color: Color(0xFF364970)), 
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), 
              padding: const EdgeInsets.symmetric(vertical: 12)
            ),
            onPressed: () async {
              try {
                await favoriteService.toggleFavorite(_displayBook.id);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('已加入收藏'), duration: Duration(seconds: 1)));
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('操作失敗: $e'), backgroundColor: Colors.red));
                }
              }
            },
          ),
        ),
      );
    }

    // 🟢 如果已收藏，顯示「通知」+「已蒐藏」兩顆按鈕
    return Container(
      padding: const EdgeInsets.all(10).copyWith(
        bottom: MediaQuery.of(context).padding.bottom + 10,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, -5)),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: isAlertActive
                ? ElevatedButton.icon(
                    icon: const Icon(Icons.notifications_active, size: 20),
                    label: const Text('已設定'),
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF364970), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), padding: const EdgeInsets.symmetric(vertical: 12)),
                    onPressed: () async {
                      // 點擊已設定 -> 取消通知 (OFF)
                      try {
                        await favoriteService.updateNotification(_displayBook.id, 'OFF');
                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('已取消降價提醒'), duration: Duration(seconds: 1)));
                      } catch (e) {
                          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('操作失敗: $e')));
                      }
                    },
                  )
                : OutlinedButton.icon(
                    icon: const Icon(Icons.notifications_none_outlined),
                    label: const Text('降價提醒'),
                    style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFF364970), side: const BorderSide(color: Color(0xFF364970)), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), padding: const EdgeInsets.symmetric(vertical: 12)),
                    onPressed: () {
                      _showPriceAlertModal(context); 
                    },
                  ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: ElevatedButton.icon(
              icon: const Icon(Icons.favorite, size: 20),
              label: const Text('已蒐藏'),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF364970), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), padding: const EdgeInsets.symmetric(vertical: 12)),
              onPressed: () async {
                // 🟢 取消收藏前的確認邏輯
                if (isAlertActive) {
                   final bool? confirm = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('取消收藏'),
                        content: const Text('這本書目前已開啟降價提醒，取消收藏將同時關閉通知。\n確定要取消嗎？'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('保留')),
                          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('確認取消', style: TextStyle(color: Colors.red))),
                        ],
                      ),
                   );
                   if (confirm != true) return;
                }

                try {
                  await favoriteService.toggleFavorite(_displayBook.id);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('已取消收藏'), duration: Duration(seconds: 1)));
                  }
                } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('操作失敗: $e'), backgroundColor: Colors.red));
                    }
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FullscreenImageViewer extends StatelessWidget {
  final String imageUrl;
  const _FullscreenImageViewer({required this.imageUrl});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: () => Navigator.pop(context),
        child: Center(
          child: InteractiveViewer(
            panEnabled: false,
            minScale: 1.0,
            maxScale: 4.0,
            child: Image.network(
              imageUrl, 
              fit: BoxFit.contain, 
              width: double.infinity, 
              height: double.infinity,
              errorBuilder: (ctx, err, stack) => const Icon(Icons.broken_image, color: Colors.white, size: 50),
            ),
          ),
        ),
      ),
    );
  }
}