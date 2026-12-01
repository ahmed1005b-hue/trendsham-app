import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trendsham/l10n/app_localizations.dart';
import 'package:trendsham/models/page_result.dart';
import 'package:trendsham/models/seller_parcel.dart';
import 'package:trendsham/screens/admin/admin_withdrawals_screen.dart';
import 'package:trendsham/services/admin_service.dart';

class _FakeAdminService extends AdminService {
  _FakeAdminService(this.rows);

  final List<Map<String, dynamic>> rows;

  @override
  Future<PageResult<Map<String, dynamic>>> withdrawals(
          {String status = 'pending', int page = 1}) async =>
      PageResult(items: rows);
}

void main() {
  test('seller order rows use the next-status names the server sends', () {
    final row = SellerOrderRow.fromJson({
      'id': 1,
      'order_id': 2,
      'parcel_status': 'processing',
      'parcel_status_label': 'Preparing',
      'delivery_mode': 'pickup',
      'next_statuses': ['shipped'],
      'next_status_labels': {'shipped': 'Ready for pickup'},
    });

    expect(row.parcelStatusLabel, 'Preparing');
    expect(row.nextStatusLabels['shipped'], 'Ready for pickup');
    // رد قديم بلا أسماء: تبقى القائمة المحلية احتياطاً
    expect(SellerOrderRow.fromJson({'next_status_labels': []}).nextStatusLabels,
        isEmpty);
  });

  testWidgets('a recently added payout account warns the admin before paying',
      (tester) async {
    Map<String, dynamic> request(int id, String status, bool recent) => {
          'id': id,
          'status': status,
          'store_name': 'متجر النور',
          'amount': 1000,
          'payout_type_label': 'شام كاش',
          'payout_provider': 'Sham Cash',
          'payout_account_number': '0933000000',
          'payout_account_holder': 'سارة',
          'payment_method_id': id,
          'payment_method_verified': false,
          'method_recently_added': recent,
        };

    await tester.pumpWidget(MaterialApp(
      locale: const Locale('ar'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: AdminWithdrawalsScreen(
        service: _FakeAdminService([request(1, 'pending', true)]),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('payout-recently-added')), findsOneWidget);
    expect(find.byKey(const ValueKey('payout-verify-1')), findsOneWidget);
  });
}
