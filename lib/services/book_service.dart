// import 'dart:convert';
import 'dart:io'; 
import 'package:image_picker/image_picker.dart';
import 'api_service.dart'; 
import '../models/book_model.dart'; 

class BookService {
  static const String _bookBasePath = '/books'; 
  static const String _collegeBasePath = '/metadata/departments';
  static const String _imageUploadPath = '/v1/upload/image'; 
   

  // 獲取書籍列表 (已修正解析邏輯)
  Future<List<Book>> getBooks() async {
    try {
      final response = await apiService.get(_bookBasePath);
      
      if (response['status'] == 'success') {
        final rawData = response['data'];
        List<dynamic> list = [];

        // 🟢 修正點：處理 API 的巢狀結構
        if (rawData is Map && rawData.containsKey('data') && rawData['data'] is List) {
          list = rawData['data'];
        } 
        else if (rawData is List) {
          list = rawData;
        }

        return list.map((json) => Book.fromJson(json)).toList();
      } else {
        throw Exception(response['message'] ?? '獲取書籍列表失敗');
      }
    } catch (e) {
      throw Exception('獲取書籍列表失敗: $e');
    }
  }

  Future<List<dynamic>> getColleges() async {
    try {
      final response = await apiService.get(_collegeBasePath);
      if (response['status'] == 'success' && response['data'] is List) {
        return response['data'];
      }
      return []; 
    } catch (e) {
      return []; 
    }
  }

  Future<Book> getBookDetail(int bookId) async {
    try {
      final response = await apiService.get('$_bookBasePath/$bookId');
      if (response['status'] == 'success') {
        final data = response['data'];
        if (data is Map<String, dynamic>) {
          return Book.fromJson(data);
        } else if (data is List && data.isNotEmpty) {
          return Book.fromJson(data[0]);
        }
      }
      throw Exception('找不到該書籍資料或資料格式錯誤');
    } catch (e) {
      throw Exception('獲取書籍詳情失敗: $e');
    }
  }

  // ✅ [修改] 透過 ISBN 查詢書籍資訊
  Future<Map<String, dynamic>?> getBookInfoByIsbn(String isbn) async {
    try {
      print('🔍 [BookService] 正在透過 ISBN 查詢書籍: $isbn');
      
      final response = await apiService.get('/books/isbn/$isbn');
      
      print('📥 [BookService] API 原始回傳內容: $response'); 

      if (response['status'] == 'success') {
        final data = response['data'];
        
        // 🟢 修正：同時支援 Map (物件) 與 List (陣列) 格式
        if (data is Map) {
           print('✅ [BookService] 查詢成功 (Map): $data');
           return Map<String, dynamic>.from(data);
        } 
        else if (data is List && data.isNotEmpty) {
          print('✅ [BookService] 查詢成功 (List): ${data[0]}');
          return data[0]; 
        } else {
           print('⚠️ [BookService] status為success，但 data 為空或格式不符: $data');
        }
      } else {
         print('⚠️ [BookService] status 不為 success: ${response['status']}');
      }
      return null;
    } catch (e) {
      print('❌ [BookService] ISBN 查詢失敗: $e');
      rethrow; 
    }
  }

  // 獲取「我發布的書籍」 (前端過濾版)
  Future<List<Book>> getMyBooks(int currentUserId) async {
    try {
      print('🚀 [BookService] 正在獲取我的書籍 (過濾 UserID: $currentUserId)');
      final List<Book> allBooks = await getBooks();
      final myBooks = allBooks.where((book) => book.sellerId == currentUserId).toList();
      return myBooks;
    } catch (e) {
      print('❌ [BookService] 獲取我的書籍失敗: $e');
      return [];
    }
  }

  // ✅ [修改] 將上傳單張圖片的方法改為公開 (public)，供 SellBookPage 編輯時使用
  Future<String> uploadImageFile(XFile image) async {
    try {
      final response = await apiService.uploadImage(_imageUploadPath, File(image.path));
      if (response['status'] == 'success') {
        final data = response['data'];
        
        if (data is Map && data.containsKey('ImageURL')) {
           return data['ImageURL'];
        }
        if (data is List && data.isNotEmpty) {
          final firstItem = data[0];
          if (firstItem is Map && firstItem.containsKey('ImageURL')) {
            return firstItem['ImageURL']; 
          }
        }
      }
      throw Exception('圖片上傳失敗');
    } catch (e) {
      throw e; 
    }
  }

  Future<bool> uploadBook({
    required String isbn,
    required String title,
    required String author,
    required String publisher,
    required String publishedDate, 
    required String price,
    required String description,
    required String meetLocation,
    required int collegeId,        
    required int departmentId,     
    required String status,        
    required List<XFile> images,
  }) async {
    
    List<String> uploadedImageUrls = [];
    try {
      // 1. 先逐張上傳圖片
      for (var image in images) {
        String url = await uploadImageFile(image); // 改用公開方法
        uploadedImageUrls.add(url);
      }
    } catch (e) {
      throw Exception('圖片上傳失敗: $e');
    }

    // 2. 構建書籍資料
    final Map<String, dynamic> bookData = {
      "ISBN": isbn,
      "Title": title,
      "Author": author,
      "Publisher": publisher,
      "PublishedDate": publishedDate,
      "Price": int.tryParse(price) ?? 0, 
      "Description": description,
      "MeetLocation": meetLocation,
      "CollegeID": collegeId,       
      "DepartmentID": departmentId, 
      "Status": status,
      "ImageURLs": uploadedImageUrls // 將圖片網址陣列帶入
    };

    try {
      // 3. 送出書籍資料
      final response = await apiService.post(_bookBasePath, bookData);
      if (response['status'] == 'success') {
        return true;
      } else {
        throw Exception(response['message'] ?? '上架失敗');
      }
    } catch (e) {
      throw Exception('上架失敗: $e');
    }
  }

  // ✅ [修改] 更新書籍資訊 (編輯模式用)
  // 新增 imageUrls 參數，支援圖片更新
  Future<bool> updateBook({
    required int bookId,
    required String title,
    required String author,
    required String publisher,
    required String publishedDate,
    required int price, 
    required String description,
    required String meetLocation,
    required int collegeId,
    required int departmentId,
    required String status,
  }) async {
    // 準備 Request Body
    final Map<String, dynamic> body = {
      "Title": title,
      "Author": author,
      "Publisher": publisher,
      "PublishedDate": publishedDate,
      "Price": price,
      "Description": description,
      "MeetLocation": meetLocation,
      "DepartmentID": departmentId,
      "CollegeID": collegeId,
      "Status": status,
    };

    try {
      print('🚀 [BookService] 更新書籍 ID: $bookId, Body: $body');
      
      final response = await apiService.put('$_bookBasePath/$bookId', body);
      
      if (response['status'] == 'success') {
        return true;
      } else {
        throw Exception(response['message'] ?? '更新失敗');
      }
    } catch (e) {
      print('❌ [BookService] 更新書籍失敗: $e');
      throw e;
    }
  }
}

final bookService = BookService();