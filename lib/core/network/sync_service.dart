import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uuid/uuid.dart';

import '../database/journal_db.dart';

typedef OutcomeProvider = Future<int> Function(List<String> ids);

// The transport is in memory. A visit's note and image never leave this device.
class DemoTransport {
  DemoTransport({Random? random}) : random = random ?? Random();
  final Random random;

  // Each store and the shared records get an independent roll from 0 to 99.
  static int statusForRoll(int roll) => switch (roll) {
    < 95 => 200,
    95 => 400,
    96 => 422,
    97 => 500,
    _ => 503,
  };

  Future<int> call(List<String> ids) async {
    final client = MockClient((request) async {
      await Future<void>.delayed(
        Duration(milliseconds: 900 + random.nextInt(800)),
      );
      return http.Response('{}', statusForRoll(random.nextInt(100)));
    });
    try {
      final result = await client.post(
        Uri.parse('https://demo.invalid/api/sync'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({'record_ids': ids}),
      );
      return result.statusCode;
    } finally {
      client.close();
    }
  }
}

enum SyncResult { offline, empty, done, busy }

typedef Report = ({SyncResult result, int? code, int count});

class BatchReport {
  const BatchReport(this.result, [this.groups = const {}]);
  final SyncResult result;
  final Map<int?, Report> groups;
  int _count(bool Function(Report) where) =>
      groups.values.where(where).fold(0, (n, r) => n + r.count);
  int get succeeded => _count((r) => r.code == 200);
  int get failed => _count((r) => r.code != null && r.code != 200);
  int get interrupted => _count((r) => r.code == null);
}

class SyncService {
  SyncService(this.store, {OutcomeProvider? respond})
    : respond = respond ?? DemoTransport().call;
  final JournalDb store;
  final OutcomeProvider respond;
  // A null scope represents the dashboard action. The lock is held from the
  // initial SQLite claim through the final write, even if the user navigates.
  final _active = <int?, Completer<int?>>{};
  bool get busy => _active.isNotEmpty;
  bool get syncingAll => _active.containsKey(null);
  bool _online = true;
  bool get online => _online;
  set online(bool value) {
    _online = value;
    if (!value) {
      for (final event in _active.values) {
        if (!event.isCompleted) event.complete(null);
      }
    }
  }

  Future<Report> sync(int shop, {Future<void> Function()? onClaim}) async {
    final batch = await _run(shop, onClaim);
    return batch.groups[shop] ?? (result: batch.result, code: null, count: 0);
  }

  Future<BatchReport> syncAll({Future<void> Function()? onClaim}) =>
      _run(null, onClaim);

  Future<BatchReport> _run(int? shop, Future<void> Function()? onClaim) async {
    if (!online) return const BatchReport(SyncResult.offline);
    if (syncingAll || (shop == null ? busy : _active.containsKey(shop))) {
      return const BatchReport(SyncResult.busy);
    }
    final cancel = _active[shop] = Completer<int?>();
    final batch = const Uuid().v4();
    try {
      final work = await store.claimPending(batch, visitsFor: shop);
      if (work.isEmpty) return const BatchReport(SyncResult.empty);
      try {
        await onClaim?.call();
      } catch (_) {
        for (final id in work.keys) {
          await store.finish(id, batch, null, 0);
        }
        rethrow;
      }
      // One independent mock HTTP outcome per store, plus a group for
      // agent profiles and receipts that are shared across stores.
      final results = await Future.wait(
        work.entries.map((entry) async {
          final watch = Stopwatch()..start();
          int? code;
          if (!cancel.isCompleted) {
            try {
              code = await Future.any<int?>([
                respond(entry.value),
                cancel.future,
              ]).timeout(const Duration(seconds: 6), onTimeout: () => null);
            } catch (_) {
              // An interrupted transport keeps the previous status for retry.
              code = null;
            }
          }
          final count = await store.finish(
            entry.key,
            batch,
            code,
            watch.elapsedMilliseconds,
          );
          return MapEntry(entry.key, (
            result: code == null ? SyncResult.offline : SyncResult.done,
            code: code,
            count: count,
          ));
        }),
      );
      return BatchReport(SyncResult.done, Map.fromEntries(results));
    } finally {
      _active.remove(shop);
    }
  }
}
