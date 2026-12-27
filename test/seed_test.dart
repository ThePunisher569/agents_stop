import 'package:field_journal/core/commerce.dart';
import 'package:field_journal/core/database/store_operations.dart';
import 'package:field_journal/core/database/journal_db.dart';
import 'package:field_journal/core/models.dart';
import 'package:field_journal/core/seed/mock_data_seeder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('first boot, relaunch with user data, and confirmed reset', () async {
    sqfliteFfiInit();
    final store = await JournalDb.open(
      factory: databaseFactoryFfi,
      name: inMemoryDatabasePath,
    );
    addTearDown(store.db.close);
    final seed = MockDataSeeder(store);
    final now = DateTime(2026, 12, 26, 8, 10);
    await seed.seed(clock: now);
    final shops = await store.shops(now);
    expect(shops.length, 7);
    expect(shops.where((s) => s.today).length, 3);
    expect(shops.where((s) => s.pending > 0).length, 2);
    expect(shops.take(3).map((s) => s.sync), [
      SyncState.synced,
      SyncState.saved,
      SyncState.failed,
    ]);
    final initial = await store.history(1);
    expect(initial.length, 2);
    expect(await store.photo(initial.first.uuid), isNotEmpty);
    const draft = Draft(note: 'Keep me', outcome: 'Owner Busy');
    await store.checkIn(1, now);
    await store.submit((await store.shops(now)).first, draft);
    await store.writeDraft(2, draft);
    await seed.seed(clock: now);
    expect((await store.history(1)).length, 3);
    expect((await store.draft(2)).note, 'Keep me');
    expect((await store.db.query('visits')).length, 5);
    final first = (await store.shops(now)).first;
    await store.addProduct(first, 'rice');
    await store.pay(await store.basketLines(), PaymentMethod.card);
    await store.addProduct(first, 'tea');
    await seed.seed(clock: now, reset: true);
    expect(
      (await store.shops(now)).every((shop) => shop.sessionId == null),
      isTrue,
    );
    expect(await store.basketLines(), isEmpty);
    expect(await store.receipts(), isEmpty);
    expect((await store.db.query('visits')).length, 4);
    expect((await store.draft(2)).empty, true);
    expect((await store.attempts(1)).length, 2);
  });
}
