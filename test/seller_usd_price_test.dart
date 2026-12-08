import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:trendsham/l10n/app_localizations.dart';
import 'package:trendsham/models/category.dart';
import 'package:trendsham/models/product.dart';
import 'package:trendsham/models/product_options.dart';
import 'package:trendsham/screens/admin/admin_settings_screen.dart';
import 'package:trendsham/screens/seller/seller_product_form_screen.dart';
import 'package:trendsham/services/admin_service.dart';
import 'package:trendsham/services/product_service.dart';
import 'package:trendsham/services/seller_service.dart';

/// السعر بالدولار: البائع يكتب بالدولار ويرى السعر بالليرة، والمدير يضع سعر الدولار.
class _FakeSeller extends SellerService {
  _FakeSeller(this.rate);

  final int? rate;
  Map<String, String>? saved;

  @override
  Future<int?> usdRate() async => rate;

  @override
  Future<List<Category>> categories() async =>
      [Category(id: 1, name: 'مطبخ', slug: 'kitchen')];

  @override
  Future<ProductOptionsCatalog> productOptions() async =>
      const ProductOptionsCatalog(colors: [], sizeSystems: []);

  @override
  Future<String?> updateProduct(int id,
      {required Map<String, String> fields, List<XFile>? images}) async {
    saved = fields;
    return null;
  }
}

class _FakeProducts extends ProductService {
  _FakeProducts(this.product);

  final Product product;

  @override
  Future<Product> show(String slug) async => product;
}

class _FakeAdmin extends AdminService {
  Map<String, Object?>? saved;

  @override
  Future<Map<String, dynamic>> settings() async =>
      {'commission_rate': 10, 'story_fee': 0, 'usd_rate': 15000};

  @override
  Future<void> updateSettings(Map<String, Object?> values) async {
    saved = values;
  }
}

Product _product({double? usd}) => Product(
      id: 3,
      slug: 'mixer',
      name: 'خلاط',
      price: 187500,
      usdPrice: usd,
      stockQuantity: 2,
      inStock: true,
      reviewsCount: 0,
      category: Category(id: 1, name: 'مطبخ', slug: 'kitchen'),
    );

Future<void> _pump(WidgetTester tester, Widget home) async {
  tester.view.physicalSize = const Size(420, 4000);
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
    home: home,
  ));
  await tester.pumpAndSettle();
}

Future<void> _save(WidgetTester tester) async {
  final button = find.text('حفظ التعديلات');
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a dollar product opens in dollars and shows the lira price',
      (tester) async {
    final seller = _FakeSeller(15000);
    final product = _product(usd: 12.5);
    await _pump(
        tester,
        SellerProductFormScreen(
            product: product,
            sellerService: seller,
            productService: _FakeProducts(product)));

    final price =
        tester.widget<TextFormField>(find.byKey(const Key('product-price')));
    expect(price.controller!.text, '12.5');
    expect(find.byKey(const Key('price-currency')), findsOneWidget);
    expect(find.text('الزبون بيشوفه: 187,500 ل.س'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('product-price')), '10');
    await tester.pump();
    expect(find.text('الزبون بيشوفه: 150,000 ل.س'), findsOneWidget);

    await _save(tester);
    expect(seller.saved!['price'], '10');
    expect(seller.saved!['price_currency'], 'USD');
  });

  testWidgets('a lira product can switch to dollars', (tester) async {
    final seller = _FakeSeller(15000);
    final product = _product();
    await _pump(
        tester,
        SellerProductFormScreen(
            product: product,
            sellerService: seller,
            productService: _FakeProducts(product)));

    expect(find.byKey(const Key('usd-preview')), findsNothing);
    await tester.tap(find.text('\$'));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('product-price')), '2');
    await tester.pump();
    expect(find.text('الزبون بيشوفه: 30,000 ل.س'), findsOneWidget);

    await _save(tester);
    expect(seller.saved!['price_currency'], 'USD');
  });

  testWidgets('without a rate the price stays in lira only', (tester) async {
    final seller = _FakeSeller(null);
    final product = _product();
    await _pump(
        tester,
        SellerProductFormScreen(
            product: product,
            sellerService: seller,
            productService: _FakeProducts(product)));

    expect(find.byKey(const Key('price-currency')), findsNothing);
    await _save(tester);
    expect(seller.saved!['price_currency'], 'SYP');
  });

  testWidgets('the admin sets and clears the dollar rate', (tester) async {
    final admin = _FakeAdmin();
    await _pump(tester, AdminSettingsScreen(service: admin));

    final field = find.byKey(const ValueKey('setting-usd_rate'));
    await tester.ensureVisible(field);
    expect(tester.widget<TextField>(field).controller!.text, '15000');

    await tester.enterText(field, '');
    final save = find.byKey(const ValueKey('settings-save'));
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(admin.saved!.containsKey('usd_rate'), isTrue);
    expect(admin.saved!['usd_rate'], isNull);

    await tester.enterText(field, '16000');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(admin.saved!['usd_rate'], 16000);
  });
}
