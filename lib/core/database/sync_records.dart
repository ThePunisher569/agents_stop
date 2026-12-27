import 'package:sqflite/sqflite.dart';

// The demo sends identifiers only. The actual data stays in its source table.
// A new edit replaces the pending revision (including its batch token), so a
// response for an older version cannot acknowledge a later edit.
Future<void> createSyncRecords(Database db) async {
  await db.execute('''CREATE TABLE agents(
    id INTEGER PRIMARY KEY, name TEXT NOT NULL)''');
  await db.execute("INSERT INTO agents(id,name) VALUES(1,'Local agent')");
  await db.execute('''CREATE TABLE staff(
    id TEXT PRIMARY KEY, shop_id INTEGER NOT NULL REFERENCES shops(id) ON DELETE CASCADE,
    name TEXT NOT NULL)''');
  await db.execute(
    "INSERT INTO staff SELECT 'owner-' || id, id, owner_name FROM shops",
  );
  await db.execute(
    'ALTER TABLE visits ADD COLUMN agent_id INTEGER NOT NULL DEFAULT 1',
  );
  await db.execute(
    'ALTER TABLE store_sessions ADD COLUMN agent_id INTEGER NOT NULL DEFAULT 1',
  );
  await db.execute('''CREATE TABLE sync_records(
    record_key TEXT PRIMARY KEY,
    shop_id INTEGER REFERENCES shops(id) ON DELETE CASCADE,
    removed INTEGER NOT NULL DEFAULT 0,
    sync_status TEXT NOT NULL DEFAULT 'saved_offline'
      CHECK(sync_status IN ('saved_offline','syncing','synced','failed')),
    retry_count INTEGER NOT NULL DEFAULT 0, last_http_code INTEGER,
    synced_at INTEGER, batch TEXT, started_at INTEGER)''');
  await db.execute(
    'CREATE INDEX record_status ON sync_records(sync_status,shop_id)',
  );

  // Backfill operational data from earlier app versions. The built-in route,
  // owner contacts and local agent start as reference data.
  await db.execute("""INSERT INTO sync_records(record_key,shop_id)
    SELECT 'session:'||id,shop_id FROM store_sessions
    UNION ALL SELECT 'basket:'||shop_id||':'||sku,shop_id FROM basket
    UNION ALL SELECT 'payment:'||id,NULL FROM payments""");

  await db.execute("""CREATE TRIGGER add_owner AFTER INSERT ON shops BEGIN
    INSERT INTO staff(id,shop_id,name) VALUES('owner-'||NEW.id,NEW.id,NEW.owner_name);
    END""");
  await db.execute(
    """CREATE TRIGGER rename_owner AFTER UPDATE OF owner_name ON shops
    WHEN NEW.owner_name<>OLD.owner_name BEGIN
    UPDATE staff SET name=NEW.owner_name WHERE id='owner-'||NEW.id;
    END""",
  );

  // Ignore last_checkin_at on shops. The session owns that change.
  for (final (table, kind, key, shop, fields) in const [
    ('agents', 'agent', 'id', 'NULL', 'name'),
    (
      'shops',
      'store',
      'id',
      'id',
      'name,area,address,distance_meters,distance_label',
    ),
    ('staff', 'staff', 'id', 'shop_id', 'name,shop_id'),
    ('store_sessions', 'session', 'id', 'shop_id', 'ended_at,agent_id'),
    ('basket', 'basket', 'sku', 'shop_id', 'revision'),
    ('payments', 'payment', 'id', 'NULL', 'amount,items,method'),
  ]) {
    for (final action in ['INSERT', 'UPDATE', 'DELETE']) {
      final deleting = action == 'DELETE';
      final ref = deleting ? 'OLD' : 'NEW';
      final columns = action == 'UPDATE' ? ' OF $fields' : '';
      final id = table == 'basket'
          ? "$ref.shop_id||':'||$ref.sku"
          : '$ref.$key';
      final scope = shop == 'NULL' || (table == 'shops' && deleting)
          ? 'NULL'
          : '$ref.$shop';
      // A cascading deletion must not enqueue orphaned child rows.
      final when = deleting && shop == 'shop_id'
          ? 'WHEN EXISTS (SELECT 1 FROM shops WHERE id=OLD.shop_id)'
          : '';
      await db.execute(
        """CREATE TRIGGER queue_${table}_$action AFTER $action$columns ON $table
        $when BEGIN
        INSERT OR REPLACE INTO sync_records(record_key,shop_id,removed)
          VALUES('$kind:'||$id,$scope,${deleting ? 1 : 0});
        END""",
      );
    }
  }
}
