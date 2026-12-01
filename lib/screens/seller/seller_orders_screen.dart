import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import '../../l10n/app_localizations.dart';
import '../../config/theme.dart';
import '../../models/order.dart';
import '../../models/seller_parcel.dart';
import '../../services/seller_service.dart';
import '../../models/page_result.dart';
import '../../utils/paged_list.dart';
import '../../widgets/app_state_message.dart';
import 'parcel_actions.dart';
import 'seller_order_detail_screen.dart';
import '../../utils/money.dart';

/// طلبات المتجر: صف لكل طرد بحالة طرده هو، مع البحث والأقسام (نفس قائمة الموقع).
class SellerOrdersScreen extends StatefulWidget {
  const SellerOrdersScreen({super.key, this.service, this.initialView = 'all'});

  /// للاختبار: خدمة بديلة بلا شبكة
  final SellerService? service;
  final String initialView;

  @override
  State<SellerOrdersScreen> createState() => _SellerOrdersScreenState();
}

class _SellerOrdersScreenState extends State<SellerOrdersScreen> {
  late final SellerService _service = widget.service ?? SellerService();
  final _search = TextEditingController();
  late String _view = widget.initialView;
  late final PagedList<SellerOrderRow> _paged = PagedList<SellerOrderRow>(
    _fetch,
    errorMessage: 'تعذّر تحميل الطلبات.',
  )..addListener(_onPageChanged);

  String? get _error => _paged.error;

  /// نفس أقسام الموقع (SellerParcelSearch::VIEWS)
  static const _views = {
    'all': 'كل الطلبات',
    'new': 'جديدة',
    'processing': 'قيد التجهيز',
    'late': 'متأخرة',
    'shipped': 'مشحونة',
    'delivered': 'تم التسليم',
    'cancelled': 'ملغاة',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    _paged.dispose();
    super.dispose();
  }

  void _onPageChanged() {
    if (mounted) setState(() {});
  }

  Future<PageResult<SellerOrderRow>> _fetch(int page) async {
    final result = await _service.orders(
        query: _search.text.trim(), view: _view, page: page);
    return PageResult(
      items: result.rows,
      currentPage: result.currentPage,
      lastPage: result.lastPage,
      extra: {'counts': result.counts},
    );
  }

  Future<void> _load() => _paged.refresh();

  Future<void> _openDetail(int orderId) async {
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) =>
            SellerOrderDetailScreen(orderId: orderId, service: widget.service)));
    if (mounted) _load();
  }

  Future<void> _updateStatus(int orderId, String newStatus) async {
    if (await changeParcelStatus(context, _service, orderId, newStatus)) {
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const AppText('طلبات متجري')),
      body: Column(
        children: [
          _buildFilters(),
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

  Widget _buildFilters() {
    final counts = _paged.extra['counts'] is Map<String, int>
        ? _paged.extra['counts'] as Map<String, int>
        : const <String, int>{};
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: Column(
        children: [
          TextField(
            key: const ValueKey('seller-orders-search'),
            controller: _search,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _load(),
            decoration: InputDecoration(
              isDense: true,
              border: const OutlineInputBorder(),
              prefixIcon: const Icon(Icons.search),
              hintText: context.tr('رقم الطلب، اسم الزبون أو هاتفه'),
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final entry in _views.entries)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: ChoiceChip(
                      key: ValueKey('seller-orders-view-${entry.key}'),
                      label: Text(counts.containsKey(entry.key)
                          ? '${context.tr(entry.value)} (${counts[entry.key]})'
                          : context.tr(entry.value)),
                      selected: _view == entry.key,
                      onSelected: (_) {
                        setState(() => _view = entry.key);
                        _load();
                      },
                    ),
                  ),
              ],
            ),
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
    final rows = _paged.loaded ? _paged.items : null;
    if (rows == null) {
      return const LoadingIndicator();
    }
    if (rows.isEmpty) {
      final filtered = _search.text.trim().isNotEmpty || _view != 'all';
      return AppStateMessage(
          message: filtered
              ? 'لا توجد طلبات تطابق البحث'
              : 'لا يوجد طلبات على منتجاتك بعد.',
          icon: Icons.receipt_long_outlined);
    }

    return NotificationListener<ScrollNotification>(
      onNotification: _paged.onScroll,
      child: ListView.separated(
        padding: const EdgeInsets.all(12),
        itemCount: rows.length + 1,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, index) => index == rows.length
            ? PagedListFooter(list: _paged)
            : _buildRow(rows[index]),
      ),
    );
  }

  /// «طردك: الحالة» و«رقم التتبع: …» (كل نص عبر context.tr)
  String _statusText(SellerOrderRow row) {
    final label = row.parcelStatusLabel ??
        Shipment.statusLabels[row.parcelStatus] ??
        row.parcelStatus;
    return '${context.tr('طردك')}: ${context.tr(label)}';
  }

  String _trackingText(SellerOrderRow row) =>
      '${context.tr('رقم التتبع:')} ${row.trackingNumber}';

  Widget _buildRow(SellerOrderRow row) {
    final products = row.items.take(2).map((i) => '${i.name} × ${i.quantity}');
    final more = row.items.length > 2
        ? context
            .tr('و:n غيرها')
            .replaceAll(':n', '${row.items.length - 2}')
        : null;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('seller-order-${row.parcelId}'),
        onTap: () => _openDetail(row.orderId),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('#${row.orderNumber}',
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  const Spacer(),
                  AppText('${formatSyp(row.total)} ل.س',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.emerald)),
                ],
              ),
              const SizedBox(height: 4),
              for (final line in products)
                Text(line, maxLines: 1, overflow: TextOverflow.ellipsis),
              if (more != null)
                Text(more,
                    style:
                        const TextStyle(color: AppColors.muted, fontSize: 12)),
              const SizedBox(height: 4),
              Text(
                [
                  if (row.customerName.isNotEmpty) row.customerName,
                  if (row.createdAt != null)
                    DateFormat('yyyy-MM-dd').format(row.createdAt!.toLocal()),
                ].join(' • '),
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.emerald.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      _statusText(row),
                      key: ValueKey('seller-order-status-${row.parcelId}'),
                      style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: AppColors.emeraldDark),
                    ),
                  ),
                  if (row.isLate) ...[
                    const SizedBox(width: 6),
                    const Icon(Icons.alarm, size: 14, color: AppColors.danger),
                    const SizedBox(width: 2),
                    AppText('متأخر',
                        key: ValueKey('seller-order-late-${row.parcelId}'),
                        style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: AppColors.danger)),
                  ],
                  const Spacer(),
                  if (row.nextStatuses.isNotEmpty)
                    PopupMenuButton<String>(
                      key: ValueKey('seller-order-actions-${row.parcelId}'),
                      onSelected: (status) =>
                          _updateStatus(row.orderId, status),
                      itemBuilder: (context) => [
                        for (final s in row.nextStatuses)
                          PopupMenuItem(
                            value: s,
                            child: AppText(
                                'تغيير إلى: ${row.nextStatusLabels[s] ?? Shipment.labelFor(s, row.deliveryMode)}'),
                          ),
                      ],
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AppText('تحديث الحالة',
                                style: TextStyle(
                                    color: Colors.white, fontSize: 11)),
                            SizedBox(width: 4),
                            Icon(Icons.arrow_drop_down,
                                color: Colors.white, size: 16),
                          ],
                        ),
                      ),
                    )
                  else if ((row.trackingNumber ?? '').isNotEmpty)
                    Text(
                      _trackingText(row),
                      style:
                          const TextStyle(fontSize: 11, color: AppColors.muted),
                    ),
                ],
              ),
              if (row.canPrintLabel)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    key: ValueKey('parcel-label-${row.parcelId}'),
                    onPressed: () => printParcelLabel(
                        context, _service, row.orderId, row.orderNumber),
                    icon: const Icon(Icons.print_outlined, size: 18),
                    label: const AppText('طباعة ملصق الشحنة'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
