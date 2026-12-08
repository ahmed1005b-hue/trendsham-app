import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trendsham/l10n/app_localizations.dart';
import 'package:trendsham/screens/seller/parcel_actions.dart';
import 'package:trendsham/screens/seller/seller_insights_screen.dart';
import 'package:trendsham/services/api_exception.dart';
import 'package:trendsham/services/seller_service.dart';

/// «فرص البيع» وبطاقة الشكر بالتطبيق: نفس بيانات وخطوات الموقع.
class _FakeSeller extends SellerService {
  _FakeSeller({this.failDiscount = false});

  final bool failDiscount;
  final List<Map<String, int>> discounts = [];
  final List<int> thankYouPercents = [];
  int cardsRequested = 0;

  @override
  Future<Map<String, dynamic>> insights() async => {
        'searches': {
          'popular': [
            {'term': 'حذاء رياضي', 'searches': 12, 'mine': 2},
            {'term': 'ساعة', 'searches': 5, 'mine': 0},
          ],
          'missing': [
            {'term': 'شنتة جلد', 'searches': 7},
          ],
        },
        'running_out': [
          {'id': 1, 'name': 'كوب', 'stock': 4, 'sold': 30, 'days_left': 4},
          {'id': 2, 'name': 'شال', 'stock': 0, 'sold': 3, 'days_left': 0},
        ],
        'interested': [
          {
            'id': 9,
            'name': 'خلاط',
            'price': 50000,
            'favorites': 2,
            'carts': 1,
            'people': 3
          },
        ],
        'percents': [5, 10, 15],
        'days': [1, 3, 7],
      };

  @override
  Future<String> sendInterestedDiscount(int productId,
      {required int percent, required int days}) async {
    if (failDiscount) {
      throw const ApiException('بعتت خصم للمهتمين بهالمنتج من وقت قريب.');
    }
    discounts.add({'product': productId, 'percent': percent, 'days': days});
    return 'وصل الخصم لـ 3 زبون مهتم.';
  }

  @override
  Future<bool> sendThankYouCoupon(int orderId, int percent) async {
    thankYouPercents.add(percent);
    return percent > 0;
  }

  @override
  Future<Uint8List> thankYouCard(int orderId) async {
    cardsRequested++;
    return Uint8List(0);
  }
}

Future<void> _pump(WidgetTester tester, Widget home) async {
  tester.view.physicalSize = const Size(420, 3000);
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

void main() {
  testWidgets('insights show searches, stock running out and interested people',
      (tester) async {
    await _pump(tester, SellerInsightsScreen(service: _FakeSeller()));

    expect(find.text('حذاء رياضي'), findsOneWidget);
    expect(find.text('عندك 2'), findsOneWidget);
    expect(find.text('ما عندك'), findsOneWidget);
    expect(find.text('شنتة جلد'), findsOneWidget);
    expect(find.text('7 مرة'), findsOneWidget);
    expect(find.text('بتخلص بعد 4 يوم تقريباً'), findsOneWidget);
    expect(find.text('خلصت'), findsOneWidget);
    expect(find.text('3 شخص مهتم'), findsOneWidget);
  });

  testWidgets('seller sends a discount to interested people', (tester) async {
    final seller = _FakeSeller();
    await _pump(tester, SellerInsightsScreen(service: seller));

    await tester.tap(find.byKey(const ValueKey('interested-discount-9')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('discount-percent-15')));
    await tester.tap(find.byKey(const ValueKey('discount-days-7')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('discount-send')));
    await tester.pumpAndSettle();

    expect(seller.discounts, [
      {'product': 9, 'percent': 15, 'days': 7}
    ]);
    expect(find.text('وصل الخصم لـ 3 زبون مهتم.'), findsOneWidget);
  });

  testWidgets('a refused discount shows the server message', (tester) async {
    await _pump(
        tester, SellerInsightsScreen(service: _FakeSeller(failDiscount: true)));

    await tester.tap(find.byKey(const ValueKey('interested-discount-9')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('discount-send')));
    await tester.pumpAndSettle();

    expect(
        find.text('بعتت خصم للمهتمين بهالمنتج من وقت قريب.'), findsOneWidget);
  });

  testWidgets('thank-you card sends the chosen coupon then opens the card',
      (tester) async {
    final seller = _FakeSeller();
    await _pump(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => printThankYouCard(context, seller, 7, 'TS-1'),
            child: const Text('open'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('thank-you-percent-20')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('thank-you-print')));
    await tester.pumpAndSettle();

    expect(seller.thankYouPercents, [20]);
    expect(seller.cardsRequested, 1);

    // إلغاء: ما بيبعت شي
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();
    expect(seller.thankYouPercents, [20]);
  });
}
