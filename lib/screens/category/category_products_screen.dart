import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/category_translations.dart';
import '../../models/category.dart';
import '../../models/product.dart';
import '../../models/page_result.dart';
import '../../services/product_service.dart';
import '../../utils/paged_list.dart';
import '../../widgets/app_state_message.dart';
import '../../widgets/product_card.dart';
import '../../widgets/shimmer_loading.dart';
import '../product/product_detail_screen.dart';

class CategoryProductsScreen extends StatefulWidget {
  final String slug;
  final String name;
  final List<Category> children;
  final CategoryService? categoryService;

  const CategoryProductsScreen({
    super.key,
    required this.slug,
    required this.name,
    this.children = const [],
    this.categoryService,
  });

  @override
  State<CategoryProductsScreen> createState() => _CategoryProductsScreenState();
}

class _CategoryProductsScreenState extends State<CategoryProductsScreen> {
  late final CategoryService _categoryService =
      widget.categoryService ?? CategoryService();

  /// newest | price_asc | price_desc | rating (null = الأحدث)
  String? _sort;
  late final PagedList<Product> _paged = PagedList<Product>(
    _fetch,
    errorMessage: 'تعذّر تحميل المنتجات.',
  )..addListener(_onPageChanged);

  static const _sortOptions = [
    ('newest', 'الأحدث'),
    ('price_asc', 'الأقل سعراً'),
    ('price_desc', 'الأعلى سعراً'),
    ('rating', 'الأعلى تقييماً'),
  ];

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

  Future<PageResult<Product>> _fetch(int page) =>
      _categoryService.products(widget.slug, sort: _sort, page: page);

  void _onPageChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _load() => _paged.refresh();

  void _changeSort(String sort) {
    if (sort == (_sort ?? 'newest')) return;
    _sort = sort == 'newest' ? null : sort;
    _paged.reload(_fetch);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: AppText(CategoryTranslations.translate(
            widget.name, Localizations.localeOf(context))),
        actions: [
          PopupMenuButton<String>(
            tooltip: context.tr('الترتيب'),
            icon: const Icon(Icons.sort_rounded),
            initialValue: _sort ?? 'newest',
            onSelected: _changeSort,
            itemBuilder: (context) => [
              for (final (key, label) in _sortOptions)
                PopupMenuItem(value: key, child: AppText(label)),
            ],
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_error != null) {
      return AppStateMessage(
          message: _error!, icon: Icons.error_outline, onRetry: _load);
    }
    if (_products == null) {
      return const SingleChildScrollView(
        child: ProductGridSkeleton(itemCount: 6),
      );
    }
    if (_products!.isEmpty && widget.children.isEmpty) {
      return const AppStateMessage(
          message: 'لا يوجد منتجات بهذا القسم حالياً.',
          icon: Icons.inventory_2_outlined);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.children.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: AppText(
              'تصفح الأقسام الفرعية',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          SizedBox(
            height: 48,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              scrollDirection: Axis.horizontal,
              itemCount: widget.children.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final child = widget.children[index];
                return ActionChip(
                  label: AppText(CategoryTranslations.translate(
                      child.name, Localizations.localeOf(context))),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => CategoryProductsScreen(
                        slug: child.slug,
                        name: child.name,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (_products!.isEmpty)
          const Expanded(
            child: AppStateMessage(
              message: 'لا يوجد منتجات بهذا القسم حالياً.',
              icon: Icons.inventory_2_outlined,
            ),
          )
        else
          Expanded(
            child: NotificationListener<ScrollNotification>(
              onNotification: _paged.onScroll,
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.all(12),
                    sliver: SliverGrid.builder(
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        childAspectRatio: 0.62,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                      ),
                      itemCount: _products!.length,
                      itemBuilder: (context, index) {
                        final product = _products![index];
                        return ProductCard(
                          product: product,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  ProductDetailScreen(slug: product.slug),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  SliverToBoxAdapter(child: PagedListFooter(list: _paged)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
