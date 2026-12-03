import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:trendsham/l10n/app_localizations.dart';
import 'package:trendsham/models/order.dart';
import 'package:trendsham/models/seller_parcel.dart';
import 'package:trendsham/screens/seller/seller_order_detail_screen.dart';
import 'package:trendsham/screens/seller/seller_orders_screen.dart';
import 'package:trendsham/services/seller_service.dart';

/// قائمة طلبات البائع في التطبيق: صف لكل طرد بحالته هو، البحث والأقسام، وسبب الإلغاء.
class _FakeSellerService extends SellerService {
  final calls = <String>[];

  static final _rows = [
    SellerOrderRow.fromJson({
      'id': 31,
      'order_id': 9,
      'order_number': 'TS-LATE1',
      'parcel_status': 'processing',
      'parcel_status_label': 'قيد التجهيز',
      'customer_name': 'سارة',
      'total': 110,
      'items': [
        {'product_name': 'قميص', 'quantity': 1},
        {'product_name': 'حزام', 'quantity': 2},
        {'product_name': 'قبعة', 'quantity': 1},
      ],
      'is_late': true,
      'next_statuses': ['shipped', 'cancelled'],
      'can_print_label': true,
    }),
  ];

  @override
  Future<SellerOrdersPage> orders(
      {String? query, String? view, int page = 1}) async {
    calls.add('list:${query ?? ''}:${view ?? ''}');
    return SellerOrdersPage(
        rows: _rows, counts: const {'all': 4, 'late': 1, 'new': 2});
  }

  @override
  Future<void> updateOrderStatus(int orderId, String status,
      {String? trackingNumber,
      String? reason,
      String? deliveryCode,
      XFile? deliveryPhoto}) async {
    calls.add('status:$orderId:$status:${reason ?? ''}');
  }

  @override
  Future<(Order, SellerParcel)> orderDetail(int orderId) async => (
        Order.fromJson({
          'id': orderId,
          'order_number': 'TS-LATE1',
          'status': 'shipped',
          'payment_status': 'unpaid',
          'subtotal': 100,
          'shipping_fee': 10,
          'discount_amount': 0,
          'total': 110,
          'shipping_name': 'سارة',
          'shipping_phone': '0933',
          'shipping_address': 'دمشق',
          'items': const [],
        }),
        SellerParcel.fromJson({
          'status': 'shipped',
          'delivery_mode': 'platform',
          'total': 110,
          'next_statuses': <String>[],
          'platform_delivers_note':
              'طرد شركة الشحن يسجّل تسليمه فريق المنصة بعد تأكيد المندوب.',
        }),
      );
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
  testWidgets('one row per parcel with its own status, search and views',
      (tester) async {
    final service = _FakeSellerService();
    await _pump(tester, SellerOrdersScreen(service: service));

    expect(service.calls, ['list::all']);
    expect(find.text('#TS-LATE1'), findsOneWidget);
    expect(find.text('قميص × 1'), findsOneWidget);
    expect(find.text('حزام × 2'), findsOneWidget);
    expect(find.text('قبعة × 1'), findsNothing, reason: 'أول منتجين فقط');
    expect(find.textContaining('قيد التجهيز'), findsWidgets);
    expect(find.byKey(const ValueKey('seller-order-late-31')), findsOneWidget);
    expect(find.text('متأخرة (1)'), findsOneWidget);

    await tester.enterText(
        find.byKey(const ValueKey('seller-orders-search')), 'سارة');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('seller-orders-view-late')));
    await tester.pumpAndSettle();

    expect(service.calls, ['list::all', 'list:سارة:all', 'list:سارة:late']);
  });

  testWidgets('cancelling a parcel asks for a reason that is sent',
      (tester) async {
    final service = _FakeSellerService();
    await _pump(tester, SellerOrdersScreen(service: service));

    Future<void> chooseCancel() async {
      await tester.tap(find.byKey(const ValueKey('seller-order-actions-31')));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('ملغي').last);
      await tester.pumpAndSettle();
    }

    await chooseCancel();
    await tester.tap(find.byKey(const ValueKey('cancel-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('اكتب سبب الإلغاء حتى يعرفه الزبون.'), findsOneWidget);
    expect(service.calls.where((c) => c.startsWith('status')), isEmpty);

    await tester.enterText(
        find.byKey(const ValueKey('cancel-reason')), 'نفدت الكمية');
    await tester.tap(find.byKey(const ValueKey('cancel-confirm')));
    await tester.pumpAndSettle();

    expect(service.calls, contains('status:9:cancelled:نفدت الكمية'));
  });

  testWidgets('the order page shows the parcel value and who records delivery',
      (tester) async {
    await _pump(tester,
        SellerOrderDetailScreen(orderId: 9, service: _FakeSellerService()));

    expect(find.byKey(const ValueKey('parcel-total')), findsOneWidget);
    expect(find.textContaining('110'), findsWidgets);
    expect(
        find.byKey(const ValueKey('platform-delivers-note')), findsOneWidget);
  });
}
