import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'register_page.dart';
import 'home_page.dart';
import 'forgot_password_page.dart';
import 'services/auth_service.dart'; // 匯入您的 Auth Service

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  _LoginPageState createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  String _errorMessage = '';
  bool _isLoading = false;
  bool _rememberMe = false; // 「記住我」的當前狀態

  // ⬇️ 1. 新增 initState，在頁面載入時執行
  @override
  void initState() {
    super.initState();
    _loadRememberMeData(); // 載入儲存的「記住我」資料
  }

  // ⬇️ 2. 載入 _loadRememberMeData
  Future<void> _loadRememberMeData() async {
    final prefs = await SharedPreferences.getInstance();
    bool rememberMe = prefs.getBool('rememberMe') ?? false;

    if (mounted) {
      setState(() {
        _rememberMe = rememberMe;
        if (_rememberMe) {
          _emailController.text = prefs.getString('savedEmail') ?? '';
          _passwordController.text = prefs.getString('savedPassword') ?? '';
        }
      });
    }
  }

  // ⬇️ 3. 修改後的登入邏輯 (串接真實 API)
  Future<void> _login() async {
    // 隱藏鍵盤
    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    // 取得使用者輸入
    String email = _emailController.text.trim();
    String password = _passwordController.text.trim();

    // 簡單驗證
    if (email.isEmpty || password.isEmpty) {
      setState(() {
        _isLoading = false;
        _errorMessage = '請輸入帳號與密碼';
      });
      return;
    }

    try {
      // ==========================================================
      // == 呼叫真實 API (AuthService)
      // 🎯 修正：authService.login 回傳的是 String? token，而非 bool
      // ==========================================================
      String? token = await authService.login(email, password);

      // 判斷登入是否成功：如果 token 不為 null，則登入成功
      if (token != null) {
        // 登入成功：處理「記住我」 (Token 已由 AuthService 存好)
        final prefs = await SharedPreferences.getInstance();
        
        if (_rememberMe) {
          await prefs.setBool('rememberMe', true);
          await prefs.setString('savedEmail', email);
          await prefs.setString('savedPassword', password);
        } else {
          await prefs.setBool('rememberMe', false);
          await prefs.remove('savedEmail');
          await prefs.remove('savedPassword');
        }

        // 導航到主頁
        if (!mounted) return;
        // 使用 pushReplacement 以避免使用者返回登入頁
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const HomePage()),
        );
      } else {
        // API 回傳失敗 (例如帳密錯誤，AuthService.login 返回 null)
        setState(() {
          _errorMessage = 'Email 或密碼錯誤';
        });
      }
    } catch (e) {
      // 捕捉網路錯誤或 API 拋出的例外
      setState(() {
        // 過濾掉 "Exception: " 字樣
        _errorMessage = e.toString().replaceAll('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(' 登入'),
        foregroundColor: Colors.white,
      ), 
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 30.0), // 調整左右邊距
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 80), // 上方留白更多
              // ================================== 帳號輸入框 ==================================
              Row(
                crossAxisAlignment: CrossAxisAlignment.end, // 讓 TextField 的 underline 對齊 Label
                children: [
                  const SizedBox(
                    width: 60, // 帳號 Label 的固定寬度
                    child: Text('帳號', style: TextStyle(fontSize: 16)),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: TextField(
                      controller: _emailController, // Controller 會自動填入資料
                      decoration: const InputDecoration(
                        hintText: '高科大電子郵件', // 預設文字
                        enabledBorder: UnderlineInputBorder( // 正常狀態下只有底線
                          borderSide: BorderSide(color: Colors.grey),
                        ),
                        focusedBorder: UnderlineInputBorder( // 焦點狀態下底線顏色
                          borderSide: BorderSide(color: Color(0xFF364970)),
                        ),
                        contentPadding: EdgeInsets.symmetric(vertical: 0), // 調整內容邊距
                      ),
                      keyboardType: TextInputType.emailAddress,
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 30), // 增加間距
              // ================================== 密碼輸入框 ==================================
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const SizedBox(
                    width: 60, // 密碼 Label 的固定寬度
                    child: Text('密碼', style: TextStyle(fontSize: 16)),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: TextField(
                      controller: _passwordController, // Controller 會自動填入資料
                      decoration: const InputDecoration(
                        enabledBorder: UnderlineInputBorder(
                          borderSide: BorderSide(color: Colors.grey),
                        ),
                        focusedBorder: UnderlineInputBorder(
                          borderSide: BorderSide(color: Color(0xFF364970)),
                        ),
                        contentPadding: EdgeInsets.symmetric(vertical: 0),
                      ),
                      obscureText: true,
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              // ================================== 記住我 ==================================
              Align(
                alignment: Alignment.centerLeft, // 讓「記住我」靠左對齊
                child: Row(
                  mainAxisSize: MainAxisSize.min, // 讓 Row 只佔用需要的空間
                  children: [
                    Checkbox(
                      value: _rememberMe, // 狀態由 _rememberMe 控制
                      onChanged: (bool? newValue) {
                        setState(() {
                          _rememberMe = newValue ?? false;
                        });
                      },
                      activeColor: const Color(0xFF364970),
                    ),
                    const Text('記住我', style: TextStyle(fontSize: 15)),
                  ],
                ),
              ),
              const SizedBox(height: 40), // 增加間距

              // ================================== 錯誤訊息 (新增) ==================================
              if (_errorMessage.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 20.0),
                  child: Text(
                    _errorMessage,
                    style: const TextStyle(color: Colors.red, fontSize: 14),
                    textAlign: TextAlign.center,
                  ),
                ),

              // ================================== 忘記密碼 & 登入按鈕 ==================================
              Row(
                children: [
                  // 忘記密碼 (佔 50% 寬度)
                  Expanded(
                    flex: 1, 
                    child: TextButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => const ForgotPasswordPage()),
                        );
                      },
                      child: const Text('忘記密碼', style: TextStyle(fontSize: 15, color: Colors.grey)),
                    ),
                  ),
                  const SizedBox(width: 20), // 中間加個間距
                  // 登入按鈕 (佔 50% 寬度)
                  Expanded(
                    flex: 1, 
                    child: ElevatedButton(
                      // ⬇️ 如果在讀取中 (isLoading)，onPressed 設為 null (禁用按鈕)
                      onPressed: _isLoading ? null : _login,
                      
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF364970), // 深藍色背景
                        disabledBackgroundColor: const Color(0xFF364970).withOpacity(0.7), // 禁用時的顏色
                        foregroundColor: Colors.white, // 白色文字
                        minimumSize: const Size(double.infinity, 48), // 寬度填滿 Expanded，高度 48
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10), // 圓角
                        ),
                        elevation: 5, // 陰影
                      ),
                      
                      // ⬇️ 根據 _isLoading 決定 child 是「文字」還是「讀取中圓圈」
                      child: _isLoading
                          ? const SizedBox(
                              width: 24, // 限制圓圈大小
                              height: 24, // 限制圓圈大小
                              child: CircularProgressIndicator(
                                color: Colors.white, // 圓圈設為白色
                                strokeWidth: 3, // 圓圈線條寬度
                              ),
                            )
                          : const Text('登入', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 40),
              // ================================== 還沒有帳號嗎？ ==================================
              Align(
                alignment: Alignment.centerRight, // 靠右對齊
                child: TextButton(
                  onPressed: () {
                    // 導航到註冊頁面
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const RegisterPage()),
                    );
                  },
                  child: const Text('我還沒有帳號？', style: TextStyle(fontSize: 15)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}