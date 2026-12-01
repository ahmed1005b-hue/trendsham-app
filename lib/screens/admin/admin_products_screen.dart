import '../../theme/theme_switcher.dart';
import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';
import '../../config/theme.dart';
import '../../models/product.dart';
import '../../services/admin_service.dart';
import '../../services/api_exception.dart';
import '../../utils/paged_list.dart';
import '../../widgets/app_state_message.dart';
import '../../widgets/text_prompt_dialog.dart';

class AdminProductsScreen extends StatefulWidget {
  final bool employeeMode;

  const AdminProductsScreen({super.key, this.employeeMode = false});

  @override
  State<AdminProductsScreen> createState() => _AdminProductsScreenState();
}

class _AdminProductsScreenState extends State<AdminProductsScreen> {
  final AdminService _service = AdminService();
  String _filter = 'pending';
  late final PagedList<Product> _paged = PagedList<Product>(
    (page) => _service.pendingProducts(
        filter: _filter, employeeMode: widget.employeeMode, page: page),
    errorMessage: 'تعذّر تحميل المنتجات.',
  )..addListener(_onPageChanged);

  List<Product>? get _products => _paged.loaded ? _paged.items : null;
  String? get _error => _paged.error;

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

  /// بعد الموافقة أو الرفض يخرج المنتج من قائمة المعلّقة دون إعادة تحميل الصفحات.
  void _removeLocally(Product product) => _paged
      .replaceItems(_paged.items.where((p) => p.id != product.id).toList());

  Future<void> _approve(Product product) async {
    try {
      await _service.approveProduct(product.id,
          employeeMode: widget.employeeMode);
      _removeLocally(product);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: AppText(e.message)));
      }
    }
  }

  Future<void> _reject(Product product) async {
    final note = await showTextPrompt(
      context,
      title: 'رفض "${product.name}"',
      label: 'سبب الرفض',
      required: true,
    );
    if (note == null || note.isEmpty) return;
    try {
      await _service.rejectProduct(product.id, note,
          employeeMode: widget.employeeMode);
      _removeLocally(product);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: AppText(e.message)));
      }
    }
  }

  Future<void> _edit(Product product) async {
    final name = TextEditingController(text: product.name);
    final description = TextEditingController(text: product.description ?? '');
    final price = TextEditingController(text: product.price.toStringAsFixed(2));
    final comparePrice = TextEditingController(
        text: product.compareAtPrice?.toStringAsFixed(2) ?? '');
    final stockShown = product.stockQuantity;
    final stock = TextEditingController(text: product.stockQuantity.toString());
    final formKey = GlobalKey<FormState>();
    final saved = await showDialogDisposing<bool>(
      context: context,
      dispose: [name, description, price, comparePrice, stock],
      builder: (dialogContext) => AlertDialog(
        title: AppText('تعديل ${product.name}'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: name,
                  decoration: InputDecoration(labelText: context.tr('اسم المنتج')),
                  validator: (value) =>
                      value == null || value.trim().isEmpty ? context.tr('مطلوب') : null,
                ),
                TextFormField(
                  controller: description,
                  decoration: InputDecoration(labelText: context.tr('الوصف')),
                  maxLines: 3,
                ),
                TextFormField(
                  controller: price,
                  decoration: InputDecoration(
                      labelText: context.tr('السعر (ل.س)'), suffixText: context.tr('ل.س')),
                  keyboardType: TextInputType.number,
                  validator: (value) => (double.tryParse(value ?? '') ?? 0) <= 0
                      ? context.tr('سعر غير صالح')
                      : null,
                ),
                TextFormField(
                  key: const ValueKey('employee-compare-price'),
                  controller: comparePrice,
                  decoration: InputDecoration(
                      labelText: context.tr('السعر قبل الخصم'),
                      helperText: context.tr('اختياري'),
                      suffixText: context.tr('ل.س')),
                  keyboardType: TextInputType.number,
                ),
                TextFormField(
                  controller: stock,
                  decoration: InputDecoration(labelText: context.tr('المخزون')),
                  keyboardType: TextInputType.number,
                  validator: (value) => int.tryParse(value ?? '') == null
                      ? context.tr('كمية غير صالحة')
                      : null,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const AppText('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const AppText('حفظ'),
          ),
        ],
      ),
    );
    if (saved == true && product.category != null) {
      try {
        await _service.updateEmployeeProduct(
          id: product.id,
          name: name.text.trim(),
          description: description.text.trim(),
          categoryId: product.category!.id,
          price: double.parse(price.text),
          compareAtPrice: double.tryParse(comparePrice.text.trim()),
          stockQuantity: int.parse(stock.text),
          stockShown: stockShown,
        );
        await _load();
      } on ApiException catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: AppText(e.message)));
        }
      }
    }
  }

  Future<void> _archive(Product product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const AppText('إخفاء المنتج'),
        content: const AppText('سيتم إخفاؤه مع الاحتفاظ بسجله وطلباته.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const AppText('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const AppText('إخفاء'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _service.archiveEmployeeProduct(product.id);
      await _load();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: AppText(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const AppText('مراجعة المنتجات'),
        actions: const [ThemeToggleButton()],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'pending', label: AppText('معلّقة')),
                ButtonSegment(value: 'live', label: AppText('معتمدة')),
                ButtonSegment(value: 'draft', label: AppText('مسودات')),
              ],
              selected: {_filter},
              onSelectionChanged: (s) {
                setState(() => _filter = s.first);
                _load();
              },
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
    if (_products == null) {
      return const LoadingIndicator();
    }
    if (_products!.isEmpty) {
      return const AppStateMessage(
          message: 'لا يوجد منتجات بهذا التصنيف.',
          icon: Icons.inventory_2_outlined);
    }

    return NotificationListener<ScrollNotification>(
      onNotification: _paged.onScroll,
      child: ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: _products!.length + 1,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        if (index == _products!.length) return PagedListFooter(list: _paged);
        final product = _products![index];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(product.name,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                if (product.vendor != null)
                  AppText(product.vendor!.storeName,
                      style: const TextStyle(
                          color: AppColors.muted, fontSize: 12)),
                AppText(product.formattedPrice,
                    style: const TextStyle(color: AppColors.emeraldDark)),
                if (widget.employeeMode) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _edit(product),
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const AppText('تعديل'),
                      ),
                      if (product.status != 'inactive')
                        OutlinedButton.icon(
                          onPressed: () => _archive(product),
                          icon: const Icon(Icons.visibility_off_outlined,
                              size: 18),
                          label: const AppText('إخفاء'),
                        ),
                    ],
                  ),
                ],
                if (_filter == 'pending') ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                            onPressed: () => _approve(product),
                            child: const AppText('موافقة')),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _reject(product),
                          style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.danger,
                              side: const BorderSide(color: AppColors.danger)),
                          child: const AppText('رفض'),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
      ),
    );
  }
}
