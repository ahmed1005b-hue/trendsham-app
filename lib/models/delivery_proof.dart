/// كيف ثبت تسليم الطرد: code = أعطى الزبون رمز الاستلام، photo = صورة الطرد،
/// staff = سجّله فريق المنصة (شركة الشحن).
class DeliveryProofInfo {
  final String method;
  final String label;

  /// رابط موقّع مؤقت (لا يحتاج تسجيل دخول)
  final String? photoUrl;
  final DateTime? at;

  const DeliveryProofInfo(
      {required this.method, required this.label, this.photoUrl, this.at});

  static DeliveryProofInfo? tryParse(dynamic json) {
    if (json is! Map || json['method'] == null) return null;
    return DeliveryProofInfo(
      method: json['method'].toString(),
      label: json['label']?.toString() ?? '',
      photoUrl: json['photo_url']?.toString(),
      at: DateTime.tryParse(json['at']?.toString() ?? '')?.toLocal(),
    );
  }
}
