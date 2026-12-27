import 'dart:async';

import 'package:field_journal/core/models.dart';
import 'package:field_journal/core/theme.dart';
import 'package:field_journal/features/shop_detail/details.dart';
import 'package:field_journal/features/shops/dashboard.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fixture.dart';

void main() {
  testWidgets(
    'leaving during sync refreshes dashboard without a stale retry action',
    (tester) async {
      final response = Completer<int>();
      final journal = (await tester.runAsync(
        () => fixture(respond: (_) => response.future),
      ))!;
      addTearDown(journal.store.db.close);
      await tester.pumpWidget(
        MaterialApp(theme: journalTheme(), home: Dashboard(journal)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Resume'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sync visits (1)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(journal.shop(1).sync, SyncState.syncing);
      await tester.tap(find.byTooltip('Back to shops'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      response.complete(503);
      await tester.pumpAndSettle();
      expect(find.byType(Details), findsNothing);
      expect(journal.shop(1).sync, SyncState.failed);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.text('Failed'), findsOneWidget);
    },
  );

  testWidgets(
    'keyboard search, 422 correction and retry preserve the original row',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 900);
      addTearDown(tester.view.reset);
      final replies = [422, 200];
      final journal = (await tester.runAsync(
        () => fixture(respond: (_) async => replies.removeAt(0)),
      ))!;
      addTearDown(journal.store.db.close);
      final uuid = journal.history(1).single.uuid;
      await tester.pumpWidget(
        MaterialApp(theme: journalTheme(), home: Dashboard(journal)),
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.slash);
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus,
        isTrue,
      );
      await tester.enterText(find.byType(TextField), 'Market 1');
      await tester.pumpAndSettle();
      expect(find.text('Corner Market 2'), findsNothing);
      await tester.tap(find.text('Resume'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sync visits (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Failed 422'), findsOneWidget);
      await tester.tap(find.text('Edit & retry').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Corrected quantity');
      await tester.tap(find.text('Save & retry pending visits'));
      await tester.pumpAndSettle();
      final visit = journal.history(1).single;
      expect(visit.uuid, uuid);
      expect(visit.status, SyncState.synced);
      expect(visit.note, 'Corrected quantity');
      expect(find.text('Synced'), findsOneWidget);
      expect(journal.shop(1).pending, 0);
      expect(
        journal.pending,
        1,
      ); // The open check-in is synced from the dashboard.
    },
  );

  testWidgets(
    'Android recovery resumes the original check-in and commits the latest edit',
    (tester) async {
      final journal = (await tester.runAsync(fixture))!;
      addTearDown(journal.store.db.close);
      final stamp = journal.shop(1).checkedIn;
      await tester.runAsync(() async {
        await journal.store.writeDraft(
          1,
          const Draft(note: 'Before camera', outcome: 'Owner Busy'),
        );
        await journal.refresh(1);
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: journalTheme(),
          home: Dashboard(journal, restoredShopId: 1),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Details), findsOneWidget);
      expect(find.text('Before camera'), findsOneWidget);
      final note = find.byType(TextField).last;
      await tester.enterText(note, 'First edit');
      await tester.enterText(note, 'Final edit');
      await tester.tap(find.text('Save visit'));
      await tester.pumpAndSettle();
      expect(journal.history(1).length, 2);
      await tester.drag(find.byType(ListView).last, const Offset(0, -360));
      await tester.pumpAndSettle();
      expect(find.text('Final edit'), findsOneWidget);
      expect(journal.history(1).first.checkin, stamp);
      expect(journal.history(1).first.status, SyncState.saved);
      expect(journal.shop(1).draft, isFalse);
    },
  );

  testWidgets(
    'quick check-in goes to the next unvisited shop and does not count a visit',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      final journal = (await tester.runAsync(() => fixture(checkedIn: false)))!;
      addTearDown(journal.store.db.close);
      await tester.pumpWidget(
        MaterialApp(theme: journalTheme(), home: Dashboard(journal)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Check in'));
      await tester.pumpAndSettle();
      expect(journal.active, isNull);
      await tester.tap(find.byKey(const ValueKey('confirm-store')));
      await tester.pumpAndSettle();
      expect(journal.lastOpenedId, 2);
      expect(journal.today, 1);
      expect(find.text('No visits yet'), findsOneWidget);
      await tester.tap(find.text('Log new visit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save visit'));
      await tester.pumpAndSettle();
      expect(find.text('Choose a visit outcome to continue.'), findsOneWidget);
      expect(journal.history(2), isEmpty);
    },
  );
}
