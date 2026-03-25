import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:io';
// 引入你的 Model 和 Service
import 'models/book_model.dart';
import 'services/book_service.dart';

import 'login_page.dart';
import 'chat_page.dart';
import 'sell_book_page.dart';
import 'favorite_page.dart';
import 'account_page.dart'; 
import 'book_detail_page.dart'; // ✅ 已確認匯入詳情頁

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  _HomePageState createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  // 🟢 改用 API 的 Book Model
  List<Book> _books = [];
  bool _isLoading = true;
  String? _errorMessage;

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  Map<String, dynamic> _appliedFilters = {
    'dateSort': null, 
    'priceSort': null, 
    'departments': <String>[], 
  };

  @override
  void initState() {
    super.initState();
    _fetchBooks();
  }

  // 🟢 抓取書籍列表 (已修正解析錯誤)
  Future<void> _fetchBooks() async {
    print('🚀 [HomePage] 開始呼叫取得書籍 API...'); // Debug 1
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // 🟢 修正點：BookService.getBooks() 現在已經回傳處理好的 List<Book> 了
      // 不需要再用 dynamic 接收，也不需要再判斷 Map/List 結構或呼叫 fromJson
      final List<Book> books = await bookService.getBooks();
      
      print('✅ [HomePage] 載入成功，共取得 ${books.length} 本書'); // Debug 3

      if (mounted) {
        setState(() {
          _books = books; // 直接賦值
          _isLoading = false;
        });
      }
    } catch (e) {
      print('❌ [HomePage] 載入書籍錯誤: $e'); // Error Debug
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceAll('Exception:', '');
          _isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('token');
    await prefs.remove('user');
    await prefs.remove('authToken'); // 補上移除 authToken

    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => LoginPage()),
      (Route<dynamic> route) => false,
    );
  }

  Future<void> _showFilterModal() async {
    final Map<String, dynamic>? newFilters = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => _FilterModal(
          appliedFilters: _appliedFilters,
        ),
        fullscreenDialog: true, 
      ),
    );

    if (newFilters != null) {
      setState(() {
        _appliedFilters = newFilters;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // 🟢 [修正] 使用 _searchQuery 轉小寫，並在下方篩選邏輯中使用它
    final String queryLower = _searchQuery.toLowerCase(); 
    final String? dateSort = _appliedFilters['dateSort'];
    final String? priceSort = _appliedFilters['priceSort'];
    final List<String> departments = _appliedFilters['departments'];

    // 🟢 使用 API 資料進行篩選
    List<Book> filteredBooks = List.from(_books);

    // 1. 搜尋過濾
    if (queryLower.isNotEmpty) {
      filteredBooks = filteredBooks.where((book) {
        final titleLower = book.title.toLowerCase();
        final sellerLower = book.sellerName.toLowerCase(); 
        // 🟢 [修正] 這裡使用 queryLower，解決變數未使用的警告
        return titleLower.contains(queryLower) || sellerLower.contains(queryLower);
      }).toList();
    }

    // 2. 科系篩選
    if (departments.isNotEmpty) {
      filteredBooks = filteredBooks.where((book) {
        return departments.contains(book.departmentName);
      }).toList();
    }
    
    // 3. 排序邏輯
    filteredBooks.sort((a, b) {
      int result = 0;
      if (dateSort != null) {
        if (dateSort == 'oldToNew') {
          result = a.id.compareTo(b.id);
        } else {
          result = b.id.compareTo(a.id);
        }
      }
      if (result == 0 && priceSort != null) {
        if (priceSort == 'lowToHigh') {
          result = a.price.compareTo(b.price);
        } else {
          result = b.price.compareTo(a.price);
        }
      }
      return result;
    });

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF364970),
        foregroundColor: Colors.white,
        leading: Builder(
          builder: (BuildContext context) {
            return IconButton(
              icon: const Icon(Icons.menu),
              onPressed: () {
                Scaffold.of(context).openDrawer();
              },
              tooltip: '選單',
            );
          },
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _fetchBooks,
            tooltip: '刷新',
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _logout,
            tooltip: '登出',
          ),
        ],
      ),
      drawer: _AppDrawer(
        onNavigateToSellPage: (dynamic result) {
          _fetchBooks();
        },
        myUploadedBooks: [], 
        onRefresh: () {
          _fetchBooks();
        },
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16.0),
            color: Colors.white,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8.0),
              decoration: BoxDecoration(
                color: const Color(0xFFF2F2F2),
                borderRadius: BorderRadius.circular(10.0),
              ),
              child: Row(
                children: [
                  const Icon(Icons.search, color: Colors.grey),
                  const SizedBox(width: 8.0),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (value) {
                        setState(() {
                          _searchQuery = value;
                        });
                      },
                      decoration: InputDecoration(
                        hintText: '輸入書籍名稱或賣家',
                        border: InputBorder.none,
                        hintStyle: const TextStyle(color: Colors.grey),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.filter_list, color: Colors.black),
                    onPressed: _showFilterModal, 
                    tooltip: '篩選',
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: _isLoading 
                ? const Center(child: CircularProgressIndicator()) 
                : _errorMessage != null
                    ? Center(child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
                          TextButton(onPressed: _fetchBooks, child: const Text("重試"))
                        ],
                      ))
                    : _books.isEmpty
                        ? const Center(
                            child: Text(
                              '目前尚未上架任何書籍。',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 16, color: Colors.grey),
                            ),
                          )
                        : filteredBooks.isEmpty
                            ? const Center(
                                child: Text(
                                  '找不到符合條件的書籍', 
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 16, color: Colors.grey),
                                ),
                              )
                            : RefreshIndicator(
                                onRefresh: _fetchBooks,
                                child: GridView.builder(
                                  padding: const EdgeInsets.all(16.0),
                                  gridDelegate:
                                      const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 2,
                                      crossAxisSpacing: 16.0,
                                      mainAxisSpacing: 16.0,
                                      childAspectRatio: 0.7,
                                    ),
                                  itemCount: filteredBooks.length, 
                                  itemBuilder: (context, index) {
                                    final book = filteredBooks[index]; 
                                    return InkWell(
                                      onTap: () {
                                        // 🟢 加入 LOG，證明這是從 API 拿到的 ID
                                        print('🖱️ [HomePage] 準備跳轉詳情頁，書籍 ID: ${book.id}, 標題: ${book.title}');
                                        
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) =>
                                                BookDetailPage(book: book), 
                                          ),
                                        );
                                      },
                                      // 🟢 傳入 URL 顯示圖片
                                      child: BookCard(
                                        title: book.title,
                                        price: book.price.toString(),
                                        imageUrl: book.coverImageUrl,
                                      ),
                                    );
                                  },
                                ),
                              ),
          ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xFF364970),
        unselectedItemColor: Colors.grey,
        currentIndex: 0, // 目前在首頁
        onTap: (index) {
          if (index == 0) return; // 已經在首頁
          
          Widget page;
          switch (index) {
            case 1:
              page = const FavoritePage();
              break;
            case 2:
              page = const SellBookPage(); // 賣書
              break;
            case 3:
              page = const ChatPage(); 
              break;
            case 4:
              page = const AccountPage(); // 帳戶
              break;
            default:
              return;
          }
          
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => page),
          ).then((_) {
            // 從其他頁面回來時，順便刷新一下首頁
            _fetchBooks();
          });
        },
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: '首頁'),
          BottomNavigationBarItem(icon: Icon(Icons.favorite_border), label: '收藏'),
          BottomNavigationBarItem(icon: Icon(Icons.add_circle_outline, size: 40), label: '賣書'),
          BottomNavigationBarItem(icon: Icon(Icons.chat_bubble_outline), label: '訊息'), 
          BottomNavigationBarItem(icon: Icon(Icons.person_outline), label: '帳戶'),
        ],
      ),
    );
  }
}

// 🟢 修改後的 BookCard：支援網路圖片
class BookCard extends StatelessWidget {
  final String title;
  final String price;
  final File? imageFile;
  final String? imageUrl; // 新增

  const BookCard({
    super.key,
    required this.title,
    required this.price,
    this.imageFile,
    this.imageUrl,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2.0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10.0),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _buildImage(),
          ),
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8.0),
                Text(
                  'NT\$ $price',
                  style: TextStyle(
                    color: Colors.red[700],
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImage() {
    if (imageUrl != null && imageUrl!.isNotEmpty) {
      return Image.network(
        imageUrl!,
        fit: BoxFit.cover,
        width: double.infinity,
        errorBuilder: (context, error, stackTrace) => Container(
          color: Colors.grey[200],
          child: const Center(child: Icon(Icons.broken_image, color: Colors.grey)),
        ),
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Container(
            color: Colors.grey[100],
            child: const Center(child: CircularProgressIndicator()),
          );
        },
      );
    } else if (imageFile != null) {
      return Image.file(
        imageFile!,
        fit: BoxFit.cover,
        width: double.infinity,
      );
    } else {
      return Container(
        color: Colors.grey[200],
        child: Center(
          child: Icon(Icons.book, size: 50, color: Colors.grey[400]),
        ),
      );
    }
  }
}

// -------------------------------------------------------------------
// Drawer 保持原樣
// -------------------------------------------------------------------
class _AppDrawer extends StatelessWidget {
  final Function(dynamic result) onNavigateToSellPage;
  final List<dynamic> myUploadedBooks; 
  final VoidCallback? onRefresh;

  const _AppDrawer({
    required this.onNavigateToSellPage,
    required this.myUploadedBooks,
    this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          SizedBox(height: MediaQuery.of(context).padding.top + 20),
          ListTile(
            leading: const Icon(Icons.account_circle_outlined, size: 28),
            title: const Text('我的帳戶', style: TextStyle(fontSize: 18)),
            onTap: () async {
              Navigator.pop(context);
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const AccountPage(), 
                ),
              );
              if (onRefresh != null) {
                onRefresh!();
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.chat_bubble_outline, size: 28),
            title: const Text('聊天室', style: TextStyle(fontSize: 18)),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const ChatPage()),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.upload_file_outlined, size: 28),
            title: const Text('我要上架', style: TextStyle(fontSize: 18)),
            onTap: () async {
              Navigator.pop(context);
              final result = await Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const SellBookPage()),
              );
              onNavigateToSellPage(result);
            },
          ),
          ListTile(
            leading: const Icon(Icons.favorite_border, size: 28),
            title: const Text('珍藏/降價提醒', style: TextStyle(fontSize: 18)),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const FavoritePage()),
              );
            },
          ),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------------
// 篩選頁面 Widget (完全保留)
// -------------------------------------------------------------------
class _FilterModal extends StatefulWidget {
  final Map<String, dynamic> appliedFilters;

  const _FilterModal({
    required this.appliedFilters,
  });

  @override
  _FilterModalState createState() => _FilterModalState();
}

class _FilterModalState extends State<_FilterModal> {
  late String? _selectedDateSort;
  late String? _selectedPriceSort;
  late Set<String> _selectedDepartments;
  
  Map<String, List<String>> _collegeData = {};
  bool _isLoading = true;

  List<bool> _isExpanded = []; 
  List<String> _collegeKeys = [];

  @override
  void initState() {
    super.initState();
    _selectedDateSort = widget.appliedFilters['dateSort'];
    _selectedPriceSort = widget.appliedFilters['priceSort'];
    _selectedDepartments = Set<String>.from(widget.appliedFilters['departments'] ?? []);
    _fetchColleges();
  }

  Future<void> _fetchColleges() async {
    try {
      final List<dynamic> data = await bookService.getColleges();
      
      Map<String, List<String>> tempMap = {};
      
      for (var college in data) {
        String cName = college['name'] ?? '其他學院';
        List<dynamic> depts = college['departments'] ?? [];
        
        List<String> dNames = depts.map<String>((d) {
          return d['name'].toString();
        }).toList();
        
        tempMap[cName] = dNames;
      }

      if (mounted) {
        setState(() {
          _collegeData = tempMap;
          _collegeKeys = _collegeData.keys.toList();
          _isExpanded = List.generate(_collegeKeys.length, (_) => false);
          _isLoading = false;
        });
      }
    } catch (e) {
      print('載入學院資料失敗: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _clearFilters() {
    setState(() {
      _selectedDateSort = null; 
      _selectedPriceSort = null;
      _selectedDepartments.clear();
      _isExpanded = List.generate(_collegeKeys.length, (_) => false);
    });
  }

  void _submitFilters() {
    final Map<String, dynamic> newFilters = {
      'dateSort': _selectedDateSort,
      'priceSort': _selectedPriceSort,
      'departments': _selectedDepartments.toList(), 
    };
    Navigator.pop(context, newFilters);
  }

  int _getCollegeSelectionState(String collegeName) {
    final List<String> departments = _collegeData[collegeName] ?? [];
    if (departments.isEmpty) return 0; 

    int selectedCount = 0;
    for (var dept in departments) {
      if (_selectedDepartments.contains(dept)) {
        selectedCount++;
      }
    }

    if (selectedCount == 0) return 0; 
    if (selectedCount == departments.length) return 2; 
    return 1; 
  }

  void _selectAllDepartments(String collegeName, bool select) {
    final List<String> departments = _collegeData[collegeName] ?? [];
    setState(() {
      if (select) {
        _selectedDepartments.addAll(departments);
      } else {
        _selectedDepartments.removeAll(departments);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context), 
        ),
        title: const Text('篩選'),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 1,
        actions: [
          TextButton(
            onPressed: _clearFilters,
            child: const Text('清除', style: TextStyle(fontSize: 16)),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('時間排序', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _buildToggleChip(
                    label: '由近到遠',
                    value: 'newToOld',
                    groupValue: _selectedDateSort,
                    onChanged: (newValue) {
                      setState(() {
                        _selectedDateSort = newValue;
                      });
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildToggleChip(
                    label: '由遠到近',
                    value: 'oldToNew',
                    groupValue: _selectedDateSort,
                    onChanged: (newValue) {
                      setState(() {
                        _selectedDateSort = newValue;
                      });
                    },
                  ),
                ),
              ],
            ),
            
            const SizedBox(height: 30),

            const Text('價格排序', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _buildToggleChip(
                    label: '由低到高',
                    value: 'lowToHigh',
                    groupValue: _selectedPriceSort,
                    onChanged: (newValue) {
                      setState(() {
                        _selectedPriceSort = newValue;
                      });
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildToggleChip(
                    label: '由高到低',
                    value: 'highToLow',
                    groupValue: _selectedPriceSort,
                    onChanged: (newValue) {
                      setState(() {
                        _selectedPriceSort = newValue;
                      });
                    },
                  ),
                ),
              ],
            ),

            const SizedBox(height: 30),

            const Text('科系', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            
            _isLoading 
              ? const Center(child: Padding(
                  padding: EdgeInsets.all(20.0),
                  child: CircularProgressIndicator(),
                ))
              : ExpansionPanelList(
                  elevation: 1, 
                  expansionCallback: (int index, bool isExpanded) {
                    setState(() {
                      _isExpanded[index] = isExpanded;
                    });
                  },
                  children: List.generate(_collegeKeys.length, (index) {
                    final String collegeName = _collegeKeys[index];
                    final List<String> departments = _collegeData[collegeName]!;
                    
                    final int selectionState = _getCollegeSelectionState(collegeName);
                    final bool isFullySelected = (selectionState == 2);
                    final bool isPartiallySelected = (selectionState == 1);

                    return ExpansionPanel(
                      isExpanded: _isExpanded[index],
                      headerBuilder: (BuildContext context, bool isExpanded) {
                        return CheckboxListTile(
                          controlAffinity: ListTileControlAffinity.leading, 
                          activeColor: const Color(0xFF364970),
                          title: Text(
                            collegeName, 
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          tristate: true, 
                          value: isFullySelected ? true : (isPartiallySelected ? null : false),
                          onChanged: (bool? newValue) {
                            _selectAllDepartments(collegeName, newValue == true);
                          },
                        );
                      },

                      body: Container(
                        padding: const EdgeInsets.only(bottom: 16.0),
                        child: ListView(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(), 
                          children: departments.map((department) {
                            final bool isSelected = _selectedDepartments.contains(department);
                            return CheckboxListTile(
                              title: Text(department),
                              value: isSelected,
                              onChanged: (bool? selected) {
                                setState(() {
                                  if (selected == true) {
                                    _selectedDepartments.add(department);
                                  } else {
                                    _selectedDepartments.remove(department);
                                  }
                                });
                              },
                              controlAffinity: ListTileControlAffinity.leading,
                              activeColor: const Color(0xFF364970),
                            );
                          }).toList(),
                        ),
                      ),
                    );
                  }),
                ),
          ],
        ),
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.all(20.0),
        child: ElevatedButton(
          onPressed: _submitFilters,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF364970),
            foregroundColor: Colors.white,
            minimumSize: const Size(double.infinity, 50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: const Text('送出', style: TextStyle(fontSize: 18)),
        ),
      ),
    );
  }

  Widget _buildToggleChip({
    required String label,
    required String value,
    required String? groupValue,
    required ValueChanged<String?> onChanged,
  }) {
    final bool isSelected = (value == groupValue);
    
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (bool selected) {
        onChanged(selected ? value : null);
      },
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : Colors.black,
        fontWeight: FontWeight.bold,
      ),
      backgroundColor: Colors.grey[200],
      selectedColor: const Color(0xFF364970),
      showCheckmark: false,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: isSelected ? const Color(0xFF364970) : Colors.grey[300]!,
        ),
      ),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
    );
  }
}