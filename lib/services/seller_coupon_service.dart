import '../models/page_result.dart';
import '../models/seller_coupon.dart';
import 'api_client.dart';

/// كوبونات البائع (نفس قواعد لوحة البائع في الموقع).
class SellerCouponService {
  SellerCouponService({ApiClient? api}) : _api = api ?? ApiClient();

  final ApiClient _api;

  Map<String, dynamic> _map(dynamic raw) =>
      raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};

  /// صفحة من الكوبونات (20 في الصفحة)؛ ما يحتاجه نموذج الإنشاء في extra
  /// (يُقرأ بـ SellerCouponsPage.fromJson).
  Future<PageResult<SellerCoupon>> list({int page = 1}) async =>
      PageResult.fromJson(
          await _api.get('/seller/coupons', query: {'page': page}),
          SellerCoupon.fromJson,
          page: page);

  /// يعيد رسالة الخادم (مثلاً: بانتظار موافقة الإدارة).
  Future<String> create(Map<String, dynamic> body) async =>
      '${_map(await _api.post('/seller/coupons', body: body))['message'] ?? ''}';

  Future<String> update(int id, Map<String, dynamic> body) async =>
      '${_map(await _api.put('/seller/coupons/$id', body: body))['message'] ?? ''}';

  Future<SellerCoupon> toggle(int id) async => SellerCoupon.fromJson(
      _map(_map(await _api.post('/seller/coupons/$id/toggle'))['data']));

  Future<void> delete(int id) => _api.delete('/seller/coupons/$id');

  /// إحصاءات الكوبون وآخر الطلبات التي استُخدم فيها (نفس صفحة الكوبون في الموقع).
  Future<SellerCouponStats> stats(int id) async =>
      SellerCouponStats.fromJson(_map(await _api.get('/seller/coupons/$id')));
}

/// طلب استُخدم فيه الكوبون.
class SellerCouponOrder {
  const SellerCouponOrder(
      {required this.orderNumber,
      required this.statusLabel,
      required this.saving,
      this.reversed = false});

  final String orderNumber;
  final String statusLabel;
  final double saving;

  /// أُلغي الخصم (أُلغي الطلب أو أُرجع)
  final bool reversed;

  factory SellerCouponOrder.fromJson(Map<String, dynamic> j) =>
      SellerCouponOrder(
        orderNumber: '${j['order_number'] ?? ''}',
        statusLabel: '${j['status_label'] ?? j['status'] ?? ''}',
        saving: (j['saving'] as num?)?.toDouble() ?? 0,
        reversed: j['reversed'] == true,
      );
}

class SellerCouponStats {
  const SellerCouponStats({
    required this.issued,
    required this.redeemed,
    required this.discountTotal,
    required this.salesTotal,
    this.recentOrders = const [],
  });

  final int issued;
  final int redeemed;
  final double discountTotal;
  final double salesTotal;
  final List<SellerCouponOrder> recentOrders;

  factory SellerCouponStats.fromJson(Map<String, dynamic> j) {
    final stats =
        j['stats'] is Map ? Map<String, dynamic>.from(j['stats']) : const {};
    return SellerCouponStats(
      issued: (stats['issued'] as num?)?.toInt() ?? 0,
      redeemed: (stats['redeemed'] as num?)?.toInt() ?? 0,
      discountTotal: (stats['discount_total'] as num?)?.toDouble() ?? 0,
      salesTotal: (stats['sales_total'] as num?)?.toDouble() ?? 0,
      recentOrders: (j['recent_orders'] as List? ?? const [])
          .whereType<Map>()
          .map((o) => SellerCouponOrder.fromJson(Map<String, dynamic>.from(o)))
          .toList(),
    );
  }
}
