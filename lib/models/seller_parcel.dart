import 'delivery_proof.dart';

/// طرد البائع في طلب واحد: كيف يُوصَّل، وكم يحصّل من الزبون، وما الخطوة التالية.
class SellerParcel {
  const SellerParcel({
    required this.status,
    this.statusLabel,
    this.deliveryMode = 'platform',
    this.deliveryModeLabel,
    this.sellerDelivers = false,
    this.codAmount = 0,
    this.shippingFee = 0,
    this.trackingNumber,
    this.governorate,
    this.isShared = false,
    this.nextStatuses = const [],
    this.canPrintLabel = false,
    this.total = 0,
    this.platformDeliversNote,
    this.nextStatusLabels = const {},
    this.canRecordRefusal = false,
    this.expectedLabel,
    this.deliveryProof,
  });

  final String status;
  final String? statusLabel;

  /// platform = شركة الشحن، self = المتجر يوصل، pickup = الزبون يستلم من المحل
  final String deliveryMode;
  final String? deliveryModeLabel;
  final bool sellerDelivers;

  /// المبلغ الذي يُحصَّل من الزبون عند التسليم (بالليرة)
  final double codAmount;
  final double shippingFee;
  final String? trackingNumber;
  final String? governorate;

  /// في الطلب منتجات من متاجر أخرى
  final bool isShared;
  final List<String> nextStatuses;
  final bool canPrintLabel;

  /// قيمة طرد البائع وحده: منتجاته بعد الخصم + أجرة شحن طرده (بالليرة)
  final double total;

  /// طرد شركة الشحن بعد شحنه: التسليم يسجّله فريق المنصة
  final String? platformDeliversNote;

  /// اسم كل حالة تالية لطريقة التوصيل (الاستلام من المحل: «جاهز للاستلام»)
  final Map<String, String> nextStatusLabels;

  /// طرد يوصله البائع وخرج للزبون: يسجّل «رفض الاستلام» أو «لم يحضر»
  final bool canRecordRefusal;
  final String? expectedLabel;

  /// كيف ثبت تسليم الطرد (رمز الزبون / صورة / فريق المنصة)
  final DeliveryProofInfo? deliveryProof;

  bool get isPickup => deliveryMode == 'pickup';

  factory SellerParcel.fromJson(Map<String, dynamic> json) => SellerParcel(
        status: json['status']?.toString() ?? 'pending',
        statusLabel: json['status_label']?.toString(),
        deliveryMode: json['delivery_mode']?.toString() ?? 'platform',
        deliveryModeLabel: json['delivery_mode_label']?.toString(),
        sellerDelivers: json['seller_delivers'] == true,
        codAmount: (json['cod_amount'] as num?)?.toDouble() ?? 0,
        shippingFee: (json['shipping_fee'] as num?)?.toDouble() ?? 0,
        trackingNumber: json['tracking_number']?.toString(),
        governorate: json['shipping_governorate']?.toString(),
        isShared: json['is_shared'] == true,
        nextStatuses: (json['next_statuses'] as List? ?? const [])
            .map((s) => s.toString())
            .toList(),
        canPrintLabel: json['can_print_label'] == true,
        total: (json['total'] as num?)?.toDouble() ?? 0,
        platformDeliversNote: json['platform_delivers_note']?.toString(),
        nextStatusLabels: json['next_status_labels'] is Map
            ? (json['next_status_labels'] as Map)
                .map((k, v) => MapEntry(k.toString(), v.toString()))
            : const {},
        canRecordRefusal: json['can_record_refusal'] == true,
        expectedLabel: json['expected_label']?.toString(),
        deliveryProof: DeliveryProofInfo.tryParse(json['delivery_proof']),
      );
}

/// صف في قائمة طلبات البائع: طرد متجره في طلب واحد، بحالة طرده هو (نفس قائمة الموقع).
class SellerOrderRow {
  const SellerOrderRow({
    required this.parcelId,
    required this.orderId,
    required this.orderNumber,
    required this.parcelStatus,
    this.parcelStatusLabel,
    this.customerName = '',
    this.createdAt,
    this.trackingNumber,
    this.total = 0,
    this.itemsCount = 0,
    this.items = const [],
    this.image,
    this.isLate = false,
    this.nextStatuses = const [],
    this.canPrintLabel = false,
    this.deliveryMode = 'platform',
    this.nextStatusLabels = const {},
  });

  final int parcelId;
  final int orderId;
  final String orderNumber;
  final String parcelStatus;
  final String? parcelStatusLabel;
  final String customerName;
  final DateTime? createdAt;
  final String? trackingNumber;
  final double total;
  final int itemsCount;

  /// منتجات المتجر في الطلب: (الاسم، الكمية)
  final List<({String name, int quantity})> items;
  final String? image;
  final bool isLate;
  final List<String> nextStatuses;
  final bool canPrintLabel;
  final String deliveryMode;

  /// اسم كل حالة تالية من السيرفر بلغة المستخدم (الاستلام من المحل: «جاهز للاستلام»)
  final Map<String, String> nextStatusLabels;

  factory SellerOrderRow.fromJson(Map<String, dynamic> json) => SellerOrderRow(
        parcelId: (json['id'] as num?)?.toInt() ?? 0,
        orderId: (json['order_id'] as num?)?.toInt() ?? 0,
        orderNumber: json['order_number']?.toString() ?? '',
        parcelStatus: json['parcel_status']?.toString() ?? 'pending',
        parcelStatusLabel: json['parcel_status_label']?.toString(),
        customerName: json['customer_name']?.toString() ?? '',
        createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
        trackingNumber: json['tracking_number']?.toString(),
        total: (json['total'] as num?)?.toDouble() ?? 0,
        itemsCount: (json['items_count'] as num?)?.toInt() ?? 0,
        items: (json['items'] as List? ?? const [])
            .whereType<Map>()
            .map((i) => (
                  name: i['product_name']?.toString() ?? '',
                  quantity: (i['quantity'] as num?)?.toInt() ?? 1,
                ))
            .toList(),
        image: json['image']?.toString(),
        isLate: json['is_late'] == true,
        nextStatuses: (json['next_statuses'] as List? ?? const [])
            .map((s) => s.toString())
            .toList(),
        canPrintLabel: json['can_print_label'] == true,
        deliveryMode: json['delivery_mode']?.toString() ?? 'platform',
        nextStatusLabels: json['next_status_labels'] is Map
            ? (json['next_status_labels'] as Map)
                .map((k, v) => MapEntry(k.toString(), v.toString()))
            : const {},
      );
}

/// صفحة من قائمة طلبات البائع مع عدد الطرود في كل قسم.
class SellerOrdersPage {
  const SellerOrdersPage({
    required this.rows,
    this.counts = const {},
    this.currentPage = 1,
    this.lastPage = 1,
  });

  final List<SellerOrderRow> rows;
  final Map<String, int> counts;

  /// السيرفر يقسّم الطرود 20 في الصفحة.
  final int currentPage;
  final int lastPage;
}
