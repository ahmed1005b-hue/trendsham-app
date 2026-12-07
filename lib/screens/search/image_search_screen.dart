import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../config/theme.dart';
import '../../l10n/app_localizations.dart';
import '../../models/product.dart';
import '../../services/api_exception.dart';
import '../../services/product_service.dart';
import '../../utils/image_picker_helper.dart';
import '../../widgets/app_state_message.dart';
import '../../widgets/product_card.dart';
import '../product/product_detail_screen.dart';

/// يختار صورة من الكاميرا أو المعرض. null = تراجع.
typedef PickSearchPhoto = Future<XFile?> Function(ImageSource source);

/// البحث بالصورة: الزبون يصوّر قطعة شافها، فتظهر المنتجات التي تشبهها.
/// الصورة تُرسل للبحث فقط ولا تُحفظ على السيرفر.
class ImageSearchScreen extends StatefulWidget {
  const ImageSearchScreen({super.key, this.productService, this.pickPhoto});

  final ProductService? productService;
  final PickSearchPhoto? pickPhoto;

  @override
  State<ImageSearchScreen> createState() => _ImageSearchScreenState();
}

class _ImageSearchScreenState extends State<ImageSearchScreen> {
  late final ProductService _service =
      widget.productService ?? ProductService();
  XFile? _photo;
  List<Product>? _results;
  String? _error;
  bool _loading = false;

  Future<XFile?> _pick(ImageSource source) async {
    if (widget.pickPhoto != null) return widget.pickPhoto!(source);
    final result = await ImagePickerHelper.pickSingle(source: source);
    if (!mounted) return null;
    if (result.errors.isNotEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: AppText(result.errors.first)));
    }
    return result.accepted.isEmpty ? null : result.accepted.first;
  }

  Future<void> _search(ImageSource source) async {
    final photo = await _pick(source);
    if (photo == null || !mounted) return;
    setState(() {
      _photo = photo;
      _loading = true;
      _error = null;
      _results = null;
    });
    try {
      final products = await _service.searchByImage(photo);
      if (!mounted) return;
      setState(() => _results = products);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = context.tr('حدث خطأ، حاول مرة أخرى.'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const AppText('ابحث بالصورة')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(context),
          Expanded(child: _body(context)),
        ],
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.softBorder),
      ),
      child: Row(
        children: [
          if (_photo != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.file(File(_photo!.path),
                    key: const Key('image-search-preview'),
                    width: 84,
                    height: 84,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox(
                        width: 84,
                        height: 84,
                        child: Icon(Icons.image_outlined))),
              ),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_photo == null)
                  const AppText(
                      'صوّر قطعة شفتها عند حدا، أو اختار صورة من جهازك، وبنطلعلك المنتجات اللي بتشبهها.',
                      style: TextStyle(fontSize: 13)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      key: const Key('image-search-camera'),
                      onPressed:
                          _loading ? null : () => _search(ImageSource.camera),
                      icon: const Icon(Icons.photo_camera_outlined),
                      label: const AppText('صوّر'),
                    ),
                    OutlinedButton.icon(
                      key: const Key('image-search-gallery'),
                      onPressed:
                          _loading ? null : () => _search(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const AppText('من المعرض'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(children: [
                  Icon(Icons.lock_outline, size: 14, color: context.mutedText),
                  const SizedBox(width: 4),
                  Expanded(
                    child: AppText('صورتك ما بتنحفظ، بنستعملها للبحث بس.',
                        style:
                            TextStyle(fontSize: 11, color: context.mutedText)),
                  ),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (_loading) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          CircularProgressIndicator(color: context.accent),
          const SizedBox(height: 12),
          const AppText('عم ندوّر على منتجات بتشبه صورتك...'),
        ]),
      );
    }
    if (_error != null) {
      return AppStateMessage(message: _error!, icon: Icons.image_not_supported);
    }
    final results = _results;
    if (results == null) {
      return const AppStateMessage(
          message: 'صوّر القطعة ونلاقيلك اللي بيشبهها',
          icon: Icons.image_search);
    }
    if (results.isEmpty) {
      return const AppStateMessage(
          message:
              'ما لقينا منتجات بتشبه صورتك. جرّب صورة أوضح للقطعة لحالها، أو ابحث بالكلمات.',
          icon: Icons.image_search);
    }
    return GridView.builder(
      key: const Key('image-search-results'),
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        childAspectRatio: 0.62,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: results.length,
      itemBuilder: (context, index) {
        final product = results[index];
        return ProductCard(
          product: product,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => ProductDetailScreen(slug: product.slug))),
        );
      },
    );
  }
}
