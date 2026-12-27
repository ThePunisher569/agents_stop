import 'package:field_journal/core/journal.dart';
import 'package:field_journal/core/theme.dart';
import 'package:field_journal/features/shops/dashboard.dart';
import 'package:field_journal/features/visit_form/visit_form.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fixture.dart';

void main() {
  Future<Journal> openForm(WidgetTester tester) async {
    final journal = (await tester.runAsync(fixture))!;
    addTearDown(journal.store.db.close);
    await tester.pumpWidget(
      MaterialApp(theme: journalTheme(), home: Dashboard(journal)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Resume'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log new visit'));
    await tester.pumpAndSettle();
    return journal;
  }

  testWidgets(
    'no partial notes or flickering save status during a typing burst',
    (tester) async {
      final journal = await openForm(tester);
      Future<String?> stored() =>
          tester.runAsync(() async => (await journal.store.draft(1)).note);
      final note = find.byType(TextField).last;
      for (final text in ['O', 'Or', 'Order']) {
        await tester.enterText(note, text);
        await tester.pump(const Duration(milliseconds: 400));
        expect(await stored(), isEmpty);
        expect(find.text('Saving draft…'), findsNothing);
        expect(find.text('Draft saved locally'), findsNothing);
      }
      await tester.pump(const Duration(milliseconds: 301));
      await tester.pump();
      expect(await stored(), 'Order');
      expect(find.text('Draft saved locally'), findsOneWidget);
      expect(find.bySemanticsLabel('Draft saved locally'), findsOneWidget);
      await tester.enterText(note, 'Order received');
      await tester.pump(const Duration(milliseconds: 300));
      expect(await stored(), 'Order');
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(await stored(), 'Order received');
      expect(find.text('Resume draft'), findsOneWidget);
      await tester.tap(find.text('Resume draft'));
      await tester.pumpAndSettle();
      expect(find.text('Order received'), findsOneWidget);
    },
  );

  testWidgets(
    'back before timeout and background both preserve the latest draft',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      final journal = await openForm(tester);
      final note = find.byType(TextField).last;
      await tester.enterText(note, 'App paused');
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      expect(
        (await tester.runAsync(() => journal.store.draft(1)))!.note,
        'App paused',
      );
      await tester.enterText(note, 'Back now');
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(VisitForm), findsNothing);
      expect(
        (await tester.runAsync(() => journal.store.draft(1)))!.note,
        'Back now',
      );
      expect(journal.shop(1).draft, isTrue);
    },
  );

  testWidgets('submitting before debounce commits the final note only once', (
    tester,
  ) async {
    final journal = await openForm(tester);
    await tester.tap(find.text('Owner Busy'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Final note');
    await tester.tap(find.text('Save visit'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    expect(journal.history(1).length, 2);
    expect(journal.history(1).first.note, 'Final note');
    expect(
      (await tester.runAsync(() => journal.store.draft(1)))!.empty,
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });
}
