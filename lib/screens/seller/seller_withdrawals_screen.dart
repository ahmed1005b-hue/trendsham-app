import 'package:flutter/material.dart';

import '../../config/theme.dart';
import '../../l10n/app_localizations.dart';
import '../../services/seller_service.dart';
import '../../utils/money.dart';
import '../../utils/paged_list.dart';
import '../../utils/withdrawal_receipt.dart';
import '../../widgets/app_state_message.dart';

/// كل طلبات سحب البائع مع حالتها ورقم الحوالة (صفحات من السيرفر).
class SellerWithdrawalsScreen extends StatefulWidget {
  const SellerWithdrawalsScreen({super.key, this.service});

  /// للاختبار: خدمة بديلة بلا شبكة
  final SellerService? service;

  @override
  State<SellerWithdrawalsScreen> createState() =>
      _SellerWithdrawalsScreenState();
}

class _SellerWithdrawalsScreenState extends State<SellerWithdrawalsScreen> {
  late final SellerService _service = widget.service ?? SellerService();
  late final PagedList<Map<String, dynamic>> _paged =
      PagedList<Map<String, dynamic>>(
    (page) => _service.withdrawals(page: page),
    errorMessage: 'تعذّر تحميل طلبات السحب.',
  )..addListener(_onPageChanged);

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

  @override
  Widget build(BuildContext context) {
    final items = _paged.loaded ? _paged.items : null;
    return Scaffold(
      appBar: AppBar(title: const AppText('طلبات السحب')),
      body: _paged.error != null
          ? AppStateMessage(
              message: _paged.error!, icon: Icons.error_outline, onRetry: _load)
          : items == null
              ? const LoadingIndicator()
              : items.isEmpty
                  ? const AppStateMessage(
                      message: 'لا توجد طلبات سحب بعد.',
                      icon: Icons.account_balance_wallet_outlined)
                  : RefreshIndicator(
                      onRefresh: _load,
                      color: AppColors.emerald,
                      child: NotificationListener<ScrollNotification>(
                        onNotification: _paged.onScroll,
                        child: ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: items.length + 1,
                          itemBuilder: (_, i) => i == items.length
                              ? PagedListFooter(list: _paged)
                              : WithdrawalTile(
                                  key: ValueKey('withdrawal-${items[i]['id']}'),
                                  withdrawal: items[i]),
                        ),
                      ),
                    ),
    );
  }
}

/// طلب سحب واحد: المبلغ والحالة، ورقم الحوالة أو سبب الرفض، وإيصال التحويل.
class WithdrawalTile extends StatelessWidget {
  const WithdrawalTile({super.key, required this.withdrawal});

  final Map<String, dynamic> withdrawal;

  static const _colors = {
    'pending': Color(0xFFB25E00),
    'approved': Color(0xFF1A56DB),
    'processing': Color(0xFF1A56DB),
    'paid': Color(0xFF18794E),
    'failed': AppColors.danger,
    'rejected': AppColors.danger,
  };

  @override
  Widget build(BuildContext context) {
    final w = withdrawal;
    final status = (w['status'] ?? '').toString();
    final color = _colors[status] ?? AppColors.muted;
    final amount = double.tryParse((w['amount'] ?? 0).toString()) ?? 0;
    final note = status == 'paid'
        ? 'رقم الحوالة: ${w['transfer_reference'] ?? '—'}'
        : status == 'rejected'
            ? (w['admin_note'] ?? '').toString()
            : status == 'failed'
                ? (w['failure_reason'] ?? '').toString()
                : '${w['payout_provider'] ?? ''} ${w['masked_account'] ?? ''}';
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: context.softTint(color),
          child: Icon(
              status == 'paid'
                  ? Icons.check_circle_rounded
                  : (status == 'failed' || status == 'rejected')
                      ? Icons.cancel_rounded
                      : Icons.schedule_rounded,
              color: color),
        ),
        title: AppText('${formatSyp(amount)} ل.س',
            style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: note.trim().isEmpty && w['has_receipt'] != true
            ? null
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (note.trim().isNotEmpty)
                    SelectableText(note, style: const TextStyle(fontSize: 12)),
                  // إيصال التحويل الذي رفعه المدير (نفس رابط الموقع)
                  if (w['has_receipt'] == true && w['id'] is num)
                    TextButton.icon(
                      key: ValueKey('withdrawal-receipt-${w['id']}'),
                      style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact),
                      onPressed: () => openWithdrawalReceipt(
                          context, (w['id'] as num).toInt()),
                      icon: const Icon(Icons.receipt_long_outlined, size: 16),
                      label: const AppText('عرض إيصال التحويل'),
                    ),
                ],
              ),
        trailing: AppText((w['status_label'] ?? status).toString(),
            style: TextStyle(
                fontSize: 11, color: color, fontWeight: FontWeight.bold)),
      ),
    );
  }
}
