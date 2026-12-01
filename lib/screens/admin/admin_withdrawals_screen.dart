import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../config/theme.dart';
import '../../l10n/app_localizations.dart';
import '../../services/admin_service.dart';
import '../../services/api_exception.dart';
import '../../utils/image_picker_helper.dart';
import '../../utils/paged_list.dart';
import '../../widgets/app_state_message.dart';
import '../../widgets/text_prompt_dialog.dart';
import '../../utils/money.dart';
import '../../utils/withdrawal_receipt.dart';

/// تحويل أرباح البائعين: موافقة (خصم من المحفظة) ← تحويل ← تسجيل رقم الحوالة، أو فشل (إرجاع المبلغ).
class AdminWithdrawalsScreen extends StatefulWidget {
  const AdminWithdrawalsScreen({super.key, this.service});
  final AdminService? service;

  @override
  State<AdminWithdrawalsScreen> createState() => _AdminWithdrawalsScreenState();
}

class _AdminWithdrawalsScreenState extends State<AdminWithdrawalsScreen> {
  late final AdminService _service = widget.service ?? AdminService();
  String _status = 'open';
  late final PagedList<Map<String, dynamic>> _paged =
      PagedList<Map<String, dynamic>>(
    (page) => _service.withdrawals(status: _status, page: page),
    errorMessage: 'تعذّر تحميل الطلبات.',
  )..addListener(_onPageChanged);

  /// إجراء قيد التنفيذ: يمنع الضغط المزدوج (خصم أو تحويل مرتين).
  bool _busy = false;

  List<Map<String, dynamic>>? get _requests =>
      _paged.loaded ? _paged.items : null;
  String? get _error => _paged.error;

  static const _filters = {
    'open': 'بحاجة لإجراء',
    'pending': 'بانتظار المراجعة',
    'approved': 'بانتظار التحويل',
    'processing': 'لدى البنك',
    'paid': 'تم التحويل',
    'failed': 'فشل',
    'rejected': 'مرفوض',
    'all': 'الكل',
  };

  static const _statusColors = {
    'pending': Color(0xFFB25E00),
    'approved': Color(0xFF1A56DB),
    'processing': Color(0xFF1A56DB),
    'paid': Color(0xFF18794E),
    'failed': AppColors.danger,
    'rejected': AppColors.danger,
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _paged.dispose();
    super.dispose();
  }

  void _onPageChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _load() => _paged.refresh();

  Future<void> _act(Future<void> Function() action, String success) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      _toast(success);
      await _load();
    } on ApiException catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast('تعذّر تنفيذ العملية.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: AppText(msg)));
  }

  Future<bool> _confirm(String title, String body) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: AppText(title),
          content: AppText(body),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const AppText('إلغاء')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const AppText('متابعة')),
          ],
        ),
      ) ==
      true;

  Future<String?> _askText(String title, String label) async {
    final text = await showTextPrompt(context,
        title: title, label: label, required: true, maxLines: 3);
    return text == null || text.isEmpty ? null : text;
  }

  Future<void> _markPaid(Map r) async {
    final result = await showDialog<(String, XFile?)>(
      context: context,
      builder: (_) => _MarkPaidDialog(
          initialReference: (r['transfer_reference'] ?? '').toString()),
    );
    if (result == null) return;
    final (reference, receipt) = result;
    await _act(
        () => _service.markWithdrawalPaid(r['id'] as int, reference,
            receipt: receipt),
        'تم تأكيد التحويل وإشعار البائع.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const AppText('تحويل أرباح البائعين')),
      body: Column(
        children: [
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              children: [
                for (final e in _filters.entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: AppText(e.value),
                      selected: _status == e.key,
                      onSelected: (_) {
                        setState(() => _status = e.key);
                        _load();
                      },
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
                onRefresh: _load,
                color: AppColors.emerald,
                child: _buildBody()),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_error != null) {
      return AppStateMessage(
          message: _error!, icon: Icons.error_outline, onRetry: _load);
    }
    if (_requests == null) return const LoadingIndicator();
    if (_requests!.isEmpty) {
      return const AppStateMessage(
          message: 'لا توجد طلبات في هذا القسم.',
          icon: Icons.payments_outlined);
    }

    return NotificationListener<ScrollNotification>(
      onNotification: _paged.onScroll,
      child: ListView.separated(
        padding: const EdgeInsets.all(12),
        itemCount: _requests!.length + 1,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, index) => index == _requests!.length
            ? PagedListFooter(list: _paged)
            : _card(_requests![index]),
      ),
    );
  }

  Widget _card(Map r) {
    final status = (r['status'] ?? '').toString();
    final color = _statusColors[status] ?? AppColors.muted;
    final amount = double.tryParse(r['amount'].toString()) ?? 0;
    final account = (r['payout_account_number'] ?? '').toString();
    final holder = (r['payout_account_holder_name'] ?? '').toString();
    final id = r['id'] as int;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: AppText(r['vendor_name'] ?? '',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                      color: context.softTint(color),
                      borderRadius: BorderRadius.circular(20)),
                  child: AppText((r['status_label'] ?? status).toString(),
                      style: TextStyle(
                          fontSize: 11,
                          color: color,
                          fontWeight: FontWeight.bold)),
                ),
              ],
            ),
            AppText('${formatSyp(amount)} ل.س · طلب #$id',
                style: const TextStyle(
                    color: AppColors.emerald,
                    fontSize: 17,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: context.softTint(AppColors.emerald),
                borderRadius: BorderRadius.circular(10),
              ),
              child: account.isEmpty
                  ? const AppText('لا توجد بيانات تحويل محفوظة لهذا الطلب.',
                      style: TextStyle(color: AppColors.danger))
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: AppText(
                                  '${r['payout_type_label'] ?? ''} · ${r['payout_provider'] ?? ''}',
                                  style: const TextStyle(fontSize: 12)),
                            ),
                            if (r['payment_method_id'] is int)
                              _verifyButton(r['payment_method_id'] as int,
                                  r['payment_method_verified'] == true),
                          ],
                        ),
                        // حساب أُضيف قبل الطلب بقليل: تنبيه قبل التحويل (كالموقع)
                        if (r['method_recently_added'] == true &&
                            const ['pending', 'approved', 'processing']
                                .contains(status))
                          const Padding(
                            key: ValueKey('payout-recently-added'),
                            padding: EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                Icon(Icons.warning_amber_rounded,
                                    size: 16, color: AppColors.danger),
                                SizedBox(width: 4),
                                Expanded(
                                  child: AppText(
                                      'حساب أُضيف حديثاً: تأكد من البائع قبل التحويل',
                                      style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.danger)),
                                ),
                              ],
                            ),
                          ),
                        _copyRow(account, ltr: true),
                        _copyRow(holder),
                      ],
                    ),
            ),
            if ((r['transfer_reference'] ?? '').toString().isNotEmpty &&
                status == 'paid')
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child:
                    SelectableText('رقم الحوالة: ${r['transfer_reference']}'),
              ),
            if (r['has_receipt'] == true)
              TextButton.icon(
                key: ValueKey('withdrawal-receipt-$id'),
                onPressed: () => openWithdrawalReceipt(context, id),
                icon: const Icon(Icons.receipt_long_outlined, size: 16),
                label: const AppText('عرض إيصال التحويل'),
              ),
            if (status == 'rejected' ||
                status == 'failed' ||
                (r['failure_reason'] ?? '').toString().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: AppText(
                    (r['admin_note'] ?? r['failure_reason'] ?? '').toString(),
                    style:
                        const TextStyle(fontSize: 12, color: AppColors.danger)),
              ),
            const SizedBox(height: 8),
            ..._actions(r, status, id, amount, account.isNotEmpty),
          ],
        ),
      ),
    );
  }

  List<Widget> _actions(
      Map r, String status, int id, double amount, bool hasAccount) {
    switch (status) {
      case 'pending':
        return [
          Row(children: [
            Expanded(
              child: FilledButton(
                onPressed: hasAccount && !_busy
                    ? () async {
                        if (await _confirm('موافقة على السحب',
                            'سيُخصم ${formatSyp(amount)} ل.س من محفظة البائع، ثم تحوّل المبلغ وتسجّل رقم الحوالة.')) {
                          await _act(() => _service.approveWithdrawal(id),
                              'تمت الموافقة. حوّل المبلغ ثم سجّل رقم الحوالة.');
                        }
                      }
                    : null,
                child: const AppText('موافقة'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    side: const BorderSide(color: AppColors.danger)),
                onPressed: _busy
                    ? null
                    : () async {
                  final note = await _askText('رفض طلب السحب', 'سبب الرفض');
                  if (note != null) {
                    await _act(() => _service.rejectWithdrawal(id, note),
                        'تم رفض الطلب.');
                  }
                },
                child: const AppText('رفض'),
              ),
            ),
          ]),
        ];
      case 'approved':
      case 'processing':
        return [
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.emerald),
              onPressed: _busy ? null : () => _markPaid(r),
              icon: const Icon(Icons.price_check_rounded),
              label: const AppText('تم التحويل'),
            ),
          ),
          Row(children: [
            if (status == 'approved')
              TextButton.icon(
                onPressed: _busy
                    ? null
                    : () => _act(() => _service.sendWithdrawal(id),
                        'أُرسلت الحوالة للبنك.'),
                icon: const Icon(Icons.send_rounded, size: 18),
                label: const AppText('إرسال عبر البنك'),
              ),
            const Spacer(),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: AppColors.danger),
              onPressed: _busy
                  ? null
                  : () async {
                final reason = await _askText('فشل التحويل', 'سبب فشل التحويل');
                if (reason != null) {
                  await _act(() => _service.markWithdrawalFailed(id, reason),
                      'أُعيد المبلغ لمحفظة البائع.');
                }
              },
              child: const AppText('فشل التحويل'),
            ),
          ]),
        ];
      default:
        return const [];
    }
  }

  /// توثيق حساب الاستلام أو إلغاء توثيقه (نفس زر صفحة السحوبات في الموقع).
  Widget _verifyButton(int paymentMethodId, bool verified) => TextButton.icon(
        key: ValueKey('payout-verify-$paymentMethodId'),
        style: TextButton.styleFrom(
          foregroundColor: verified ? AppColors.emerald : const Color(0xFFB25E00),
          visualDensity: VisualDensity.compact,
        ),
        onPressed: _busy ? null : () => _toggleVerified(paymentMethodId),
        icon: Icon(
            verified ? Icons.verified_rounded : Icons.gpp_maybe_outlined,
            size: 18),
        label: AppText(verified ? 'موثّق' : 'غير موثّق',
            style: const TextStyle(fontSize: 12)),
      );

  Future<void> _toggleVerified(int paymentMethodId) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final verified =
          await _service.togglePayoutMethodVerified(paymentMethodId);
      _paged.replaceItems([
        for (final item in _paged.items)
          item['payment_method_id'] == paymentMethodId
              ? {...item, 'payment_method_verified': verified}
              : item,
      ]);
      _toast(verified ? 'تم توثيق حساب الاستلام.' : 'أُلغي توثيق حساب الاستلام.');
    } on ApiException catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast('تعذّر تنفيذ العملية.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _copyRow(String value, {bool ltr = false}) => Row(
        children: [
          Expanded(
            child: SelectableText(value,
                textDirection: ltr ? TextDirection.ltr : null,
                textAlign: ltr ? TextAlign.right : TextAlign.start,
                style: TextStyle(
                    fontWeight: ltr ? FontWeight.w600 : FontWeight.normal,
                    letterSpacing: ltr ? 1 : 0)),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.copy_rounded, size: 18),
            tooltip: context.tr('نسخ'),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: value));
              _toast('تم النسخ');
            },
          ),
        ],
      );
}

/// تأكيد التحويل: رقم الحوالة إلزامي وصورة الإيصال اختيارية.
/// النافذة تملك حقلها فلا يُغلق قبل انتهاء حركة الإغلاق.
class _MarkPaidDialog extends StatefulWidget {
  const _MarkPaidDialog({required this.initialReference});

  final String initialReference;

  @override
  State<_MarkPaidDialog> createState() => _MarkPaidDialogState();
}

class _MarkPaidDialogState extends State<_MarkPaidDialog> {
  late final TextEditingController _reference =
      TextEditingController(text: widget.initialReference);
  XFile? _receipt;

  @override
  void dispose() {
    _reference.dispose();
    super.dispose();
  }

  Future<void> _pickReceipt() async {
    final result = await ImagePickerHelper.pickSingle();
    if (!mounted) return;
    if (result.accepted.isNotEmpty) {
      setState(() => _receipt = result.accepted.first);
    } else if (result.errors.isNotEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: AppText(result.errors.first)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const AppText('تأكيد التحويل'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _reference,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
                labelText: context.tr('رقم الحوالة / المرجع البنكي')),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _pickReceipt,
            icon: Icon(_receipt == null
                ? Icons.receipt_long_outlined
                : Icons.check_circle_rounded),
            label: AppText(_receipt == null
                ? 'إرفاق صورة الإيصال (اختياري)'
                : 'تم إرفاق الإيصال'),
          ),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const AppText('إلغاء')),
        FilledButton(
          onPressed: () {
            final reference = _reference.text.trim();
            if (reference.isNotEmpty) {
              Navigator.pop(context, (reference, _receipt));
            }
          },
          child: const AppText('تم التحويل'),
        ),
      ],
    );
  }
}
