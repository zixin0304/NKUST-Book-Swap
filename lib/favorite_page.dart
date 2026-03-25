import 'package:flutter/material.dart';
import 'services/favorite_service.dart'; 
import 'services/api_service.dart'; 
import 'models/book_model.dart'; 
import 'book_detail_page.dart'; 

class FavoritePage extends StatefulWidget {
  const FavoritePage({super.key});

  @override
  _FavoritePageState createState() => _FavoritePageState();
}

class _FavoritePageState extends State<FavoritePage> {
  // 用來存抓回來的書籍資料
  List<Book> _favoriteBooks = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchFavoriteBooks(); // 進來時先抓資料
    
    // 同步 Service 狀態
    favoriteService.fetchFavorites();
    
    favoriteService.addListener(_onFavoritesChanged);
  }

  @override
  void dispose() {
    favoriteService.removeListener(_onFavoritesChanged);
    super.dispose();
  }

  // 當 Service 狀態改變 (例如點擊愛心/鈴鐺後)，刷新畫面
  void _onFavoritesChanged() {
    if (mounted) {
      setState(() {});
    }
    // 這裡是否要重新呼叫 API 取決於你的 UX 需求
    // 如果希望即時看到後端資料變化 (例如被別人買走)，可以打開
    // 但頻繁重刷可能會讓愛心狀態跳動 (取決於後端回傳的資料)
    _fetchFavoriteBooks();
  }

  // 直接呼叫 API 取得「書籍列表」
  Future<void> _fetchFavoriteBooks() async {
    if (!mounted) return;
    
    try {
      // 呼叫 GET /users/me/favorites
      final response = await apiService.get('/users/me/favorites');

      if (response['status'] == 'success') {
        final List data = response['data'] ?? [];
        
        // 解析成 Book Model 列表
        final List<Book> fetchedBooks = data.map((json) {
           if (json is Map<String, dynamic>) {
             return Book.fromJson(json);
           }
           return Book.fromJson({}); 
        }).toList();

        if (mounted) {
          setState(() {
            _favoriteBooks = fetchedBooks;
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      print('無法載入列表: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // -----------------------------------------------------
  // 互動邏輯 (保持不變)
  // -----------------------------------------------------

  // 點擊愛心
  Future<void> _handleHeartTap(Book book) async {
    bool isAlert = favoriteService.isAlertActive(book.id);
    
    if (isAlert) {
      // 若有開啟通知，跳出確認視窗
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

    // 執行取消收藏
    await favoriteService.toggleFavorite(book.id);
    
    // 從列表中移除 (視覺上)
    if (mounted) {
      setState(() {
        _favoriteBooks.removeWhere((b) => b.id == book.id);
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('已取消收藏'), duration: Duration(seconds: 1)));
    }
  }

  // 點擊鈴鐺 (串接 API)
  Future<void> _handleBellTap(Book book) async {
    final bool isAlertOn = favoriteService.isAlertActive(book.id);

    if (isAlertOn) {
      // 如果已經開啟，則呼叫 API 關閉 (notifyType = OFF)
      try {
        await favoriteService.updateNotification(book.id, 'OFF');
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('已關閉降價提醒'),
              duration: Duration(seconds: 1),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('操作失敗: $e'), backgroundColor: Colors.red),
          );
        }
      }
    } else {
      // 如果沒開啟，顯示完整設定彈窗
      _showPriceAlertModal(context, book);
    }
  }
  
  // 呼叫 Service 設定通知
  Future<void> _updateNotification(int bookId, String notifyType, {double? targetPrice}) async {
    try {
      await favoriteService.updateNotification(bookId, notifyType, targetPrice: targetPrice);
      if (mounted) {
        String msg = (notifyType == 'OFF') ? '已取消通知' : '設定成功';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 1)));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('操作失敗: $e'), backgroundColor: Colors.red));
    }
  }

  // 🟢 [完整版] 顯示降價提醒設定彈窗 (包含金額輸入)
  void _showPriceAlertModal(BuildContext context, Book book) {
    String? selectedOption;
    String? errorMessage;
    final TextEditingController priceController = TextEditingController();
    final double currentPrice = book.price.toDouble();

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

              // 關閉彈窗
              Navigator.pop(context);
              
              // 呼叫邏輯
              await _updateNotification(book.id, notifyType, targetPrice: targetPrice);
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('我的收藏', style: TextStyle(color: Colors.white)),
        backgroundColor: const Color(0xFF364970),
        centerTitle: true,
      ),
      body: _isLoading 
          ? const Center(child: CircularProgressIndicator())
          : _favoriteBooks.isEmpty
              ? const Center(child: Text('目前沒有收藏書籍'))
              : ListView.builder(
                  padding: const EdgeInsets.all(10),
                  itemCount: _favoriteBooks.length,
                  itemBuilder: (context, index) {
                    final book = _favoriteBooks[index];
                    
                    // 檢查 Service 狀態 (可能在詳情頁被改過)
                    bool isFav = favoriteService.isFavorite(book.id);
                    bool isAlert = favoriteService.isAlertActive(book.id);
                    
                    // 如果 Service 說不是最愛了 (可能資料不同步)，就不顯示或顯示空心
                    // 但通常我們會希望從列表移除。這裡簡單處理：顯示真實狀態
                    
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 2,
                      child: InkWell(
                        onTap: () {
                           Navigator.push(
                            context,
                            MaterialPageRoute(builder: (context) => BookDetailPage(book: book)),
                          ).then((_) {
                             // 回來後刷新列表 (可能在詳情頁取消收藏了)
                             _fetchFavoriteBooks(); 
                          });
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Row(
                            children: [
                              // 圖片
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.network(
                                  book.coverImageUrl,
                                  width: 80,
                                  height: 80,
                                  fit: BoxFit.cover,
                                  errorBuilder: (c,e,s) => Container(width: 80, height: 80, color: Colors.grey[200], child: const Icon(Icons.book, color: Colors.grey)),
                                ),
                              ),
                              const SizedBox(width: 15),
                              // 資訊
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      book.title,
                                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      'NT\$ ${book.price}', 
                                      style: TextStyle(color: Colors.red[700], fontWeight: FontWeight.bold, fontSize: 15)
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      '${book.collegeName} / ${book.departmentName}',
                                      style: const TextStyle(color: Colors.grey, fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                              // 按鈕區
                              Column(
                                children: [
                                  Row(
                                    children: [
                                      // 愛心按鈕
                                      GestureDetector(
                                        onTap: () => _handleHeartTap(book), // 🟢 改用新的處理函式
                                        child: Padding(
                                          padding: const EdgeInsets.all(8.0),
                                          child: Icon(
                                            isFav ? Icons.favorite : Icons.favorite_border,
                                            color: isFav ? Colors.red : Colors.grey, 
                                            size: 24,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 4), // 調整間距
                                      // 鈴鐺按鈕
                                      GestureDetector(
                                        onTap: () => _handleBellTap(book),
                                        child: Padding(
                                          padding: const EdgeInsets.all(8.0),
                                          child: Icon(
                                            isAlert ? Icons.notifications_active : Icons.notifications_none,
                                            color: isAlert ? const Color(0xFF364970) : Colors.grey,
                                            size: 24,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}