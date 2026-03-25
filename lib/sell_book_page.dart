import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'dart:math'; 
import 'isbn_scanner_page.dart'; 
import 'services/book_service.dart'; 
import 'models/book_model.dart'; // ✅ [新增] 引入 Book Model

class BookForSale {
  String id;
  String isbn;
  String title;
  String author;
  String publisher;
  String publishDate;
  String price;
  String description;
  String tradingLocation; 
  String status; 
  int? collegeId; 
  int? departmentId;
  String collegeName;
  String departmentName;
  
  List<XFile> images; 
  List<String> existingImageUrls; // ✅ [新增] 存放編輯模式下的舊圖片網址

  BookForSale({
    String? id,
    this.isbn = '',
    this.title = '',
    this.author = '',
    this.publisher = '',
    this.publishDate = '',
    this.price = '',
    this.description = '',
    this.tradingLocation = '',
    this.status = '上架',
    this.collegeId,
    this.departmentId,
    this.collegeName = '',
    this.departmentName = '',
    List<XFile>? images,
    this.existingImageUrls = const [], // ✅ [新增] 初始化
  })  : images = images ?? [],
        id = id ?? 'book_${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(9999)}';
}

class SellBookPage extends StatefulWidget {
  final Book? editBook; // ✅ [修改] 改為接收 Book 物件

  const SellBookPage({super.key, this.editBook});

  @override
  _SellBookPageState createState() => _SellBookPageState();
}

class _SellBookPageState extends State<SellBookPage> {
  final PageController _pageController = PageController();
  int _currentPageIndex = 0;

  final List<BookForSale> _booksToUpload = [];
  late BookForSale _currentBook; 

  // 🟢 控制是否允許關閉頁面的變數
  bool _canPop = false; 
  // 🟢 控制是否正在送出資料 (用來顯示 Loading 遮罩)
  bool _isSubmitting = false;

  final TextEditingController _isbnController = TextEditingController();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _authorController = TextEditingController();
  final TextEditingController _publisherController = TextEditingController();
  final TextEditingController _publishDateController = TextEditingController();
  final TextEditingController _priceController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _tradingLocationController = TextEditingController();

  final ImagePicker _picker = ImagePicker();

  String _isbnError = '';
  String? _priceErrorText;

  bool get isEditing => widget.editBook != null; // ✅ [修改] 判斷邏輯

  List<dynamic> _collegeList = []; 
  int? _selectedCollegeId;
  List<dynamic> _currentDepartments = [];
  int? _selectedDepartmentId;
  
  bool _isLoadingColleges = true; 

  @override
  void initState() {
    super.initState();
    if (isEditing) {
      _initEditMode(widget.editBook!); // ✅ [新增] 初始化編輯模式
    } else {
      _currentBook = BookForSale();
    }

    _fetchColleges();
  }

  // ✅ [新增] 編輯模式初始化邏輯
  void _initEditMode(Book book) {
    _currentBook = BookForSale(
      id: book.id.toString(),
      isbn: book.isbn,
      title: book.title,
      author: book.author,
      publisher: book.publisher,
      // 🟢 修正：使用 book.publishDate (對應 Model)
      publishDate: book.publishDate, 
      price: book.price.toString(),
      description: book.description,
      tradingLocation: book.meetLocation,
      status: book.status,
      // 🟢 修正：現在 Model 有 ID 了，可以取消註解
      collegeId: book.collegeId,
      departmentId: book.departmentId,
      collegeName: book.collegeName,
      departmentName: book.departmentName,
      // 🟢 修正：使用 book.images (對應 Model)
      existingImageUrls: List.from(book.images), 
    );

    // 回填 Controllers
    _isbnController.text = _currentBook.isbn;
    _titleController.text = _currentBook.title;
    _authorController.text = _currentBook.author;
    _publisherController.text = _currentBook.publisher;
    _publishDateController.text = _currentBook.publishDate;
    _priceController.text = _currentBook.price;
    _descriptionController.text = _currentBook.description;
    _tradingLocationController.text = _currentBook.tradingLocation;
    
    _selectedCollegeId = _currentBook.collegeId;
    _selectedDepartmentId = _currentBook.departmentId;
  }

  // 🛠️ 安全轉換 ID 的輔助方法
  int? _parseId(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is String) return int.tryParse(value);
    return null;
  }

  Future<void> _fetchColleges() async {
    try {
      final data = await bookService.getColleges();
      
      if (mounted) {
        setState(() {
          _collegeList = data;
          _isLoadingColleges = false;

          if (_selectedCollegeId != null) {
             _updateDepartmentList(_selectedCollegeId!);
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingColleges = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('無法載入學院資料: ${e.toString().replaceAll('Exception: ', '')}')),
        );
      }
    }
  }

  void _updateDepartmentList(int collegeId) {
    try {
      final college = _collegeList.firstWhere(
        (c) => _parseId(c['id']) == collegeId, 
        orElse: () => null
      );

      if (college != null) {
        setState(() {
          _currentDepartments = college['departments'] ?? [];
          // 如果是編輯模式，且選中的科系還在清單內，保留選取；否則清空
          if (!isEditing || !_currentDepartments.any((d) => _parseId(d['id']) == _selectedDepartmentId)) {
             // 注意：如果是編輯剛進來，_selectedDepartmentId 是有值的，這裡不要誤清
             // 但如果切換了學院，則必須清空
             if (_selectedCollegeId != _currentBook.collegeId) { 
                _selectedDepartmentId = null; 
             }
          }
        });
      }
    } catch (e) {
      print('解析科系資料錯誤: $e');
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _isbnController.dispose();
    _titleController.dispose();
    _authorController.dispose();
    _publisherController.dispose();
    _publishDateController.dispose();
    _priceController.dispose();
    _descriptionController.dispose();
    _tradingLocationController.dispose();
    super.dispose();
  }

  Future<void> _handlePopScope() async {
    // 如果正在送出資料，禁止退出
    if (_isSubmitting) return;

    final bool? shouldPop = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isEditing ? '取消編輯' : '取消上架'),
        content: Text(isEditing 
            ? '確定要取消此次編輯嗎？\n未儲存的內容將會遺失。'
            : '確定要取消上架嗎？\n已填寫的內容將會遺失。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false), 
            child: const Text('繼續', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true), 
            child: const Text('確認離開', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (shouldPop == true) {
      if (!mounted) return;
      Navigator.pop(context);
    }
  }

  // ✅ [新增] 獨立出來的搜尋函式，供「掃描」與「手動輸入」共用
  Future<void> _searchBookInfo(String isbn) async {
    if (isbn.isEmpty) return;

    // 關閉鍵盤
    FocusScope.of(context).unfocus();

    // 顯示 Loading
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (c) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final bookData = await bookService.getBookInfoByIsbn(isbn);
      
      if (mounted) {
        Navigator.pop(context); // 關閉 Loading

        if (bookData != null) {
          // ✅ 成功找到資料，自動填入
          setState(() {
            _titleController.text = bookData['Title'] ?? '';
            _authorController.text = bookData['Author'] ?? '';
            _publisherController.text = bookData['Publisher'] ?? '';
            _publishDateController.text = bookData['PublishedDate'] ?? '';
            
            // 同步更新暫存變數
            _currentBook.title = _titleController.text;
            _currentBook.author = _authorController.text;
            _currentBook.publisher = _publisherController.text;
            _currentBook.publishDate = _publishDateController.text;
          });
          
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('✅ 已自動帶入書籍資訊'), 
              backgroundColor: Colors.green,
              duration: Duration(seconds: 2),
            ),
          );
        } else {
          // ⚠️ 查無資料
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('⚠️ 查無資料，請手動輸入'), 
              backgroundColor: Colors.orange,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context); // 關閉 Loading
        
        // 🔍 解析錯誤訊息，去除 "Exception: " 前綴
        String errorMessage = e.toString();
        if (errorMessage.startsWith('Exception: ')) {
          errorMessage = errorMessage.substring(11);
        }

        print("自動填寫失敗: $e");
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ $errorMessage'), 
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  // ✅ [修改] 掃描 ISBN 後自動帶入資料 (串接共用函式)
  Future<void> _scanIsbn() async {
    setState(() {
      _isbnError = '';
    });
    if (!mounted) return;
    
    // 1. 跳轉到掃描頁
    final String? isbn = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const IsbnScannerPage()),
    );

    if (isbn != null) {
      if (isbn == 'FAIL_TEST') {
        setState(() {
          _isbnError = 'ISBN 掃描失敗，請確認光線充足，或改為手動輸入';
        });
      } else {
        // 填入 ISBN 並觸發搜尋
        _isbnController.text = isbn;
        _currentBook.isbn = isbn;
        _searchBookInfo(isbn); // 呼叫共用搜尋函式
      }
    } else {
      setState(() {
        _isbnError = 'ISBN 掃描已取消';
      });
    }
  }

  Future<void> _pickImages() async {
    if (_currentBook.images.length >= 10) {
      _showErrorSnackBar('最多只能上傳 10 張圖片。');
      return;
    }

    final List<XFile> pickedFiles = await _picker.pickMultiImage(maxWidth: 1024);

    if (pickedFiles.isNotEmpty) {
      setState(() {
        _currentBook.images.addAll(pickedFiles);
        if (_currentBook.images.length > 10) {
          _currentBook.images = _currentBook.images.sublist(0, 10);
        }
      });
    }
  }

  void _saveCurrentPageData() {
    if (_currentPageIndex == 0) {
      _currentBook.isbn = _isbnController.text.trim();
      _currentBook.title = _titleController.text.trim();
      _currentBook.author = _authorController.text.trim();
      _currentBook.publisher = _publisherController.text.trim();
      _currentBook.publishDate = _publishDateController.text.trim();
    } else if (_currentPageIndex == 1) {
      _currentBook.price = _priceController.text.trim();
      _currentBook.description = _descriptionController.text.trim();
      _currentBook.tradingLocation = _tradingLocationController.text.trim();
      _currentBook.collegeId = _selectedCollegeId;
      _currentBook.departmentId = _selectedDepartmentId;
      
      if (_selectedCollegeId != null && _collegeList.isNotEmpty) {
          final c = _collegeList.firstWhere((e) => _parseId(e['id']) == _selectedCollegeId, orElse: () => null);
          if (c != null) _currentBook.collegeName = c['name'] ?? '';
      }
      if (_selectedDepartmentId != null && _currentDepartments.isNotEmpty) {
          final d = _currentDepartments.firstWhere((e) => _parseId(e['id']) == _selectedDepartmentId, orElse: () => null);
          if (d != null) _currentBook.departmentName = d['name'] ?? '';
      }
    }
  }

  void _nextPage() {
    setState(() {
      _priceErrorText = null;
    });

    if (_currentPageIndex == 0) {
      if (_titleController.text.trim().isEmpty) { _showErrorSnackBar('請填寫「書名」。'); return; }
    } else if (_currentPageIndex == 1) {
      if (_priceController.text.trim().isEmpty) { _showErrorSnackBar('請填寫「書籍售價」。'); return; }
      
      // 🟢 [修正] 嚴格檢查是否為整數，避免傳送小數給 API
      if (int.tryParse(_priceController.text.trim()) == null) {
        setState(() { _priceErrorText = '請輸入整數金額 (API 不支援小數)。'; });
        return;
      }
      if (_descriptionController.text.trim().isEmpty) { _showErrorSnackBar('請填寫「商品描述」。'); return; }
      if (_tradingLocationController.text.trim().isEmpty) { _showErrorSnackBar('請填寫「面交地點」。'); return; }
      
      if (_selectedCollegeId == null) { _showErrorSnackBar('請選擇「學院」。'); return; }
      if (_selectedDepartmentId == null) { _showErrorSnackBar('請選擇「科系」。'); return; }
      
      // ✅ [修改] 編輯模式下如果有舊圖片，也可以通過
      if (!isEditing && _currentBook.images.isEmpty) { _showErrorSnackBar('請至少上傳一張照片。'); return; }
    }

    _saveCurrentPageData();
    if (_currentPageIndex < 2) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  void _prevPage() {
    _saveCurrentPageData();
    if (_currentPageIndex > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _resetFormForNextBook() async {
    FocusScope.of(context).unfocus(); 
    await Future.delayed(const Duration(milliseconds: 300)); 

    if (!mounted) return;

    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('暫存並新增下一本'),
        content: const Text('目前這本書的資料將會暫存，並清空表單讓您填寫下一本。\n\n確定要繼續嗎？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('確定', style: TextStyle(color: Color(0xFF364970))),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    _booksToUpload.add(_currentBook);
    _currentBook = BookForSale();

    _isbnController.clear();
    _titleController.clear();
    _authorController.clear();
    _publisherController.clear();
    _publishDateController.clear();
    _priceController.clear();
    _descriptionController.clear();
    _tradingLocationController.clear();

    setState(() {
      _selectedCollegeId = null;
      _selectedDepartmentId = null;
      _currentDepartments = [];
      _isbnError = '';
      _priceErrorText = null;
    });

    _pageController.jumpToPage(0);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已暫存，請輸入下一本書的資料。')),
    );
  }

  Future<void> _editPreviousBook() async {
    if (_booksToUpload.isEmpty) return;

    FocusScope.of(context).unfocus(); 
    await Future.delayed(const Duration(milliseconds: 300)); 

    if (!mounted) return;

    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('編輯上一本'),
        content: const Text('確定要回頭編輯上一本書嗎？\n(目前正在填寫的這本資料將會被放入暫存列的最後)'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('確定', style: TextStyle(color: Color(0xFF364970))),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    _booksToUpload.add(_currentBook); 
    _currentBook = _booksToUpload.removeAt(_booksToUpload.length - 2); 
    
    _isbnController.text = _currentBook.isbn;
    _titleController.text = _currentBook.title;
    _authorController.text = _currentBook.author;
    _publisherController.text = _currentBook.publisher;
    _publishDateController.text = _currentBook.publishDate;
    _priceController.text = _currentBook.price;
    _descriptionController.text = _currentBook.description;
    _tradingLocationController.text = _currentBook.tradingLocation;
    
    _selectedCollegeId = _currentBook.collegeId;
    if (_selectedCollegeId != null) _updateDepartmentList(_selectedCollegeId!);
    _selectedDepartmentId = _currentBook.departmentId;

    setState(() {});
    _pageController.jumpToPage(2);
    
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已切換至上一本書')),
    );
  }

  // ✅ 修正後的 _submit 方法
  Future<void> _submit() async {
    FocusScope.of(context).unfocus(); 
    await Future.delayed(const Duration(milliseconds: 200));

    _saveCurrentPageData();
    
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isEditing ? '確認更新' : '確認上架'), // ✅ [修改] 標題
        content: const Text('請再次確認內容是否正確。'), 
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('再檢查一下', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(isEditing ? '確認更新' : '確認上架', style: const TextStyle(color: Color(0xFF364970))),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    // 🟢 開始 Loading
    setState(() {
      _isSubmitting = true;
    });

    try {
      if (isEditing) {
         print('🚀 [SellBookPage] 準備送出更新 (Update)...');
         print('   - ID: ${_currentBook.id}');
         print('   - Title: ${_currentBook.title}');
         print('   - Price: ${_currentBook.price}');
         
         // 🟢 [優化] 使用原始輸入日期 (不自動轉換格式)
         
         // ✅ [新增] 呼叫編輯 API
         await bookService.updateBook(
          bookId: int.parse(_currentBook.id), 
          title: _currentBook.title,
          author: _currentBook.author,
          publisher: _currentBook.publisher,
          publishedDate: _currentBook.publishDate, // 使用原始日期
          // 🟢 由於前面做了驗證，這裡 int.parse 安全
          price: int.parse(_currentBook.price), 
          description: _currentBook.description,
          meetLocation: _currentBook.tradingLocation,
          collegeId: _selectedCollegeId!,
          departmentId: _selectedDepartmentId!,
          status: _currentBook.status,
          // ❌ [移除] 編輯模式不傳送 imageUrls，因為後端不支援
         );
      } else {
         print('🚀 [Debug] 準備送出新增 (Upload)...');
         
         // 🟢 對於新增，也做同樣的日期格式保護
         // String formattedDate = _currentBook.publishDate.replaceAll('/', '-');

         // 呼叫上架 API
         await bookService.uploadBook(
          isbn: _currentBook.isbn, 
          title: _currentBook.title,
          author: _currentBook.author, 
          publisher: _currentBook.publisher,
          publishedDate: _currentBook.publishDate, // 使用原始日期
          price: _currentBook.price,
          description: _currentBook.description,
          meetLocation: _currentBook.tradingLocation,
          collegeId: _selectedCollegeId!,       
          departmentId: _selectedDepartmentId!, 
          status: '上架',
          images: _currentBook.images,
        );
      }

      print('✅ [Debug] 操作成功！');

      if (!mounted) return;
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(isEditing ? '更新成功！' : '上架成功！'), backgroundColor: Colors.green),
      );
      
      // 🟢 結束 Loading 並允許退出
      setState(() {
        _isSubmitting = false;
        _canPop = true;
      });

      // 🟢 🔥 終極修正：使用 addPostFrameCallback 確保安全跳轉
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          // 如果是編輯，回傳 true 讓上一頁刷新
          Navigator.of(context).pop(true);
        }
      });

    } catch (e) {
      print('❌ [Debug] 送出失敗: $e'); // 🟢 Log
      if (!mounted) return;
      // 發生錯誤，取消 Loading
      setState(() {
        _isSubmitting = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${isEditing ? "更新" : "上架"}失敗: ${e.toString().replaceAll('Exception: ', '')}'), backgroundColor: Colors.red),
      );
    }
  }

  void _showErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _canPop, 
      onPopInvoked: (didPop) async {
        if (didPop) return;
        await _handlePopScope(); 
      },
      // 🟢 使用 Stack 包覆整個頁面，以便在最上層顯示 Loading 遮罩
      child: Stack(
        children: [
          Scaffold(
            backgroundColor: Colors.white,
            appBar: AppBar(
              title: Text(isEditing ? '編輯書籍' : '我要上架'),
              centerTitle: true,
              backgroundColor: const Color(0xFF364970),
              foregroundColor: Colors.white,
              leading: IconButton(
                icon: const Icon(Icons.close),
                onPressed: () async {
                  await _handlePopScope();
                },
              ),
            ),
            body: PageView(
              controller: _pageController,
              physics: const NeverScrollableScrollPhysics(),
              onPageChanged: (index) {
                setState(() {
                  _currentPageIndex = index;
                });
              },
              children: [
                _buildPageOne(context),
                _buildPageTwo(context),
                _buildPageThree(context),
              ],
            ),
          ),
          
          // 🟢 Loading 遮罩層
          if (_isSubmitting)
            Container(
              color: Colors.black54, // 半透明黑色背景
              child: const Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPageOne(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 30.0, vertical: 20.0),
      child: Column(
        children: [
          _buildTextFieldWithIcon(
            controller: _isbnController,
            label: 'ISBN',
            hint: isEditing ? 'ISBN 不可修改' : '請掃描或手動輸入 ISBN 碼 (選填)', // ✅ [修改] 提示文字
            icon: Icons.camera_alt,
            enabled: !isEditing, // ✅ [修改] 編輯模式下鎖定
            onIconPressed: _scanIsbn,
            // 🟢 [新增] 允許鍵盤輸入後觸發搜尋
            textInputAction: TextInputAction.search,
            onSubmitted: (value) {
                _currentBook.isbn = value;
                _searchBookInfo(value);
            },
            onChanged: (value) {
              if (_isbnError.isNotEmpty) setState(() => _isbnError = '');
            },
          ),
          if (_isbnError.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8.0, left: 12.0),
              child: Row(
                children: [
                  const Icon(Icons.error, color: Colors.red, size: 16),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_isbnError, style: const TextStyle(color: Colors.red))),
                ],
              ),
            ),
          const SizedBox(height: 25),
          
          _buildTextField(
            controller: _titleController, 
            label: '書名', 
            hint: isEditing ? '書名不可修改' : '請手動輸入書名 (必填)', // ✅ [修改] 提示文字
            enabled: !isEditing, // ✅ [修改] 編輯模式下鎖定
          ),
          
          const SizedBox(height: 25),
          _buildTextField(
            controller: _authorController, 
            label: '作者', 
            hint: '請手動輸入作者 (選填)',
          ),
          const SizedBox(height: 25),
          _buildTextField(controller: _publisherController, label: '出版社', hint: '請手動輸入出版社 (選填)'),
          const SizedBox(height: 25),
          _buildTextField(controller: _publishDateController, label: '出版時間', hint: '例如：2023/11 (選填)'),
          const SizedBox(height: 50),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // 編輯模式不顯示「編輯上一本」
              !isEditing && _booksToUpload.isNotEmpty
                  ? TextButton(onPressed: _editPreviousBook, child: const Text('« 編輯上一本', style: TextStyle(fontSize: 16, color: Colors.grey)))
                  : TextButton(
                      onPressed: () async {
                        await _handlePopScope();
                      }, 
                      child: const Text('取消', style: TextStyle(fontSize: 16, color: Colors.grey))
                    ),
              ElevatedButton(onPressed: _nextPage, style: _buildButtonStyle(), child: const Text('下一步', style: TextStyle(fontSize: 18))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPageTwo(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 30.0, vertical: 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildTextField(
            controller: _priceController,
            label: '書籍售價',
            hint: '請輸入價格 (必填)',
            // 🟢 [修正] 移除 decimal: true，限制只能輸入數字 (iOS 可能還是會顯示標點，需靠 validator 把關)
            keyboardType: TextInputType.number, 
            errorText: _priceErrorText,
            onChanged: (value) {
              if (value.isEmpty) {
                if (_priceErrorText != null) setState(() => _priceErrorText = null);
              } else {
                // 🟢 [修正] 嚴格檢查是否為整數
                final bool isInt = int.tryParse(value) != null;
                if (!isInt) {
                  setState(() => _priceErrorText = '「書籍售價」必須是整數。');
                } else {
                  if (_priceErrorText != null) setState(() => _priceErrorText = null);
                }
              }
            },
          ),
          const SizedBox(height: 25),
          const Text('商品描述 (必填)', style: TextStyle(color: Colors.grey, fontSize: 12)),
          TextField(
            controller: _descriptionController,
            maxLines: 4,
            decoration: const InputDecoration(
              hintText: '描述書本狀況... (必填)',
              border: OutlineInputBorder(borderSide: BorderSide(color: Colors.grey)),
              focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: Color(0xFF364970), width: 2.0)),
            ),
          ),
          const SizedBox(height: 25),
          _buildTextField(controller: _tradingLocationController, label: '面交地點', hint: '請輸入面交地點 (必填)'),
          const SizedBox(height: 25),
          const Text('商品狀態', style: TextStyle(fontSize: 16)),
          Row(children: [_buildRadio('上架'), _buildRadio('等待面交'), _buildRadio('下架')]),
          const SizedBox(height: 10),
          
          // ⬇️ 學院下拉選單 (API 資料)
          _isLoadingColleges 
              ? const Center(child: CircularProgressIndicator())
              : _buildApiDropdown(
                label: '學院',
                hint: '請選擇學院 (必填)',
                value: _selectedCollegeId,
                items: _collegeList.map((c) => DropdownMenuItem<int>(
                  value: _parseId(c['id']), 
                  child: Text(c['name'] ?? '未知'),
                )).toList(),
                onChanged: (newValue) {
                  if (newValue != null) {
                    setState(() {
                      _selectedCollegeId = newValue;
                      _updateDepartmentList(newValue);
                    });
                  }
                },
              ),
              
          const SizedBox(height: 25),
          
          // ⬇️ 科系下拉選單
          _buildApiDropdown(
            label: '科系',
            hint: '請選擇科系 (必填)',
            value: _selectedDepartmentId,
            items: _currentDepartments.map((d) => DropdownMenuItem<int>(
              value: _parseId(d['id']), 
              child: Text(d['name'] ?? '未知'),
            )).toList(),
            onChanged: (newValue) {
              if (newValue != null) setState(() => _selectedDepartmentId = newValue);
            },
            disabled: _selectedCollegeId == null || _currentDepartments.isEmpty,
          ),
          
          const SizedBox(height: 25),
          const Text('照片上傳', style: TextStyle(fontSize: 16)),
          const SizedBox(height: 10),
          
          // ✅ [修改] 圖片顯示區域：編輯模式下只顯示舊圖且不可操作
          Container(
            height: 200,
            width: double.infinity,
            decoration: BoxDecoration(border: Border.all(color: Colors.grey), borderRadius: BorderRadius.circular(8)),
            child: (isEditing && _currentBook.existingImageUrls.isNotEmpty)
                ? GridView.builder(
                    padding: const EdgeInsets.all(8.0),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 8.0, mainAxisSpacing: 8.0),
                    itemCount: _currentBook.existingImageUrls.length,
                    itemBuilder: (context, index) {
                       return ClipRRect(
                         borderRadius: BorderRadius.circular(8),
                         child: Image.network(
                           _currentBook.existingImageUrls[index],
                           fit: BoxFit.cover,
                           errorBuilder: (context, error, stackTrace) => Container(color: Colors.grey[300], child: const Icon(Icons.broken_image)),
                         ),
                       );
                    },
                  )
                : _currentBook.images.isEmpty
                    ? Center(child: Icon(Icons.image, size: 50, color: Colors.grey[400]))
                    : GridView.builder(
                        padding: const EdgeInsets.all(8.0),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, crossAxisSpacing: 8.0, mainAxisSpacing: 8.0),
                        itemCount: _currentBook.images.length,
                        itemBuilder: (context, index) {
                          return Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Image.file(
                                File(_currentBook.images[index].path),
                                fit: BoxFit.cover,
                                width: double.infinity,
                                height: double.infinity,
                                cacheWidth: 200, 
                              ),
                              Positioned(
                                top: -8,
                                right: -8,
                                child: InkWell(
                                  onTap: () => setState(() => _currentBook.images.removeAt(index)),
                                  child: const CircleAvatar(radius: 12, backgroundColor: Colors.red, child: Icon(Icons.close, size: 14, color: Colors.white)),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
          ),
          
          // ✅ [修改] 編輯模式下隱藏「從附件選擇圖片」，因為 API 暫不支援修改圖片
          if (!isEditing)
             TextButton.icon(onPressed: _pickImages, icon: const Icon(Icons.attach_file), label: const Text('從附件選擇圖片'))
          else
             const Padding(
               padding: EdgeInsets.only(top: 8.0),
               child: Text("※ 編輯模式暫不支援修改圖片", style: TextStyle(color: Colors.orange, fontSize: 12)),
             ),

          const SizedBox(height: 30),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(onPressed: _prevPage, child: const Text('上一步', style: TextStyle(fontSize: 16, color: Colors.grey))),
              ElevatedButton(onPressed: _nextPage, style: _buildButtonStyle(), child: const Text('下一步', style: TextStyle(fontSize: 18))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPageThree(BuildContext context) {
    // 移除 log
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 30.0, vertical: 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
           _buildInfoRow('ISBN', _currentBook.isbn),
           _buildInfoRow('書名', _currentBook.title),
           _buildInfoRow('作者', _currentBook.author),
           _buildInfoRow('出版社', _currentBook.publisher),
           _buildInfoRow('出版時間', _currentBook.publishDate),
           _buildInfoRow('書籍售價', _currentBook.price),
           _buildInfoRow('商品描述', _currentBook.description),
           _buildInfoRow('面交地點', _currentBook.tradingLocation),
           _buildInfoRow('商品狀態', _currentBook.status),
           // 這裡顯示中文名稱 (存放在 BookForSale 中)
           _buildInfoRow('科系用書', '${_currentBook.collegeName} / ${_currentBook.departmentName}'),
           _buildInfoRow('圖片數量', '${isEditing ? _currentBook.existingImageUrls.length : _currentBook.images.length} 張'),

          if (!isEditing && _currentBook.images.isNotEmpty)
            Container(
              height: 100,
              margin: const EdgeInsets.only(top: 10),
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _currentBook.images.length,
                itemBuilder: (context, index) => Padding(
                  padding: const EdgeInsets.only(right: 8.0), 
                  child: Image.file(
                    File(_currentBook.images[index].path),
                    cacheWidth: 100, 
                  ),
                ),
              ),
            ),

          const SizedBox(height: 50),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: _prevPage,
                child: const Text('上一步', style: TextStyle(fontSize: 16, color: Colors.grey)),
              ),
              Row(
                children: [
                  if (!isEditing) 
                    ElevatedButton(
                      onPressed: _resetFormForNextBook,
                      style: _buildButtonStyle(isPrimary: false),
                      child: const Text('下一本', style: TextStyle(fontSize: 18)),
                    ),
                  if (!isEditing) const SizedBox(width: 10),
                  
                  ElevatedButton(
                    onPressed: _submit,
                    style: _buildButtonStyle(),
                    child: Text(isEditing ? '確認修改' : '上架', style: const TextStyle(fontSize: 18)),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
  
  Widget _buildTextField({
    required TextEditingController controller, 
    required String label, 
    String? hint, 
    TextInputType? keyboardType, 
    String? errorText, 
    ValueChanged<String>? onChanged,
    bool enabled = true, 
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      onChanged: onChanged,
      enabled: enabled, 
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 14, color: Colors.grey),
        errorText: errorText,
        filled: !enabled,
        fillColor: !enabled ? Colors.grey[200] : null,
        border: const UnderlineInputBorder(borderSide: BorderSide(color: Colors.grey)),
        enabledBorder: const UnderlineInputBorder(borderSide: BorderSide(color: Colors.grey)),
        focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFF364970))),
      ),
    );
  }
  
  Widget _buildTextFieldWithIcon({
    required TextEditingController controller, 
    required String label, 
    required String hint, 
    required IconData icon, 
    required VoidCallback onIconPressed, 
    ValueChanged<String>? onChanged,
    bool enabled = true, 
    TextInputAction? textInputAction,
    ValueChanged<String>? onSubmitted,
  }) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      enabled: enabled, 
      textInputAction: textInputAction, 
      onSubmitted: onSubmitted, 
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 14, color: Colors.grey),
        filled: !enabled,
        fillColor: !enabled ? Colors.grey[200] : null,
        border: const UnderlineInputBorder(borderSide: BorderSide(color: Colors.grey)),
        enabledBorder: const UnderlineInputBorder(borderSide: BorderSide(color: Colors.grey)),
        focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFF364970))),
        suffixIcon: IconButton(
          icon: Icon(icon, color: enabled ? const Color(0xFF364970) : Colors.grey), 
          onPressed: enabled ? onIconPressed : null,
        ),
      ),
    );
  }

  Widget _buildApiDropdown({required String label, required String hint, int? value, required List<DropdownMenuItem<int>> items, required ValueChanged<int?> onChanged, bool disabled = false}) {
    return DropdownButtonFormField<int>(
      value: value,
      items: items,
      onChanged: disabled ? null : onChanged,
      decoration: InputDecoration(labelText: label, hintText: hint, hintStyle: const TextStyle(fontSize: 14, color: Colors.grey), filled: disabled, fillColor: Colors.grey[100], border: const UnderlineInputBorder(borderSide: BorderSide(color: Colors.grey)), enabledBorder: const UnderlineInputBorder(borderSide: BorderSide(color: Colors.grey)), focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFF364970))), disabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.grey[300]!))),
      isExpanded: true,
    );
  }
  
  Widget _buildRadio(String value) {
    return Row(mainAxisSize: MainAxisSize.min, children: [Radio<String>(value: value, groupValue: _currentBook.status, onChanged: (String? newValue) { if (newValue != null) setState(() => _currentBook.status = newValue); }), Text(value)]);
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [SizedBox(width: 80, child: Text(label, style: const TextStyle(fontSize: 16, color: Colors.grey))), const SizedBox(width: 20), Expanded(child: Text(value.isEmpty ? '(未填寫)' : value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)))]),
    );
  }

  ButtonStyle _buildButtonStyle({bool isPrimary = true}) {
    return ElevatedButton.styleFrom(backgroundColor: isPrimary ? const Color(0xFF364970) : Colors.white, foregroundColor: isPrimary ? Colors.white : const Color(0xFF364970), side: isPrimary ? null : const BorderSide(color: Color(0xFF364970)), padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)));
  }
}