import 'package:field_journal/core/database/store_operations.dart';
import 'package:field_journal/core/commerce.dart';
import 'package:field_journal/core/theme.dart';
import 'package:field_journal/features/shops/dashboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fixture.dart';

void main() {
  for (final width in [320, 1200]) {
    testWidgets(
      'confirm, resume, switch stores and pay in dark mode at $width px',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width.toDouble(), 820);
        addTearDown(tester.view.reset);
        final journal = (await tester.runAsync(
          () => fixture(checkedIn: false),
        ))!;
        addTearDown(journal.store.db.close);
        await tester.pumpWidget(
          ValueListenableBuilder<ThemeMode>(
            valueListenable: journal.appearance,
            builder: (context, mode, _) => MaterialApp(
              theme: journalTheme(),
              darkTheme: journalTheme(dark: true),
              themeMode: mode,
              home: Dashboard(journal),
            ),
          ),
        );
        await tester.pumpAndSettle();

        Future<void> tap(Finder finder) async {
          expect(finder, findsOneWidget);
          if (finder.hitTestable().evaluate().isEmpty) {
            await tester.ensureVisible(finder);
            await tester.pumpAndSettle();
          }
          await tester.tap(finder);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }

        Future<void> choose(String name) => tap(find.text(name));
        Future<void> keyed(String key) => tap(find.byKey(ValueKey(key)));
        await tap(find.byTooltip('Use dark mode'));
        expect(journal.appearance.value, ThemeMode.dark);
        await choose('Corner Market 1');
        expect(find.text('Check in?'), findsOneWidget);
        await choose('Cancel');
        expect(journal.active, isNull);
        await choose('Corner Market 1');
        await keyed('confirm-store');
        final original = journal.active!.sessionId;
        await choose('Check out');
        await choose('Cancel');
        expect(journal.active!.sessionId, original);
        await choose('Products');
        await keyed('add-rice');
        expect(journal.basket.total, 14500);
        await tap(find.byTooltip('Back to shops'));
        await choose('Resume');
        expect(journal.active!.sessionId, original);
        await tap(find.byTooltip('Back to shops'));
        await choose('Corner Market 2');
        expect(find.text('Switch stores?'), findsOneWidget);
        await choose('Cancel');
        expect(journal.active!.id, 1);
        await choose('Corner Market 2');
        await keyed('confirm-store');
        expect(journal.active!.id, 2);
        await choose('Products');
        await keyed('add-milk');
        expect(journal.basket.byStore.length, 2);
        await keyed('basket');
        await tap(find.byTooltip('Increase Basmati rice'));
        expect(journal.basket.total, 32200);
        await choose('Basket checkout');
        await choose('Cancel');
        expect(journal.basket.units, 3);
        await choose('Basket checkout');
        await choose('UPI');
        await choose('Confirm mock payment');
        expect(find.textContaining('Mock payment logged'), findsOneWidget);
        expect(find.textContaining('2 × Basmati rice'), findsOneWidget);
        expect(journal.basket, isEmpty);
        expect(journal.active!.id, 2);
        await choose('Done');
        await choose('Check out');
        await keyed('confirm-store');
        expect(journal.active, isNull);
        await keyed('basket');
        expect(find.text('Your basket is empty'), findsOneWidget);
        await choose('Payment log');
        expect(find.textContaining('UPI'), findsOneWidget);
        await choose('Done');
        await tap(find.byTooltip('Use light mode'));
        expect(journal.appearance.value, ThemeMode.light);
        final payments = await tester.runAsync(journal.store.receipts);
        expect(payments!.single.total, 32200);
      },
    );
  }
  testWidgets('short landscape screens can scroll to basket checkout', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(765, 320);
    addTearDown(tester.view.reset);
    final journal = (await tester.runAsync(fixture))!;
    addTearDown(journal.store.db.close);
    await tester.runAsync(
      () => journal.add(journal.active!, catalogs[1]!.first),
    );
    await tester.pumpWidget(
      MaterialApp(theme: journalTheme(), home: Dashboard(journal)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('basket')));
    await tester.pumpAndSettle();
    expect(find.text('Basmati rice'), findsOneWidget);
    await tester.ensureVisible(find.text('Basket checkout'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Basket checkout'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm basket checkout'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
