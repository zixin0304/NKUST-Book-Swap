import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'home_page.dart';
import 'login_page.dart';

// main 函式，App 的進入點
void main() {
  // 確保 Flutter 元件都初始化完成
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp()); // <-- 加上 const
}

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key); // <-- 修正 Key 警告

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '高科二手書交易系統', // <-- 你已更新
      theme: ThemeData(
        // 舊的 primarySwatch: Colors.blue, // <-- 1. 我們不再需要這個，可以刪除
        // 現代化的 UI 風格
        colorScheme: ColorScheme.fromSeed(seedColor: Color(0xFF364970)), // <-- 2. 這行才是重點，你做得很好！
        useMaterial3: true,
        // 讓輸入框有圓角
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      // App 的首頁由 AuthWrapper 決定
      home: const AuthWrapper(), // <-- 加上 const
      debugShowCheckedModeBanner: false, // 移除右上角的 Debug 標籤
    );
  }
}

// AuthWrapper: 驗證邏輯的核心
// 檢查使用者是否已經登入 (透過檢查 SharedPreferences 裡的 token)
class AuthWrapper extends StatefulWidget {
  const AuthWrapper({Key? key}) : super(key: key); // <-- 修正 Key 警告

  @override
  _AuthWrapperState createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  // 我們把「檢查登入」和「Logo 停留」兩個異步任務包在一起
  Future<String?> _checkLoginStatus() async {
    // 1. 先取得 SharedPreferences 的 token（這是同步邏輯，較簡潔且避免
    //    回傳已完成的 Future 造成理解困擾）
    final prefs = await SharedPreferences.getInstance();
    final String? token = prefs.getString('token');

    // 2. 移除強制等待 2 秒
    // await Future.delayed(const Duration(seconds: 2)); // <-- 刪除這一行

    // 3. 回傳 token（可能為 null）
    return token;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: _checkLoginStatus(), // 執行「檢查+延遲」
      builder: (context, snapshot) {
        
        // 1. 正在檢查中 (snapshot 還沒有資料)
        //    因為移除了 2 秒延遲，這個狀態現在只會持續一瞬間
        //    我們不再顯示 Logo，只顯示一個快速的讀取中畫面
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: Colors.white,
            body: Center(
              // 只顯示一個讀取指示器，而不是 Logo
              child: CircularProgressIndicator(),
            ),
          );
        }

        // 2. 檢查完畢，且 snapshot 有資料 (token 存在)
        if (snapshot.hasData && snapshot.data != null) {
          // Token 存在，代表使用者已登入 -> 導向主頁
          return HomePage();
        }

        // 3. 檢查完畢，但 snapshot 沒有資料 (token == null)
        // Token 不存在，代表使用者未登入 -> 導向登入頁
        return LoginPage();
      },
    );
  }
}