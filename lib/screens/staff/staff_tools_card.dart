import 'package:flutter/material.dart';

import '../../config/theme.dart';
import '../../l10n/app_localizations.dart';
import '../../services/staff_service.dart';
import 'staff_guide_screen.dart';
import 'staff_replies_screen.dart';
import 'staff_search_screen.dart';
import 'staff_work_screen.dart';

/// بطاقة أدوات الفريق بأعلى لوحة المدير والموظف: آخر ملاحظة تسليم من زميل
/// (أول شي بيشوفه)، وأزرار شغلي اليوم والبحث والردود والدليل.
class StaffToolsCard extends StatefulWidget {
  const StaffToolsCard({super.key, this.service, this.employeeMode = false});

  final StaffService? service;
  final bool employeeMode;

  @override
  State<StaffToolsCard> createState() => _StaffToolsCardState();
}

class _StaffToolsCardState extends State<StaffToolsCard> {
  late final StaffService _service = widget.service ?? StaffService();
  StaffWork? _work;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final work = await _service.work();
      if (mounted) setState(() => _work = work);
    } catch (_) {
      // البطاقة إضافية: إن فشل التحميل تبقى الأزرار تعمل
    }
  }

  Future<void> _open(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final note = _work?.latestFromOthers;
    final tasks = _work?.tasks.length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (note != null)
        Card(
          key: const ValueKey('handover-alert'),
          margin: const EdgeInsets.only(bottom: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: AppColors.gold, width: 1.5),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                  context
                      .tr('ملاحظة تسليم من :name')
                      .replaceAll(':name', note.name),
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              if (note.pending != null)
                Text(context
                    .tr('لسا معلّق: :text')
                    .replaceAll(':text', note.pending!)),
              if (note.done != null)
                Text(context.tr('خلّص: :text').replaceAll(':text', note.done!)),
            ]),
          ),
        ),
      Wrap(spacing: 8, runSpacing: 8, children: [
        FilledButton.icon(
          key: const ValueKey('open-staff-work'),
          onPressed: () => _open(StaffWorkScreen(
              service: widget.service, employeeMode: widget.employeeMode)),
          icon: const Icon(Icons.checklist),
          label: Text(tasks == null
              ? context.tr('شغلي اليوم')
              : '${context.tr('شغلي اليوم')} ($tasks)'),
        ),
        OutlinedButton.icon(
          key: const ValueKey('open-staff-search'),
          onPressed: () => _open(StaffSearchScreen(
              service: widget.service, employeeMode: widget.employeeMode)),
          icon: const Icon(Icons.search),
          label: const AppText('بحث سريع'),
        ),
        OutlinedButton.icon(
          key: const ValueKey('open-staff-replies'),
          onPressed: () => _open(StaffRepliesScreen(service: widget.service)),
          icon: const Icon(Icons.quickreply_outlined),
          label: const AppText('ردود جاهزة'),
        ),
        OutlinedButton.icon(
          key: const ValueKey('open-staff-guide'),
          onPressed: () => _open(StaffGuideScreen(service: widget.service)),
          icon: const Icon(Icons.menu_book_outlined),
          label: const AppText('دليل الموظف'),
        ),
      ]),
      const SizedBox(height: 12),
    ]);
  }
}
