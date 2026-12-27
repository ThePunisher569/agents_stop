import 'dart:convert';

import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../commerce.dart';
import '../models.dart';
import 'journal_db.dart';

Future<void> createStoreTables(Database db) async {
  // Multiple closed rows may have NULL here. Only one row can hold 1.
  await db.execute('''CREATE TABLE store_sessions(
    id TEXT PRIMARY KEY, shop_id INTEGER NOT NULL REFERENCES shops(id) ON DELETE CASCADE,
    started_at INTEGER NOT NULL, ended_at INTEGER,
    active INTEGER UNIQUE CHECK(active IS NULL OR active=1))''');
  await db.execute('''CREATE TABLE basket(
    shop_id INTEGER NOT NULL REFERENCES shops(id) ON DELETE CASCADE,
    sku TEXT NOT NULL, name TEXT NOT NULL, unit TEXT NOT NULL,
    paise INTEGER NOT NULL CHECK(paise > 0), quantity INTEGER NOT NULL CHECK(quantity BETWEEN 1 AND 999),
    revision TEXT NOT NULL, PRIMARY KEY(shop_id, sku))''');
  await db.execute(
    '''CREATE TABLE payments(
    id INTEGER PRIMARY KEY AUTOINCREMENT, paid_at INTEGER NOT NULL,
    method TEXT NOT NULL, amount INTEGER NOT NULL CHECK(amount>0), items TEXT NOT NULL)''',
  );
  await db.execute(
    'CREATE TABLE preferences(name TEXT PRIMARY KEY, value TEXT NOT NULL)',
  );
}

Future<void> requireSession(Transaction tx, Shop shop) async {
  if (shop.sessionId == null ||
      (await tx.query(
        'store_sessions',
        columns: ['id'],
        where: 'active=1 AND shop_id=? AND id=?',
        whereArgs: [shop.id, shop.sessionId],
      )).isEmpty) {
    throw const StaleSession();
  }
}

extension StoreOperations on JournalDb {
  Future<void> checkIn(int shop, DateTime now, {String? replacing}) =>
      db.transaction((tx) async {
        final current = (await tx.query(
          'store_sessions',
          where: 'active=1',
        )).firstOrNull;
        if (current?['shop_id'] == shop) return;
        if (current?['id'] != replacing) throw const StaleSession();
        final stamp = now.millisecondsSinceEpoch;
        if (current != null) {
          await tx.update('store_sessions', {
            'active': null,
            'ended_at': stamp,
          }, where: 'active=1');
        }
        await tx.insert('store_sessions', {
          'id': const Uuid().v4(),
          'shop_id': shop,
          'active': 1,
          'started_at': stamp,
        });
        await tx.update(
          'shops',
          {'last_checkin_at': stamp},
          where: 'id=?',
          whereArgs: [shop],
        );
      });

  Future<void> checkOut(Shop shop) async {
    final changed = await db.update(
      'store_sessions',
      {'ended_at': DateTime.now().millisecondsSinceEpoch, 'active': null},
      where: 'active=1 AND shop_id=? AND id=?',
      whereArgs: [shop.id, shop.sessionId],
    );
    if (changed != 1) throw const StaleSession();
  }

  Future<List<RowData>> _rows(DatabaseExecutor executor) =>
      executor.rawQuery('''
    SELECT b.*,s.name store_name FROM basket b JOIN shops s ON b.shop_id=s.id
    ORDER BY b.shop_id,b.rowid''');
  Future<List<BasketLine>> basketLines() async =>
      (await _rows(db)).map(BasketLine.new).toList(growable: false);

  Future<void> addProduct(Shop shop, String sku) => db.transaction((tx) async {
    await requireSession(tx, shop);
    final product = catalogs[shop.id]!.firstWhere((p) => p.sku == sku);
    final key = [shop.id, sku];
    final row = (await tx.query(
      'basket',
      where: 'shop_id=? AND sku=?',
      whereArgs: key,
    )).firstOrNull;
    if (row != null && row['quantity'] == 999) throw const BasketChanged();
    final revision = const Uuid().v4();
    if (row == null) {
      await tx.insert('basket', {
        'shop_id': shop.id,
        'sku': sku,
        'name': product.name,
        'paise': product.paise,
        'unit': product.unit,
        'quantity': 1,
        'revision': revision,
      });
    } else {
      await tx.rawUpdate(
        'UPDATE basket SET quantity=quantity+1, revision=? WHERE shop_id=? AND sku=?',
        [revision, ...key],
      );
    }
  });

  Future<void> setQuantity(BasketLine line, int quantity) async {
    if (quantity < 0 || quantity > 999) {
      throw RangeError.range(quantity, 0, 999);
    }
    const where = 'shop_id=? AND sku=? AND revision=?';
    final args = [line.shopId, line.product.sku, line.revision];
    final changed = quantity == 0
        ? await db.delete('basket', where: where, whereArgs: args)
        : await db.update(
            'basket',
            {'quantity': quantity, 'revision': const Uuid().v4()},
            where: where,
            whereArgs: args,
          );
    if (changed != 1) throw const BasketChanged();
  }

  // Re-read inside the transaction. A stale confirmation must never pay for
  // items added in a different tab or create a second receipt.
  Future<Receipt> pay(List<BasketLine> reviewed, PaymentMethod method) =>
      db.transaction((tx) async {
        final rows = await _rows(tx);
        if (rows.isEmpty || reviewed.length != rows.length) {
          throw const BasketChanged();
        }
        for (final (i, row) in rows.indexed) {
          if (reviewed[i].revision != row['revision']) {
            throw const BasketChanged();
          }
        }
        final payment = {
          'paid_at': DateTime.now().millisecondsSinceEpoch,
          'method': method.label,
          'amount': rows.map(BasketLine.new).toList().total,
          'items': jsonEncode(rows),
        };
        final id = await tx.insert('payments', payment);
        await tx.delete('basket');
        return Receipt({...payment, 'id': id});
      });

  Future<List<Receipt>> receipts() async => (await db.query(
    'payments',
    orderBy: 'id DESC',
  )).map(Receipt.new).toList();
  Future<String?> themeName() async =>
      (await db.query(
            'preferences',
            where: "name='theme'",
          )).firstOrNull?['value']
          as String?;
  Future<void> saveTheme(String name) => db.insert('preferences', {
    'name': 'theme',
    'value': name,
  }, conflictAlgorithm: ConflictAlgorithm.replace);
}
