import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trendsham/l10n/app_localizations.dart';
import 'package:trendsham/models/order.dart';
import 'package:trendsham/screens/orders/order_detail_screen.dart';

/// طلب بطاقة لم يُدفع: نفس مربع "بانتظار الدفع" في صفحة الطلب بالموقع.
Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(MaterialApp(
    locale: const Locale('ar'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: Scaffold(body: child),
  ));
  await tester.pump();
}

void main() {
  final now = DateTime(2026, 12, 3, 10, 0);

  test('the order reads the card payment deadline', () {
    final order = Order.fromJson({
      'id': 9,
      'order_number': 'TS-9',
      'status': 'pending',
      'total': 100,
      'payment_method': 'card',
      'card_payment_deadline': '2026-12-03T10:30:00+03:00',
    });
    expect(order.cardPaymentDeadline, isNotNull);
    expect(
        Order.fromJson({'id': 1, 'order_number': 'TS-1', 'status': 'pending'})
            .cardPaymentDeadline,
        isNull);
  });

  testWidgets('shows the minutes left before the order is cancelled',
      (tester) async {
    await _pump(
        tester,
        CardPaymentDueNote(
            deadline: now.add(const Duration(minutes: 12, seconds: 5)),
            now: () => now));

    expect(find.text('هذا الطلب بانتظار الدفع.'), findsOneWidget);
    expect(find.text('ادفع خلال 13 دقيقة، وإلا بينلغي الطلب لحاله.'),
        findsOneWidget);
  });

  testWidgets('after the deadline it says the order will be cancelled',
      (tester) async {
    await _pump(
        tester,
        CardPaymentDueNote(
            deadline: now.subtract(const Duration(minutes: 1)),
            now: () => now));

    expect(
        find.text(
            'انتهت مهلة دفع هذا الطلب، ورح ينلغي لحاله. بتقدر تطلب من جديد.'),
        findsOneWidget);
  });
}
