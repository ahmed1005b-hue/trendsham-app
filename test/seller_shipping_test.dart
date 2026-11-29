import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trendsham/l10n/app_localizations.dart';
import 'package:trendsham/models/order.dart';
import 'package:trendsham/models/seller_parcel.dart';
import 'package:trendsham/screens/seller/seller_order_detail_screen.dart';
import 'package:trendsham/services/seller_service.dart';

/// مراجعة الشحن في التطبيق: «جاهز للاستلام» للاستلام من المحل، وموعد الوصول،
/// والبائع يسجّل رفض طرد وصّله بنفسه.
class _FakeSellerService extends SellerService {
  _FakeSellerService(this.parcel);

  Map<String, dynamic> parcel;
  final calls = <String>[];

  @override
  Future<(Order, SellerParcel)> orderDetail(int orderId) async => (
        Order.fromJson({
          'id': orderId,
          'order_number': 'TS-SELF1',
          'status': 'shipped',
          'payment_status': 'unpaid',
          'subtotal': 100,
          'shipping_fee': 20,
          'discount_amount': 0,
          'total': 120,
          'shipping_name': 'سارة',
          'shipping_phone': '0933',
          'shipping_address': 'دمشق',
          'items': const [],
        }),
        SellerParcel.fromJson(parcel),
      );

  @override
  Future<String?> recordRefusal(int orderId) async {
    calls.add('refused:$orderId');
    parcel = {...parcel, 'status': 'cancelled', 'can_record_refusal': false};
    return 'سُجّل';
  }
}

Future<void> _open(WidgetTester tester, SellerService service) async {
  await tester.pumpWidget(MaterialApp(
    locale: const Locale('ar'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: SellerOrderDetailScreen(orderId: 9, service: service),
  ));
  await tester.pumpAndSettle();
}

void main() {
  test('a pickup parcel that is shipped reads ready for pickup', () {
    final pickup = Shipment.fromJson({
      'status': 'shipped',
      'delivery_mode': 'pickup',
      'pickup_address': 'دمشق، شارع الحمرا',
      'expected_label': 'جاهز للاستلام المتوقع: 2 ديسمبر',
    });
    expect(pickup.statusLabel, 'جاهز للاستلام من المحل');
    expect(pickup.pickupAddress, 'دمشق، شارع الحمرا');
    expect(pickup.expectedLabel, isNotNull);
    expect(Shipment.fromJson({'status': 'shipped'}).statusLabel, 'تم الشحن');
  });

  testWidgets('the seller records a refused self delivery', (tester) async {
    final service = _FakeSellerService({
      'status': 'shipped',
      'delivery_mode': 'self',
      'seller_delivers': true,
      'next_statuses': ['delivered'],
      'next_status_labels': {'delivered': 'تم التسليم'},
      'can_record_refusal': true,
      'expected_label': 'الوصول المتوقع: 3 ديسمبر',
    });
    await _open(tester, service);

    expect(find.byKey(const ValueKey('parcel-expected')), findsOneWidget);
    await tester.scrollUntilVisible(
        find.byKey(const ValueKey('detail-refused')), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(const ValueKey('detail-refused')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('refusal-confirm')));
    await tester.pumpAndSettle();

    expect(service.calls, ['refused:9']);
    expect(find.byKey(const ValueKey('detail-refused')), findsNothing);
  });

  testWidgets('pickup buttons say ready for pickup', (tester) async {
    await _open(
        tester,
        _FakeSellerService({
          'status': 'processing',
          'delivery_mode': 'pickup',
          'seller_delivers': true,
          'next_statuses': ['shipped', 'cancelled'],
        }));

    expect(find.byKey(const ValueKey('detail-refused')), findsNothing);
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('detail-status-shipped')),
            matching: find.text('جاهز للاستلام من المحل')),
        findsOneWidget);
  });
}
