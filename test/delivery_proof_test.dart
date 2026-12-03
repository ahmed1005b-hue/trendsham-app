import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:trendsham/l10n/app_localizations.dart';
import 'package:trendsham/models/order.dart';
import 'package:trendsham/models/seller_parcel.dart';
import 'package:trendsham/widgets/delivery_proof_view.dart';

/// إثبات التسليم: رمز الاستلام للزبون، ونافذة البائع (رمز أو صورة).
Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(MaterialApp(
    locale: const Locale('ar'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: Scaffold(body: child),
  ));
  await tester.pump();
}

void main() {
  test('the parcel reads the delivery code and the proof', () {
    final shipment = Shipment.fromJson({
      'id': 1,
      'status': 'shipped',
      'delivery_code': '4821',
    });
    expect(shipment.deliveryCode, '4821');

    final delivered = Shipment.fromJson({
      'id': 2,
      'status': 'delivered',
      'delivery_proof': {
        'method': 'photo',
        'label': 'صورة الطرد عند التسليم',
        'photo_url': 'http://x/p.jpg',
        'at': '2026-12-03T10:00:00+03:00',
      },
    });
    expect(delivered.deliveryProof?.method, 'photo');
    expect(delivered.deliveryProof?.photoUrl, 'http://x/p.jpg');

    final parcel = SellerParcel.fromJson({
      'status': 'delivered',
      'delivery_proof': {'method': 'code', 'label': 'أعطى الزبون رمز الاستلام'},
    });
    expect(parcel.deliveryProof?.method, 'code');
  });

  testWidgets('the customer sees the code to give at delivery', (tester) async {
    await _pump(tester, const DeliveryCodeBox(code: '4821'));
    expect(find.text('4821'), findsOneWidget);
    expect(find.text('اعطِه لمن يسلّمك الطرد، وبس لما تستلمه بإيدك.'),
        findsOneWidget);
  });

  testWidgets('the seller confirms only with a 4-digit code or a photo',
      (tester) async {
    DeliveryProofInput? result;
    var asked = false;
    await _pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            asked = true;
            result = await askDeliveryProof(context,
                takePhoto: () async => XFile('parcel.jpg'));
          },
          child: const Text('open'),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(asked, isTrue);

    FilledButton confirm() => tester
        .widget<FilledButton>(find.byKey(const Key('delivery-proof-confirm')));
    expect(confirm().onPressed, isNull);

    await tester.enterText(find.byKey(const Key('delivery-code-input')), '48');
    await tester.pump();
    expect(confirm().onPressed, isNull);

    await tester.enterText(
        find.byKey(const Key('delivery-code-input')), '4821');
    await tester.pump();
    await tester.tap(find.byKey(const Key('delivery-proof-confirm')));
    await tester.pumpAndSettle();
    expect(result?.code, '4821');
    expect(result?.photo, isNull);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delivery-photo-button')));
    await tester.pumpAndSettle();
    expect(find.text('تم تصوير الطرد'), findsOneWidget);
    await tester.tap(find.byKey(const Key('delivery-proof-confirm')));
    await tester.pumpAndSettle();
    expect(result?.photo?.path, 'parcel.jpg');
    expect(result?.code, isNull);
  });
}
