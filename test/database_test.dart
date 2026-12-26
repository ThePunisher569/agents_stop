import 'dart:io';
import 'dart:typed_data';

import 'package:field_journal/core/database/journal_db.dart';
import 'package:field_journal/core/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fixture.dart';

void main() {
  test('draft, photo, check-in, unique key and restart recovery', () async {
    final directory = await Directory.systemTemp.createTemp('journal_test');
    final name = '${directory.path}/test.db';
    final journal = await fixture(name: name);
    var store = journal.store;
    addTearDown(() async {
      await store.db.close();
      await directory.delete(recursive: true);
    });
    final shop = journal.shop(1);
    final blob = Uint8List.fromList([1, 42, 255]);
    await store.writeDraft(1, Draft(outcome: outcomes.last, image: blob));
    await store.writeDraft(
      1,
      Draft(outcome: outcomes.last, note: 'Ready', image: blob),
      updateImage: false,
    );
    await store.db.close();
    store = await JournalDb.open(factory: databaseFactoryFfi, name: name);
    final loaded = await store.draft(1);
    expect(loaded.image, blob);
    expect(loaded.note, 'Ready');
    expect(loaded.outcome, outcomes.last);
    expect((await store.draft(2)).empty, true);
    final first = (await store.history(1)).single;
    await expectLater(
      store.submit(shop, loaded, uuid: first.uuid),
      throwsA(isA<DatabaseException>()),
    );
    expect((await store.draft(1)).empty, false);
    await store.submit(shop, loaded);
    expect((await store.draft(1)).empty, true);
    await store.claim(1, 'old');
    await store.db.update('visits', {'started_at': 0});
    await store.db.close();
    store = await JournalDb.open(factory: databaseFactoryFfi, name: name);
    final history = await store.history(1);
    expect(history.length, 2);
    expect(history.first.checkin, shop.checkedIn);
    expect(history.first.status, SyncState.saved);
    expect(await store.photo(history.first.uuid), blob);
    final shops = await store.shops(DateTime.now());
    expect(shops.first.pending, 2);
    expect(shops.first.today, true);
    expect(shops.last.today, false);
    expect(
      (await store.shops(DateTime.now().add(const Duration(days: 2))))
          .first
          .today,
      false,
    );
  });
}
