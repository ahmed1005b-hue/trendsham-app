/// مساعد المقاسات (size_advice في صفحة القطعة):
/// login = سجّل دخولك، needs_measurements = اكتب طولك ووزنك، ok = المقاس المقترح.
class SizeAdvice {
  final String status;
  final String? size;
  final List<String> notes;
  final int? heightCm;
  final int? weightKg;

  const SizeAdvice({
    required this.status,
    this.size,
    this.notes = const [],
    this.heightCm,
    this.weightKg,
  });

  bool get isOk => status == 'ok' && size != null;
  bool get needsLogin => status == 'login';

  static SizeAdvice? tryParse(dynamic json) {
    if (json is! Map) return null;
    final status = json['status']?.toString();
    if (status == null || status.isEmpty) return null;
    final notes = json['notes'];
    return SizeAdvice(
      status: status,
      size: json['size']?.toString(),
      notes: notes is List ? notes.map((e) => e.toString()).toList() : const [],
      heightCm: (json['height_cm'] as num?)?.toInt(),
      weightKg: (json['weight_kg'] as num?)?.toInt(),
    );
  }

  /// يوحّد كتابة المقاس مثل السيرفر: m → M، 2XL → XXL.
  static String? letter(String? size) {
    if (size == null) return null;
    final s = size.replaceAll(' ', '').trim().toUpperCase();
    const aliases = {'2XL': 'XXL', '3XL': 'XXXL', 'XXXXL': '4XL'};
    return aliases[s] ?? s;
  }
}
