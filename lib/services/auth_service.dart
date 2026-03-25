import 'package:shared_preferences/shared_preferences.dart';
import 'api_service.dart';

/// 身份驗證服務，處理登入、註冊、重設密碼及驗證碼發送等邏輯。
class AuthService {
  // 儲存從 API 取得的 Token
  String? _authToken;

  String? get authToken => _authToken;

  // ---------------- 輔助函式 (Token 存儲與驗證) ----------------

  /// 將 Token 存入本機儲存空間
  Future<void> _saveToken(String token) async {
    _authToken = token;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('authToken', token);
  }

  /// 從本機讀取 Token (App 啟動時使用)
  Future<void> loadToken() async {
    final prefs = await SharedPreferences.getInstance();
    _authToken = prefs.getString('authToken');
  }

  // ---------------- 核心功能 ----------------

  /// 登入功能
  Future<String?> login(String email, String password) async {
    const String endpoint = '/auth/login';
    try {
      final response = await apiService.post(endpoint, {
        'email': email,
        'password': password,
      });

      // 🎯 修正點 1: 直接將 data 視為 Map 存取 (保留您的修正)
      final data = response['data'];
      final token = data is Map ? data['token'] : null;

      if (token is String && token.isNotEmpty) {
        await _saveToken(token); // 儲存 Token
        return token;
      } else {
        // 雖然 API 返回成功狀態碼，但數據結構不符合預期
        throw Exception('登入成功，但伺服器未提供有效的 Token。');
      }
    } catch (e) {
      rethrow;
    }
  }

  /// 註冊或忘記密碼時，發送 Email 驗證碼
  Future<bool> sendOtp(String email, String type) async {
    if (type != 'registration' && type != 'forgot_password') {
      throw Exception('無效的驗證碼請求類型。必須是 "registration" 或 "forgot_password"。');
    }
    const String endpoint = '/notifications/send-otp';
    try {
      await apiService.post(endpoint, {'email': email, 'type': type});
      return true;
    } catch (e) {
      rethrow;
    }
  }

  /// 學生註冊功能
  Future<bool> register(
      String email,
      String password,
      String name,
      String otp_code,
      String avatar_url,
      ) async {
    const String endpoint = '/auth/register';

    try {
      final response = await apiService.post(endpoint, {
        'email': email,
        'password': password,
        'name': name,
        'otp_code': otp_code,
        'avatar_url': avatar_url,
      });

      // 🎯 修正點 2: 直接將 data 視為 Map 存取 (保留您的修正)
      final data = response['data'];
      final token = data is Map ? data['token'] : null;

      if (token is String && token.isNotEmpty) {
        await _saveToken(token); // 儲存 Token
        return true;
      } else {
        throw Exception('註冊成功，但未獲得完整的登入資料 (token)。');
      }

    } catch (e) {
      rethrow;
    }
  }

  /// 重設密碼功能 (忘記密碼用)
  Future<bool> resetPassword(String email, String otp_code, String new_password) async {
    const String endpoint = '/auth/resetPassword';
    try {
      final response = await apiService.post(endpoint, {
        'email': email,
        'otp_code': otp_code,
        'new_password': new_password,
      });
      return response['status'] == 'success';
    } catch (e) {
      rethrow;
    }
  }

  /// ⬇️ [新增] 修改密碼功能 (登入後修改用)
  Future<void> changePassword(String oldPassword, String newPassword) async {
    // 根據 API 規格：PUT /v1/auth/changePassword
    const String endpoint = '/auth/changePassword'; 
    try {
      // 使用 PUT 方法
      final response = await apiService.put(endpoint, {
        'old_password': oldPassword,
        'new_password': newPassword,
      });

      if (response['status'] != 'success') {
         throw Exception(response['message'] ?? '修改密碼失敗');
      }
    } catch (e) {
      rethrow;
    }
  }

  // ------------------- 登出狀態檢查與清除 -------------------
  Future<void> logout() async {
    _authToken = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('authToken');
  }
}

// 實例化 AuthService 供全域使用
final AuthService authService = AuthService();