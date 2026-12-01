import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:trendsham/l10n/app_localizations.dart';
import 'package:trendsham/screens/admin/admin_support_screen.dart';
import 'package:trendsham/screens/admin/staff_store_support_screen.dart';
import 'package:trendsham/services/admin_operations_service.dart';
import 'package:trendsham/services/api_client.dart';

class _FakeOperations extends AdminOperationsService {
  _FakeOperations({required this.storeOpen, this.expiresIn});

  final bool storeOpen;
  final Duration? expiresIn;
  final calls = <String>[];
  final replies = <String>[];

  @override
  Future<Map<String, dynamic>> supportConversation(int id) async => {
        'conversation': {
          'id': id,
          'subject': 'مشكلة في الشحن',
          'status': 'open',
          'vendor_id': 7,
          'store_name': 'متجر النور',
          'store_access': {'active': storeOpen},
        },
        'messages': [],
      };

  @override
  Future<StoreSupportSession> enterStore(int storeId) async {
    calls.add('enter:$storeId');
    return StoreSupportSession(
      token: 'support-token',
      expiresAt: DateTime.now().add(expiresIn ?? const Duration(hours: 2)),
      storeId: storeId,
      storeName: 'متجر النور',
    );
  }

  @override
  Future<void> leaveStore() async {
    calls.add('leave:${ApiClient.supportAccessToken}');
  }

  @override
  Future<void> replySupport(int id, String body) async {
    replies.add(body);
  }
}

Widget _app(Widget home) => MaterialApp(
      locale: const Locale('ar'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: home,
    );

void main() {
  tearDown(() => ApiClient.endSupportAccess());

  Widget detail(_FakeOperations service) => AdminSupportDetailScreen(
        conversationId: 3,
        service: service,
        storePanelBuilder: (session) => StaffStoreSupportScreen(
          session: session,
          service: service,
          storeHome: const Scaffold(body: Center(child: AppText('لوحة المتجر'))),
        ),
      );

  testWidgets('staff open a store the seller allowed, see the time left, then leave',
      (tester) async {
    final service = _FakeOperations(storeOpen: true);
    await tester.pumpWidget(_app(detail(service)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('فتح لوحة المتجر'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(service.calls, ['enter:7']);
    expect(ApiClient.supportAccessToken, 'support-token');
    expect(find.text('متجر النور'), findsOneWidget);
    expect(find.textContaining('الوقت المتبقي: 1:59:'), findsOneWidget);

    await tester.tap(find.text('الخروج من لوحة المتجر'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // الخروج يُرسل بتوكن الدعم نفسه، ثم تعود الطلبات إلى توكن الموظف
    expect(service.calls, ['enter:7', 'leave:support-token']);
    expect(ApiClient.supportAccessToken, isNull);
    expect(find.text('اطلب الإذن من البائع'), findsNothing);
    expect(find.text('فتح لوحة المتجر'), findsOneWidget);
  });

  testWidgets('without the seller permission staff can only ask for it',
      (tester) async {
    final service = _FakeOperations(storeOpen: false);
    await tester.pumpWidget(_app(detail(service)));
    await tester.pumpAndSettle();

    expect(find.text('فتح لوحة المتجر'), findsNothing);
    await tester.tap(find.text('اطلب الإذن من البائع'));
    await tester.pumpAndSettle();

    expect(service.calls, isEmpty);
    expect(service.replies.single, contains('اسمح لفريق الدعم'));
  });

  testWidgets('the store panel closes on its own when the time is up',
      (tester) async {
    // ساعة الاختبار لا تتقدم مع pump: توكن ينتهي الآن يُغلق مع أول دقة للعدّاد
    final service =
        _FakeOperations(storeOpen: true, expiresIn: Duration.zero);
    await tester.pumpWidget(_app(detail(service)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('فتح لوحة المتجر'));
    await tester.pump();
    expect(ApiClient.supportAccessToken, 'support-token');

    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 400));

    expect(ApiClient.supportAccessToken, isNull);
    expect(find.text('الخروج من لوحة المتجر'), findsNothing);
    expect(find.text('انتهت مدة الدخول إلى لوحة المتجر.'), findsOneWidget);
  });

  group('server ends support access', () {
    http.Response response(int status, Map<String, dynamic> body, String token) {
      final request = http.Request('GET', Uri.parse('https://example.test/x'))
        ..headers['Authorization'] = 'Bearer $token';
      return http.Response.bytes(utf8.encode(jsonEncode(body)), status,
          request: request);
    }

    test('409 support_access_ended and 401 end it without logging staff out',
        () {
      var ended = '';
      var loggedOut = false;
      ApiClient.onUnauthorized = (_) => loggedOut = true;
      ApiClient.startSupportAccess('tok-1', onEnded: (m) => ended = m);

      expect(
        ApiClient.supportAccessEndMessage(response(
            409,
            {'message': 'أنهى البائع إذن الدخول إلى لوحة متجره.', 'code': 'support_access_ended'},
            'tok-1')),
        'أنهى البائع إذن الدخول إلى لوحة متجره.',
      );
      expect(ApiClient.supportAccessEndMessage(response(401, {}, 'tok-1')),
          'انتهى دخولك إلى لوحة المتجر.');
      // 409 عادي، أو 401 بتوكن الموظف نفسه: ليس من «وضع الدعم»
      expect(
          ApiClient.supportAccessEndMessage(
              response(409, {'message': 'x'}, 'tok-1')),
          isNull);
      expect(ApiClient.supportAccessEndMessage(response(401, {}, 'staff')),
          isNull);

      expect(ended, isEmpty);
      expect(loggedOut, isFalse);
      ApiClient.onUnauthorized = null;
    });
  });
}
