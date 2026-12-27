import 'dart:io';

import 'package:field_journal/core/commerce.dart';
import 'package:field_journal/core/database/journal_db.dart';
import 'package:field_journal/core/database/store_operations.dart';
import 'package:field_journal/core/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fixture.dart';

void main() {
  test(
    'resume is idempotent, switching requires the original active session',
    () async {
      final journal = await fixture();
      final db = journal.store;
      addTearDown(db.db.close);
      final old = journal.active!;
      const draft = Draft(note: 'Keep this draft', outcome: 'Owner Busy');
      await db.writeDraft(old.id, draft);
      await journal.checkIn(1);
      expect(journal.active!.sessionId, old.sessionId);
      expect(journal.active!.checkedIn, old.checkedIn);
      await expectLater(journal.checkIn(2), throwsA(isA<StaleSession>()));
      expect(journal.active!.id, 1);
      await journal.checkIn(2, replacing: old.sessionId);
      expect(
        journal.shops.where((shop) => shop.checkedIn != null).single.id,
        2,
      );
      await expectLater(journal.checkOut(old), throwsA(isA<StaleSession>()));
      await expectLater(db.submit(old, draft), throwsA(isA<StaleSession>()));
      await expectLater(
        db.addProduct(old, 'tea'),
        throwsA(isA<StaleSession>()),
      );
      expect(journal.active!.id, 2);
      await journal.checkOut(journal.active!);
      expect(journal.active, isNull);
      await journal.checkIn(1);
      expect(journal.active!.sessionId, isNot(old.sessionId));
      expect((await db.draft(1)).note, draft.note);
      expect(journal.history(1).single.note, 'Test visit');
      await expectLater(journal.checkOut(old), throwsA(isA<StaleSession>()));
      expect(
        (await db.db.query(
          'store_sessions',
          where: 'ended_at IS NOT NULL',
        )).length,
        2,
      );
    },
  );

  test('cross-store basket revisions protect quantities and prevent stale or duplicate payments', () async {
    final journal = await fixture();
    final db = journal.store;
    addTearDown(db.db.close);
    await journal.add(journal.active!, catalogs[1]![1]);
    final first = journal.basket.single;
    await journal.add(journal.active!, first.product);
    expect(journal.basket.single.quantity, 2);
    await expectLater(
      journal.updateLine(first, 0),
      throwsA(isA<BasketChanged>()),
    );
    await journal.checkIn(2, replacing: journal.active!.sessionId);
    await journal.add(journal.active!, catalogs[2]![2]);
    await journal.add(journal.active!, catalogs[2]!.first);
    await journal.checkOut(journal.active!);
    await journal.updateLine(journal.line(2, 'milk')!, 0);
    final review = journal.basket;
    expect(review.byStore.length, 2);
    expect(review.units, 3);
    expect(review.total, 30800);
    await journal.updateLine(journal.line(1, 'tea')!, 3);
    await expectLater(
      journal.pay(review, PaymentMethod.cash),
      throwsA(isA<BasketChanged>()),
    );
    expect(await db.receipts(), isEmpty);
    final updated = journal.basket;
    expect(updated.total, 42800);
    final receipt = await journal.pay(updated, PaymentMethod.upi);
    expect(receipt.total, 42800);
    expect(journal.basket, isEmpty);
    await expectLater(
      journal.pay(updated, PaymentMethod.card),
      throwsA(isA<BasketChanged>()),
    );
    final log = (await db.receipts()).single;
    expect(log.method, 'UPI');
    expect(log.lines.units, 4);
    expect(log.lines.map((item) => item.product.name), [
      'Assam tea',
      'Masala tea',
    ]);
    expect(log.total, log.lines.total);
    expect(journal.updatingBasket, isFalse);
  });

  test(
    'a failed receipt insert leaves the entire basket available to retry',
    () async {
      final journal = await fixture();
      final db = journal.store;
      addTearDown(db.db.close);
      await journal.add(journal.active!, catalogs[1]!.first);
      await db.db.execute(
        "CREATE TRIGGER fail_payment BEFORE INSERT ON payments BEGIN SELECT RAISE(ABORT, 'test'); END",
      );
      await expectLater(
        journal.pay(journal.basket, PaymentMethod.cash),
        throwsA(isA<DatabaseException>()),
      );
      expect(journal.basket.total, 14500);
      expect(await db.receipts(), isEmpty);
      expect(journal.updatingBasket, isFalse);
    },
  );

  test(
    'sessions, preferences, paid receipts and a new basket survive restart',
    () async {
      final dir = await Directory.systemTemp.createTemp('field_journal');
      final name = '${dir.path}/restart.db';
      final journal = await fixture(name: name);
      var store = journal.store;
      addTearDown(() async {
        await store.db.close();
        await dir.delete(recursive: true);
      });
      await journal.setTheme(ThemeMode.dark);
      final shop = journal.active!;
      await journal.add(shop, catalogs[1]!.first);
      await journal.pay(journal.basket, PaymentMethod.cash);
      await journal.add(shop, catalogs[1]!.last);
      await store.db.close();
      store = await JournalDb.open(
        factory: databaseFactoryFfiNoIsolate,
        name: name,
      );
      expect(
        (await store.shops(DateTime.now())).first.sessionId,
        shop.sessionId,
      );
      expect(await store.themeName(), 'dark');
      expect((await store.receipts()).single.total, 14500);
      expect((await store.basketLines()).single.product.sku, 'cookies');
    },
  );
  for (final camera in [false, true]) {
    test(
      'v1 migration preserves history and drafts, interrupted camera = $camera',
      () async {
        final dir = await Directory.systemTemp.createTemp('field_journal');
        final name = '${dir.path}/upgrade.db';
        final journal = await fixture(name: name);
        var store = journal.store;
        addTearDown(() async {
          await store.db.close();
          await dir.delete(recursive: true);
        });
        await store.writeDraft(1, const Draft(note: 'before upgrade'));
        if (camera) await store.markPicker(1);
        await removeSyncSchema(store);
        for (final table in [
          'store_sessions',
          'basket',
          'payments',
          'preferences',
        ]) {
          await store.db.execute('DROP TABLE $table');
        }
        await store.db.setVersion(1);
        await store.db.close();
        store = await JournalDb.open(
          factory: databaseFactoryFfiNoIsolate,
          name: name,
        );
        final active = (await store.shops(DateTime.now()))
            .where((s) => s.sessionId != null);
        expect(active.length, camera ? 1 : 0);
        if (camera) expect(active.single.checkedIn, journal.active!.checkedIn);
        expect((await store.history(1)).single.note, 'Test visit');
        expect((await store.draft(1)).note, 'before upgrade');
        expect(await store.basketLines(), isEmpty);
      },
    );
  }
}
