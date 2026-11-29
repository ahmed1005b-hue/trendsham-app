import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;

import '../../config/theme.dart';
import '../../l10n/app_localizations.dart';
import '../../services/admin_review_service.dart';
import '../../services/api_exception.dart';
import '../../widgets/app_state_message.dart';

/// دفعات تحتاج استرجاعاً (نفس صفحة الموقع): مبالغ قبضها البنك ولا تخص طلباً مدفوعاً
/// (دفع مكرر، تأكيد بعد الإلغاء، أو مبلغ غير ثمن الطلب). يردّها المدير ثم يسجّل ذلك.
class AdminPaymentRefundsScreen extends StatefulWidget {
  const AdminPaymentRefundsScreen({super.key, this.service});

  /// للاختبار: خدمة بديلة بلا شبكة
  final AdminReviewService? service;

  @override
  State<AdminPaymentRefundsScreen> createState() =>
      _AdminPaymentRefundsScreenState();
}

class _AdminPaymentRefundsScreenState extends State<AdminPaymentRefundsScreen> {
  late final AdminReviewService _service =
      widget.service ?? AdminReviewService();
  final _money = NumberFormat.decimalPattern('en');
  PaymentRefundsPage? _page;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final page = await _service.paymentRefunds();
      if (mounted) setState(() => _page = page);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'تعذّر تحميل الدفعات.');
    }
  }

  Future<void> _record(PaymentToRefund payment) async {
    final message = await showDialog<String>(
      context: context,
      builder: (_) => _RefundDialog(
          payment: payment,
          methods: _page?.methods ?? const {},
          service: _service),
    );
    if (message == null || !mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: AppText(message)));
    _load();
  }

  String _price(double v) => '${_money.format(v)} ل.س';

  @override
  Widget build(BuildContext context) {
    final page = _page;
    return Scaffold(
      appBar: AppBar(title: const AppText('دفعات تحتاج استرجاعاً')),
      body: _error != null
          ? AppStateMessage(
              message: _error!, icon: Icons.error_outline, onRetry: _load)
          : page == null
              ? const LoadingIndicator()
              : page.payments.isEmpty
                  ? const AppStateMessage(
                      message: 'لا توجد دفعات تحتاج استرجاعاً.',
                      icon: Icons.check_circle_outline)
                  : RefreshIndicator(
                      onRefresh: _load,
                      color: AppColors.primary,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: page.payments.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, i) => _buildCard(page.payments[i]),
                      ),
                    ),
    );
  }

  Widget _buildCard(PaymentToRefund p) {
    return Card(
      key: ValueKey('refund-${p.id}'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              AppText(_price(p.amount),
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold)),
              const Spacer(),
              if (p.orderNumber != null)
                Text('#${p.orderNumber}', textDirection: TextDirection.ltr),
            ]),
            Text(p.reason, style: const TextStyle(color: AppColors.danger)),
            if ((p.customerName ?? '').isNotEmpty)
              Text([p.customerName, p.customerPhone]
                  .whereType<String>()
                  .join(' — ')),
            if ((p.transactionId ?? '').isNotEmpty)
              Text(p.transactionId!,
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(color: AppColors.muted, fontSize: 12)),
            if (p.paidAt != null)
              Text(DateFormat('yyyy-MM-dd HH:mm').format(p.paidAt!.toLocal()),
                  style: const TextStyle(color: AppColors.muted, fontSize: 12)),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FilledButton.icon(
                key: ValueKey('refund-record-${p.id}'),
                onPressed: () => _record(p),
                icon: const Icon(Icons.check),
                label: const AppText('سجّل الاسترجاع'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RefundDialog extends StatefulWidget {
  const _RefundDialog(
      {required this.payment, required this.methods, required this.service});

  final PaymentToRefund payment;
  final Map<String, String> methods;
  final AdminReviewService service;

  @override
  State<_RefundDialog> createState() => _RefundDialogState();
}

class _RefundDialogState extends State<_RefundDialog> {
  final _note = TextEditingController();
  late String _method =
      widget.methods.keys.isNotEmpty ? widget.methods.keys.first : 'card';
  bool _saving = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final message = await widget.service.markPaymentRefunded(
          widget.payment.id, _method,
          note: _note.text.trim());
      if (mounted) Navigator.pop(context, message);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: AppText(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const AppText('سجّل الاسترجاع'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const AppText('تأكيد أنك رددت المبلغ للزبون؟ سيصله إشعار بذلك.'),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: const ValueKey('refund-method'),
              initialValue: _method,
              decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  labelText: context.tr('كيف رُدّ المال')),
              items: [
                for (final entry in widget.methods.entries)
                  DropdownMenuItem(value: entry.key, child: Text(entry.value)),
              ],
              onChanged: (v) => setState(() => _method = v ?? _method),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('refund-note'),
              controller: _note,
              maxLength: 500,
              decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  labelText: context.tr('ملاحظة (اختياري)')),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const AppText('تراجع')),
        FilledButton(
          key: const ValueKey('refund-save'),
          onPressed: _saving ? null : _save,
          child: const AppText('سجّل الاسترجاع'),
        ),
      ],
    );
  }
}
