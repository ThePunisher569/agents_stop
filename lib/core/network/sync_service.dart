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

  Future<int> call(List<String> ids) async {
    final client = MockClient((request) async {
      await Future<void>.delayed(
        Duration(milliseconds: 900 + random.nextInt(800)),
      );
      final roll = random.nextInt(100);
      final code = roll < 45
          ? 200
          : roll < 75
          ? (random.nextBool() ? 400 : 422)
          : (random.nextBool() ? 500 : 503);
      return http.Response('{}', code);
    });
    try {
      final result = await client.post(
        Uri.parse('https://demo.invalid/api/visits'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({'client_uuids': ids}),
      );
      return result.statusCode;
    } finally {
      client.close();
    }
  }
}

enum SyncResult { offline, empty, done, busy }

typedef Report = ({SyncResult result, int? code, int count});

class SyncService {
  SyncService(this.store, {OutcomeProvider? respond})
    : respond = respond ?? DemoTransport().call;
  final JournalDb store;
  final OutcomeProvider respond;
  final _active = <int, Completer<int?>>{};
  bool get busy => _active.isNotEmpty;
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
    if (!online) return (result: SyncResult.offline, code: null, count: 0);
    if (_active.containsKey(shop)) {
      return (result: SyncResult.busy, code: null, count: 0);
    }
    final cancel = _active[shop] = Completer<int?>();
    final batch = const Uuid().v4();
    try {
      final ids = await store.claim(shop, batch);
      if (ids.isEmpty) return (result: SyncResult.empty, code: null, count: 0);
      final watch = Stopwatch()..start();
      int? code;
      try {
        await onClaim?.call();
        if (!cancel.isCompleted) {
          code = await Future.any<int?>([respond(ids), cancel.future])
              .timeout(const Duration(seconds: 6), onTimeout: () => null);
        }
      } on Exception {
        code = null;
      } finally {
        await store.finish(shop, batch, code, watch.elapsedMilliseconds);
      }
      return (
        result: code == null ? SyncResult.offline : SyncResult.done,
        code: code,
        count: ids.length,
      );
    } finally {
      _active.remove(shop);
    }
  }
}
