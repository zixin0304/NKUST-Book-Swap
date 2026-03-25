class Book {
  final int id;
  final String title;
  final int price;
  final String coverImageUrl; // 封面圖 (列表頁用)
  final String sellerName;
  final int sellerId; // ⬇️ 關鍵：用來辨識是否為自己的書
  final String sellerAvatarUrl; // 賣家頭貼
  
  // ⬇️ 詳情頁需要的欄位
  final String isbn;
  final String author;
  final String publisher;
  final String publishDate;
  final String description;
  final String meetLocation;
  
  // 🟢 [新增] 編輯功能需要這兩個 ID 來回填下拉選單
  final int? departmentId;
  final int? collegeId;

  final String departmentName;
  final String collegeName;
  final String status;
  final List<String> images; // 多張圖片的網址列表

  Book({
    required this.id,
    required this.title,
    required this.price,
    required this.coverImageUrl,
    required this.sellerName,
    this.sellerId = 0,
    this.sellerAvatarUrl = '',
    this.isbn = '',
    this.author = '',
    this.publisher = '',
    this.publishDate = '',
    this.description = '',
    this.meetLocation = '',
    
    // 🟢 [新增] 建構子加入這兩個欄位
    this.departmentId,
    this.collegeId,

    this.departmentName = '',
    this.collegeName = '',
    this.status = '上架',
    this.images = const [],
  });

  // 根據 API 規格解析 JSON
  factory Book.fromJson(Map<String, dynamic> json) {
    // 1. 處理圖片列表 (詳情頁通常會有 Images 陣列)
    List<String> imgList = [];
    if (json['Images'] != null && json['Images'] is List) {
      List<dynamic> rawImages = List.from(json['Images']);
      // 依照 SortOrder 排序
      rawImages.sort((a, b) {
        if (a is Map && b is Map) {
          int orderA = a['SortOrder'] ?? 0;
          int orderB = b['SortOrder'] ?? 0;
          return orderA.compareTo(orderB);
        }
        return 0;
      });
      imgList = rawImages.map<String>((item) {
        if (item is Map && item.containsKey('ImageURL')) {
          return item['ImageURL']?.toString() ?? '';
        }
        return '';
      }).where((url) => url.isNotEmpty).toList();
    }
    
    // 2. 處理封面圖 (優先使用 CoverImageURL，沒有則抓第一張圖)
    String cover = json['CoverImageURL'] ?? '';
    if (cover.isEmpty && imgList.isNotEmpty) {
      cover = imgList.first;
    }
    // 反之，如果 imgList 是空的但有封面圖，也可以把封面圖加進列表當作預覽圖
    if (imgList.isEmpty && cover.isNotEmpty) {
      imgList.add(cover);
    }

    // 3. 處理賣家資訊 (相容列表頁扁平結構 與 詳情頁巢狀結構)
    String sName = '匿名賣家';
    int sId = 0;
    String sAvatar = '';
    
    // 情況 A: 詳情頁資料 (Seller 是一個陣列包物件)
    if (json['Seller'] != null && json['Seller'] is List && (json['Seller'] as List).isNotEmpty) {
      final sellerObj = json['Seller'][0]; 
      sName = sellerObj['Name'] ?? '匿名賣家';
      sId = sellerObj['UsersID'] ?? 0;
      sAvatar = sellerObj['AvatarURL'] ?? '';
    } 
    // 情況 B: 列表頁資料 (扁平化結構，直接在根目錄)
    else {
      sName = json['SellerName'] ?? '匿名賣家';
      sAvatar = json['SellerAvatar'] ?? ''; 
      
      if (json['SellerID'] != null) {
        sId = json['SellerID'];
      } else if (json['UsersID'] != null) {
        sId = json['UsersID'];
      }
    }

    return Book(
      id: json['BooksID'] ?? 0,
      title: json['Title'] ?? '未命名書籍',
      // 安全轉型，避免字串 "200" 導致崩潰
      price: json['Price'] is int 
          ? json['Price'] 
          : int.tryParse(json['Price'].toString()) ?? 0,
      coverImageUrl: cover,
      sellerName: sName,
      sellerId: sId, 
      sellerAvatarUrl: sAvatar,
      
      // 其他詳情頁欄位
      isbn: json['ISBN'] ?? '', 
      author: json['Author'] ?? '',
      publisher: json['Publisher'] ?? '',
      publishDate: json['PublishedDate'] ?? '', 
      description: json['Description'] ?? '暫無描述',
      meetLocation: json['MeetLocation'] ?? '',
      
      // 🟢 [新增] 解析 ID，確保編輯時能回填
      collegeId: json['CollegeID'] is int 
          ? json['CollegeID'] 
          : int.tryParse(json['CollegeID']?.toString() ?? ''),
      departmentId: json['DepartmentID'] is int 
          ? json['DepartmentID'] 
          : int.tryParse(json['DepartmentID']?.toString() ?? ''),

      departmentName: json['DepartmentName'] ?? '',
      collegeName: json['CollegeName'] ?? '',
      status: json['Status'] ?? '上架',
      images: imgList,
    );
  }
}