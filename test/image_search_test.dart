import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trendsham/config/theme.dart';
import 'package:trendsham/l10n/app_localizations.dart';
import 'package:trendsham/models/category.dart' as model;
import 'package:trendsham/models/product.dart';
import 'package:trendsham/providers/app_settings_provider.dart';
import 'package:trendsham/providers/auth_provider.dart';
import 'package:trendsham/providers/cart_provider.dart';
import 'package:trendsham/screens/search/image_search_screen.dart';
import 'package:trendsham/screens/search/search_screen.dart';
import 'package:trendsham/services/api_exception.dart';
import 'package:trendsham/services/product_service.dart';
import 'package:trendsham/theme/theme_switcher.dart';

/// البحث بالصورة في التطبيق: زر الكاميرا في البحث، والمنتجات التي تشبه الصورة.
class _FakeProducts extends ProductService {
  List<Product> found = [];
  ApiException? failure;
  final List<String> photos = [];

  @override
  Future<List<String>> trending() async => const [];

  @override
  Future<List<Product>> searchByImage(XFile photo) async {
    photos.add(photo.name);
    if (failure != null) throw failure!;
    return found;
  }
}

class _NoCategories extends CategoryService {
  @override
  Future<List<model.Category>> list() async => [];
}

Product _p(String name, int id) =>
    Product.fromJson({'id': id, 'name': name, 'slug': 'p$id', 'price': 1000});

Future<void> _pump(WidgetTester tester, Widget home) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  tester.view.physicalSize = const Size(420, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: AuthProvider()),
      ChangeNotifierProvider.value(value: CartProvider()),
      ChangeNotifierProvider(create: (_) => ThemeController(prefs: prefs)),
      ChangeNotifierProvider(
          create: (_) => AppSettingsProvider(preferences: prefs)),
    ],
    child: MaterialApp(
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
    ),
  ));
  await tester.pump();
}

void main() {
  testWidgets('the search bar opens search by photo', (tester) async {
    final service = _FakeProducts();
    await _pump(
        tester,
        SearchScreen(
            productService: service, categoryService: _NoCategories()));

    await tester.tap(find.byKey(const Key('image-search-button')));
    await tester.pumpAndSettle();

    expect(find.byType(ImageSearchScreen), findsOneWidget);
    expect(find.byKey(const Key('image-search-camera')), findsOneWidget);
    expect(find.byKey(const Key('image-search-gallery')), findsOneWidget);
  });

  testWidgets('a photo shows the products that look like it', (tester) async {
    final service = _FakeProducts()
      ..found = [_p('حقيبة حمراء', 1), _p('حقيبة برتقالية', 2)];
    final sources = <ImageSource>[];
    await _pump(
      tester,
      ImageSearchScreen(
        productService: service,
        pickPhoto: (source) async {
          sources.add(source);
          return XFile('look.jpg');
        },
      ),
    );

    await tester.tap(find.byKey(const Key('image-search-camera')));
    await tester.pumpAndSettle();

    expect(sources, [ImageSource.camera]);
    expect(service.photos, ['look.jpg']);
    expect(find.byKey(const Key('image-search-preview')), findsOneWidget);
    expect(find.byKey(const Key('image-search-results')), findsOneWidget);
    expect(find.text('حقيبة حمراء'), findsOneWidget);
    expect(find.text('حقيبة برتقالية'), findsOneWidget);

    service.found = [];
    await tester.tap(find.byKey(const Key('image-search-gallery')));
    await tester.pumpAndSettle();
    expect(sources.last, ImageSource.gallery);
    expect(
        find.text(
            'ما لقينا منتجات بتشبه صورتك. جرّب صورة أوضح للقطعة لحالها، أو ابحث بالكلمات.'),
        findsOneWidget);
  });

  testWidgets('the server message shows when the search cannot run',
      (tester) async {
    final service = _FakeProducts()
      ..failure = const ApiException(
          'البحث بالصورة غير متاح حالياً، جرّب البحث بالكلمات.',
          statusCode: 422);
    await _pump(
      tester,
      ImageSearchScreen(
          productService: service, pickPhoto: (_) async => XFile('look.jpg')),
    );

    await tester.tap(find.byKey(const Key('image-search-gallery')));
    await tester.pumpAndSettle();

    expect(find.text('البحث بالصورة غير متاح حالياً، جرّب البحث بالكلمات.'),
        findsOneWidget);
  });

  testWidgets('cancelling the picker keeps the screen as it was',
      (tester) async {
    final service = _FakeProducts();
    await _pump(
        tester,
        ImageSearchScreen(
            productService: service, pickPhoto: (_) async => null));

    await tester.tap(find.byKey(const Key('image-search-camera')));
    await tester.pumpAndSettle();

    expect(service.photos, isEmpty);
    expect(find.text('صوّر القطعة ونلاقيلك اللي بيشبهها'), findsOneWidget);
  });
}
