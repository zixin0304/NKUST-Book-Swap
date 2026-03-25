// 測試應用程式的啟動與登入頁面
//
// 這個測試檔案驗證以下幾點：
// 1. App 啟動時，由於未登入，會自動導向到 LoginPage。
// 2. LoginPage 上應該要顯示 Email、密碼輸入框，以及登入和註冊按鈕。

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nkust_app/main.dart';
import 'package:nkust_app/login_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // Ensure SharedPreferences starts empty in tests to avoid persistent state
  SharedPreferences.setMockInitialValues({});
  // 測試 App 是否能正確啟動並導向到登入頁
  testWidgets('App starts and navigates to LoginPage', (WidgetTester tester) async {
    // 建立 App 並觸發一個 frame
    await tester.pumpWidget(const MyApp());

  // 在 AuthWrapper 中，FutureBuilder 會先顯示一個靜態 Logo（Image）
  expect(find.byType(Image), findsOneWidget);

  // 等待 Future.delayed 等候時間結束（AuthWrapper 內有 2 秒延遲）
  await tester.pump(const Duration(seconds: 2));
  await tester.pumpAndSettle();

    // 異步操作完成後，因為沒有 token，應該會導向到 LoginPage
    expect(find.byType(LoginPage), findsOneWidget);

    // 驗證 LoginPage 的標題是否存在
    expect(find.text('高科二手書 - 會員登入 (API版)'), findsOneWidget);
  });

  // 測試登入頁面的 UI 元件是否存在
  testWidgets('LoginPage UI contains necessary widgets', (WidgetTester tester) async {
  // 建立 App 並等待導向完成（推進模擬時間以讓 Future.delayed 完成）
  await tester.pumpWidget(const MyApp());
  await tester.pump(const Duration(seconds: 2));
  await tester.pumpAndSettle();

    // 驗證 Email 輸入框存在
    expect(find.widgetWithText(TextField, 'Email'), findsOneWidget);

    // 驗證密碼輸入框存在
    expect(find.widgetWithText(TextField, '密碼'), findsOneWidget);

    // 驗證登入按鈕存在
    expect(find.widgetWithText(ElevatedButton, '登入'), findsOneWidget);

    // 驗證前往註冊頁的按鈕存在
    expect(find.text('還沒有帳號嗎？ 點此註冊'), findsOneWidget);
  });
}
