import 'package:flutter/material.dart';
import 'models/book_model.dart';
import 'services/book_service.dart';
import 'book_detail_page.dart';

class SellerPage extends StatefulWidget {
  final int sellerId;
  final String sellerName;
  final String sellerAvatarUrl;

  const SellerPage({
    super.key,
    required this.sellerId,
    required this.sellerName,
    required this.sellerAvatarUrl,
  });

  @override
  _SellerPageState createState() => _SellerPageState();
}

class _SellerPageState extends State<SellerPage> {
  List<Book> _allSellerBooks = []; 
  List<Book> _filteredBooks = []; 
  bool _isLoading = true;

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  Map<String, dynamic> _appliedFilters = {
    'dateSort': null, 
    'priceSort': null, 
    'departments': <String>[], 
  };

  List<dynamic> _colleges = [];

  @override
  void initState() {
    super.initState();
    _initData();
  }

  Future<void> _initData() async {
    await Future.wait([
      _fetchSellerBooks(),
      _fetchColleges(),
    ]);
  }

  Future<void> _fetchColleges() async {
    try {
      final data = await bookService.getColleges();
      if (mounted) {
        setState(() {
          _colleges = data;
        });
      }
    } catch (e) {
      print('載入學院失敗: $e');
    }
  }

  Future<void> _fetchSellerBooks() async {
    setState(() => _isLoading = true);
    try {
      final allBooks = await bookService.getBooks();
      // 過濾出該賣家的書籍
      final sellerBooks = allBooks.where((b) => b.sellerId == widget.sellerId).toList();
      
      if (mounted) {
        setState(() {
          _allSellerBooks = sellerBooks;
          _filteredBooks = sellerBooks; 
          _isLoading = false;
        });
        _applyFilters();
      }
    } catch (e) {
      print('載入賣家書籍失敗: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // 🟢 [邏輯同步] 排序邏輯與 HomePage 完全一致
  void _applyFilters() {
    List<Book> tempBooks = List.from(_allSellerBooks);
    final String? dateSort = _appliedFilters['dateSort'];
    final String? priceSort = _appliedFilters['priceSort'];
    final List<String> departments = List<String>.from(_appliedFilters['departments'] ?? []);

    // 1. 搜尋過濾
    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      tempBooks = tempBooks.where((book) {
        return book.title.toLowerCase().contains(q) ||
               book.author.toLowerCase().contains(q) ||
               book.isbn.contains(q);
      }).toList();
    }

    // 2. 科系篩選
    if (departments.isNotEmpty) {
      tempBooks = tempBooks.where((book) {
        return departments.contains(book.departmentName);
      }).toList();
    }

    // 3. 排序邏輯 (修正為與 HomePage 一致：支援複合排序)
    tempBooks.sort((a, b) {
      int result = 0;
      
      // 先排時間
      if (dateSort != null) {
        if (dateSort == 'oldToNew') {
          // 假設 ID 越大代表越新，或是您有 publishDate 欄位
          // 這裡依照 HomePage 邏輯使用 id 比較，若有 publishDate 請自行替換
          result = a.id.compareTo(b.id); 
        } else {
          result = b.id.compareTo(a.id);
        }
      }
      
      // 若時間相同 (或未選時間排序)，再排價格
      if (result == 0 && priceSort != null) {
        if (priceSort == 'lowToHigh') {
          result = a.price.compareTo(b.price);
        } else {
          result = b.price.compareTo(a.price);
        }
      }
      return result;
    });

    setState(() {
      _filteredBooks = tempBooks;
    });
  }

  Future<void> _showFilterModal() async {
    final Map<String, dynamic>? result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => _FilterModal(
          appliedFilters: _appliedFilters,
          colleges: _colleges, // 將已載入的學院資料傳入
        ),
        fullscreenDialog: true, 
      ),
    );

    if (result != null) {
      setState(() {
        _appliedFilters = result;
        _applyFilters();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('賣家資訊'),
        backgroundColor: const Color(0xFF364970),
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // 賣家資訊區塊
          Container(
            padding: const EdgeInsets.all(20),
            color: Colors.white,
            child: Row(
              children: [
                CircleAvatar(
                  radius: 35,
                  backgroundColor: const Color(0xFF364970),
                  backgroundImage: widget.sellerAvatarUrl.isNotEmpty
                      ? NetworkImage(widget.sellerAvatarUrl)
                      : null,
                  child: widget.sellerAvatarUrl.isEmpty
                      ? const Icon(Icons.person, size: 35, color: Colors.white)
                      : null,
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.sellerName,
                        style: const TextStyle(
                          fontSize: 20, 
                          fontWeight: FontWeight.bold
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '架上書籍：${_allSellerBooks.length} 本',
                        style: TextStyle(color: Colors.grey[600], fontSize: 14),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // 搜尋與篩選列
          Padding(
            padding: const EdgeInsets.all(10.0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: '搜尋賣場書籍...',
                      prefixIcon: const Icon(Icons.search, color: Colors.grey),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(vertical: 0),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onChanged: (val) {
                      _searchQuery = val;
                      _applyFilters();
                    },
                  ),
                ),
                const SizedBox(width: 10),
                InkWell(
                  onTap: _showFilterModal, 
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.grey[300]!), 
                    ),
                    child: const Icon(Icons.filter_list, color: Color(0xFF364970)),
                  ),
                ),
              ],
            ),
          ),

          // 書籍列表
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredBooks.isEmpty
                    ? const Center(child: Text("沒有符合條件的書籍"))
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        itemCount: _filteredBooks.length,
                        itemBuilder: (context, index) {
                          final book = _filteredBooks[index];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            elevation: 2,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            child: InkWell(
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => BookDetailPage(
                                      book: book,
                                      // 如果您希望從賣家頁點進去也可以看到賣家資訊，這裡不需要特別隱藏
                                    ),
                                  ),
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(10.0),
                                child: Row(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: Image.network(
                                        book.coverImageUrl,
                                        width: 80, 
                                        height: 80, 
                                        fit: BoxFit.cover,
                                        errorBuilder: (c,e,s) => Container(width:80, height:80, color:Colors.grey[200], child:const Icon(Icons.book, color:Colors.grey)),
                                      ),
                                    ),
                                    const SizedBox(width: 15),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(book.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold), maxLines: 2, overflow: TextOverflow.ellipsis),
                                          const SizedBox(height: 5),
                                          Text('NT\$ ${book.price}', style: TextStyle(color: Colors.red[700], fontWeight: FontWeight.bold)),
                                          const SizedBox(height: 5),
                                          Text('${book.collegeName} / ${book.departmentName}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: book.status == '上架' ? Colors.green[50] : Colors.grey[100],
                                        borderRadius: BorderRadius.circular(5),
                                      ),
                                      child: Text(
                                        book.status,
                                        style: TextStyle(
                                          color: book.status == '上架' ? Colors.green[700] : Colors.grey,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

// 🟢 [完全同步] 這裡的 _FilterModal 改為與 HomePage 一模一樣的 ExpansionPanelList 樣式
class _FilterModal extends StatefulWidget {
  final Map<String, dynamic> appliedFilters;
  final List<dynamic> colleges;

  const _FilterModal({
    required this.appliedFilters,
    required this.colleges,
  });

  @override
  _FilterModalState createState() => _FilterModalState();
}

class _FilterModalState extends State<_FilterModal> {
  late String? _selectedDateSort;
  late String? _selectedPriceSort;
  late Set<String> _selectedDepartments;
  
  Map<String, List<String>> _collegeData = {};
  List<bool> _isExpanded = []; 
  List<String> _collegeKeys = [];

  @override
  void initState() {
    super.initState();
    _selectedDateSort = widget.appliedFilters['dateSort'];
    _selectedPriceSort = widget.appliedFilters['priceSort'];
    _selectedDepartments = Set<String>.from(widget.appliedFilters['departments'] ?? []);
    
    _processCollegeData();
  }

  // 處理傳入的學院資料，轉換為與 HomePage 相同的 Map 結構
  void _processCollegeData() {
    Map<String, List<String>> tempMap = {};
    
    for (var college in widget.colleges) {
      String cName = college['name'] ?? '其他學院';
      List<dynamic> depts = college['departments'] ?? [];
      
      List<String> dNames = depts.map<String>((d) {
        return d['name'].toString();
      }).toList();
      
      tempMap[cName] = dNames;
    }

    setState(() {
      _collegeData = tempMap;
      _collegeKeys = _collegeData.keys.toList();
      _isExpanded = List.generate(_collegeKeys.length, (_) => false);
    });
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

  // 計算學院的選取狀態：0=未選, 1=部分選, 2=全選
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
            // 1. 時間排序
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
                        // 注意：這裡不清除 PriceSort，與 HomePage 邏輯保持一致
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

            // 2. 價格排序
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
                        // 注意：這裡不清除 DateSort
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

            // 3. 科系篩選 (ExpansionPanelList 樣式)
            const Text('科系', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            
            ExpansionPanelList(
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