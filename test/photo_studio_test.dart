import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trendsham/l10n/app_localizations.dart';
import 'package:trendsham/models/photo_studio.dart';
import 'package:trendsham/models/vendor.dart';
import 'package:trendsham/screens/seller/photo_studio_screen.dart';

/// استوديو الصور: معاينة كل خلفية، اختيار واحدة، والرجوع للأصل (نفس صفحة الموقع).
const _pixel =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';

PhotoStudioPreview _preview({bool canRestore = false}) =>
    PhotoStudioPreview.fromJson({
      'scenes': [
        {'key': 'white', 'label': 'أبيض', 'preview': _pixel},
        {'key': 'studio', 'label': 'استوديو رمادي', 'preview': _pixel},
        {'key': 'broken', 'label': 'x', 'preview': 'data:image/jpeg;base64,'},
      ],
      'can_restore': canRestore,
    });

ProductImage _image({bool edited = true}) => ProductImage.fromJson({
      'id': 5,
      'url': 'http://x/a.jpg',
      'is_primary': true,
      'studio_edited': edited
    });

Future<void> _pump(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(420, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    locale: const Locale('ar'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () async {
              final result = await Navigator.of(context).push<ProductImage>(
                  MaterialPageRoute(builder: (_) => screen));
              if (result != null) _popped = result;
            },
            child: const Text('open'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

ProductImage? _popped;

void main() {
  setUp(() => _popped = null);

  test('the preview and the image read the studio fields', () {
    final preview = _preview(canRestore: true);
    expect(preview.scenes.map((s) => s.key), ['white', 'studio']);
    expect(preview.scenes.first.preview, isNotEmpty);
    expect(preview.canRestore, isTrue);
    expect(_image().studioEdited, isTrue);
    expect(_image(edited: false).studioEdited, isFalse);
  });

  testWidgets('the seller picks a backdrop and gets the new photo back',
      (tester) async {
    String? appliedScene;
    await _pump(
      tester,
      PhotoStudioScreen(
        loadPreview: () async => _preview(),
        apply: (scene) async {
          appliedScene = scene;
          return _image();
        },
        restore: () async => _image(edited: false),
      ),
    );

    expect(find.byKey(const Key('photo-studio-scene-white')), findsOneWidget);
    expect(find.byKey(const Key('photo-studio-restore')), findsNothing);

    await tester.tap(find.byKey(const Key('photo-studio-scene-studio')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('photo-studio-apply')));
    await tester.pumpAndSettle();

    expect(appliedScene, 'studio');
    expect(_popped?.studioEdited, isTrue);
  });

  testWidgets('an edited photo can go back to the original', (tester) async {
    await _pump(
      tester,
      PhotoStudioScreen(
        loadPreview: () async => _preview(canRestore: true),
        apply: (_) async => _image(),
        restore: () async => _image(edited: false),
      ),
    );

    await tester.tap(find.byKey(const Key('photo-studio-restore')));
    await tester.pumpAndSettle();

    expect(_popped?.studioEdited, isFalse);
  });

  testWidgets('a failed cut shows a retry button', (tester) async {
    var attempts = 0;
    await _pump(
      tester,
      PhotoStudioScreen(
        loadPreview: () async {
          attempts++;
          throw Exception('down');
        },
        apply: (_) async => _image(),
        restore: () async => _image(edited: false),
      ),
    );

    expect(
        find.text('تعذّر تجهيز الصورة الآن. جرّب بعد قليل.'), findsOneWidget);
    await tester.tap(find.text('إعادة المحاولة'));
    await tester.pumpAndSettle();
    expect(attempts, 2);
  });
}
