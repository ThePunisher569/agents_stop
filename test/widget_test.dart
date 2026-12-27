import 'package:field_journal/core/theme.dart';
import 'package:field_journal/features/shops/dashboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fixture.dart';

void main() {
  for (final width in [320, 390, 820, 1200]) {
    testWidgets('Dashboard and check-in at $width px', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width.toDouble(), 840);
      addTearDown(tester.view.reset);
      final journal = (await tester.runAsync(() => fixture(checkedIn: false)))!;
      addTearDown(journal.store.db.close);
      await tester.pumpWidget(
        MaterialApp(theme: journalTheme(), home: Dashboard(journal)),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(ListView),
          matching: find.text('Corner Market 2'),
        ),
        findsOneWidget,
      );
      expect(
        find.text('Check in'),
        width <= 650 ? findsOneWidget : findsNothing,
      );
      await tester.tap(find.text('Pending sync'));
      await tester.pumpAndSettle();
      expect(find.text('Corner Market 2'), findsNothing);
      expect(find.text('Check in'), findsNothing);
      await tester.tap(
        width < 480 ? find.byTooltip('Online') : find.text('Online'),
      );
      await tester.pumpAndSettle();
      expect(journal.sync.online, false);
      await tester.enterText(find.byType(TextField), 'zzzz');
      await tester.pumpAndSettle();
      expect(find.text('No matching shops'), findsOneWidget);
      await tester.tap(find.text('Show all nearby shops'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Corner Market 1'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('confirm-store')));
      await tester.pumpAndSettle();
      expect(find.text('Visit history'), findsOneWidget);
      if (find.text('Test visit').evaluate().isEmpty) {
        await tester.drag(find.byType(ListView).last, const Offset(0, -450));
        await tester.pumpAndSettle();
      }
      expect(find.text('Test visit'), findsOneWidget);
      await tester.tap(find.text('Log new visit'));
      await tester.pumpAndSettle();
      expect(find.text('Owner Busy'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
