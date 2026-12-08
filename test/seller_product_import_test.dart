import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:trendsham/config/theme.dart';
import 'package:trendsham/l10n/app_localizations.dart';
import 'package:trendsham/screens/seller/seller_product_import_screen.dart';
import 'package:trendsham/services/api_exception.dart';

/// إضافة منتجات البائع من ملف Excel في التطبيق.
Future<void> _pump(WidgetTester tester, Widget home) async {
  tester.view.physicalSize = const Size(420, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.light,
    locale: const Locale('ar'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: home,
  ));
  await tester.pump();
}

/// شاشة تفتح شاشة الرفع وتحفظ ما ترجعه.
class _Opener extends StatefulWidget {
  const _Opener(this.screen);
  final SellerProductImportScreen screen;

  @override
  State<_Opener> createState() => _OpenerState();
}

class _OpenerState extends State<_Opener> {
  String? result;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Column(children: [
          TextButton(
            key: const Key('open'),
            onPressed: () async {
              final message = await Navigator.of(context).push<String>(
                  MaterialPageRoute(builder: (_) => widget.screen));
              setState(() => result = message);
            },
            child: const Text('open'),
          ),
          Text('result:${result ?? ''}'),
        ]),
      );
}

void main() {
  testWidgets('the template opens and the chosen file is uploaded',
      (tester) async {
    final opened = <Uri>[];
    final uploads = <String>[];
    await _pump(
      tester,
      _Opener(SellerProductImportScreen(
        openUrl: (url) async => opened.add(url),
        pickFile: () async => XFile('/tmp/products.xlsx', name: 'products.xlsx'),
        upload: (file, publish) async {
          uploads.add('${file.path.split(RegExp(r'[\/]')).last}:$publish');
          return 'تمت إضافة 3 منتج كمسودة.';
        },
      )),
    );
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('import-template')));
    expect(opened.single.path, endsWith('/products-template.xlsx'));

    final submit = find.byKey(const Key('import-submit'));
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);

    await tester.tap(find.byKey(const Key('import-choose')));
    await tester.pumpAndSettle();
    expect(find.textContaining('products.xlsx'), findsOneWidget);

    await tester.tap(find.byKey(const Key('import-publish')));
    await tester.pump();
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(uploads, ['products.xlsx:true']);
    expect(find.byType(SellerProductImportScreen), findsNothing);
    expect(find.text('result:تمت إضافة 3 منتج كمسودة.'), findsOneWidget);
  });

  testWidgets('row errors are listed and the screen stays open',
      (tester) async {
    await _pump(
      tester,
      SellerProductImportScreen(
        pickFile: () async => XFile('/tmp/p.csv', name: 'p.csv'),
        upload: (file, publish) async => throw const ApiException(
          'الصف 2: السعر مطلوب.',
          statusCode: 422,
          errors: {
            'rows': ['الصف 2: السعر مطلوب.', 'الصف 5: ما في قسم اسمه «أحذية».'],
          },
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('import-choose')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('import-submit')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('import-error')), findsOneWidget);
    expect(find.text('• الصف 2: السعر مطلوب.'), findsOneWidget);
    expect(find.text('• الصف 5: ما في قسم اسمه «أحذية».'), findsOneWidget);
    expect(find.byType(SellerProductImportScreen), findsOneWidget);
  });
}
