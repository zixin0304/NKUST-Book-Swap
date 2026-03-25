import 'package:flutter/material.dart';
import 'api_service.dart'; // 同層目錄直接引用

class FavoriteService extends ChangeNotifier {
  // 本地暫存的收藏 ID 列表
  final Set<int> _favoriteBookIds = {};
  
  // 用來存「有開啟通知」的書籍 ID (只有 NotifyType 為 TARGET 或 ANY 時才會加入)
  final Set<int> _alertBookIds = {};

  List<int> get favoriteBookIds => _favoriteBookIds.toList();

  bool isFavorite(int bookId) => _favoriteBookIds.contains(bookId);
  
  // UI 依據這個判斷鈴鐺是否變色
  bool isAlertActive(int bookId) => _alertBookIds.contains(bookId);

  // 🟢 [獲取收藏列表] GET /v1/users/me/favorites
  Future<void> fetchFavorites() async {
    try {
      final response = await apiService.get('/users/me/favorites');

      if (response['status'] == 'success') {
        final List data = response['data'] ?? [];
        
        _favoriteBookIds.clear();
        _alertBookIds.clear(); 

        // 🔍 Debug: 確認後端回傳格式
        if (data.isNotEmpty) {
          print('📥 [FavoriteService] API 回傳第一筆資料範例: ${data[0]}');
        }

        for (var item in data) {
           if (item is Map) {
             // 假設後端回傳的欄位是 BooksID 或 id
             int? id;
             if (item.containsKey('BooksID')) id = item['BooksID'];
             else if (item.containsKey('id')) id = item['id'];

             if (id != null) {
               _favoriteBookIds.add(id);
               
               // 檢查是否有開啟通知 (NotifyType != 'OFF')
               String? notifyType = item['NotifyType'];
               if (notifyType != null && notifyType != 'OFF') {
                 _alertBookIds.add(id);
               }
             }
           }
        }
        notifyListeners();
      }
    } catch (e) {
      print('❌ 獲取收藏列表失敗: $e');
    }
  }

  // 🟢 [切換收藏狀態] POST /favorites/:id (新增) 或 DELETE /favorites/:id (移除)
  Future<void> toggleFavorite(int bookId) async {
    if (_favoriteBookIds.contains(bookId)) {
      // 移除收藏
      _favoriteBookIds.remove(bookId);
      // ✅ [新增] 移除收藏時，同步移除該書的通知狀態 (邏輯上沒收藏就不會有通知)
      _alertBookIds.remove(bookId); 
      notifyListeners();

      try {
        await apiService.delete('/favorites/$bookId');
        print('✅ 已移除收藏: $bookId');
      } catch (e) {
        // 失敗則復原
        _favoriteBookIds.add(bookId); 
        // 注意：這裡復原比較複雜，因為不知道原本是否有通知，暫時只復原收藏狀態
        notifyListeners();
        print('❌ 移除收藏失敗: $e');
        rethrow;
      }
    } else {
      // 加入收藏
      _favoriteBookIds.add(bookId);
      notifyListeners();

      try {
        await apiService.post('/favorites/$bookId', {});
        print('✅ 已加入收藏: $bookId');
      } catch (e) {
        // 失敗則復原
        _favoriteBookIds.remove(bookId);
        notifyListeners();
        print('❌ 加入收藏失敗: $e');
        rethrow;
      }
    }
  }

  // 🟢 [修改通知設定] PUT /v1/favorites/:book_id
  Future<void> updateNotification(int bookId, String notifyType, {double? targetPrice}) async {
    try {
      // ⚠️ [嚴格模式] 這裡「不」先修改 _alertBookIds
      // 我們要等後端點頭才亮燈

      // 🟢 [修正] 將 double 轉為 int，解決後端寫入失敗的問題
      Map<String, dynamic> body = {
        "notifyType": notifyType
      };
      
      if (notifyType == 'TARGET' && targetPrice != null) {
        // 轉成整數 (300.0 -> 300)
        body["targetPrice"] = targetPrice.toInt(); 
      }

      print('🔔 [FavoriteService] 發送 PUT 請求: ID=$bookId, Body=$body');
      
      final response = await apiService.put('/favorites/$bookId', body);
      print('✅ [FavoriteService] 後端回應: $response');

      if (response['status'] == 'success') {
        // 🟢 [確認成功] 後端回應成功後，才更新本地狀態並點亮(或熄滅)鈴鐺
        if (notifyType == 'OFF') {
          _alertBookIds.remove(bookId);
        } else {
          _alertBookIds.add(bookId);
        }
        notifyListeners(); 
      } else {
        throw Exception(response['message'] ?? '設定失敗');
      }
    } catch (e) {
      print('❌ 設定通知失敗: $e');
      rethrow;
    }
  }
}

final favoriteService = FavoriteService();