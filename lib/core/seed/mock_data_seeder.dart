import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../database/journal_db.dart';

class MockDataSeeder {
  const MockDataSeeder(this.store);
  final JournalDb store;
  static const shops = [
    (
      'Sharma Kirana & General',
      'Kothrud',
      85,
      'Ravi Sharma',
      '12 Paud Road, Kothrud, Pune',
    ),
    (
      'Mehta Daily Needs',
      'Erandwane',
      220,
      'Nisha Mehta',
      '4 Karve Road, Erandwane, Pune',
    ),
    (
      'Patel Stationery & Xerox',
      'Deccan',
      350,
      'Ketan Patel',
      '18 Bhandarkar Road, Deccan, Pune',
    ),
    (
      'Al-Noor Fresh Bakery',
      'Prabhat Road',
      520,
      'Farah Shaikh',
      'Lane 7, Prabhat Road, Pune',
    ),
    (
      'Deshmukh Agro Mart',
      'Kothrud',
      780,
      'Amit Deshmukh',
      '24 DP Road, Kothrud, Pune',
    ),
    (
      'Kulkarni Medicals',
      'Shivajinagar',
      1100,
      'Asha Kulkarni',
      '8 FC Road, Shivajinagar, Pune',
    ),
    (
      'Sai Hardware & Paints',
      'Model Colony',
      1400,
      'Sanjay Joshi',
      '16 Canal Road, Model Colony, Pune',
    ),
  ];

  Future<void> seed({bool reset = false, DateTime? clock}) async {
    if (!reset &&
        (await store.db.query('shops', columns: ['id'], limit: 1)).isNotEmpty) {
      return;
    }
    final bytes = await rootBundle.load('assets/shopfront.png');
    final now = clock ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    // Before the usual visit hours, fit all samples between midnight and now.
    DateTime time(int minutes, int order) => today.add(
      Duration(
        minutes: now.difference(today).inMinutes >= 642
            ? minutes
            : now.difference(today).inMinutes * order ~/ 4,
      ),
    );
    final visits = [
      (
        1,
        time(9 * 60 + 15, 1),
        'Order Placed',
        'Booked 12 cartons of tea and 6 packs of biscuits. Deliver before noon on Friday.',
        200,
      ),
      (
        2,
        time(10 * 60 + 5, 2),
        'Follow-Up Needed',
        'Nisha requested the updated price list. Call after 4 pm to confirm quantities.',
        null,
      ),
      (
        3,
        time(10 * 60 + 42, 3),
        'Restock Requested',
        'Only two reams of A4 left. Bring five boxes and a sample of the new notebooks.',
        500,
      ),
      (
        1,
        DateTime(now.year, now.month, now.day - 1, 17, 25),
        'Shop Closed',
        'Shutters down for maintenance. Return tomorrow morning.',
        200,
      ),
    ];
    await store.db.transaction((tx) async {
      if (reset) {
        await tx.delete('payments');
        await tx.delete('shops');
      } else if ((await tx.query(
        'shops',
        columns: ['id'],
        limit: 1,
      )).isNotEmpty) {
        return;
      }
      for (final (i, (name, area, meters, owner, address)) in shops.indexed) {
        await tx.insert('shops', {
          'id': i + 1,
          'name': name,
          'area': area,
          'owner_name': owner,
          'address': address,
          'distance_meters': meters,
          'distance_label': meters < 1000 ? '$meters m' : '${meters / 1000} km',
        });
      }
      // The sample route and owner records represent already-loaded data.
      await tx.delete('sync_records');
      for (final (i, (id, at, outcome, note, code)) in visits.indexed) {
        final stamp = at.millisecondsSinceEpoch;
        final checkin = at
            .subtract(const Duration(minutes: 4))
            .millisecondsSinceEpoch;
        final attempted = math.min(now.millisecondsSinceEpoch, stamp + 45000);
        await tx.insert('visits', {
          'shop_id': id,
          'shop_name': shops[id - 1].$1,
          'client_uuid': const Uuid().v4(),
          'outcome': outcome,
          'note': note,
          'checkin_at': checkin,
          'visited_at': stamp,
          'sync_status': code == null
              ? 'saved_offline'
              : code == 200
              ? 'synced'
              : 'failed',
          'last_http_code': code,
          'retry_count': code == 500 ? 1 : 0,
          'synced_at': code == 200 ? attempted : null,
          if (i == 0)
            'image_data': bytes.buffer.asUint8List(
              bytes.offsetInBytes,
              bytes.lengthInBytes,
            ),
        });
        if (i < 3) {
          await tx.update(
            'shops',
            {'last_checkin_at': checkin},
            where: 'id = ?',
            whereArgs: [id],
          );
        }
        if (code != null) {
          await tx.insert('attempts', {
            'shop_id': id,
            'at': attempted,
            'latency': 815 + i * 143,
            'quantity': 1,
            'code': code,
          });
        }
      }
    });
  }
}
