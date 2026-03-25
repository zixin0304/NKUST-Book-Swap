import 'dart:io'; // 需引入 dart:io 來使用 File
import 'api_service.dart';
import '../models/user_model.dart';

class UserService {
  // API 路徑
  static const String _profilePath = '/users/me';
  
  // 上傳圖片路徑 (包含 /v1)
  static const String _uploadPath = '/v1/upload/image'; 

  // 獲取個人資料
  Future<User> getUserProfile() async {
    try {
      final response = await apiService.get(_profilePath);

      if (response['status'] == 'success') {
        final data = response['data'];
        if (data is Map<String, dynamic>) {
          return User.fromJson(data);
        }
      }
      throw Exception('獲取個人資料失敗：資料格式錯誤');
    } catch (e) {
      print('❌ [UserService] 獲取個人資料失敗: $e');
      throw Exception('獲取個人資料失敗: $e');
    }
  }

  // 上傳頭貼並取得 URL
  Future<String> uploadAvatar(File imageFile) async {
    try {
      final response = await apiService.uploadImage(_uploadPath, imageFile);
      
      // 解析回應
      // 根據 Log 顯示，結構是: "data": { "ImageURL": "http://..." }
      if (response['status'] == 'success') {
        final data = response['data'];
        
        // 修正點：優先檢查 data 是否為 Map (物件)
        if (data is Map && data.containsKey('ImageURL')) {
          return data['ImageURL']; 
        }
        // 保險起見：保留 List 的判斷，以防萬一不同 API 回傳格式不一致
        else if (data is List && data.isNotEmpty) {
          final firstItem = data[0];
          if (firstItem is Map && firstItem.containsKey('ImageURL')) {
            return firstItem['ImageURL'];
          }
        }
      }
      
      throw Exception('上傳成功但找不到 ImageURL，回應資料: $response');
      
    } catch (e) {
      print('❌ [UserService] 上傳頭貼失敗: $e');
      throw Exception('上傳頭貼失敗: $e');
    }
  }

  // 更新個人資料
  Future<void> updateUserProfile({
    required String name,
    required String avatarUrl,
  }) async {
    try {
      final response = await apiService.put(_profilePath, {
        'name': name,
        'avatar_url': avatarUrl,
      });

      if (response['status'] != 'success') {
         throw Exception(response['message'] ?? '更新失敗');
      }
    } catch (e) {
      print('❌ [UserService] 更新個人資料失敗: $e');
      throw Exception('更新個人資料失敗: $e');
    }
  }
}

final userService = UserService();