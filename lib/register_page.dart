import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'services/auth_service.dart';
import 'services/api_service.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  _RegisterPageState createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _verificationCodeController = TextEditingController();

  String _errorMessage = '';
  bool _isLoading = false;
  bool _isSendingOtp = false;

  // ---------------- 大頭貼 ----------------
  File? _avatarImage;
  final ImagePicker _picker = ImagePicker();
  
  // 圖片上傳 API 端點。請確認此路徑是否與後端設定的路徑完全一致。
  static const String _uploadEndpoint = '/v1/upload/image';

  Future<void> _pickAvatar() async {
    final XFile? picked = await _picker.pickImage(source: ImageSource.gallery);
    if (picked != null) {
      setState(() {
        _avatarImage = File(picked.path);
      });
    }
  }

  // ---------------- 取得驗證碼 (已實作) ----------------
  Future<void> _getVerificationCode() async {
    FocusScope.of(context).unfocus();

    String email = _emailController.text.trim();
    if (email.isEmpty) {
      setState(() {
        _errorMessage = '請先輸入電子郵件';
      });
      return;
    }

    if (!email.endsWith('@nkust.edu.tw')) {
      setState(() {
        _errorMessage = '請使用高科大 Email (@nkust.edu.tw)';
      });
      return;
    }

    setState(() {
      _errorMessage = '';
      _isSendingOtp = true;
    });

    try {
      bool success = await authService.sendOtp(email, 'registration');

      if (success) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('驗證碼已寄送到 $email，請查收'),
            backgroundColor: Colors.green,
          ),
        );
      } 
    } catch (e) {
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
        print('驗證碼發送失敗錯誤: $_errorMessage'); 
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSendingOtp = false;
        });
      }
    }
  }

  // ---------------- 註冊 (已實作) ----------------
  Future<void> _register() async {
    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    // 依據 JSON 結構調整變數名稱
    String name = _usernameController.text.trim(); 
    String email = _emailController.text.trim();
    String password = _passwordController.text.trim();
    String otpCode = _verificationCodeController.text.trim(); // otp_code
    
    // 宣告一個區域變數，用於儲存上傳成功後獲得的非空 URL (avatar_url)
    late final String avatarUrl; 

    // ----------- 欄位驗證 ----------- 
    if (_avatarImage == null) {
      setState(() { _errorMessage = '請選擇大頭貼'; _isLoading = false; });
      return;
    }
    // 使用新的變數名稱進行驗證
    if (name.isEmpty || password.isEmpty || email.isEmpty || otpCode.isEmpty) { 
      setState(() { _errorMessage = '請填寫所有欄位'; _isLoading = false; });
      return;
    }
    if (password.length < 6) {
      setState(() { _errorMessage = '密碼至少 6 位數'; _isLoading = false; });
      return;
    }
    if (!email.endsWith('@nkust.edu.tw')) {
      setState(() { _errorMessage = '請使用高科大 Email (@nkust.edu.tw)'; _isLoading = false; });
      return;
    }

    try {
      // =====================================================
      // 步驟 1: 上傳圖片並取得 URL
      // =====================================================
      print('--- 開始上傳圖片至路徑: $_uploadEndpoint ---');

      final uploadResponse = await apiService.uploadImage(
        _uploadEndpoint,
        _avatarImage!,
      );

      // 🎯 修正判斷邏輯: 確保後端回傳的是物件，不是陣列
      if (uploadResponse['status'] == 'success' &&
          uploadResponse['data'] is Map && // 必須是 Map，不是 List
          uploadResponse['data']['ImageURL'] is String
      ) {
        // 圖片上傳成功
        avatarUrl = uploadResponse['data']['ImageURL'] as String;
        print('圖片上傳成功，獲得 URL: $avatarUrl');
      } else {
        // 處理結構不符或 ImageURL 遺失的情況
        final message = uploadResponse['message'] ?? '伺服器回傳的 URL 格式異常。';
        print('圖片上傳失敗，伺服器回傳訊息: $message');
        // 丟出例外，停止註冊流程
        throw Exception(message);
      }

      // =====================================================
      // 步驟 2: 呼叫註冊 API (使用取得的 URL)
      // =====================================================
      print('--- 開始呼叫註冊 API (/auth/register) ---'); 
      // 輸出註冊參數，使用新的變數名稱
      print('註冊資料: email=$email, password=***, name=$name, otp_code=$otpCode, avatar_url=$avatarUrl'); 

      bool success = await authService.register(
        email,
        password,
        name,           // 對應 JSON 欄位 "name"
        otpCode,        // 對應 JSON 欄位 "otp_code"
        avatarUrl,      // 對應 JSON 欄位 "avatar_url"
      );

      if (success) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('註冊成功！'), backgroundColor: Colors.green),
        );

        await Future.delayed(const Duration(seconds: 1));
        if (!mounted) return;
        Navigator.pop(context); // 註冊成功後返回登入頁
      } 
    } catch (e) {
      final errorMsg = e.toString().replaceFirst('Exception: ', '');
      print('註冊流程最終錯誤: $errorMsg'); 
      setState(() {
        _errorMessage = errorMsg;
      });

    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }


// ---------------- 釋放 Controller ----------------
  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _verificationCodeController.dispose();
    super.dispose();
  }
  
  // ---------------- UI ----------------
  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    bool obscureText = false,
    TextInputType? keyboardType,
    Widget? suffixIcon,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: suffixIcon,
        border: const UnderlineInputBorder(
          borderSide: BorderSide(color: Colors.grey),
        ),
        enabledBorder: const UnderlineInputBorder(
          borderSide: BorderSide(color: Colors.grey),
        ),
        focusedBorder: const UnderlineInputBorder(
          borderSide: BorderSide(color: Color(0xFF364970)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('註冊'),
        centerTitle: true,
        backgroundColor: const Color(0xFF364970),
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 30.0),
        child: SingleChildScrollView(
          child: Column(
            children: [
              const SizedBox(height: 40),

              // ---------------- 大頭貼 ----------------
              GestureDetector(
                onTap: _isLoading || _isSendingOtp ? null : _pickAvatar,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircleAvatar(
                      radius: 48,
                      backgroundColor: Colors.grey.shade300,
                      backgroundImage:
                          _avatarImage != null ? FileImage(_avatarImage!) : null,
                      child: _avatarImage == null 
                          ? const Icon(Icons.person, size: 60, color: Colors.black54)
                          : null,
                    ),
                    Positioned(
                        bottom: 0,
                        right: 0,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.grey.shade300, width: 2),
                          ),
                          child: const Icon(Icons.camera_alt, color: Color(0xFF364970), size: 20),
                        ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 40),

              _buildTextField(
                controller: _usernameController,
                label: '用戶名稱',
              ),
              const SizedBox(height: 25),

              // 密碼欄位加上提示
              _buildTextField(
                controller: _passwordController,
                label: '密碼',
                obscureText: true,
                suffixIcon: const Tooltip(
                  message: '密碼長度需至少 6 位',
                  child: Icon(Icons.info_outline, color: Colors.grey, size: 20),
                ),
              ),
              const SizedBox(height: 25),

              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: _buildTextField(
                      controller: _emailController,
                      label: '電子郵件',
                      keyboardType: TextInputType.emailAddress,
                      suffixIcon: const Tooltip(
                        message: '請使用高科大 Email (@nkust.edu.tw)',
                        child: Icon(Icons.school_outlined, color: Colors.grey, size: 20),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    onPressed: (_isLoading || _isSendingOtp) ? null : _getVerificationCode, 
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.black,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: Colors.grey,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: _isSendingOtp 
                        ? const SizedBox(
                            width: 20, 
                            height: 20, 
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
                          )
                        : const Text('獲取驗證碼'),
                  ),
                ],
              ),
              const SizedBox(height: 25),

              _buildTextField(
                controller: _verificationCodeController,
                label: '驗證碼',
                keyboardType: TextInputType.number,
              ),

              const SizedBox(height: 20),

              if (_errorMessage.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    _errorMessage,
                    style: const TextStyle(color: Colors.red),
                    textAlign: TextAlign.center,
                  ),
                ),

              const SizedBox(height: 40),

              _isLoading
                  ? const CircularProgressIndicator(color: Color(0xFF364970))
                  : ElevatedButton(
                      onPressed: (_isLoading || _isSendingOtp) ? null : _register,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF364970),
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text(
                        '註冊',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}