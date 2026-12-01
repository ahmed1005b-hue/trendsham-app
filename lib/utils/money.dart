import 'package:intl/intl.dart' show NumberFormat;

final NumberFormat _sypFormat = NumberFormat('#,##0.##', 'en');

/// صيغة واحدة لكل مبلغ يظهر بالليرة: فواصل آلاف وكسور حقيقية فقط
/// (1000 ← 1,000 و 12.5 ← 12.5). العملة (ل.س) تبقى في النص المترجَم حولها.
String formatSyp(num? value) => _sypFormat.format(value ?? 0);
