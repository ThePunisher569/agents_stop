import 'package:field_journal/core/database/journal_db.dart';
import 'package:field_journal/core/journal.dart';
import 'package:field_journal/core/models.dart';
import 'package:field_journal/core/network/sync_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<Journal> fixture({
  String name = inMemoryDatabasePath,
  OutcomeProvider? respond,
  bool checkedIn = true,
}) async {
  sqfliteFfiInit();
  final store = await JournalDb.open(
    factory: databaseFactoryFfiNoIsolate,
    name: name,
  );
  final journal = Journal(store, respond: respond ?? (_) async => 200);
  for (final id in [1, 2]) {
    await store.db.insert('shops', {
      'id': id,
      'name': 'Corner Market $id',
      'area': 'West Park',
      'address': '7 Main Street',
      'distance_label': '${id * 50} m',
      'distance_meters': id * 50,
      'owner_name': 'Sam',
    });
  }
  // The fixture shops and their owners are preloaded reference data.
  await store.db.delete('sync_records');
  await journal.checkIn(1);
  await store.submit(
    journal.shop(1),
    const Draft(outcome: 'Order Placed', note: 'Test visit'),
  );
  await journal.refresh(1);
  if (!checkedIn) await journal.checkOut(journal.shop(1));
  return journal;
}

// Reconstruct the old schema from a disposable test database.
Future<void> removeSyncSchema(JournalDb store) async {
  final db = store.db;
  final triggers = await db.rawQuery(
    "SELECT name FROM sqlite_master WHERE type='trigger'",
  );
  for (final row in triggers) {
    await db.execute("DROP TRIGGER ${row['name']}");
  }
  await db.execute('ALTER TABLE visits DROP COLUMN agent_id');
  await db.execute('ALTER TABLE store_sessions DROP COLUMN agent_id');
  for (final table in ['staff', 'agents', 'sync_records']) {
    await db.execute('DROP TABLE $table');
  }
}
