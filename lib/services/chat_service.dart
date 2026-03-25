import 'dart:io';
import 'api_service.dart';

class ChatService {
  final ApiService _apiService = ApiService();

  // 1. 獲取聊天列表
  Future<List<dynamic>> getChatRooms() async {
    try {
      final response = await _apiService.get('/chats');
      if (response['status'] == 'success') {
        return response['data'] ?? [];
      }
      return [];
    } catch (e) {
      print('❌ [ChatService] 獲取聊天列表失敗: $e');
      return [];
    }
  }

  // 2. 獲取特定聊天室的訊息記錄
  Future<List<dynamic>> getMessages(String chatRoomId) async {
    try {
      if (chatRoomId.isEmpty) return [];

      print('📡 [ChatService] 正在請求訊息: /chats/$chatRoomId/messages');
      final response = await _apiService.get('/chats/$chatRoomId/messages');
      
      // 🔍 Debug Log: 印出原始回應，確認 Key 是大寫還是小寫
      // print('📥 [ChatService] 訊息 API 原始回應: $response'); 

      if (response['status'] == 'success') {
        final data = response['data'];
        
        // 情境 A: data 是 Map (包含分頁資訊，如 total_messages, messages)
        if (data != null && data is Map) {
          // 🟢 關鍵修正：同時檢查 'messages' (小寫) 和 'Messages' (大寫)
          if (data['messages'] != null) {
             print('✅ [ChatService] 成功取得訊息 (key: messages), 數量: ${(data['messages'] as List).length}');
             return data['messages'];
          }
          if (data['Messages'] != null) {
             print('✅ [ChatService] 成功取得訊息 (key: Messages), 數量: ${(data['Messages'] as List).length}');
             return data['Messages'];
          }
        }
        
        // 情境 B: data 直接就是 List
        if (data is List) {
           print('✅ [ChatService] 成功取得訊息 (data is List), 數量: ${data.length}');
           return data;
        }
        
        print('⚠️ [ChatService] API 回傳 success 但找不到 messages 列表');
      }
      return [];
    } catch (e) {
      print('❌ [ChatService] 獲取訊息失敗: $e');
      return [];
    }
  }

  // 3. 發送訊息
  Future<bool> sendMessage({
    required int receiverId, 
    required String content,
    String messageType = 'TEXT',
  }) async {
    try {
      // 根據之前的經驗，後端似乎吃 camelCase 參數，但回傳 PascalCase
      // 這裡維持之前修正過的版本
      final Map<String, dynamic> body = {
        'receiverId': receiverId,   
        'content': content,          
        'messageType': messageType
      };
      
      print('📤 [ChatService] 發送 Payload: $body');

      final response = await _apiService.post('/chats/messages', body);
      
      if (response['status'] == 'success') {
        return true;
      }
      return false;
    } catch (e) {
      print('❌ [ChatService] 發送訊息失敗: $e');
      return false;
    }
  }

  // 4. 上傳圖片
  Future<String?> uploadImage(File imageFile) async {
    try {
      print('📤 [ChatService] 開始上傳圖片 (File: ${imageFile.path})...');
      
      final response = await _apiService.uploadImage('/v1/upload/image', imageFile);

      print('📥 [ChatService] 上傳回應原始資料: $response');

      if (response['status'] == 'success') {
        final data = response['data'];
        
        // 嘗試解析圖片網址，支援多種格式
        if (data is List && data.isNotEmpty) {
          final item = data[0];
          final url = item['ImageURL'] ?? item['image_url'] ?? item['url'] ?? item['Imageurl'];
          if (url != null) return url.toString();
        } else if (data is Map) {
          final url = data['ImageURL'] ?? data['image_url'] ?? data['url'] ?? data['Imageurl'];
          if (url != null) return url.toString();
        }
        
        print('⚠️ [ChatService] 上傳狀態為 success，但找不到 ImageURL 欄位！');
      } else {
        print('⚠️ [ChatService] 上傳失敗，Status: ${response['status']}, Message: ${response['message']}');
      }
      return null;
    } catch (e) {
      print('❌ [ChatService] 圖片上傳發生例外: $e');
      return null;
    }
  }
}