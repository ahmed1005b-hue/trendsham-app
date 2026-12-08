import 'package:flutter/material.dart';

import '../../config/theme.dart';
import '../../l10n/app_localizations.dart';
import '../../services/api_exception.dart';
import '../../services/staff_service.dart';
import '../../widgets/app_state_message.dart';

/// يفتح قائمة الردود الجاهزة ويرجع نص الرد المختار (والاسم موضوع مكانه).
Future<String?> pickStaffReply(BuildContext context,
    {int? chatId, int? supportId, StaffService? service}) async {
  final s = service ?? StaffService();
  List<StaffReplyItem> replies;
  try {
    replies = await s.replies(chatId: chatId, supportId: supportId);
  } on ApiException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
    return null;
  }
  if (!context.mounted) return null;
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: replies.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const AppText('لسا ما في ردود جاهزة. ضيف أول واحد.'),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => StaffRepliesScreen(service: s)));
                  },
                  child: const AppText('ضيف ردود جاهزة'),
                ),
              ]),
            )
          : ListView(
              shrinkWrap: true,
              children: [
                for (final r in replies)
                  ListTile(
                    key: ValueKey('pick-reply-${r.id}'),
                    title: Text(r.title,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(r.body, maxLines: 2),
                    onTap: () => Navigator.pop(ctx, r.body),
                  ),
              ],
            ),
    ),
  );
}

/// زر «رد جاهز» بجانب خانة الكتابة.
class StaffReplyButton extends StatelessWidget {
  const StaffReplyButton(
      {super.key,
      required this.controller,
      this.chatId,
      this.supportId,
      this.service});

  final TextEditingController controller;
  final int? chatId;
  final int? supportId;
  final StaffService? service;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      key: const ValueKey('staff-reply-button'),
      tooltip: context.tr('رد جاهز'),
      icon: const Icon(Icons.quickreply_outlined),
      onPressed: () async {
        final text = await pickStaffReply(context,
            chatId: chatId, supportId: supportId, service: service);
        if (text != null) {
          controller.text = text;
          controller.selection =
              TextSelection.collapsed(offset: controller.text.length);
        }
      },
    );
  }
}

/// إدارة الردود الجاهزة: أي موظف بيضيف، والكل بيستعمل.
class StaffRepliesScreen extends StatefulWidget {
  const StaffRepliesScreen({super.key, this.service});

  final StaffService? service;

  @override
  State<StaffRepliesScreen> createState() => _StaffRepliesScreenState();
}

class _StaffRepliesScreenState extends State<StaffRepliesScreen> {
  late final StaffService _service = widget.service ?? StaffService();
  List<StaffReplyItem>? _replies;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final replies = await _service.replies();
      if (mounted) setState(() => _replies = replies);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'تعذّر تحميل الردود الجاهزة.');
    }
  }

  void _toast(String message) {
    if (!mounted || message.isEmpty) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(context.tr(message))));
  }

  Future<void> _add() async {
    final title = TextEditingController();
    final body = TextEditingController(text: context.tr('أهلاً {الاسم}، '));
    final save = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const AppText('رد جديد'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              key: const ValueKey('reply-title'),
              controller: title,
              maxLength: 80,
              decoration: InputDecoration(
                  labelText: ctx.tr('العنوان'),
                  hintText: ctx.tr('مثلاً: مدة التوصيل')),
            ),
            TextField(
              key: const ValueKey('reply-body'),
              controller: body,
              maxLines: 4,
              maxLength: 2000,
              decoration: InputDecoration(labelText: ctx.tr('نص الرد')),
            ),
            const AppText('{الاسم} بيتبدل باسم الشخص لحاله.',
                style: TextStyle(color: AppColors.muted, fontSize: 12)),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const AppText('إلغاء')),
          FilledButton(
              key: const ValueKey('reply-save'),
              onPressed: () => Navigator.pop(ctx, true),
              child: const AppText('احفظ الرد')),
        ],
      ),
    );
    // لا نتخلص من المتحكمات هنا: الحوار يستعملها أثناء حركة الإغلاق.
    final titleText = title.text.trim();
    final bodyText = body.text.trim();
    if (save != true || titleText.isEmpty || bodyText.isEmpty) return;
    try {
      _toast(await _service.addReply(titleText, bodyText));
    } on ApiException catch (e) {
      _toast(e.message);
    }
    await _load();
  }

  Future<void> _delete(StaffReplyItem reply) async {
    try {
      _toast(await _service.deleteReply(reply.id));
    } on ApiException catch (e) {
      _toast(e.message);
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final replies = _replies;
    Widget body;
    if (_error != null) {
      body = AppStateMessage(
          message: _error!, icon: Icons.error_outline, onRetry: _load);
    } else if (replies == null) {
      body = const LoadingIndicator();
    } else {
      body = ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          const AppText(
              'بتلاقي هالردود جنب خانة الكتابة بمحادثات الزبائن ودعم البائعين.',
              style: TextStyle(color: AppColors.muted)),
          const SizedBox(height: 8),
          if (replies.isEmpty)
            const AppText('لسا ما في ردود جاهزة. ضيف أول واحد.'),
          for (final r in replies)
            Card(
              key: ValueKey('reply-${r.id}'),
              child: ListTile(
                title: Text(r.title,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(r.body),
                trailing: r.canDelete
                    ? IconButton(
                        key: ValueKey('delete-reply-${r.id}'),
                        tooltip: context.tr('احذف'),
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _delete(r),
                      )
                    : null,
              ),
            ),
        ],
      );
    }
    return Scaffold(
      appBar: AppBar(title: const AppText('ردود جاهزة')),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('add-reply'),
        onPressed: _add,
        icon: const Icon(Icons.add),
        label: const AppText('رد جديد'),
      ),
      body: body,
    );
  }
}
