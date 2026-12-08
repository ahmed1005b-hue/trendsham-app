import 'package:flutter/material.dart';

import '../../config/theme.dart';
import '../../l10n/app_localizations.dart';
import '../../services/api_exception.dart';
import '../../services/staff_service.dart';
import 'staff_item_screen.dart';

/// البحث السريع: رقم طلب، تلفون، اسم زبون أو متجر أو منتج (نتائج أقسام الموظف فقط).
class StaffSearchScreen extends StatefulWidget {
  const StaffSearchScreen(
      {super.key, this.service, this.employeeMode = false, this.opener});

  final StaffService? service;
  final bool employeeMode;
  final StaffItemOpener? opener;

  @override
  State<StaffSearchScreen> createState() => _StaffSearchScreenState();
}

class _StaffSearchScreenState extends State<StaffSearchScreen> {
  late final StaffService _service = widget.service ?? StaffService();
  final _query = TextEditingController();
  List<StaffSearchResult>? _results;
  String? _error;
  bool _loading = false;

  static const _typeLabels = {
    'order': 'طلب',
    'return': 'إرجاع',
    'chat': 'محادثة زبون',
    'support': 'دعم بائع',
    'product': 'منتج',
    'store': 'متجر',
  };

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = _query.text.trim();
    if (q.length < 2) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await _service.search(q);
      if (mounted) setState(() => _results = results);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'تعذّر البحث.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final results = _results;
    return Scaffold(
      appBar: AppBar(title: const AppText('بحث سريع')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            key: const ValueKey('staff-search-field'),
            controller: _query,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _search(),
            decoration: InputDecoration(
              hintText: context.tr('رقم طلب، تلفون، اسم...'),
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                key: const ValueKey('staff-search-go'),
                icon: const Icon(Icons.arrow_forward),
                tooltip: context.tr('بحث'),
                onPressed: _search,
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (_loading) const Center(child: CircularProgressIndicator()),
          if (_error != null)
            AppText(_error!, style: const TextStyle(color: Colors.red)),
          if (!_loading && results == null)
            const AppText(
                'اكتب رقم طلب أو رقم تلفون أو اسم زبون أو متجر أو منتج.',
                style: TextStyle(color: AppColors.muted)),
          if (!_loading && results != null && results.isEmpty)
            const AppText('ما لقينا شي.'),
          if (!_loading && results != null)
            for (final r in results)
              Card(
                key: ValueKey('result-${r.type}-${r.id}'),
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(r.title,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: r.subtitle.isEmpty ? null : Text(r.subtitle),
                  trailing: AppText(_typeLabels[r.type] ?? '',
                      style: const TextStyle(color: AppColors.muted)),
                  onTap: () => (widget.opener ??
                      (context, type, id) => openStaffItem(context, type, id,
                          employeeMode:
                              widget.employeeMode))(context, r.type, r.id),
                ),
              ),
        ],
      ),
    );
  }
}
