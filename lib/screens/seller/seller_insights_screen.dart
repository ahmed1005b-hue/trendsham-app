import 'package:flutter/material.dart';

import '../../config/theme.dart';
import '../../l10n/app_localizations.dart';
import '../../services/api_exception.dart';
import '../../services/seller_service.dart';
import '../../widgets/app_state_message.dart';

/// «فرص البيع» (نفس صفحة الموقع): شو عم يدوّروا الزبائن، شو رح يخلص،
/// ومين مهتم بمنتجاتك مع خصم بكبسة وحدة.
class SellerInsightsScreen extends StatefulWidget {
  const SellerInsightsScreen({super.key, this.service});

  final SellerService? service;

  @override
  State<SellerInsightsScreen> createState() => _SellerInsightsScreenState();
}

class _SellerInsightsScreenState extends State<SellerInsightsScreen> {
  late final SellerService _service = widget.service ?? SellerService();
  Map<String, dynamic>? _data;
  String? _error;
  bool _loading = true;
  final Set<int> _sending = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _service.insights();
      if (!mounted) return;
      setState(() => _data = data);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'تعذّر تحميل فرص البيع.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Map<String, dynamic>> _list(dynamic value) => value is List
      ? value.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : [];

  List<int> _ints(dynamic value, List<int> fallback) => value is List
      ? value.whereType<num>().map((e) => e.toInt()).toList()
      : fallback;

  String _n(String key, Map<String, Object?> values) {
    var text = context.tr(key);
    values.forEach((k, v) => text = text.replaceAll(':$k', '$v'));
    return text;
  }

  Future<void> _sendDiscount(Map<String, dynamic> product) async {
    final id = (product['id'] as num).toInt();
    final percents = _ints(_data?['percents'], [5, 10, 15, 20, 25, 30]);
    final daysList = _ints(_data?['days'], [1, 3, 7]);
    var percent = percents.contains(10) ? 10 : percents.first;
    var days = daysList.contains(3) ? 3 : daysList.first;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setInner) => AlertDialog(
          title: Text(product['name']?.toString() ?? ''),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_n(':n شخص مهتم', {'n': product['people']})),
              const SizedBox(height: 12),
              const AppText('نسبة الخصم'),
              Wrap(
                spacing: 6,
                children: [
                  for (final p in percents)
                    ChoiceChip(
                      key: ValueKey('discount-percent-$p'),
                      label: Text('$p%'),
                      selected: percent == p,
                      onSelected: (_) => setInner(() => percent = p),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              const AppText('مدة الخصم'),
              Wrap(
                spacing: 6,
                children: [
                  for (final d in daysList)
                    ChoiceChip(
                      key: ValueKey('discount-days-$d'),
                      label: Text(_n('لمدة :n يوم', {'n': d})),
                      selected: days == d,
                      onSelected: (_) => setInner(() => days = d),
                    ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const AppText('إلغاء')),
            FilledButton(
                key: const ValueKey('discount-send'),
                onPressed: () => Navigator.pop(ctx, true),
                child: const AppText('ابعتلهن الخصم')),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _sending.add(id));
    try {
      final message = await _service.sendInterestedDiscount(id,
          percent: percent, days: days);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message), backgroundColor: AppColors.emerald));
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _sending.remove(id));
    }
  }

  Widget _section(
      {required IconData icon,
      required String title,
      required String hint,
      required List<Widget> rows,
      required String empty,
      Key? key}) {
    return Card(
      key: key,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(icon, size: 20, color: AppColors.emerald),
              const SizedBox(width: 6),
              Expanded(
                  child: AppText(title,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 15))),
            ]),
            const SizedBox(height: 4),
            AppText(hint,
                style: const TextStyle(color: AppColors.muted, fontSize: 12)),
            const SizedBox(height: 6),
            if (rows.isEmpty)
              AppText(empty, style: const TextStyle(color: AppColors.muted))
            else
              ...rows,
          ],
        ),
      ),
    );
  }

  Widget _row(String title, Widget trailing, {Key? key}) => Padding(
        key: key,
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Expanded(
              child: Text(title,
                  style: const TextStyle(fontWeight: FontWeight.w600))),
          const SizedBox(width: 8),
          trailing,
        ]),
      );

  Widget _badge(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(10)),
        child: Text(text,
            style: TextStyle(
                color: color, fontSize: 12, fontWeight: FontWeight.bold)),
      );

  @override
  Widget build(BuildContext context) {
    final searches = _data?['searches'] is Map
        ? Map<String, dynamic>.from(_data!['searches'])
        : <String, dynamic>{};
    final popular = _list(searches['popular']);
    final missing = _list(searches['missing']);
    final runningOut = _list(_data?['running_out']);
    final interested = _list(_data?['interested']);

    return Scaffold(
      appBar: AppBar(title: const AppText('فرص البيع')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? AppStateMessage(
                  message: _error!, icon: Icons.error_outline, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(12),
                    children: [
                      _section(
                        key: const ValueKey('insights-popular'),
                        icon: Icons.search,
                        title: 'شو عم يدوّروا الزبائن',
                        hint:
                            'أكتر كلمات انكتبت بالبحث آخر 30 يوم، وقديش عندك منتجات فيها.',
                        empty: 'لسا ما في بحث كافي.',
                        rows: [
                          for (final row in popular)
                            _row(
                              row['term'].toString(),
                              Row(mainAxisSize: MainAxisSize.min, children: [
                                Text(_n(':n بحث', {'n': row['searches']}),
                                    style: const TextStyle(
                                        color: AppColors.muted, fontSize: 12)),
                                const SizedBox(width: 6),
                                (row['mine'] as num? ?? 0) > 0
                                    ? _badge(_n('عندك :n', {'n': row['mine']}),
                                        AppColors.emerald)
                                    : _badge(
                                        context.tr('ما عندك'), Colors.orange),
                              ]),
                            ),
                        ],
                      ),
                      _section(
                        key: const ValueKey('insights-missing'),
                        icon: Icons.help_outline,
                        title: 'دوّروا عليه وما لقوه',
                        hint:
                            'الزبائن دوّروا على هالأشياء وما طلعلهن ولا منتج. إذا بتقدر تجيبها، إلك الزبون.',
                        empty: 'كل شي دوّروا عليه الزبائن لقوه.',
                        rows: [
                          for (final row in missing)
                            _row(
                              row['term'].toString(),
                              Text(_n(':n مرة', {'n': row['searches']}),
                                  style: const TextStyle(
                                      color: AppColors.muted, fontSize: 12)),
                            ),
                        ],
                      ),
                      _section(
                        key: const ValueKey('insights-running-out'),
                        icon: Icons.hourglass_bottom,
                        title: 'بضاعة رح تخلص قريباً',
                        hint:
                            'حسبناها من سرعة البيع آخر 30 يوم. جيب بضاعة قبل ما تخلص وتخسر بيعات.',
                        empty: 'ما في منتج رح يخلص قريباً.',
                        rows: [
                          for (final row in runningOut)
                            _row(
                              row['name'].toString(),
                              (row['days_left'] as num? ?? 0) == 0
                                  ? _badge(context.tr('خلصت'), Colors.red)
                                  : _badge(
                                      _n('بتخلص بعد :n يوم تقريباً',
                                          {'n': row['days_left']}),
                                      Colors.orange),
                              key: ValueKey('running-out-${row['id']}'),
                            ),
                        ],
                      ),
                      _section(
                        key: const ValueKey('insights-interested'),
                        icon: Icons.favorite_border,
                        title: 'المهتمين بمنتجاتك',
                        hint:
                            'ناس حطّوا المنتج بالمفضلة أو بالسلة وما اشتروه. ابعتلهن خصم بكبسة، والخصم عليك متل باقي كوبوناتك.',
                        empty: 'لسا ما حدا حط منتجاتك بالمفضلة أو بالسلة.',
                        rows: [
                          for (final row in interested)
                            _row(
                              row['name'].toString(),
                              Row(mainAxisSize: MainAxisSize.min, children: [
                                Text(_n(':n شخص مهتم', {'n': row['people']}),
                                    style: const TextStyle(
                                        color: AppColors.muted, fontSize: 12)),
                                const SizedBox(width: 6),
                                _sending.contains((row['id'] as num).toInt())
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2))
                                    : FilledButton(
                                        key: ValueKey(
                                            'interested-discount-${row['id']}'),
                                        style: FilledButton.styleFrom(
                                            visualDensity:
                                                VisualDensity.compact),
                                        onPressed: () => _sendDiscount(row),
                                        child: const AppText('ابعت خصم'),
                                      ),
                              ]),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
    );
  }
}
