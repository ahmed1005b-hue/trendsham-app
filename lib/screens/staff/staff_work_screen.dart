import 'package:flutter/material.dart';

import '../../config/theme.dart';
import '../../l10n/app_localizations.dart';
import '../../services/api_exception.dart';
import '../../services/staff_service.dart';
import '../../widgets/app_state_message.dart';
import 'staff_item_screen.dart';

String _time(DateTime? t) {
  if (t == null) return '';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}';
}

/// «شغلي اليوم»: كل شي ناطر الفريق، الأعجل فوق، مع «أنا بستلمها»
/// وملاحظات تسليم الوردية (مثل الموقع).
class StaffWorkScreen extends StatefulWidget {
  const StaffWorkScreen(
      {super.key, this.service, this.employeeMode = false, this.opener});

  final StaffService? service;
  final bool employeeMode;

  /// للاختبار: بديل فتح الشاشة.
  final StaffItemOpener? opener;

  @override
  State<StaffWorkScreen> createState() => _StaffWorkScreenState();
}

class _StaffWorkScreenState extends State<StaffWorkScreen> {
  late final StaffService _service = widget.service ?? StaffService();
  StaffWork? _work;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final work = await _service.work();
      if (mounted) setState(() => _work = work);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'تعذّر تحميل شغلي اليوم.');
    }
  }

  void _toast(String message) {
    if (!mounted || message.isEmpty) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(context.tr(message))));
  }

  Future<void> _act(Future<String> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      _toast(await action());
    } on ApiException catch (e) {
      _toast(e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    await _load();
  }

  Future<void> _open(StaffTask task) async {
    final opener = widget.opener ??
        (context, type, id) =>
            openStaffItem(context, type, id, employeeMode: widget.employeeMode);
    await opener(context, task.type, task.id);
    if (mounted) _load();
  }

  Future<void> _writeNote() async {
    final done = TextEditingController();
    final pending = TextEditingController();
    final send = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const AppText('اكتب ملاحظة لآخر دوامك'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              key: const ValueKey('note-done'),
              controller: done,
              maxLines: 3,
              maxLength: 2000,
              decoration: InputDecoration(labelText: ctx.tr('شو خلّصت')),
            ),
            TextField(
              key: const ValueKey('note-pending'),
              controller: pending,
              maxLines: 3,
              maxLength: 2000,
              decoration: InputDecoration(labelText: ctx.tr('شو لسا معلّق')),
            ),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const AppText('إلغاء')),
          FilledButton(
              key: const ValueKey('note-save'),
              onPressed: () => Navigator.pop(ctx, true),
              child: const AppText('احفظ الملاحظة')),
        ],
      ),
    );
    // لا نتخلص من المتحكمات هنا: الحوار يستعملها أثناء حركة الإغلاق.
    final doneText = done.text;
    final pendingText = pending.text;
    if (send != true) return;
    if (doneText.trim().isEmpty && pendingText.trim().isEmpty) {
      _toast('اكتب شو خلّصت أو شو لسا معلّق.');
      return;
    }
    await _act(
        () => _service.addShiftNote(done: doneText, pending: pendingText));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const AppText('شغلي اليوم')),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('write-shift-note'),
        onPressed: _busy ? null : _writeNote,
        icon: const Icon(Icons.swap_horiz),
        label: const AppText('تسليم الوردية'),
      ),
      body: RefreshIndicator(
          onRefresh: _load, color: AppColors.emerald, child: _body()),
    );
  }

  Widget _body() {
    if (_error != null) {
      return AppStateMessage(
          message: _error!, icon: Icons.error_outline, onRetry: _load);
    }
    final work = _work;
    if (work == null) return const LoadingIndicator();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        if (work.notes.isNotEmpty) ...[
          const AppText('تسليم الوردية',
              style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          for (final note in work.notes) _noteCard(note),
          const SizedBox(height: 12),
        ],
        const AppText(
            'كل شي ناطرك، الأعجل فوق. اكبس «أنا بستلمها» كرمال ما يشتغل غيرك على نفس الشغلة.',
            style: TextStyle(color: AppColors.muted)),
        const SizedBox(height: 8),
        if (work.tasks.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: AppText('ما في شي ناطرك هلق.', textAlign: TextAlign.center),
          ),
        for (final task in work.tasks) _taskCard(task),
      ],
    );
  }

  Widget _noteCard(ShiftNoteItem note) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            [note.mine ? context.tr('أنت') : note.name, _time(note.at)]
                .join(' · '),
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
          if (note.done != null)
            Text(context.tr('خلّص: :text').replaceAll(':text', note.done!)),
          if (note.pending != null)
            Text(
                context
                    .tr('لسا معلّق: :text')
                    .replaceAll(':text', note.pending!),
                style: const TextStyle(fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }

  Widget _taskCard(StaffTask task) {
    Widget? badge;
    if (task.claimedByMe) {
      badge = Chip(
          label: const AppText('معك'),
          backgroundColor: AppColors.emerald.withValues(alpha: 0.15));
    } else if (task.isClaimed) {
      badge = Chip(
          label: Text(context
              .tr('مع :name')
              .replaceAll(':name', task.claimedBy ?? '')));
    }

    return Card(
      key: ValueKey('task-${task.type}-${task.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: () => _open(task),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: AppText(task.title,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
              if (badge != null) badge,
            ]),
            Text(task.subtitle),
            if (task.since != null)
              Text(
                  context.tr('من :time').replaceAll(':time', _time(task.since)),
                  style: const TextStyle(color: AppColors.muted, fontSize: 12)),
            const SizedBox(height: 6),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: !task.isClaimed
                  ? FilledButton(
                      key: ValueKey('claim-${task.type}-${task.id}'),
                      onPressed: _busy
                          ? null
                          : () =>
                              _act(() => _service.claim(task.type, task.id)),
                      child: const AppText('أنا بستلمها'),
                    )
                  : (task.claimedByMe || !widget.employeeMode)
                      ? OutlinedButton(
                          key: ValueKey('release-${task.type}-${task.id}'),
                          onPressed: _busy
                              ? null
                              : () => _act(
                                  () => _service.release(task.type, task.id)),
                          child: const AppText('اتركها'),
                        )
                      : const SizedBox.shrink(),
            ),
          ]),
        ),
      ),
    );
  }
}
