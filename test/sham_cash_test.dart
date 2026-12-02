import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trendsham/l10n/app_localizations.dart';
import 'package:trendsham/models/order.dart';
import 'package:trendsham/screens/orders/order_detail_screen.dart';
import 'package:trendsham/services/payment_api.dart';

/// الدفع بتحويل شام كاش: رقم المحفظة والمبلغ، وخانة رقم العملية (نفس صفحة الطلب في الموقع).
Map<String, dynamic> _orderJson({String? reference}) => {
      'id': 7,
      'order_number': 'TS-7',
      'status': 'pending',
      'total': 1500,
      'subtotal': 1350,
      'shipping_fee': 150,
      'discount_amount': 0,
      'can_be_cancelled': true,
      'payment_method': 'sham_cash',
      'payment_method_label': 'شام كاش',
      'payment': {
        'method': 'sham_cash',
        'status': 'pending',
        'payer_reference': reference
      },
      'sham_cash': {
        'wallet': 'SC-123456',
        'holder': 'تريندشام',
        'amount': 1500,
        'reference': reference,
        'can_submit': true,
      },
    };

Future<void> _pump(WidgetTester tester, ShamCashTransfer transfer,
    Future<void> Function(String) onSubmit) async {
  tester.view.physicalSize = const Size(420, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    locale: const Locale('ar'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: Scaffold(
      body: SingleChildScrollView(
          child: ShamCashBox(transfer: transfer, onSubmit: onSubmit)),
    ),
  ));
  await tester.pump();
}

void main() {
  test('the order and the payment config read the Sham Cash fields', () {
    final order = Order.fromJson(_orderJson(reference: 'TX-1'));
    expect(order.paymentMethodLabel, 'شام كاش');
    expect(order.shamCash?.wallet, 'SC-123456');
    expect(order.shamCash?.amount, 1500);
    expect(order.shamCash?.referenceSent, isTrue);
    expect(order.payerReference, 'TX-1');
    expect(order.awaitsOnlinePayment, isFalse); // لا زر دفع بالبطاقة

    expect(
        Order.fromJson({..._orderJson(), 'sham_cash': null}).shamCash, isNull);
    expect(PaymentConfig.fromJson({'sham_cash_enabled': true}).shamCashEnabled,
        isTrue);
  });

  testWidgets('shows where to transfer and sends the transfer number',
      (tester) async {
    String? sent;
    await _pump(tester, Order.fromJson(_orderJson()).shamCash!,
        (reference) async => sent = reference);

    expect(find.text('SC-123456'), findsOneWidget);
    expect(find.text('1,500 ل.س'), findsOneWidget);
    expect(find.text('تريندشام'), findsOneWidget);

    // بلا رقم: يطلب كتابته ولا يرسل شيئاً
    await tester.tap(find.byKey(const ValueKey('sham-cash-submit')));
    await tester.pump();
    expect(sent, isNull);
    expect(find.text('اكتب رقم عملية التحويل.'), findsOneWidget);

    await tester.enterText(
        find.byKey(const ValueKey('sham-cash-reference')), ' TX-998877 ');
    await tester.tap(find.byKey(const ValueKey('sham-cash-submit')));
    await tester.pumpAndSettle();
    expect(sent, 'TX-998877');
  });

  testWidgets('a sent number is shown and can still be corrected',
      (tester) async {
    await _pump(tester, Order.fromJson(_orderJson(reference: 'TX-1')).shamCash!,
        (_) async {});

    expect(find.textContaining('TX-1'), findsWidgets);
    expect(find.text('تعديل الرقم'), findsOneWidget);
  });
}
