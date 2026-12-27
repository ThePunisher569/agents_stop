import 'dart:async';

import 'package:field_journal/core/database/journal_db.dart';
import 'package:field_journal/core/database/store_operations.dart';
import 'package:field_journal/core/models.dart';
import 'package:field_journal/core/network/sync_service.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixture.dart';

void main() {
  late JournalDb db;
  late List<int> codes;
  late SyncService service;
  late List<List<String>> requests;
  Future<Visit> visit() async => (await db.history(1)).single;
  setUp(() async {
    db = (await fixture()).store;
    requests = [];
    codes = [200];
    service = SyncService(
      db,
      respond: (ids) async {
        requests.add(ids);
        return codes.removeAt(0);
      },
    );
  });
  tearDown(() => db.db.close());

  test('demo sync succeeds on 95 of 100 possible rolls', () {
    final codes = List.generate(100, DemoTransport.statusForRoll);
    expect(codes.where((code) => code == 200), hasLength(95));
    expect(
      codes.where((code) => code != 200),
      unorderedEquals([400, 422, 500, 503, 503]),
    );
  });

  test(
    'only eligible records transition through syncing to timestamped 200',
    () async {
      expect((await visit()).status, SyncState.saved);
      await service.sync(
        1,
        onClaim: () async => expect((await visit()).status, SyncState.syncing),
      );
      final row = await visit();
      expect(row.code, 200);
      expect(row.status, SyncState.synced);
      expect(row.synced, isNotNull);
      expect((await service.sync(1)).result, SyncResult.empty);
      expect(requests.length, 1);
    },
  );
  for (final code in [400, 422, 500, 503]) {
    test(
      '$code persists, retry sends same UUID once and preserves the corrected note',
      () async {
        codes.insert(0, code);
        final uuid = (await visit()).uuid;
        await service.sync(1);
        final failed = await visit();
        expect(failed.status, SyncState.failed);
        expect(failed.code, code);
        expect(failed.retries, 1);
        expect(failed.synced, isNull);
        await db.editNote(uuid, 'Corrected');
        await service.sync(1);
        expect(requests, [
          [uuid],
          [uuid],
        ]);
        final row = await visit();
        expect(row.uuid, uuid);
        expect(row.note, 'Corrected');
        expect(row.retries, 1);
        expect(row.status, SyncState.synced);
        expect((await db.attempts(1)).map((a) => a['code']), [200, code]);
      },
    );
  }
  test('no signal leaves a local visit untouched', () async {
    service.online = false;
    expect((await service.sync(1)).result, SyncResult.offline);
    expect(requests, isEmpty);
    final row = await visit();
    expect(row.note, 'Test visit');
    expect(row.status, SyncState.saved);
    expect(row.retries, 0);
    expect(row.code, isNull);
  });
  test(
    'concurrent click, new entry and loss of signal during a batch',
    () async {
      final ready = Completer<void>();
      final reply = Completer<int>();
      final sync = SyncService(
        db,
        respond: (ids) {
          ready.complete();
          return reply.future;
        },
      );
      final pending = sync.sync(1);
      await ready.future;
      expect((await sync.sync(1)).result, SyncResult.busy);
      final shops = await db.shops(DateTime.now());
      await db.submit(shops.first, const Draft(outcome: 'Owner Busy'));
      await db.checkIn(2, DateTime.now(), replacing: shops.first.sessionId);
      await db.submit(
        (await db.shops(DateTime.now())).last,
        const Draft(outcome: 'Shop Closed'),
      );
      sync.online = false;
      expect((await pending).result, SyncResult.offline);
      reply.complete(200);
      expect((await db.history(1)).map((v) => v.status), [
        SyncState.saved,
        SyncState.saved,
      ]);
      await service.sync(1);
      expect(requests.single.length, 2);
      expect((await db.history(2)).single.status, SyncState.saved);
    },
  );
}
