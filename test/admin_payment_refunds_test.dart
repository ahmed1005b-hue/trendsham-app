import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trendsham/l10n/app_localizations.dart';
import 'package:trendsham/screens/admin/admin_payment_refunds_screen.dart';
import 'package:trendsham/services/admin_review_service.dart';

/// دفعات تحتاج استرجاعاً في تطبيق المدير: تُعرض ويُسجَّل ردّها فتختفي.
class _FakeReviewService extends AdminReviewService {
  final calls = <String>[];
  bool refunded = false;

  @override
  Future<PaymentRefundsPage> paymentRefunds() async => PaymentRefundsPage(
        refunded
            ? const []
            : [
                PaymentToRefund.fromJson({
                  'id': 4,
                  'amount': 115,
                  'reason': 'أكّد البنك الدفع بعد إلغاء الطلب',
                  'gateway_txn_id': 'TX-9',
                  'order_number': 'TS-AB12',
                  'customer_name': 'سارة',
                }),
              ],
        const {
          'card': 'إلى بطاقة الزبون',
          'bank_transfer': 'تحويل بنكي',
          'cash': 'نقداً'
        },
      );

  @override
  Future<String> markPaymentRefunded(int paymentId, String method,
      {String? note}) async {
    calls.add('$paymentId:$method:${note ?? ''}');
    refunded = true;
    return 'سُجّل';
  }
}

void main() {
  testWidgets('the admin records a refund and the payment leaves the list',
      (tester) async {
    final service = _FakeReviewService();
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('ar'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: AdminPaymentRefundsScreen(service: service),
    ));
    await tester.pumpAndSettle();

    expect(find.text('أكّد البنك الدفع بعد إلغاء الطلب'), findsOneWidget);
    expect(find.text('TX-9'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('refund-record-4')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('refund-note')), 'رُدّت للبطاقة');
    await tester.tap(find.byKey(const ValueKey('refund-save')));
    await tester.pumpAndSettle();

    expect(service.calls, ['4:card:رُدّت للبطاقة']);
    expect(find.byKey(const ValueKey('refund-4')), findsNothing);
  });
}
