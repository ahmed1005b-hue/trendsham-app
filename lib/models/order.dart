import 'delivery_proof.dart';

int? _toInt(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString());
}

double _toDouble(dynamic value, [double fallback = 0]) {
  if (value == null) return fallback;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString()) ?? fallback;
}

List<String> _stringList(dynamic value) =>
    value is List ? value.map((e) => e.toString()).toList() : const <String>[];

bool _toBool(dynamic value, [bool fallback = false]) {
  if (value == null) return fallback;
  if (value is bool) return value;
  final s = value.toString().toLowerCase().trim();
  if (s == '1' || s == 'true') return true;
  if (s == '0' || s == 'false') return false;
  return fallback;
}

class OrderItem {
  final int id;
  final int? productId;
  final String productName;
  final String? vendorName;

  /// متجر البند (لربطه بطرد متجره في الطلب)
  final int? vendorId;
  final String? orderNumber;
  final String? orderStatus;
  final double unitPrice;
  final double? originalUnitPrice;
  final bool hasDealPrice;
  final int? dealDiscountPercentage;
  final int quantity;
  final double subtotal;
  final bool canBeReviewed;
  final bool? hasReview;

  /// بند هدية من كوبون المتجر (سعره 0)
  final bool isGift;

  /// الاسم للعرض مع علامة الهدية
  String get displayName => isGift ? '$productName (هدية)' : productName;

  /// رقم الطلب (في قائمة طلبات البائع؛ id هو رقم المنتج داخل الطلب)
  final int? orderId;

  /// الحالات التي يسمح الخادم للبائع بنقل طرده إليها الآن
  final List<String>? nextStatuses;

  /// في قائمة طلبات البائع: حالة طرده (جزء الطلب الخاص بمتجره) ورقم تتبعه
  final String? parcelStatus;
  final String? trackingNumber;

  OrderItem({
    required this.id,
    this.productId,
    required this.productName,
    this.vendorName,
    this.vendorId,
    this.orderNumber,
    this.orderStatus,
    required this.unitPrice,
    this.originalUnitPrice,
    this.hasDealPrice = false,
    this.dealDiscountPercentage,
    required this.quantity,
    required this.subtotal,
    required this.canBeReviewed,
    this.hasReview,
    this.isGift = false,
    this.orderId,
    this.nextStatuses,
    this.parcelStatus,
    this.trackingNumber,
  });

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    double? d(dynamic v) => v == null ? null : _toDouble(v);
    return OrderItem(
      id: _toInt(json['id']) ?? 0,
      productId: _toInt(json['product_id']),
      productName: json['product_name']?.toString() ?? '',
      isGift: _toBool(json['is_gift']),
      vendorName: json['vendor_name']?.toString(),
      vendorId: _toInt(json['vendor_id']),
      orderNumber: json['order_number']?.toString(),
      orderStatus: json['order_status']?.toString(),
      unitPrice: _toDouble(json['unit_price']),
      originalUnitPrice: d(json['original_unit_price']),
      hasDealPrice: _toBool(json['has_deal_price']),
      dealDiscountPercentage: _toInt(json['deal_discount_percentage']),
      quantity: _toInt(json['quantity']) ?? 0,
      subtotal: _toDouble(json['subtotal']),
      canBeReviewed: _toBool(json['can_be_reviewed']),
      hasReview:
          json['has_review'] == null ? null : _toBool(json['has_review']),
      orderId: _toInt(json['order_id']),
      nextStatuses: json['next_statuses'] is List
          ? (json['next_statuses'] as List).map((e) => e.toString()).toList()
          : null,
      parcelStatus: json['parcel_status']?.toString(),
      trackingNumber: json['tracking_number']?.toString(),
    );
  }
}

class Shipment {
  final int? id;
  final int? sellerProfileId;
  final String? sellerName;
  final String status;
  final String? trackingNumber;
  final String? shippingCompany;

  /// رقم شركة الشحن (المطابقة بالرقم لا بالاسم)
  final int? shippingCompanyId;

  /// اسم الحالة من الخادم بلغة المستخدم (إن أُرسل)
  final String? serverStatusLabel;

  /// للمدير والموظف: الحالات التي يقبلها الخادم الآن لهذا الطرد
  final List<String> nextStatuses;

  /// للزبون بعد التسليم: يقيّم هذا المتجر (مرة لكل متجر في الطلب)، أو تقييمه السابق
  final bool canRateStore;
  final int? storeRating;

  /// صفحة تتبع الطرد عند شركة الشحن (من الخادم، إن وضع المدير رابطاً للشركة)
  final String? trackingUrl;
  final DateTime? shippedAt;
  final DateTime? deliveredAt;

  /// العميل يلغي طرد هذا المتجر وحده ما دام «قيد المراجعة»
  final bool canBeCancelled;

  /// ما أُعيد للعميل عند إلغاء الطرد (ليرة)
  final double refundAmount;
  final bool refused;

  /// platform = شركة الشحن، self = المتجر يوصل، pickup = الزبون يستلم من المحل
  final String deliveryMode;

  /// عنوان المحل لطرد يستلمه الزبون منه
  final String? pickupAddress;

  /// موعد الوصول المتوقع (نص من الخادم بلغة الزبون) لطرد لم يُسلَّم بعد
  final String? expectedLabel;

  /// رمز الاستلام: لصاحب الطلب وحده، يعطيه لمن يسلّمه الطرد
  final String? deliveryCode;

  /// كيف ثبت التسليم (للطرد المُسلَّم)
  final DeliveryProofInfo? deliveryProof;

  Shipment({
    this.id,
    this.sellerProfileId,
    this.sellerName,
    required this.status,
    this.trackingNumber,
    this.shippingCompany,
    this.shippingCompanyId,
    this.serverStatusLabel,
    this.nextStatuses = const [],
    this.canRateStore = false,
    this.storeRating,
    this.trackingUrl,
    this.shippedAt,
    this.deliveredAt,
    this.canBeCancelled = false,
    this.refundAmount = 0,
    this.refused = false,
    this.deliveryMode = 'platform',
    this.pickupAddress,
    this.expectedLabel,
    this.deliveryCode,
    this.deliveryProof,
  });

  bool get isOpen => status != 'cancelled' && status != 'returned';

  /// خرج من المتجر: لا يُلغى بعدها (رفض استلام أو إرجاع). نفس قاعدة الخادم.
  bool get hasShipped =>
      ['shipped', 'in_transit', 'delivered'].contains(status);

  /// مُسلَّم أو مغلق: لا تتغيّر حالته من أدوات الطرود.
  bool get isLocked => !isOpen || status == 'delivered';

  /// يُسجَّل عليه «الزبون رفض الاستلام»
  bool get canRecordRefusal =>
      !refused && (status == 'shipped' || status == 'in_transit');

  static const Map<String, String> statusLabels = {
    'pending': 'قيد المراجعة',
    'processing': 'قيد التجهيز',
    'cancelled': 'ملغي',
    'shipped': 'تم الشحن',
    'in_transit': 'في الطريق',
    'delivered': 'تم التسليم',
    'returned': 'مرتجع',
  };

  String get statusLabel => (serverStatusLabel?.isNotEmpty ?? false)
      ? serverStatusLabel!
      : labelFor(status, deliveryMode);

  /// الاستلام من المحل لا «يُشحن» بل يصبح جاهزاً للاستلام (نفس الخادم)
  static String labelFor(String status, String? mode) =>
      mode == 'pickup' && (status == 'shipped' || status == 'in_transit')
          ? 'جاهز للاستلام من المحل'
          : statusLabels[status] ?? status;

  factory Shipment.fromJson(Map<String, dynamic> json) {
    return Shipment(
      id: _toInt(json['id']),
      sellerProfileId: _toInt(json['seller_profile_id']),
      sellerName: json['seller_name']?.toString(),
      status: json['status']?.toString() ?? 'pending',
      canBeCancelled: _toBool(json['can_be_cancelled']),
      refundAmount: _toDouble(json['refund_amount']),
      refused: _toBool(json['refused']),
      deliveryMode: json['delivery_mode']?.toString() ?? 'platform',
      pickupAddress: json['pickup_address']?.toString(),
      expectedLabel: json['expected_label']?.toString(),
      deliveryCode: json['delivery_code']?.toString(),
      deliveryProof: DeliveryProofInfo.tryParse(json['delivery_proof']),
      trackingNumber: json['tracking_number']?.toString(),
      shippingCompany: json['shipping_company']?.toString(),
      shippingCompanyId: _toInt(json['shipping_company_id']),
      serverStatusLabel: json['status_label']?.toString(),
      nextStatuses: _stringList(json['next_statuses']),
      canRateStore: _toBool(json['can_rate_store']),
      storeRating: _toInt(json['store_rating']),
      trackingUrl: json['tracking_url']?.toString(),
      shippedAt: json['shipped_at'] != null
          ? DateTime.tryParse(json['shipped_at'].toString())
          : null,
      deliveredAt: json['delivered_at'] != null
          ? DateTime.tryParse(json['delivered_at'].toString())
          : null,
    );
  }
}

/// حدث في السجل الزمني للطلب (صفحة المدير والموظف).
class OrderTimelineEvent {
  const OrderTimelineEvent(
      {required this.kind, required this.text, this.at, this.by});

  /// created | paid | shipped | delivered | refused | cancelled | return | staff
  final String kind;
  final String text;
  final DateTime? at;
  final String? by;

  factory OrderTimelineEvent.fromJson(Map<String, dynamic> json) =>
      OrderTimelineEvent(
        kind: json['kind']?.toString() ?? '',
        text: json['text']?.toString() ?? '',
        at: json['at'] != null
            ? DateTime.tryParse(json['at'].toString())
            : null,
        by: json['by']?.toString(),
      );
}

class Order {
  final int id;
  final String orderNumber;
  final String status;
  final DateTime? archivedAt;
  final double subtotal;
  final double shippingFee;
  final double discountAmount;
  final double total;
  final String shippingName;
  final String shippingPhone;
  final String shippingAddress;

  /// home توصيل للبيت | center استلام من مركز كرم
  final String deliveryMethod;

  /// أجرة شحن طلب رفضه الزبون سابقاً وأُضيفت لهذا الطلب
  final double shippingDebtCharged;

  /// رفض الزبون استلام هذا الطلب
  final bool refused;
  final int? itemsCount;
  final bool canBeCancelled;

  /// مدفوع ولم يُرد مبلغه: لا يُلغى إلا من المدير مع تسجيل رد المال
  final bool needsRefundBeforeCancel;
  final List<OrderItem> items;
  final String? paymentStatus;

  /// طريقة الدفع التي اختارها العميل: cash_on_delivery | card | sham_cash | wallet
  final String? paymentMethod;

  /// اسم طريقة الدفع من الخادم بلغة المستخدم
  final String? paymentMethodLabel;

  /// طلب ينتظر تحويل شام كاش: رقم المحفظة والمبلغ ورقم العملية المكتوب
  final ShamCashTransfer? shamCash;

  /// طلب بطاقة لم يُدفع: آخر وقت للدفع قبل الإلغاء التلقائي
  final DateTime? cardPaymentDeadline;

  /// للمدير: رقم عملية التحويل الذي كتبه الزبون (ليطابقه قبل تأكيد الدفع)
  final String? payerReference;
  final List<Shipment> shipments;
  final DateTime? createdAt;

  /// للمدير والموظف فقط: ما جرى على الطلب بالترتيب
  final List<OrderTimelineEvent> timeline;

  /// لماذا لا يُؤرشف الآن (null = جاهز للأرشفة أو مؤرشف)
  final String? archiveBlocker;

  /// للمدير والموظف: الحالات التي يقبلها الخادم الآن (StaffOrderStatusChanger)
  final List<String> nextStatuses;

  /// اسما الحالة وحالة الدفع من الخادم بلغة المستخدم (إن أُرسلا)
  final String? serverStatusLabel;
  final String? serverPaymentStatusLabel;

  Order({
    required this.id,
    required this.orderNumber,
    required this.status,
    this.archivedAt,
    required this.subtotal,
    required this.shippingFee,
    required this.discountAmount,
    required this.total,
    required this.shippingName,
    required this.shippingPhone,
    required this.shippingAddress,
    this.deliveryMethod = 'home',
    this.shippingDebtCharged = 0,
    this.refused = false,
    this.itemsCount,
    required this.canBeCancelled,
    this.needsRefundBeforeCancel = false,
    this.items = const [],
    this.paymentStatus,
    this.paymentMethod,
    this.paymentMethodLabel,
    this.shamCash,
    this.cardPaymentDeadline,
    this.payerReference,
    this.shipments = const [],
    this.createdAt,
    this.timeline = const [],
    this.archiveBlocker,
    this.nextStatuses = const [],
    this.serverStatusLabel,
    this.serverPaymentStatusLabel,
  });

  static const Map<String, String> statusLabels = {
    'pending': 'قيد المراجعة',
    'paid': 'مدفوع',
    'processing': 'قيد التجهيز',
    'shipped': 'تم الشحن',
    'delivered': 'تم التسليم',
    'cancelled': 'ملغي',
  };

  String get statusLabel => (serverStatusLabel?.isNotEmpty ?? false)
      ? serverStatusLabel!
      : statusLabels[status] ?? status;

  /// أُلغي طرد متجر هذا البند: يبقى في سجل الطلب لكنه خارج المبلغ (نفس الموقع).
  bool itemParcelCancelled(OrderItem item) =>
      item.vendorId != null &&
      shipments.any(
          (s) => s.sellerProfileId == item.vendorId && s.status == 'cancelled');

  /// خرجت بضاعة من الطلب: لا يُلغى بعدها (رفض استلام أو إرجاع). نفس قاعدة الخادم.
  bool get hasShipped =>
      status == 'shipped' ||
      status == 'delivered' ||
      shipments.any((s) =>
          s.isOpen &&
          ['shipped', 'in_transit', 'delivered'].contains(s.status));

  /// طلب من عدة متاجر وصل بعض طروده للشحن وبعضها لم يُشحن بعد
  bool get isPartiallyShipped {
    final open = shipments.where((s) => s.isOpen).toList();
    bool shipped(Shipment s) =>
        ['shipped', 'in_transit', 'delivered'].contains(s.status);
    return open.length > 1 && open.any(shipped) && !open.every(shipped);
  }

  int get effectiveItemsCount {
    if (items.isNotEmpty) return items.length;
    if (itemsCount != null && itemsCount! > 0) return itemsCount!;
    return 0;
  }

  String? get shipmentStatus =>
      shipments.isNotEmpty ? shipments.first.status : null;
  String? get trackingNumber =>
      shipments.isNotEmpty ? shipments.first.trackingNumber : null;
  String? get shippingCompany =>
      shipments.isNotEmpty ? shipments.first.shippingCompany : null;

  bool get isPaid => (paymentStatus ?? '').toLowerCase() == 'paid';

  /// الطلب بانتظار دفع إلكتروني (العميل اختار البطاقة ولم يكتمل الدفع بعد)
  bool get awaitsOnlinePayment =>
      paymentMethod == 'card' && !isPaid && status != 'cancelled';
  bool get isPaymentFailed {
    final s = (paymentStatus ?? '').toLowerCase();
    return s == 'failed' || s == 'cancelled';
  }

  String get paymentStatusLabel {
    if (serverPaymentStatusLabel?.isNotEmpty ?? false) {
      return serverPaymentStatusLabel!;
    }
    switch ((paymentStatus ?? 'none').toLowerCase()) {
      case 'paid':
        return 'مدفوع';
      case 'failed':
        return 'فشل الدفع';
      case 'cancelled':
        return 'ملغي';
      case 'refunded':
        return 'مُسترد';
      case 'pending':
      case 'none':
      case '':
        return 'غير مدفوع';
      default:
        return paymentStatus ?? 'غير مدفوع';
    }
  }

  factory Order.fromJson(Map<String, dynamic> json) {
    final payment = json['payment'] is Map
        ? Map<String, dynamic>.from(json['payment'] as Map)
        : null;

    final shipments = <Shipment>[];
    if (json['shipments'] is List) {
      for (final s in json['shipments'] as List) {
        if (s is Map) {
          shipments.add(Shipment.fromJson(Map<String, dynamic>.from(s)));
        }
      }
    }
    if (shipments.isEmpty && json['shipment'] is Map) {
      shipments.add(Shipment.fromJson(
          Map<String, dynamic>.from(json['shipment'] as Map)));
    }

    return Order(
      id: _toInt(json['id']) ?? 0,
      orderNumber: json['order_number']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      archivedAt: json['archived_at'] != null
          ? DateTime.tryParse(json['archived_at'].toString())
          : null,
      subtotal: _toDouble(json['subtotal']),
      shippingFee: _toDouble(json['shipping_fee']),
      discountAmount: _toDouble(json['discount_amount']),
      total: _toDouble(json['total']),
      shippingName: json['shipping_name']?.toString() ?? '',
      shippingPhone: json['shipping_phone']?.toString() ?? '',
      shippingAddress: json['shipping_address']?.toString() ?? '',
      deliveryMethod: json['delivery_method']?.toString() ?? 'home',
      shippingDebtCharged: _toDouble(json['shipping_debt_charged']),
      refused: _toBool(json['refused']),
      itemsCount:
          _toInt(json['items_count'] ?? json['total_items'] ?? json['count']),
      canBeCancelled: _toBool(json['can_be_cancelled']),
      needsRefundBeforeCancel: _toBool(json['needs_refund_before_cancel']),
      items: (json['items'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((i) => OrderItem.fromJson(Map<String, dynamic>.from(i)))
          .toList(),
      paymentStatus:
          json['payment_status']?.toString() ?? payment?['status']?.toString(),
      paymentMethod:
          json['payment_method']?.toString() ?? payment?['method']?.toString(),
      paymentMethodLabel: json['payment_method_label']?.toString(),
      shamCash: json['sham_cash'] is Map
          ? ShamCashTransfer.fromJson(
              Map<String, dynamic>.from(json['sham_cash'] as Map))
          : null,
      cardPaymentDeadline:
          DateTime.tryParse(json['card_payment_deadline']?.toString() ?? '')
              ?.toLocal(),
      payerReference: payment?['payer_reference']?.toString(),
      shipments: shipments,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      timeline: (json['timeline'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((e) => OrderTimelineEvent.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      archiveBlocker: json['archive_blocker']?.toString(),
      nextStatuses: _stringList(json['next_statuses']),
      serverStatusLabel: json['status_label']?.toString(),
      serverPaymentStatusLabel: json['payment_status_label']?.toString(),
    );
  }
}

/// تحويل شام كاش ينتظره الطلب: يحوّل الزبون المبلغ لمحفظة المنصة ويكتب رقم العملية.
class ShamCashTransfer {
  const ShamCashTransfer({
    required this.wallet,
    this.holder,
    required this.amount,
    this.reference,
    required this.canSubmit,
  });

  final String wallet;
  final String? holder;
  final double amount;

  /// رقم العملية الذي كتبه الزبون (null = لم يكتبه بعد)
  final String? reference;
  final bool canSubmit;

  bool get referenceSent => reference != null && reference!.isNotEmpty;

  factory ShamCashTransfer.fromJson(Map<String, dynamic> json) =>
      ShamCashTransfer(
        wallet: json['wallet']?.toString() ?? '',
        holder: json['holder']?.toString(),
        amount: (json['amount'] as num?)?.toDouble() ?? 0,
        reference: json['reference']?.toString(),
        canSubmit: json['can_submit'] == true,
      );
}
