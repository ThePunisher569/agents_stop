import 'dart:typed_data';

import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../models.dart';
import 'factory.dart' if (dart.library.js_interop) 'factory_web.dart';

class JournalDb {
  JournalDb._(this.db);
  final Database db;

  static Future<JournalDb> open({
    DatabaseFactory? factory,
    String name = 'field_journal.db',
  }) async {
    final db = await (factory ?? factoryForPlatform).openDatabase(
      name,
      options: OpenDatabaseOptions(
        version: 1,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          await db.execute(
            '''CREATE TABLE shops(
          id INTEGER PRIMARY KEY, name TEXT NOT NULL, area TEXT NOT NULL,
          distance_meters INTEGER NOT NULL, distance_label TEXT NOT NULL,
          owner_name TEXT NOT NULL, address TEXT NOT NULL, last_checkin_at INTEGER)''',
          );
          await db.execute('''CREATE TABLE visits(
          id INTEGER PRIMARY KEY, client_uuid TEXT UNIQUE NOT NULL,
          shop_id INTEGER NOT NULL REFERENCES shops(id) ON DELETE CASCADE,
          shop_name TEXT NOT NULL, outcome TEXT NOT NULL, note TEXT NOT NULL,
          image_data BLOB, checkin_at INTEGER NOT NULL, visited_at INTEGER NOT NULL,
          sync_status TEXT NOT NULL CHECK(sync_status IN ('saved_offline','syncing','synced','failed')),
          last_http_code INTEGER, retry_count INTEGER NOT NULL DEFAULT 0, synced_at INTEGER,
          batch TEXT, started_at INTEGER)''');
          await db.execute(
            'CREATE INDEX by_shop ON visits(shop_id, visited_at DESC, id DESC)',
          );
          await db.execute(
            '''CREATE TABLE visit_drafts(
          shop_id INTEGER PRIMARY KEY REFERENCES shops(id) ON DELETE CASCADE,
          outcome TEXT, note TEXT NOT NULL, image_data BLOB, updated_at INTEGER NOT NULL)''',
          );
          await db.execute(
            '''CREATE TABLE attempts(id INTEGER PRIMARY KEY,
          shop_id INTEGER NOT NULL REFERENCES shops(id) ON DELETE CASCADE,
          at INTEGER NOT NULL, code INTEGER, latency INTEGER NOT NULL, quantity INTEGER NOT NULL)''',
          );
          await db.execute('''CREATE TABLE capture(id INTEGER PRIMARY KEY, shop_id INTEGER NOT NULL
          REFERENCES shops(id) ON DELETE CASCADE)''');
        },
      ),
    );
    final result = JournalDb._(db);
    await result.recoverInterrupted();
    return result;
  }

  // A short lease avoids stealing a live batch from another browser tab.
  Future<int> recoverInterrupted() => db.rawUpdate(
    """
    UPDATE visits SET sync_status = CASE WHEN retry_count > 0 THEN 'failed' ELSE 'saved_offline' END,
      batch = NULL, started_at = NULL
    WHERE sync_status = 'syncing' AND (started_at IS NULL OR started_at < ?)""",
    [DateTime.now().millisecondsSinceEpoch - 15000],
  );

  Future<List<Shop>> shops(DateTime now) async {
    final rows = await db.rawQuery(
      '''
      SELECT s.*, d.shop_id IS NOT NULL draft, MAX(v.visited_at) last_visit,
      MAX(CASE WHEN v.visited_at >= ? AND v.visited_at < ? THEN 1 ELSE 0 END) today,
      SUM(CASE WHEN v.sync_status <> 'synced' THEN 1 ELSE 0 END) pending,
      MAX(CASE v.sync_status WHEN 'syncing' THEN 4 WHEN 'failed' THEN 3
        WHEN 'saved_offline' THEN 2 WHEN 'synced' THEN 1 ELSE 0 END) priority
      FROM shops s LEFT JOIN visits v ON s.id = v.shop_id
      LEFT JOIN visit_drafts d ON d.shop_id = s.id
      GROUP BY s.id ORDER BY s.distance_meters, s.id''',
      [
        DateTime(now.year, now.month, now.day).millisecondsSinceEpoch,
        DateTime(now.year, now.month, now.day + 1).millisecondsSinceEpoch,
      ],
    );
    return rows.map(Shop.new).toList();
  }

  Future<void> checkIn(int shop, DateTime now) => db.update(
    'shops',
    {'last_checkin_at': now.millisecondsSinceEpoch},
    where: 'id = ?',
    whereArgs: [shop],
  );

  Future<List<Visit>> history(int shop) async {
    final rows = await db.query(
      'visits',
      columns: [
        'client_uuid',
        'outcome',
        'note',
        'image_data IS NOT NULL AS has_photo',
        'checkin_at',
        'visited_at',
        'synced_at',
        'sync_status',
        'last_http_code',
        'retry_count',
      ],
      where: 'shop_id = ?',
      whereArgs: [shop],
      orderBy: 'visited_at DESC, id DESC',
    );
    return rows.map(Visit.new).toList();
  }

  Future<Uint8List?> photo(String uuid) async {
    final rows = await db.query(
      'visits',
      columns: ['image_data'],
      where: 'client_uuid = ?',
      whereArgs: [uuid],
    );
    return rows.firstOrNull?['image_data'] as Uint8List?;
  }

  Future<Draft> draft(int shop) async {
    final rows = await db.query(
      'visit_drafts',
      where: 'shop_id = ?',
      whereArgs: [shop],
    );
    final row = rows.firstOrNull;
    return Draft(
      outcome: row?['outcome'] as String?,
      note: row?['note'] as String? ?? '',
      image: row?['image_data'] as Uint8List?,
    );
  }

  Future<void> writeDraft(
    int shop,
    Draft draft, {
    bool updateImage = true,
  }) async {
    if (draft.empty) {
      await db.delete('visit_drafts', where: 'shop_id = ?', whereArgs: [shop]);
      return;
    }
    // Ordinary keystrokes do not rewrite the photo BLOB.
    final changes = {
      'outcome': draft.outcome,
      'note': draft.note,
      'updated_at': DateTime.now().millisecondsSinceEpoch,
      if (updateImage) 'image_data': draft.image,
    };
    if (!updateImage &&
        await db.update(
              'visit_drafts',
              changes,
              where: 'shop_id = ?',
              whereArgs: [shop],
            ) >
            0) {
      return;
    }
    await db.insert('visit_drafts', {
      'shop_id': shop,
      ...changes,
      'image_data': draft.image,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> markPicker(int? shop) async {
    if (shop == null) {
      await db.delete('capture');
    } else {
      await db.insert('capture', {
        'id': 1,
        'shop_id': shop,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  Future<int?> interruptedPicker() async =>
      (await db.query('capture')).firstOrNull?['shop_id'] as int?;

  Future<void> submit(Shop shop, Draft draft, {String? uuid}) async {
    if (!outcomes.contains(draft.outcome) || shop.checkedIn == null) {
      throw ArgumentError('Select an outcome after checking in.');
    }
    await db.transaction((tx) async {
      await tx.insert('visits', {
        'client_uuid': uuid ?? const Uuid().v4(),
        'shop_id': shop.id,
        'shop_name': shop.name,
        'outcome': draft.outcome,
        'note': draft.note.trim(),
        'image_data': draft.image,
        'checkin_at': shop.checkedIn!.millisecondsSinceEpoch,
        'visited_at': DateTime.now().millisecondsSinceEpoch,
        'sync_status': SyncState.saved.key,
      });
      await tx.delete(
        'visit_drafts',
        where: 'shop_id = ?',
        whereArgs: [shop.id],
      );
    });
  }

  Future<void> editNote(String uuid, String note) async {
    final changed = await db.update(
      'visits',
      {'note': note.trim()},
      where: "client_uuid = ? AND sync_status = 'failed'",
      whereArgs: [uuid],
    );
    if (changed != 1) throw StateError('Visit has changed');
  }

  Future<List<String>> claim(int shop, String batch) =>
      db.transaction((tx) async {
        await tx.update(
          'visits',
          {
            'sync_status': 'syncing',
            'batch': batch,
            'started_at': DateTime.now().millisecondsSinceEpoch,
          },
          where: "shop_id = ? AND sync_status IN ('failed','saved_offline')",
          whereArgs: [shop],
        );
        final rows = await tx.query(
          'visits',
          columns: ['client_uuid'],
          where: 'batch = ?',
          whereArgs: [batch],
        );
        return rows.map((row) => row['client_uuid'] as String).toList();
      });

  Future<void> finish(int shop, String batch, int? code, int latency) =>
      db.transaction((tx) async {
        final count = await tx.rawUpdate(
          '''
      UPDATE visits SET sync_status = CASE WHEN ? = 200 THEN 'synced'
        WHEN ? IS NULL THEN CASE WHEN retry_count > 0 THEN 'failed' ELSE 'saved_offline' END
        ELSE 'failed' END,
        last_http_code = COALESCE(?,last_http_code),
        retry_count = retry_count + ?, synced_at = ?, batch = NULL, started_at = NULL
      WHERE shop_id = ? AND batch = ?''',
          [
            code,
            code,
            code,
            code == null || code == 200 ? 0 : 1,
            code == 200 ? DateTime.now().millisecondsSinceEpoch : null,
            shop,
            batch,
          ],
        );
        if (count > 0) {
          await tx.insert('attempts', {
            'shop_id': shop,
            'at': DateTime.now().millisecondsSinceEpoch,
            'code': code,
            'latency': latency,
            'quantity': count,
          });
        }
      });

  Future<List<RowData>> attempts(int shop) => db.query(
    'attempts',
    where: 'shop_id = ?',
    whereArgs: [shop],
    orderBy: 'at DESC, id DESC',
    limit: 20,
  );
}
