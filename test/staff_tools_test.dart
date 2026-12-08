import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trendsham/l10n/app_localizations.dart';
import 'package:trendsham/screens/staff/staff_guide_screen.dart';
import 'package:trendsham/screens/staff/staff_replies_screen.dart';
import 'package:trendsham/screens/staff/staff_search_screen.dart';
import 'package:trendsham/screens/staff/staff_tools_card.dart';
import 'package:trendsham/screens/staff/staff_work_screen.dart';
import 'package:trendsham/services/api_exception.dart';
import 'package:trendsham/services/staff_service.dart';

/// أدوات الفريق بالتطبيق: نفس بيانات وخطوات صفحات الموقع تحت /staff.
class _FakeStaff extends StaffService {
  _FakeStaff({this.canEdit = false, this.claimFails = false});

  final bool canEdit;
  final bool claimFails;
  final List<String> calls = [];

  @override
  Future<StaffWork> work() async => StaffWork(tasks: [
        StaffTask(
            type: 'chat',
            id: 3,
            title: 'زبون طلب يحكي مع موظف',
            subtitle: 'ليلى',
            since: DateTime(2026, 12, 8, 10)),
        const StaffTask(
            type: 'order',
            id: 9,
            title: 'طلب متأخر',
            subtitle: 'طلب TS-9',
            claimedBy: 'رنا'),
      ], notes: const [
        ShiftNoteItem(name: 'سامر', mine: false, pending: 'طلب 55 ناطر'),
      ]);

  @override
  Future<String> claim(String type, int id) async {
    calls.add('claim $type $id');
    if (claimFails) throw const ApiException('استلمها رنا قبلك.');
    return 'استلمتها. ما حدا غيرك رح يشتغل عليها.';
  }

  @override
  Future<String> addShiftNote({String? done, String? pending}) async {
    calls.add('note $done|$pending');
    return 'انحفظت ملاحظة التسليم. اللي بعدك رح يشوفها.';
  }

  @override
  Future<List<StaffSearchResult>> search(String query) async {
    calls.add('search $query');
    return const [
      StaffSearchResult(
          type: 'order', id: 9, title: 'طلب TS-9', subtitle: 'ليلى'),
    ];
  }

  @override
  Future<List<StaffReplyItem>> replies({int? chatId, int? supportId}) async {
    calls.add('replies $chatId $supportId');
    return const [
      StaffReplyItem(
          id: 1, title: 'مدة التوصيل', body: 'أهلاً ليلى، التوصيل يومين.'),
    ];
  }

  @override
  Future<StaffGuide> guide() async => StaffGuide(
        items: const [
          StaffGuideItem(
              id: 1,
              title: 'طلب متأخر',
              section: 'orders',
              steps: ['افتح الطلبات المتأخرة.', 'تواصل مع البائع.']),
        ],
        sections: const {'orders': 'الطلبات'},
        canEdit: canEdit,
      );
}

Future<void> _pump(WidgetTester tester, Widget home) async {
  tester.view.physicalSize = const Size(420, 2400);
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
  testWidgets('work list shows tasks, who took them, and the handover note',
      (tester) async {
    final staff = _FakeStaff();
    final opened = <String>[];
    await _pump(
        tester,
        StaffWorkScreen(
            service: staff,
            employeeMode: true,
            opener: (context, type, id) async => opened.add('$type $id')));

    expect(find.text('لسا معلّق: طلب 55 ناطر'), findsOneWidget);
    expect(find.text('مع رنا'), findsOneWidget);
    expect(find.byKey(const ValueKey('claim-order-9')), findsNothing);
    expect(find.byKey(const ValueKey('release-order-9')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('claim-chat-3')));
    await tester.pumpAndSettle();
    expect(staff.calls, contains('claim chat 3'));
    expect(find.text('استلمتها. ما حدا غيرك رح يشتغل عليها.'), findsOneWidget);

    await tester.tap(find.text('طلب متأخر'));
    await tester.pumpAndSettle();
    expect(opened, ['order 9']);
  });

  testWidgets('a refused claim shows who took it first', (tester) async {
    await _pump(tester, StaffWorkScreen(service: _FakeStaff(claimFails: true)));
    await tester.tap(find.byKey(const ValueKey('claim-chat-3')));
    await tester.pumpAndSettle();
    expect(find.text('استلمها رنا قبلك.'), findsOneWidget);
  });

  testWidgets('the shift note is sent from the work screen', (tester) async {
    final staff = _FakeStaff();
    await _pump(tester, StaffWorkScreen(service: staff));

    await tester.tap(find.byKey(const ValueKey('write-shift-note')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('note-pending')), 'زبون ناطر رد');
    await tester.tap(find.byKey(const ValueKey('note-save')));
    await tester.pumpAndSettle();

    expect(staff.calls, contains('note |زبون ناطر رد'));
  });

  testWidgets('quick search finds an order and opens it', (tester) async {
    final staff = _FakeStaff();
    final opened = <String>[];
    await _pump(
        tester,
        StaffSearchScreen(
            service: staff,
            opener: (context, type, id) async => opened.add('$type $id')));

    await tester.enterText(
        find.byKey(const ValueKey('staff-search-field')), 'TS-9');
    await tester.tap(find.byKey(const ValueKey('staff-search-go')));
    await tester.pumpAndSettle();
    expect(staff.calls, contains('search TS-9'));

    await tester.tap(find.byKey(const ValueKey('result-order-9')));
    await tester.pumpAndSettle();
    expect(opened, ['order 9']);
  });

  testWidgets('a ready reply fills the message box with the name',
      (tester) async {
    final staff = _FakeStaff();
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await _pump(
        tester,
        Scaffold(
            body: StaffReplyButton(
                controller: controller, chatId: 3, service: staff)));

    await tester.tap(find.byKey(const ValueKey('staff-reply-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pick-reply-1')));
    await tester.pumpAndSettle();

    expect(staff.calls, contains('replies 3 null'));
    expect(controller.text, 'أهلاً ليلى، التوصيل يومين.');
  });

  testWidgets('everyone reads the guide, only the admin can add',
      (tester) async {
    await _pump(tester, StaffGuideScreen(service: _FakeStaff()));
    expect(find.byKey(const ValueKey('add-guide')), findsNothing);
    await tester.tap(find.text('طلب متأخر'));
    await tester.pumpAndSettle();
    expect(find.text('2. تواصل مع البائع.'), findsOneWidget);
    expect(find.byKey(const ValueKey('edit-guide-1')), findsNothing);

    await _pump(
        tester,
        StaffGuideScreen(
            key: const ValueKey('admin-guide'),
            service: _FakeStaff(canEdit: true)));
    expect(find.byKey(const ValueKey('add-guide')), findsOneWidget);
  });

  testWidgets('the home card shows a colleague handover note first',
      (tester) async {
    await _pump(
        tester,
        Scaffold(
            body: ListView(children: [StaffToolsCard(service: _FakeStaff())])));
    expect(find.byKey(const ValueKey('handover-alert')), findsOneWidget);
    expect(find.text('ملاحظة تسليم من سامر'), findsOneWidget);
    expect(find.text('شغلي اليوم (2)'), findsOneWidget);
  });
}
