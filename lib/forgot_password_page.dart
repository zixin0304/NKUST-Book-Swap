import 'package:flutter/material.dart';

import 'services/auth_service.dart'; // 1. 匯入認證服務



class ForgotPasswordPage extends StatefulWidget {

  const ForgotPasswordPage({super.key});



  @override

  // ignore: library_private_types_in_public_api

  _ForgotPasswordPageState createState() => _ForgotPasswordPageState();

}



class _ForgotPasswordPageState extends State<ForgotPasswordPage> {

  // 欄位控制器

  final TextEditingController _emailController = TextEditingController();

  final TextEditingController _verificationCodeController = TextEditingController();

  final TextEditingController _newPasswordController = TextEditingController();



  String _errorMessage = '';

  bool _isLoading = false;



  // 2. 獲取驗證碼 (串接真實 API)

  Future<void> _getVerificationCode() async {

    setState(() {

      _errorMessage = '';

    });

   

    // 隱藏鍵盤

    FocusScope.of(context).unfocus();

   

    String email = _emailController.text.trim();

    if (email.isEmpty) {

      setState(() {

        _errorMessage = '請先輸入電子郵件';

      });

      return;

    }

    // 限制高科大信箱

    if (!email.endsWith('@nkust.edu.tw')) {

      setState(() {

        _errorMessage = '請使用高科大 Email (@nkust.edu.tw)';

      });

      return;

    }



    try {

      // 呼叫 AuthService 發送 OTP

      // 🎯 修正: usage 參數使用 'forgot_password'

      bool success = await authService.sendOtp(email, 'forgot_password');



      if (success) {

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(

          SnackBar(content: Text('已傳送驗證碼至 $email，請查收')),

        );

      } else {

        setState(() {

          _errorMessage = '發送驗證碼失敗，請稍後再試';

        });

      }

    } catch (e) {

      setState(() {

        // 過濾掉 "Exception: " 字樣

        _errorMessage = e.toString().replaceAll('Exception: ', '');

      });

    }

  }



  // 3. 更新密碼 (串接真實 API)

  Future<void> _resetPassword() async {

    // 隱藏鍵盤

    FocusScope.of(context).unfocus();



    setState(() {

      _isLoading = true;

      _errorMessage = '';

    });



    String email = _emailController.text.trim();

    String code = _verificationCodeController.text.trim();

    String newPassword = _newPasswordController.text.trim();



    // 前端驗證

    if (newPassword.length < 6) {

      setState(() { _errorMessage = '新密碼長度至少需要6位數'; _isLoading = false; });

      return;

    }

    if (email.isEmpty || code.isEmpty) {

      setState(() { _errorMessage = '所有欄位都必須填寫'; _isLoading = false; });

      return;

    }

   

    try {

      // 呼叫 AuthService 重設密碼

      // 此處的 authService.resetPassword 已在 services/auth_service.dart 中新增

      bool success = await authService.resetPassword(email, code, newPassword);



      if (success) {

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(

          const SnackBar(

            content: Text('密碼更新成功！請用新密碼登入'),

            backgroundColor: Colors.green,

          ),

        );

       

        // 延遲一下讓使用者看到成功訊息

        await Future.delayed(const Duration(seconds: 1));

       

        if (!mounted) return;

        if (Navigator.canPop(context)) {

          Navigator.pop(context); // 返回上一頁 (登入頁)

        }

      } else {

        setState(() {

          _errorMessage = '更新失敗，請檢查驗證碼是否正確';

        });

      }

    } catch (e) {

      setState(() {

        _errorMessage = e.toString().replaceAll('Exception: ', '');

      });

    } finally {

      if (mounted) {

        setState(() { _isLoading = false; });

      }

    }

  }



  @override

  void dispose() {

    _emailController.dispose();

    _verificationCodeController.dispose();

    _newPasswordController.dispose();

    super.dispose();

  }



  // (使用 register_page 的輔助方法來產生 TextField) - 維持原樣

  Widget _buildTextField({

    required TextEditingController controller,

    required String label,

    bool obscureText = false,

    TextInputType? keyboardType,

  }) {

    return TextField(

      controller: controller,

      obscureText: obscureText,

      keyboardType: keyboardType,

      decoration: InputDecoration(

        labelText: label,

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

      // 1. AppBar (維持原樣)

      appBar: AppBar(

        title: const Text('忘記密碼'), // 標題

        centerTitle: true,

        backgroundColor: const Color(0xFF364970),

        foregroundColor: Colors.white,

      ),

      body: Padding(

        padding: const EdgeInsets.symmetric(horizontal: 30.0),

        child: SingleChildScrollView(

          child: Column(

            mainAxisAlignment: MainAxisAlignment.center,

            children: [

              const SizedBox(height: 50),

             

              // 2. 電子郵件 + 獲取驗證碼

              Row(

                crossAxisAlignment: CrossAxisAlignment.end,

                children: [

                  Expanded(

                    child: _buildTextField(

                      controller: _emailController,

                      label: '電子郵件',

                      keyboardType: TextInputType.emailAddress,

                    ),

                  ),

                  const SizedBox(width: 10),

                  ElevatedButton(

                    onPressed: _getVerificationCode, // 綁定新函式

                    style: ElevatedButton.styleFrom(

                      backgroundColor: Colors.black,

                      foregroundColor: Colors.white,

                      shape: RoundedRectangleBorder(

                        borderRadius: BorderRadius.circular(8),

                      ),

                    ),

                    child: const Text('獲取驗證碼'),

                  ),

                ],

              ),

              const SizedBox(height: 25),



              // 3. 驗證碼

              _buildTextField(

                controller: _verificationCodeController,

                label: '驗證碼',

                keyboardType: TextInputType.number,

              ),

              const SizedBox(height: 25),



              // 4. 新密碼

              _buildTextField(

                controller: _newPasswordController,

                label: '新密碼',

                obscureText: true,

              ),

              const SizedBox(height: 20),



              // 錯誤訊息

              if (_errorMessage.isNotEmpty)

                Padding(

                  padding: const EdgeInsets.only(top: 10, bottom: 10),

                  child: Text(

                    _errorMessage,

                    style: const TextStyle(color: Colors.red, fontSize: 14),

                    textAlign: TextAlign.center,

                  ),

                ),

              const SizedBox(height: 30),



              // 5. 更新密碼按鈕

              _isLoading

                  ? const CircularProgressIndicator(color: Color(0xFF364970))

                  : ElevatedButton(

                      onPressed: _resetPassword, // 綁定新函式

                      style: ElevatedButton.styleFrom(

                        backgroundColor: const Color(0xFF364970),

                        foregroundColor: Colors.white,

                        minimumSize: const Size(double.infinity, 50),

                        shape: RoundedRectangleBorder(

                          borderRadius: BorderRadius.circular(10),

                        ),

                        elevation: 5,

                      ),

                      child: const Text('更新密碼', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),

                    ),

            ],

          ),

        ),

      ),

    );

  }

}