import 'dart:async';
import 'dart:io';

import 'package:field_journal/core/commerce.dart';
import 'package:field_journal/core/database/journal_db.dart';
import 'package:field_journal/core/database/store_operations.dart';
import 'package:field_journal/core/models.dart';
import 'package:field_journal/core/network/sync_service.dart';
import 'package:field_journal/core/theme.dart';
import 'package:field_journal/features/shops/dashboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fixture.dart';

void main() {
  test(
    'sync all captures all local entities and retries only the failed store',
    () async {
      final sent = <List<String>>[];
      var fail = true;
      final journal = await fixture(
        respond: (ids) async {
          sent.add(ids);
          return fail && ids.contains('staff:assistant') ? 503 : 200;
        },
      );
      final db = journal.store;
      addTearDown(db.db.close);
      final original = journal.active!;
      await journal.add(original, catalogs[1]!.first);
      await journal.pay(journal.basket, PaymentMethod.cash);
      await journal.checkIn(2, replacing: original.sessionId);
      await db.submit(
        journal.active!,
        const Draft(outcome: 'Order Placed', note: 'Second store'),
      );
      await db.writeDraft(1, const Draft(note: 'Still a draft'));
      await db.db.update('shops', {
        'address': 'New address',
        'owner_name': 'New owner',
      }, where: 'id=1');
      await db.db.update('agents', {'name': 'Agent A'}, where: 'id=1');
      await db.db.insert('agents', {'id': 2, 'name': 'Agent B'});
      await db.db.insert('staff', {
        'id': 'assistant',
        'shop_id': 2,
        'name': 'Alex',
      });
      await journal.add(journal.active!, catalogs[2]!.first);
      final total = journal.pending;
      final report = await journal.syncAll();
      expect(report.groups.keys, unorderedEquals([1, 2, null]));
      expect(report.succeeded + report.failed, total);
      expect(report.failed, 4);
      expect(journal.pending, 4);
      expect(journal.history(1).single.status, SyncState.synced);
      expect(journal.history(2).single.status, SyncState.failed);
      expect(journal.history(2).single.code, 503);
      expect((await db.attempts(2)).single['quantity'], 4);
      expect(
        sent.expand((ids) => ids),
        unorderedEquals([
          journal.history(1).single.uuid,
          journal.history(2).single.uuid,
          'session:${original.sessionId}',
          'session:${journal.active!.sessionId}',
          'agent:1',
          'agent:2',
          'store:1',
          'staff:owner-1',
          'staff:assistant',
          'delete:basket:1:rice',
          'basket:2:milk',
          'payment:1',
        ]),
      );
      expect((await db.draft(1)).note, 'Still a draft');
      expect(journal.basket.single.product.sku, 'milk');
      expect((await db.receipts()).single.total, 14500);
      final rejected = sent.singleWhere(
        (ids) => ids.contains('staff:assistant'),
      );
      sent.clear();
      fail = false;
      expect((await journal.syncAll()).succeeded, 4);
      expect(sent.single, rejected);
      expect(journal.pending, 0);
      expect(journal.history(2).single.retries, 1);
      expect((await journal.syncAll()).result, SyncResult.empty);
      expect(sent.length, 1);
      expect(journal.active!.id, 2);
    },
  );

  test(
    'edits made during a batch survive and duplicate sync is blocked',
    () async {
      final started = Completer<void>();
      final reply = Completer<int>();
      final journal = await fixture(
        respond: (ids) {
          started.complete();
          return reply.future;
        },
      );
      final db = journal.store;
      addTearDown(db.db.close);
      await journal.add(journal.active!, catalogs[1]!.first);
      final future = journal.syncAll();
      await started.future;
      expect(journal.hasSyncingRecords, isTrue);
      expect((await journal.syncAll()).result, SyncResult.busy);
      expect((await journal.sync.sync(1)).result, SyncResult.busy);
      expect((await SyncService(db).syncAll()).result, SyncResult.empty);
      await journal.updateLine(journal.basket.single, 2);
      await db.submit(journal.active!, const Draft(outcome: 'Owner Busy'));
      await journal.checkOut(journal.active!);
      reply.complete(200);
      expect((await future).succeeded, 1);
      expect(journal.pending, 3);
      expect(journal.history(1).first.status, SyncState.saved);
      expect(journal.basket.single.quantity, 2);
      expect(journal.active, isNull);
      final pending = await db.db.query(
        'sync_records',
        where: "sync_status='saved_offline'",
      );
      expect(pending.length, 2);
      expect(pending.every((entry) => entry['batch'] == null), isTrue);
    },
  );

  test(
    'no signal and interrupted retries preserve previous failure information',
    () async {
      final journal = await fixture(respond: (_) async => 422);
      final db = journal.store;
      addTearDown(db.db.close);
      await journal.syncAll();
      journal.toggle();
      expect((await journal.syncAll()).result, SyncResult.offline);
      expect(journal.pending, 2);
      final started = Completer<void>();
      final reply = Completer<int>();
      final service = SyncService(
        db,
        respond: (ids) {
          started.complete();
          return reply.future;
        },
      );
      final future = service.syncAll();
      await started.future;
      service.online = false;
      expect((await future).interrupted, 2);
      reply.complete(200);
      final session = (await db.db.query('sync_records')).single;
      expect(session['last_http_code'], 422);
      expect(session['retry_count'], 1);
      expect(session['sync_status'], 'failed');
      expect((await db.history(1)).single.status, SyncState.failed);
      await db.claimPending('expired');
      await db.db.update('sync_records', {'started_at': 0});
      await db.db.update('visits', {'started_at': 0});
      expect(await db.recoverInterrupted(), 2);
      expect(
        (await db.db.query('sync_records')).single['sync_status'],
        'failed',
      );
    },
  );

  test(
    'v2 upgrade queues existing sessions, payments and current basket',
    () async {
      final dir = await Directory.systemTemp.createTemp('journal_v2');
      final name = '${dir.path}/before.db';
      final journal = await fixture(name: name);
      var db = journal.store;
      addTearDown(() async {
        await db.db.close();
        await dir.delete(recursive: true);
      });
      await journal.add(journal.active!, catalogs[1]!.first);
      await journal.pay(journal.basket, PaymentMethod.card);
      await journal.add(journal.active!, catalogs[1]!.last);
      await removeSyncSchema(db);
      await db.db.setVersion(2);
      await db.db.close();
      db = await JournalDb.open(
        factory: databaseFactoryFfiNoIsolate,
        name: name,
      );
      final report = await SyncService(db, respond: (_) async => 200).syncAll();
      expect(report.succeeded, 4);
      expect((await db.shops(DateTime.now())).first.totalPending, 0);
      expect((await db.basketLines()).single.product.sku, 'cookies');
      expect((await db.receipts()).single.method, 'Card');
      expect((await db.db.query('staff')).length, 2);
    },
  );

  testWidgets(
    'no signal preserves pending changes and blocks duplicate requests during retry',
    (tester) async {
      final reply = Completer<int>();
      int sent = 0;
      final journal = (await tester.runAsync(
        () => fixture(
          respond: (ids) {
            sent++;
            return reply.future;
          },
        ),
      ))!;
      addTearDown(journal.store.db.close);
      journal.toggle();
      await tester.pumpWidget(
        MaterialApp(theme: journalTheme(), home: Dashboard(journal)),
      );
      await tester.pumpAndSettle();
      final button = find.byKey(const ValueKey('sync-all'));
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Changes are safe on this device'),
        findsOneWidget,
      );
      expect(sent, 0);
      expect(journal.pending, 2);
      journal.toggle();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Syncing…'), findsOneWidget);
      await tester.tap(button);
      await tester.pump();
      expect(sent, 1);
      reply.complete(200);
      await tester.pumpAndSettle();
      expect(find.text('Demo sync complete · 2 synced'), findsOneWidget);
      expect(journal.pending, 0);
    },
  );

  for (final width in [320, 1200]) {
    testWidgets(
      'dashboard sync ignores filters and retries partial failures at $width px',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width.toDouble(), 820);
        addTearDown(tester.view.reset);
        final responses = [200, 500, 200];
        final journal = (await tester.runAsync(() async {
          final j = await fixture(respond: (_) async => responses.removeAt(0));
          await j.checkIn(2, replacing: j.active!.sessionId);
          return j;
        }))!;
        addTearDown(journal.store.db.close);
        await tester.pumpWidget(
          MaterialApp(theme: journalTheme(), home: Dashboard(journal)),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Market 1');
        await tester.pumpAndSettle();
        await tester.tap(find.text('3 pending sync'));
        await tester.pumpAndSettle();
        expect(find.text('Sync results'), findsOneWidget);
        expect(find.text('HTTP 500'), findsOneWidget);
        expect(find.text('2 synced  ·  1 failed'), findsOneWidget);
        expect(journal.pending, 1);
        await tester.tap(find.text('Retry pending'));
        await tester.pumpAndSettle();
        expect(find.text('0 pending sync'), findsOneWidget);
        expect(journal.pending, 0);
        expect(responses, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
