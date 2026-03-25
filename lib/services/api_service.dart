import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart'; // 用於 token 存取

// ⬇️ 這些引用是為了支援新的上架功能 (postMultipart)
import 'package:http_parser/http_parser.dart'; 
import 'package:image_picker/image_picker.dart'; 

class ApiService {
  // 基礎網址設定
  static const String baseUrl = 'http://YOUR_SERVER_IP:3000/v1'; 
  static const String basePortUrl = 'http://YOUR_SERVER_IP:3000'; 

  // 取得 Token 的輔助方法
  Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('authToken');
  }

  // ---------------- 通用回應處理 ----------------

  Map<String, dynamic> _processResponse(http.Response response) {
    dynamic body;

    // 1. 處理無內容回傳
    if (response.body.isEmpty) {
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return {'status': 'success', 'message': 'No Content'};
      } else {
        throw Exception(
            '伺服器錯誤 (HTTP ${response.statusCode})，但沒有錯誤訊息。');
      }
    }

    // 2. 嘗試解析 JSON
    try {
      // 🟢 [重要修正] 強制使用 UTF-8 解碼回應，防止亂碼
      body = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (e) {
      print('API Response 解析失敗: $e');
      try {
         body = jsonDecode(response.body);
      } catch (e2) {
        String responseBodyStart = response.body.length > 100
            ? response.body.substring(0, 100) + '...'
            : response.body;
        print('原始回應內容開頭: $responseBodyStart');
        throw Exception('伺服器回傳非預期的資料格式 (非 JSON)。錯誤碼: ${response.statusCode}。');
      }
    }

    // 3. 處理狀態碼
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (body is Map<String, dynamic>) {
        return body;
      }
      return {'data': body};
    } else {
      // 優先檢查後端是否回傳了具體的錯誤訊息
      if (body is Map && body.containsKey('message')) {
        throw Exception(body['message']);
      }

      if (response.statusCode == 401) {
        throw Exception('驗證失敗或 Token 已過期，請重新登入。');
      }
      
      throw Exception('發生未知的錯誤 (HTTP ${response.statusCode})');
    }
  }

  // ---------------- /v1 基礎 API 請求 ----------------

  Future<Map<String, dynamic>> _fetchV1(String method,
      String endpoint, {
        Map<String, dynamic>? data,
      }) async {
    final token = await _getToken();
    final url = Uri.parse('$baseUrl$endpoint');

    // 🟢 [關鍵修正] 這裡必須加上 charset=UTF-8
    final headers = {
      'Content-Type': 'application/json; charset=UTF-8',
      if (token != null) 'Authorization': 'Bearer $token',
    };

    http.Response response;

    try {
      Uri finalUrl = url;
      if (method == 'GET' && data != null && data.isNotEmpty) {
        finalUrl = url.replace(
            queryParameters: data.map((k, v) => MapEntry(k, v.toString())));
      }

      // 🔍 [Debug Log] 印出送出的資料，檢查欄位大小寫是否正確
      if ((method == 'POST' || method == 'PUT') && data != null) {
        print('📤 [ApiService] $method Request to $endpoint');
        print('📦 Payload: $data'); 
      }

      switch (method) {
        case 'GET':
          response = await http.get(finalUrl, headers: headers);
          break;
        case 'POST':
          response =
          await http.post(finalUrl, headers: headers, body: jsonEncode(data));
          break;
        case 'PUT':
          response =
          await http.put(finalUrl, headers: headers, body: jsonEncode(data));
          break;
        case 'DELETE':
          response = await http.delete(finalUrl, headers: headers,
              body: data != null ? jsonEncode(data) : null);
          break;
        default:
          throw Exception('不支援的 HTTP 方法: $method');
      }
      return _processResponse(response);
    } on SocketException {
      throw Exception('網路連線失敗，請檢查您的網路。');
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> get(String endpoint,
      {Map<String, dynamic>? params}) async {
    return _fetchV1('GET', endpoint, data: params);
  }

  Future<Map<String, dynamic>> post(String endpoint,
      Map<String, dynamic> data) async {
    return _fetchV1('POST', endpoint, data: data);
  }

  Future<Map<String, dynamic>> put(String endpoint,
      Map<String, dynamic> data) async {
    return _fetchV1('PUT', endpoint, data: data);
  }

  Future<Map<String, dynamic>> delete(String endpoint,
      {Map<String, dynamic>? data}) async {
    return _fetchV1('DELETE', endpoint, data: data);
  }

  // ---------------- 檔案上傳請求 ----------------

  Future<Map<String, dynamic>> uploadImage(String endpoint,
      File imageFile) async {
    final token = await _getToken();
    final uploadUrl = Uri.parse('$basePortUrl$endpoint'); 

    final request = http.MultipartRequest('POST', uploadUrl);

    request.headers.addAll({
      if (token != null) 'Authorization': 'Bearer $token',
    });

    String mimeType = 'image/jpeg';
    String fileExtension = imageFile.path.split('.').last.toLowerCase();

    if (fileExtension == 'png') {
      mimeType = 'image/png';
    } else if (fileExtension == 'gif') {
      mimeType = 'image/gif';
    }

    request.files.add(
      await http.MultipartFile.fromPath(
        'image_file',
        imageFile.path,
        contentType: MediaType.parse(mimeType), 
      ),
    );

    try {
      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode >= 500 &&
          response.body.startsWith('<!DOCTYPE html>')) {
        throw Exception(
            '伺服器在處理檔案時發生崩潰，請檢查後端日誌 (pm2 logs)。');
      }

      return _processResponse(response);
    } on SocketException {
      throw Exception('網路連線失敗，請檢查您的網路。');
    } catch (e) {
      rethrow;
    }
  }

  // ---------------- 書籍上架專用 (多圖 + 文字欄位) ----------------

  Future<Map<String, dynamic>> postMultipart(
      String endpoint, {
        required Map<String, String> fields,
        required List<XFile> files,
        String fileFieldName = 'images', // 書籍圖片欄位
      }) async {
    final token = await _getToken();
    final url = Uri.parse('$baseUrl$endpoint'); 

    final request = http.MultipartRequest('POST', url);

    if (token != null) {
      request.headers['Authorization'] = 'Bearer $token';
    }

    // 加入文字欄位
    fields.forEach((key, value) {
      request.fields[key] = value;
    });

    // 加入圖片檔案
    for (var file in files) {
      String mimeType = 'image/jpeg';
      String extension = file.path.split('.').last.toLowerCase();
      if (extension == 'png') mimeType = 'image/png';
      
      request.files.add(
        await http.MultipartFile.fromPath(
          fileFieldName, 
          file.path,
          contentType: MediaType.parse(mimeType),
        ),
      );
    }

    try {
      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);
      return _processResponse(response); 
    } on SocketException {
      throw Exception('網路連線失敗，請檢查您的網路。');
    } catch (e) {
      rethrow;
    }
  }
}

final apiService = ApiService();