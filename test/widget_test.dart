import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trendsham/main.dart';
import 'package:trendsham/providers/app_settings_provider.dart';
import 'package:trendsham/providers/auth_provider.dart';
import 'package:trendsham/providers/cart_provider.dart';
import 'package:trendsham/services/app_update.dart';
import 'package:trendsham/theme/theme_switcher.dart';
import 'package:trendsham/utils/notification_router.dart';

/// التطبيق كاملاً كما يبنيه main(): بوابة التحديث فوق الـ Navigator،
/// فلا تزيلها شاشة البداية حين تستبدل نفسها بالصفحة الرئيسية.
void main() {
  Future<void> pumpApp(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider()),
          ChangeNotifierProvider(create: (_) => CartProvider()),
          ChangeNotifierProvider(
              create: (_) => AppSettingsProvider(preferences: prefs)),
          ChangeNotifierProvider(create: (_) => ThemeController(prefs: prefs)),
        ],
        child: const TrendShamApp(),
      ),
    );
  }

  testWidgets('the app starts on the splash screen under the update gate',
      (tester) async {
    await pumpApp(tester);

    expect(find.byType(RootRouter), findsOneWidget);
    expect(
      find.ancestor(of: find.byType(Navigator), matching: find.byType(AppUpdateGate)),
      findsOneWidget,
      reason: 'البوابة فوق الـ Navigator وليست صفحة يمكن استبدالها',
    );
  });

  testWidgets('a required update stays on screen when the page is replaced',
      (tester) async {
    AppUpdateGate.loader = () async =>
        ('1.0.0', const AppVersionInfo(latestVersion: '2.0.0', minVersion: '1.5.0'));
    addTearDown(() => AppUpdateGate.loader = () async => ('1.1.0', null));
    await pumpApp(tester);
    await tester.pump();
    await tester.pump();
    expect(find.text('يجب تحديث التطبيق'), findsOneWidget);

    // كما تفعل شاشة البداية بعد تحميل الحساب
    NotificationRouter.navigatorKey.currentState!.pushReplacement(
      MaterialPageRoute(builder: (_) => const Scaffold(body: Text('home'))),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('home'), findsOneWidget);
    expect(find.text('يجب تحديث التطبيق'), findsOneWidget);
    expect(find.text('لاحقاً'), findsNothing);
  });
}
