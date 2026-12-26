import 'package:field_journal/core/database/journal_db.dart';
import 'package:field_journal/core/journal.dart';
import 'package:field_journal/core/models.dart';
import 'package:field_journal/core/network/sync_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<Journal> fixture({
  String name = inMemoryDatabasePath,
  OutcomeProvider? respond,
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
    await journal.checkIn(id);
  }
  await store.submit(
    journal.shop(1),
    const Draft(outcome: 'Order Placed', note: 'Test visit'),
  );
  await journal.refresh(1);
  return journal;
}
