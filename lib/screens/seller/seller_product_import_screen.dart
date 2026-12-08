import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/api_config.dart';
import '../../config/theme.dart';
import '../../l10n/app_localizations.dart';
import '../../services/api_exception.dart';
import '../../services/seller_service.dart';

/// يرفع الملف ويُرجع رسالة الخادم.
typedef UploadProductsFile = Future<String> Function(XFile file, bool publish);

/// يختار ملف Excel أو CSV. null = تراجع.
typedef PickProductsFile = Future<XFile?> Function();

/// إضافة منتجات كثيرة دفعة واحدة من ملف Excel: تنزيل القالب، ثم رفعه.
/// عند النجاح ترجع الشاشة رسالة الخادم لتعرضها قائمة المنتجات.
class SellerProductImportScreen extends StatefulWidget {
  const SellerProductImportScreen(
      {super.key, this.upload, this.pickFile, this.openUrl});

  final UploadProductsFile? upload;
  final PickProductsFile? pickFile;
  final Future<void> Function(Uri url)? openUrl;

  static Uri get templateUrl =>
      Uri.parse('${ApiConfig.storageBaseUrl}/products-template.xlsx');

  @override
  State<SellerProductImportScreen> createState() =>
      _SellerProductImportScreenState();
}

class _SellerProductImportScreenState extends State<SellerProductImportScreen> {
  XFile? _file;
  bool _publish = false;
  bool _uploading = false;
  String? _error;
  List<String> _rowErrors = const [];

  Future<void> _openTemplate() async {
    final url = SellerProductImportScreen.templateUrl;
    if (widget.openUrl != null) return widget.openUrl!(url);
    await launchUrl(url, mode: LaunchMode.externalApplication);
  }

  Future<XFile?> _defaultPick() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['xlsx', 'csv'],
    );
    final path = picked?.path;
    if (picked == null || path == null || path.isEmpty) return null;
    return XFile(path, name: picked.name);
  }

  Future<void> _choose() async {
    final file = await (widget.pickFile ?? _defaultPick)();
    if (file == null || !mounted) return;
    setState(() {
      _file = file;
      _error = null;
      _rowErrors = const [];
    });
  }

  Future<void> _submit() async {
    final file = _file;
    if (file == null || _uploading) return;
    setState(() {
      _uploading = true;
      _error = null;
      _rowErrors = const [];
    });
    try {
      final upload = widget.upload ??
          (XFile f, bool publish) =>
              SellerService().importProducts(f, publish: publish);
      final message = await upload(file, _publish);
      if (!mounted) return;
      Navigator.of(context).pop(message);
    } on ApiException catch (e) {
      if (!mounted) return;
      final rows = e.errors?['rows'];
      setState(() {
        _uploading = false;
        if (rows is List && rows.isNotEmpty) {
          _error = 'ما أضفنا ولا منتج، لأن في أخطاء بالملف. صلّحها وارفع الملف مرة تانية:';
          _rowErrors = rows.map((r) => r.toString()).toList();
        } else {
          _error = e.message;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _error = 'تعذّر رفع الملف، حاول مرة أخرى.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final fileName = _file?.name;
    return Scaffold(
      appBar: AppBar(title: const AppText('إضافة منتجات من Excel')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_error != null)
            Card(
              key: const Key('import-error'),
              color: Theme.of(context).colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(_error!,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    for (final row in _rowErrors)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('• $row'),
                      ),
                  ],
                ),
              ),
            ),
          _Step(
            number: 1,
            title: 'نزّل القالب',
            body:
                'ملف Excel جاهز فيه الأعمدة الصحيحة، وورقة فيها كل الأقسام، وورقة فيها مثال. عبّي منتجاتك بورقة «المنتجات»، كل منتج بسطر.',
            child: OutlinedButton.icon(
              key: const Key('import-template'),
              onPressed: _openTemplate,
              icon: const Icon(Icons.download_outlined),
              label: const AppText('تنزيل القالب'),
            ),
          ),
          _Step(
            number: 2,
            title: 'ارفع الملف',
            body: 'ملف المنتجات (xlsx أو CSV)',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OutlinedButton.icon(
                  key: const Key('import-choose'),
                  onPressed: _uploading ? null : _choose,
                  icon: const Icon(Icons.table_chart_outlined),
                  label: fileName == null
                      ? const AppText('اختيار الملف')
                      : Text(fileName, overflow: TextOverflow.ellipsis),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  key: const Key('import-publish'),
                  contentPadding: EdgeInsets.zero,
                  value: _publish,
                  onChanged: _uploading
                      ? null
                      : (value) => setState(() => _publish = value),
                  title: const AppText('ابعتها لموافقة الإدارة فوراً'),
                  subtitle: const AppText(
                      'إذا ما فعّلتها، بتنضاف كمسودة لحتى تضيف الصور.'),
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  key: const Key('import-submit'),
                  onPressed: _file == null || _uploading ? null : _submit,
                  icon: _uploading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.upload_outlined),
                  label: const AppText('أضف المنتجات'),
                ),
              ],
            ),
          ),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText('ملاحظات',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  SizedBox(height: 6),
                  AppText(
                      '• الأعمدة اللي عليها نجمة (*) لازم تتعبّى: اسم المنتج، القسم، السعر، الكمية.'),
                  AppText(
                      '• اكتب القسم متل ما هو بورقة «الأقسام». إذا في قسمين بنفس الاسم، اكتب «القسم الرئيسي / الفرعي».'),
                  AppText(
                      '• إذا في غلط بأي سطر، ما منضيف ولا منتج، ومنقلّك رقم السطر لتصلّحه.'),
                  AppText('• الصور بتنضاف بعدين لكل منتج من «تعديل».'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(
      {required this.number,
      required this.title,
      required this.body,
      required this.child});

  final int number;
  final String title;
  final String body;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 13,
                  backgroundColor: AppColors.emerald,
                  child: Text('$number',
                      style: const TextStyle(color: Colors.white, fontSize: 13)),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AppText(title,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            AppText(body),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}
