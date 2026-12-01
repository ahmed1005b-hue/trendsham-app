import 'dart:typed_data';

import '../models/order.dart';
import 'api_client.dart';

List<Map<String, dynamic>> _list(dynamic data, [String key = 'data']) {
  final raw = data is Map ? data[key] : data;
  return raw is List
      ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : <Map<String, dynamic>>[];
}

Map<String, dynamic> _item(dynamic data) => data is Map && data['data'] is Map
    ? Map<String, dynamic>.from(data['data'] as Map)
    : <String, dynamic>{};

/// دخول فريق الدعم إلى لوحة متجر بإذن البائع: التوكن ومدته واسم المتجر.
class StoreSupportSession {
  const StoreSupportSession({
    required this.token,
    required this.expiresAt,
    required this.storeId,
    required this.storeName,
  });

  final String token;
  final DateTime expiresAt;
  final int storeId;
  final String storeName;

  factory StoreSupportSession.fromJson(Map<String, dynamic> json) {
    final store = json['store'] is Map ? json['store'] as Map : const {};
    return StoreSupportSession(
      token: json['token']?.toString() ?? '',
      expiresAt:
          DateTime.tryParse(json['expires_at']?.toString() ?? '')?.toLocal() ??
              DateTime.now(),
      storeId: (store['id'] as num?)?.toInt() ?? 0,
      storeName: store['store_name']?.toString() ?? '',
    );
  }

  /// الوقت المتبقي (صفر بعد انتهاء المدة).
  Duration remaining([DateTime? now]) {
    final left = expiresAt.difference(now ?? DateTime.now());
    return left.isNegative ? Duration.zero : left;
  }
}

/// عمليات المدير المقابلة لصفحات الويب: الشحن، الدفع اليدوي، عروض اليوم،
/// مساحات العرض، دعم البائعين، التقارير والمحاسبة.
class AdminOperationsService {
  AdminOperationsService({ApiClient? api, this.supportBase = '/admin'})
      : _api = api ?? ApiClient();

  /// الموظف يستعمل نفس شاشات الدعم تحت '/employee'.
  AdminOperationsService.employee({ApiClient? api})
      : this(api: api, supportBase: '/employee');

  final ApiClient _api;

  /// بادئة مسارات دعم البائعين: '/admin' للمدير و'/employee' للموظف.
  final String supportBase;

  // ===== شركات الشحن + شحنة الطلب =====
  Future<List<Map<String, dynamic>>> shippingCompanies(
          {bool employeeMode = false}) async =>
      _list(await _api.get(employeeMode
          ? '/employee/shipping-companies'
          : '/admin/shipping-companies'));

  Future<void> createShippingCompany(String name,
          {String? phone, String? trackingUrl}) =>
      _api.post('/admin/shipping-companies', body: {
        'name': name,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
        if (trackingUrl != null && trackingUrl.isNotEmpty)
          'tracking_url': trackingUrl,
      });

  /// رابط تتبع الشركة: فيه {number} مكان رقم التتبع (فارغ = بلا رابط)
  Future<void> updateShippingCompanyTracking(int id, String? trackingUrl) =>
      _api.put('/admin/shipping-companies/$id/tracking', body: {
        'tracking_url':
            (trackingUrl == null || trackingUrl.isEmpty) ? null : trackingUrl,
      });

  Future<void> toggleShippingCompany(int id) =>
      _api.post('/admin/shipping-companies/$id/toggle');

  Future<void> deleteShippingCompany(int id) =>
      _api.delete('/admin/shipping-companies/$id');

  /// [reason] إلزامي عند إلغاء الطرد ويصل للزبون والبائع.
  /// [sendCompany] false: لا يُرسل رقم الشركة فتبقى كما هي في الخادم (لا تُمسح).
  Future<Order> updateShipment(
    int orderId,
    int shipmentId, {
    required String status,
    int? shippingCompanyId,
    bool sendCompany = true,
    String? trackingNumber,
    String? reason,
    bool employeeMode = false,
  }) async {
    final prefix = employeeMode ? '/employee' : '/admin';
    final data =
        await _api.put('$prefix/orders/$orderId/shipments/$shipmentId', body: {
      'status': status,
      if (sendCompany) 'shipping_company_id': shippingCompanyId,
      'tracking_number': trackingNumber,
      if (reason != null && reason.isNotEmpty) 'reason': reason,
    });
    return Order.fromJson(data['data'] ?? data);
  }

  // ===== الدفع اليدوي =====
  Future<Order> markPaid(int orderId, {String? transactionRef}) async {
    final data =
        await _api.post('/admin/orders/$orderId/payment/mark-paid', body: {
      if (transactionRef != null && transactionRef.isNotEmpty)
        'transaction_ref': transactionRef,
    });
    return Order.fromJson(data['data'] ?? data);
  }

  Future<Order> markFailed(int orderId) async {
    final data = await _api.post('/admin/orders/$orderId/payment/mark-failed');
    return Order.fromJson(data['data'] ?? data);
  }

  // ===== عروض اليوم =====
  Future<List<Map<String, dynamic>>> dailyDeals() async =>
      _list(await _api.get('/admin/daily-deals'));

  Future<List<Map<String, dynamic>>> dailyDealProducts() async =>
      _list(await _api.get('/admin/daily-deals/products'));

  Future<void> saveDailyDeal({
    int? id,
    required int productId,
    required double discountPercentage,
    double? specialPrice,
    required DateTime startsAt,
    required DateTime endsAt,
    int? maxQuantity,
  }) {
    final body = {
      'product_id': productId,
      'discount_percentage': discountPercentage,
      'special_price': specialPrice,
      'starts_at': startsAt.toIso8601String(),
      'ends_at': endsAt.toIso8601String(),
      'max_quantity': maxQuantity,
    };
    return id == null
        ? _api.post('/admin/daily-deals', body: body)
        : _api.put('/admin/daily-deals/$id', body: body);
  }

  Future<void> toggleDailyDeal(int id) =>
      _api.post('/admin/daily-deals/$id/toggle');

  Future<void> deleteDailyDeal(int id) => _api.delete('/admin/daily-deals/$id');

  // ===== مساحات العرض المؤجّرة =====
  Future<List<Map<String, dynamic>>> showcases({String? status}) async =>
      _list(await _api.get('/admin/showcases', query: {'status': status}));

  Future<void> approveShowcase(int id) =>
      _api.post('/admin/showcases/$id/approve');

  Future<void> rejectShowcase(int id, String reason) =>
      _api.post('/admin/showcases/$id/reject', body: {'reason': reason});

  Future<void> removeShowcase(int id, String reason) =>
      _api.post('/admin/showcases/$id/remove', body: {'reason': reason});

  Future<List<Map<String, dynamic>>> showcaseSlots() async =>
      _list(await _api.get('/admin/showcase-slots'));

  Future<void> saveShowcaseSlot(Map<String, dynamic> slot, {int? id}) =>
      id == null
          ? _api.post('/admin/showcase-slots', body: slot)
          : _api.put('/admin/showcase-slots/$id', body: slot);

  Future<void> deleteShowcaseSlot(int id) =>
      _api.delete('/admin/showcase-slots/$id');

  // ===== دعم البائعين =====
  Future<List<Map<String, dynamic>>> supportConversations() async =>
      _list(await _api.get('$supportBase/support'), 'conversations');

  Future<Map<String, dynamic>> supportConversation(int id) async {
    final data = await _api.get('$supportBase/support/$id');
    return data is Map ? Map<String, dynamic>.from(data) : {};
  }

  Future<void> replySupport(int id, String body) =>
      _api.post('$supportBase/support/$id/message', body: {'body': body});

  Future<void> setSupportOpen(int id, bool open) =>
      _api.post('$supportBase/support/$id/${open ? 'reopen' : 'close'}');

  /// يفتح لوحة متجر سمح بائعه لفريق الدعم بذلك: توكن محدود المدة على حساب البائع.
  Future<StoreSupportSession> enterStore(int storeId) async {
    final data = await _api.post('$supportBase/stores/$storeId/support-access');
    return StoreSupportSession.fromJson(_item(data));
  }

  /// الخروج من لوحة المتجر (يُرسل بتوكن «وضع الدعم» نفسه ليُغلقه السيرفر).
  Future<void> leaveStore() => _api.post('/support-access/leave');

  // ===== التقارير =====
  Future<Map<String, dynamic>> report(DateTime from, DateTime to) async {
    final data = await _api.get('/admin/reports', query: _range(from, to));
    return Map<String, dynamic>.from(data as Map);
  }

  Future<Uint8List> reportPdf(DateTime from, DateTime to) =>
      _api.getBytes('/admin/reports/export', query: _range(from, to));

  // ===== المحاسبة ({sellerId} = معرّف المستخدم البائع) =====
  Future<Map<String, dynamic>> accounting(DateTime from, DateTime to) async {
    final data = await _api.get('/admin/accounting', query: _range(from, to));
    return Map<String, dynamic>.from(data as Map);
  }

  Future<List<Map<String, dynamic>>> accountingSellers({String? q}) async =>
      _list(await _api.get('/admin/accounting/sellers', query: {'q': q}));

  Future<Map<String, dynamic>> sellerLedger(
      int sellerId, DateTime from, DateTime to) async {
    final data = await _api.get('/admin/accounting/sellers/$sellerId',
        query: _range(from, to));
    return Map<String, dynamic>.from(data as Map);
  }

  Future<void> adjustSeller(int sellerId,
          {required String direction,
          required double amount,
          required String reason}) =>
      _api.post('/admin/accounting/sellers/$sellerId/adjustments', body: {
        'direction': direction,
        'amount': amount,
        'reason': reason,
      });

  Future<Map<String, dynamic>> createStatement(
          int sellerId, DateTime from, DateTime to) async =>
      _item(await _api.post('/admin/accounting/sellers/$sellerId/statements',
          body: _range(from, to)));

  Future<Uint8List> statementPdf(int statementId) =>
      _api.getBytes('/admin/accounting/statements/$statementId/download');

  Future<Uint8List> sellerLedgerCsv(int sellerId, DateTime from, DateTime to) =>
      _api.getBytes('/admin/accounting/sellers/$sellerId/export',
          query: _range(from, to));

  Map<String, String> _range(DateTime from, DateTime to) => {
        'from': _date(from),
        'to': _date(to),
      };

  static String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
