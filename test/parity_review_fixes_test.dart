import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trendsham/l10n/app_localizations.dart';
import 'package:trendsham/models/order.dart';
import 'package:trendsham/screens/admin/admin_order_detail_screen.dart';
import 'package:trendsham/screens/orders/order_detail_screen.dart';
import 'package:trendsham/services/admin_operations_service.dart';
import 'package:trendsham/services/admin_service.dart';
import 'package:trendsham/services/loyalty_service.dart';
import 'package:trendsham/services/seller_coupon_service.dart';
import 'package:trendsham/utils/withdrawal_receipt.dart';

Map<String, dynamic> _orderJson({List<Map<String, dynamic>>? shipments}) => {
      'id': 9,
      'order_number': 'TS-9',
      'status': 'pending',
      'status_label': 'Under review',
      'payment_status': 'refunded',
      'payment_status_label': 'Refunded',
      'next_statuses': ['cancelled'],
      'subtotal': 200,
      'shipping_fee': 20,
      'discount_amount': 0,
      'total': 220,
      'shipments': shipments ??
          [
            {
              'id': 3,
              'status': 'pending',
              'status_label': 'Under review',
              'shipping_company_id': 77,
              'shipping_company': 'Karam',
              'next_statuses': ['cancelled'],
              'can_rate_store': false,
              'store_rating': 4,
            }
          ],
    };

class _FakeAdmin extends AdminService {
  _FakeAdmin(this.order);
  final Order order;

  @override
  Future<Order> getOrder(int id, {bool employeeMode = false}) async => order;
}

class _FakeOperations extends AdminOperationsService {
  final sent = <String>[];

  @override
  Future<List<Map<String, dynamic>>> shippingCompanies(
          {bool employeeMode = false}) async =>
      [
        {'id': 1, 'name': 'Karam', 'is_active': true},
      ];

  @override
  Future<Order> updateShipment(int orderId, int shipmentId,
      {required String status,
      int? shippingCompanyId,
      bool sendCompany = true,
      String? trackingNumber,
      String? reason,
      bool employeeMode = false}) async {
    sent.add('$status:$sendCompany:$shippingCompanyId');
    return Order.fromJson(_orderJson());
  }
}

Future<void> _pump(WidgetTester tester, Widget home) async {
  await tester.pumpWidget(MaterialApp(
    locale: const Locale('ar'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: home,
  ));
  await tester.pumpAndSettle();
}

void main() {
  test('orders read the server labels, allowed statuses and store rating', () {
    final order = Order.fromJson(_orderJson());
    expect(order.nextStatuses, ['cancelled']);
    expect(order.statusLabel, 'Under review');
    expect(order.paymentStatusLabel, 'Refunded');
    expect(order.isPaid, isFalse);

    final parcel = order.shipments.single;
    expect(parcel.shippingCompanyId, 77);
    expect(parcel.nextStatuses, ['cancelled']);
    expect(parcel.statusLabel, 'Under review');
    expect(parcel.storeRating, 4);
    expect(parcel.canRateStore, isFalse);
  });

  testWidgets(
      'the parcel dialog offers only server statuses and keeps an unknown company',
      (tester) async {
    final operations = _FakeOperations();
    await _pump(
        tester,
        AdminOrderDetailScreen(
            orderId: 9,
            service: _FakeAdmin(Order.fromJson(_orderJson())),
            operations: operations));

    await tester.scrollUntilVisible(
        find.byKey(const ValueKey('parcel-edit-3')), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(const ValueKey('parcel-edit-3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('parcel-status')));
    await tester.pumpAndSettle();
    final choices = tester
        .widgetList<DropdownMenuItem<String>>(
            find.byType(DropdownMenuItem<String>))
        .map((item) => item.value)
        .toSet();
    expect(choices, {'pending', 'cancelled'});
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('parcel-save')));
    await tester.pumpAndSettle();

    // شركة رقمها 77 غير موجودة في القائمة: لا يُرسل رقمها فلا تُمسح في الخادم
    expect(operations.sent, ['pending:false:null']);
  });

  testWidgets('the order status dropdown shows only server statuses',
      (tester) async {
    await _pump(
        tester,
        AdminOrderDetailScreen(
            orderId: 9, service: _FakeAdmin(Order.fromJson(_orderJson()))));
    await tester.tap(find.byKey(const ValueKey('order-status-pending')));
    await tester.pumpAndSettle();
    final choices = tester
        .widgetList<DropdownMenuItem<String>>(
            find.byType(DropdownMenuItem<String>))
        .map((item) => item.value)
        .toSet();
    expect(choices, {'cancelled'});
    // لا حقل رقم تتبع للطلب كله: رقم التتبع لكل طرد
    expect(find.textContaining('رقم بوليصة الشحن'), findsNothing);
  });

  test('checkout loyalty uses the points the server will redeem', () {
    final loyalty = CheckoutLoyalty.fromJson({
      'enabled': true,
      'balance': 40,
      'max_usable': 30,
      'point_value': 2.5,
      'min_redeem': 10,
      'will_earn': 7,
      'points_used': 30,
    });
    expect(loyalty.pointsUsed, 30);
    expect(loyalty.pointsDiscount, 75);
    expect(loyalty.willEarn, 7);
  });

  test('seller coupon stats include the recent orders', () {
    final stats = SellerCouponStats.fromJson({
      'stats': {
        'issued': 5,
        'redeemed': 2,
        'discount_total': 40,
        'sales_total': 900
      },
      'recent_orders': [
        {
          'order_number': 'TS-1',
          'status_label': 'تم التسليم',
          'saving': 20,
          'reversed': false
        }
      ],
    });
    expect(stats.redeemed, 2);
    expect(stats.recentOrders.single.orderNumber, 'TS-1');
    expect(stats.recentOrders.single.saving, 20);
  });

  testWidgets('the store rating dialog needs stars before sending',
      (tester) async {
    ({int rating, String comment})? answer;
    await _pump(
        tester,
        Builder(
            builder: (context) => TextButton(
                onPressed: () async => answer = await showDialog(
                    context: context,
                    builder: (_) => const StoreRatingDialog()),
                child: const Text('open'))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final submit = find.byKey(const ValueKey('store-rating-submit'));
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);
    await tester.tap(find.byKey(const ValueKey('store-star-4')));
    await tester.enterText(
        find.byKey(const ValueKey('store-rating-comment')), 'خدمة ممتازة');
    await tester.pump();
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(answer?.rating, 4);
    expect(answer?.comment, 'خدمة ممتازة');
  });

  test('receipts link to the shared route and detect PDF files', () {
    expect(withdrawalReceiptPath(12), '/withdrawals/12/receipt');
    expect(isPdfBytes(Uint8List.fromList('%PDF-1.4'.codeUnits)), isTrue);
    expect(isPdfBytes(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0])), isFalse);
  });
}
