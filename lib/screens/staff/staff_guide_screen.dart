import 'package:flutter/material.dart';

import '../../config/theme.dart';
import '../../l10n/app_localizations.dart';
import '../../services/api_exception.dart';
import '../../services/staff_service.dart';
import '../../widgets/app_state_message.dart';

/// دليل الموظف: خطوات كل حالة متكررة. الكل بيقرأ، والمدير بيضيف ويعدّل ويحذف.
class StaffGuideScreen extends StatefulWidget {
  const StaffGuideScreen({super.key, this.service});

  final StaffService? service;

  @override
  State<StaffGuideScreen> createState() => _StaffGuideScreenState();
}

class _StaffGuideScreenState extends State<StaffGuideScreen> {
  late final StaffService _service = widget.service ?? StaffService();
  StaffGuide? _guide;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final guide = await _service.guide();
      if (mounted) setState(() => _guide = guide);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'تعذّر تحميل دليل الموظف.');
    }
  }

  void _toast(String message) {
    if (!mounted || message.isEmpty) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(context.tr(message))));
  }

  Future<void> _edit([StaffGuideItem? item]) async {
    final guide = _guide;
    if (guide == null) return;
    final title = TextEditingController(text: item?.title ?? '');
    final steps = TextEditingController(text: item?.steps.join('\n') ?? '');
    String? section = item?.section;
    final save = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: AppText(item == null ? 'ضيف حالة جديدة' : 'تعديل'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                key: const ValueKey('guide-title'),
                controller: title,
                maxLength: 120,
                decoration: InputDecoration(labelText: ctx.tr('العنوان')),
              ),
              DropdownButtonFormField<String?>(
                key: const ValueKey('guide-section'),
                initialValue: section,
                decoration: InputDecoration(labelText: ctx.tr('القسم')),
                items: [
                  const DropdownMenuItem(value: null, child: AppText('عام')),
                  for (final e in guide.sections.entries)
                    DropdownMenuItem(value: e.key, child: AppText(e.value)),
                ],
                onChanged: (v) => setLocal(() => section = v),
              ),
              TextField(
                key: const ValueKey('guide-steps'),
                controller: steps,
                maxLines: 6,
                maxLength: 5000,
                decoration: InputDecoration(
                    labelText: ctx.tr('الخطوات (سطر لكل خطوة)')),
              ),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const AppText('إلغاء')),
            FilledButton(
                key: const ValueKey('guide-save'),
                onPressed: () => Navigator.pop(ctx, true),
                child: const AppText('احفظ')),
          ],
        ),
      ),
    );
    // لا نتخلص من المتحكمات هنا: الحوار يستعملها أثناء حركة الإغلاق.
    final titleText = title.text.trim();
    final stepsText = steps.text.trim();
    if (save != true || titleText.isEmpty || stepsText.isEmpty) return;
    try {
      _toast(await _service.saveGuide(
          id: item?.id, title: titleText, section: section, steps: stepsText));
    } on ApiException catch (e) {
      _toast(e.message);
    }
    await _load();
  }

  Future<void> _delete(StaffGuideItem item) async {
    try {
      _toast(await _service.deleteGuide(item.id));
    } on ApiException catch (e) {
      _toast(e.message);
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final guide = _guide;
    Widget body;
    if (_error != null) {
      body = AppStateMessage(
          message: _error!, icon: Icons.error_outline, onRetry: _load);
    } else if (guide == null) {
      body = const LoadingIndicator();
    } else {
      body = ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          const AppText('خطوات كل حالة متكررة، كرمال الكل يشتغل بنفس الطريقة.',
              style: TextStyle(color: AppColors.muted)),
          const SizedBox(height: 8),
          if (guide.items.isEmpty) const AppText('الدليل فاضي.'),
          for (final item in guide.items)
            Card(
              key: ValueKey('guide-${item.id}'),
              child: ExpansionTile(
                title: Text(item.title,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: AppText(item.section == null
                    ? 'عام'
                    : (guide.sections[item.section] ?? item.section!)),
                childrenPadding:
                    const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 12),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < item.steps.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text('${i + 1}. ${item.steps[i]}'),
                    ),
                  if (guide.canEdit)
                    Row(children: [
                      TextButton.icon(
                        key: ValueKey('edit-guide-${item.id}'),
                        onPressed: () => _edit(item),
                        icon: const Icon(Icons.edit_outlined),
                        label: const AppText('تعديل'),
                      ),
                      TextButton.icon(
                        key: ValueKey('delete-guide-${item.id}'),
                        onPressed: () => _delete(item),
                        icon: const Icon(Icons.delete_outline),
                        label: const AppText('احذف'),
                      ),
                    ]),
                ],
              ),
            ),
        ],
      );
    }
    return Scaffold(
      appBar: AppBar(title: const AppText('دليل الموظف')),
      floatingActionButton: (guide?.canEdit ?? false)
          ? FloatingActionButton.extended(
              key: const ValueKey('add-guide'),
              onPressed: () => _edit(),
              icon: const Icon(Icons.add),
              label: const AppText('ضيف حالة جديدة'),
            )
          : null,
      body: body,
    );
  }
}
