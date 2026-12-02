import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trendsham/l10n/app_localizations.dart';
import 'package:trendsham/models/product.dart';
import 'package:trendsham/models/return_request.dart';
import 'package:trendsham/models/size_advice.dart';
import 'package:trendsham/models/user.dart';
import 'package:trendsham/widgets/size_advice_box.dart';

/// مساعد المقاسات: نفس صندوق صفحة القطعة في الموقع.
Future<void> _pump(WidgetTester tester, Widget child) async {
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
    home: Scaffold(body: SingleChildScrollView(child: child)),
  ));
  await tester.pump();
}

void main() {
  test('the product, the user and the return reasons read the size fields', () {
    final product = Product.fromJson({
      'id': 3,
      'name': 'Shirt',
      'slug': 'shirt',
      'price': 100,
      'size_advice': {
        'status': 'ok',
        'size': 'L',
        'notes': ['حسب طولك ووزنك.'],
        'height_cm': 178,
        'weight_kg': 75,
      },
    });
    expect(product.sizeAdvice?.isOk, isTrue);
    expect(product.sizeAdvice?.size, 'L');
    expect(product.sizeAdvice?.heightCm, 178);
    expect(
        Product.fromJson({'id': 4, 'name': 'Mug', 'slug': 'mug', 'price': 1})
            .sizeAdvice,
        isNull);

    final user = AppUser.fromJson(
        {'id': 1, 'role': 'customer', 'height_cm': 165, 'weight_kg': 58});
    expect([user.heightCm, user.weightKg], [165, 58]);

    expect(SizeAdvice.letter(' 2xl'), 'XXL');
    expect(returnReasonKeys, containsAll(['too_small', 'too_large']));
  });

  testWidgets('the box shows the suggested size and its reasons',
      (tester) async {
    await _pump(
      tester,
      SizeAdviceBox(
        advice: const SizeAdvice(
            status: 'ok', size: 'XL', notes: ['حسب طولك ووزنك.']),
        onSave: (_, __, ___) async => null,
        onLogin: () {},
      ),
    );

    expect(find.text('XL'), findsOneWidget);
    expect(find.text('حسب طولك ووزنك.'), findsOneWidget);
  });

  testWidgets('a customer without measurements enters them once',
      (tester) async {
    List<Object?>? saved;
    await _pump(
      tester,
      SizeAdviceBox(
        advice: const SizeAdvice(status: 'needs_measurements'),
        onSave: (h, w, g) async {
          saved = [h, w, g];
          return const SizeAdvice(status: 'ok', size: 'L');
        },
        onLogin: () {},
      ),
    );

    await tester.tap(find.byKey(const Key('size-advice-start')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('measure-height')), '20');
    await tester.enterText(find.byKey(const Key('measure-weight')), '75');
    await tester.tap(find.byKey(const Key('measure-save')));
    await tester.pumpAndSettle();
    expect(saved, isNull, reason: 'a wrong height is not sent');

    await tester.enterText(find.byKey(const Key('measure-height')), '178');
    await tester.tap(find.text('ذكر'));
    await tester.tap(find.byKey(const Key('measure-save')));
    await tester.pumpAndSettle();

    expect(saved, [178, 75, 'male']);
    expect(find.byKey(const Key('measure-save')), findsNothing);
  });

  testWidgets('guests are asked to log in', (tester) async {
    var asked = false;
    await _pump(
      tester,
      SizeAdviceBox(
        advice: const SizeAdvice(status: 'login'),
        onSave: (_, __, ___) async => null,
        onLogin: () => asked = true,
      ),
    );

    await tester.tap(find.text('دخول'));
    expect(asked, isTrue);
  });
}
