import 'dart:typed_data';

typedef RowData = Map<String, Object?>;

enum SyncState {
  saved('saved_offline', 'Saved offline'),
  syncing('syncing', 'Syncing'),
  synced('synced', 'Synced'),
  failed('failed', 'Failed');

  const SyncState(this.key, this.label);
  final String key;
  final String label;

  static SyncState parse(Object? value) =>
      values.firstWhere((e) => e.key == value);
}

const outcomes = [
  'Order Placed',
  'Follow-Up Needed',
  'Shop Closed',
  'Owner Busy',
  'Restock Requested',
];

DateTime? fromMillis(Object? value) =>
    value == null ? null : DateTime.fromMillisecondsSinceEpoch(value as int);

class Shop {
  Shop(RowData row)
    : id = row['id'] as int,
      name = row['name'] as String,
      owner = row['owner_name'] as String,
      area = row['area'] as String,
      address = row['address'] as String,
      distance = row['distance_label'] as String,
      checkedIn = fromMillis(row['active_since']),
      sessionId = row['session_id'] as String?,
      visited = fromMillis(row['last_visit']),
      today = row['today'] == 1,
      draft = row['draft'] == 1,
      agentId = row['agent_id'] as int?,
      changesPending = row['changes_pending'] as int,
      changeStatus = switch (row['change_priority']) {
        4 => SyncState.syncing,
        3 => SyncState.failed,
        2 => SyncState.saved,
        _ => null,
      },
      pending = row['pending'] as int,
      sync = switch (row['priority']) {
        4 => SyncState.syncing,
        3 => SyncState.failed,
        2 => SyncState.saved,
        1 => SyncState.synced,
        _ => null,
      };
  final int id, pending, changesPending;
  final int? agentId;
  final SyncState? changeStatus;
  int get totalPending => pending + changesPending;
  SyncState? get dashboardStatus {
    if (sync == SyncState.syncing || changeStatus == SyncState.syncing) {
      return SyncState.syncing;
    }
    if (sync == SyncState.failed || changeStatus == SyncState.failed) {
      return SyncState.failed;
    }
    return changeStatus ?? sync;
  }

  final String name, owner, area, address, distance;
  final DateTime? checkedIn, visited;
  final String? sessionId;
  final bool today, draft;
  final SyncState? sync;
}

class Visit {
  Visit(RowData row)
    : uuid = row['client_uuid'] as String,
      outcome = row['outcome'] as String,
      note = row['note'] as String,
      photo = row['has_photo'] == 1,
      time = fromMillis(row['visited_at'])!,
      synced = fromMillis(row['synced_at']),
      checkin = fromMillis(row['checkin_at'])!,
      status = SyncState.parse(row['sync_status']),
      code = row['last_http_code'] as int?,
      retries = row['retry_count'] as int;
  final String uuid, outcome, note;
  final DateTime time, checkin;
  final DateTime? synced;
  final SyncState status;
  final bool photo;
  final int? code;
  final int retries;
}

class Draft {
  const Draft({this.outcome, this.note = '', this.image});
  final String? outcome;
  final String note;
  final Uint8List? image;
  bool get empty => outcome == null && note.isEmpty && image == null;
}
