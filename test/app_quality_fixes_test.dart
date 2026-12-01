import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trendsham/l10n/app_localizations.dart';
import 'package:trendsham/models/cart_item.dart';
import 'package:trendsham/models/page_result.dart';
import 'package:trendsham/models/user.dart';
import 'package:trendsham/providers/app_settings_provider.dart';
import 'package:trendsham/providers/auth_provider.dart';
import 'package:trendsham/providers/cart_provider.dart';
import 'package:trendsham/screens/auth/login_screen.dart';
import 'package:trendsham/screens/seller/seller_wallet_screen.dart';
import 'package:trendsham/services/api_client.dart';
import 'package:trendsham/services/api_exception.dart';
import 'package:trendsham/theme/theme_switcher.dart';
import 'package:trendsham/utils/money.dart';
import 'package:trendsham/utils/paged_list.dart';
import 'package:trendsham/utils/session_expiry.dart';

/// مراجعة جودة التطبيق: انتهاء الجلسة، الأخطاء غير JSON، القوائم المقسّمة، صيغة المبالغ، السلة.
void main() {
  group('ApiClient responses', () {
    final api = ApiClient();

    test('an HTML 502 page becomes a readable ApiException, not FormatException', () {
      final res = http.Response('<html><body>Bad Gateway</body></html>', 502);
      expect(
        () => api.handleResponse(res),
        throwsA(isA<ApiException>()
            .having((e) => e.statusCode, 'status', 502)
            .having((e) => e.message, 'message', 'الخادم غير متاح حالياً، حاول بعد قليل.')),
      );
    });

    test('422 with empty or non-list errors does not crash', () {
      final empty = http.Response.bytes(
          utf8.encode('{"message":"البيانات غير صالحة.","errors":{}}'), 422);
      expect(
        () => api.handleResponse(empty),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', 'البيانات غير صالحة.')),
      );
      final text = http.Response.bytes(
          utf8.encode('{"message":"x","errors":{"amount":"المبلغ مطلوب."}}'), 422);
      expect(
        () => api.handleResponse(text),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', 'المبلغ مطلوب.')),
      );
    });

    test('a 401 tells the session handler, except for the logout call itself', () {
      final calls = <String>[];
      ApiClient.onUnauthorized = calls.add;
      addTearDown(() => ApiClient.onUnauthorized = null);

      ApiClient.notifyUnauthorized('/orders');
      ApiClient.notifyUnauthorized('/auth/logout');

      expect(calls, hasLength(1));
    });
  });

  group('paged lists', () {
    test('PageResult reads data and meta from the server', () {
      final page = PageResult.fromJson({
        'data': [
          {'id': 1},
          {'id': 2},
        ],
        'meta': {'current_page': 1, 'last_page': 3, 'total': 25},
      }, (m) => m['id'] as int);
      expect(page.items, [1, 2]);
      expect(page.hasMore, isTrue);
      expect(page.total, 25);
    });

    test('PagedList loads the next page and ignores a stale one after a reload', () async {
      final calls = <String>[];
      Future<PageResult<int>> source(String name, int page) async {
        calls.add('$name:$page');
        return PageResult(items: [page * 10], currentPage: page, lastPage: 3);
      }

      final list = PagedList<int>((page) => source('a', page));
      await list.refresh();
      await list.loadMore();
      expect(list.items, [10, 20]);
      expect(list.hasMore, isTrue);

      // صفحة تالية قيد التحميل ثم فلتر جديد: ردها القديم لا يُضاف ولا يبقى «يحمّل»
      final more = list.loadMore();
      await list.reload((page) => source('b', page));
      await more;
      expect(list.items, [10]);
      expect(list.loadingMore, isFalse);
      expect(calls.last, 'b:1');
    });
  });

  test('money has thousands separators and keeps real fractions', () {
    expect(formatSyp(1000), '1,000');
    expect(formatSyp(12.5), '12.5');
    expect(formatSyp(1250000.0), '1,250,000');
    expect(formatSyp(null), '0');
  });

  test('withdraw amount accepts separators and Arabic digits', () {
    expect(parseWithdrawAmount('1,000'), 1000);
    expect(parseWithdrawAmount('١٬٢٥٠'), 1250);
    expect(parseWithdrawAmount('abc'), isNull);
  });

  test('cart lines read availability, defaulting to available', () {
    final plain = CartItem.fromJson({'id': 1, 'quantity': 1, 'product': {'id': 5, 'name': 'x', 'price': 100}});
    expect(plain.available, isTrue);
    final gone = CartItem.fromJson({
      'id': 2,
      'quantity': 1,
      'available': false,
      'unavailable_reason': 'نفدت الكمية',
      'product': {'id': 6, 'name': 'y', 'price': 100},
    });
    expect(gone.available, isFalse);
    expect(gone.unavailableReason, 'نفدت الكمية');
  });

  testWidgets('an expired session closes locally and opens login with the reason', (tester) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'auth_token': 'old'});
    final prefs = await SharedPreferences.getInstance();
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final navigatorKey = GlobalKey<NavigatorState>();
    final auth = AuthProvider()
      ..updateUser(AppUser(
          id: 1, name: 'سارة علي', firstName: 'سارة', lastName: 'علي', phone: '0933', email: 'a@b.co', role: 'customer'));
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider(create: (_) => CartProvider()),
        ChangeNotifierProvider(create: (_) => ThemeController(prefs: prefs)),
        ChangeNotifierProvider(create: (_) => AppSettingsProvider(preferences: prefs)),
      ],
      child: MaterialApp(
        navigatorKey: navigatorKey,
        locale: const Locale('ar'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const Scaffold(body: Text('home')),
      ),
    ));

    final handler = SessionExpiryHandler(auth, navigatorKey);
    // طلبان متزامنان يردان 401: يُعالج مرة واحدة
    final first = handler.handle('انتهت صلاحية الجلسة، سجّل دخولك من جديد.');
    final second = handler.handle('انتهت صلاحية الجلسة، سجّل دخولك من جديد.');
    await tester.runAsync(() => Future.wait([first, second]));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(auth.isLoggedIn, isFalse);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('انتهت صلاحية الجلسة، سجّل دخولك من جديد.'), findsOneWidget);
  });
}
