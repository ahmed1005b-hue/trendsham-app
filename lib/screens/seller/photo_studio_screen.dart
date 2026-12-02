import 'package:flutter/material.dart';
import '../../config/theme.dart';
import '../../l10n/app_localizations.dart';
import '../../models/photo_studio.dart';
import '../../models/vendor.dart';
import '../../services/api_exception.dart';

/// استوديو الصور: السيرفر يشيل خلفية صورة المنتج، والبائع يختار خلفية بيضاء
/// أو مشهداً احترافياً. يرجع بالصورة الجديدة (أو null إن لم يتغير شيء).
class PhotoStudioScreen extends StatefulWidget {
  final Future<PhotoStudioPreview> Function() loadPreview;
  final Future<ProductImage> Function(String scene) apply;
  final Future<ProductImage> Function() restore;

  const PhotoStudioScreen({
    super.key,
    required this.loadPreview,
    required this.apply,
    required this.restore,
  });

  @override
  State<PhotoStudioScreen> createState() => _PhotoStudioScreenState();
}

class _PhotoStudioScreenState extends State<PhotoStudioScreen> {
  PhotoStudioPreview? _preview;
  String? _error;
  String? _selected;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _error = null;
      _preview = null;
    });
    try {
      final preview = await widget.loadPreview();
      if (!mounted) return;
      setState(() {
        _preview = preview;
        _selected = preview.scenes.isEmpty ? null : preview.scenes.first.key;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'تعذّر تجهيز الصورة الآن. جرّب بعد قليل.');
      }
    }
  }

  Future<void> _run(Future<ProductImage> Function() action) async {
    setState(() => _saving = true);
    try {
      final image = await action();
      if (mounted) Navigator.of(context).pop(image);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: AppText(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final preview = _preview;
    return Scaffold(
      appBar: AppBar(title: const AppText('استوديو الصور')),
      body: SafeArea(
        child: _error != null
            ? _message(
                icon: Icons.error_outline,
                text: _error!,
                action: TextButton(
                    onPressed: _load, child: const AppText('إعادة المحاولة')),
              )
            : preview == null
                ? _message(
                    icon: Icons.auto_awesome,
                    text: 'جاري إزالة الخلفية... قد يستغرق بضع ثوان.',
                    action: const Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: CircularProgressIndicator(),
                    ),
                  )
                : _picker(preview),
      ),
    );
  }

  Widget _message(
      {required IconData icon, required String text, Widget? action}) {
    return Center(
      key: const Key('photo-studio-message'),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: AppColors.emerald),
            const SizedBox(height: 12),
            AppText(text, textAlign: TextAlign.center),
            if (action != null) action,
          ],
        ),
      ),
    );
  }

  Widget _picker(PhotoStudioPreview preview) {
    return Column(
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: AppText(
              'شلنا خلفية الصورة. اختر الخلفية اللي بتعجبك، وبتنحفظ مكان الصورة الحالية. الصورة الأصلية بتضل محفوظة وبتقدر ترجع لها.'),
        ),
        Expanded(
          child: GridView.count(
            crossAxisCount: 2,
            padding: const EdgeInsets.all(12),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.85,
            children: [
              for (final scene in preview.scenes) _sceneTile(scene),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton.icon(
                key: const Key('photo-studio-apply'),
                onPressed: _saving || _selected == null
                    ? null
                    : () => _run(() => widget.apply(_selected!)),
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.auto_awesome),
                label: const AppText('استخدم هذه الخلفية'),
              ),
              if (preview.canRestore)
                TextButton(
                  key: const Key('photo-studio-restore'),
                  onPressed: _saving ? null : () => _run(widget.restore),
                  child: const AppText('رجوع للصورة الأصلية'),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sceneTile(PhotoStudioScene scene) {
    final selected = scene.key == _selected;
    return InkWell(
      key: Key('photo-studio-scene-${scene.key}'),
      borderRadius: BorderRadius.circular(10),
      onTap: _saving ? null : () => setState(() => _selected = scene.key),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color: selected ? AppColors.emerald : Colors.black12,
              width: selected ? 3 : 1),
        ),
        padding: const EdgeInsets.all(4),
        child: Column(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Image.memory(scene.preview,
                    fit: BoxFit.cover, width: double.infinity),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (selected)
                  const Padding(
                    padding: EdgeInsetsDirectional.only(end: 4),
                    child: Icon(Icons.check_circle,
                        size: 16, color: AppColors.emerald),
                  ),
                Flexible(
                    child: AppText(scene.label,
                        maxLines: 1, overflow: TextOverflow.ellipsis)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
