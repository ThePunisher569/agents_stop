import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/journal.dart';
import '../../core/network/sync_service.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';

Future<void> syncDashboard(BuildContext context, Journal journal) async {
  if (journal.sync.busy) return;
  try {
    final report = await journal.syncAll();
    if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) return;
    switch (report.result) {
      case SyncResult.busy:
        return;
      case SyncResult.empty:
        notice(context, 'No new records to sync.');
      case SyncResult.offline:
        notice(
          context,
          'No signal · Changes are safe on this device',
          action: 'Retry',
          onTap: () => syncDashboard(context, journal),
        );
      case SyncResult.done:
        if (report.failed + report.interrupted == 0) {
          notice(context, 'Demo sync complete · ${report.succeeded} synced');
          return;
        }
        final retry = await panel<bool>(context, _SyncSummary(journal, report));
        if (context.mounted && retry == true) {
          await syncDashboard(context, journal);
        }
    }
  } catch (_) {
    if (context.mounted) {
      notice(
        context,
        'Sync interrupted. Your changes are still on this device.',
        error: true,
        action: 'Retry',
        onTap: () => syncDashboard(context, journal),
      );
    }
  }
}

class SyncAllButton extends StatelessWidget {
  final VoidCallback onSync;
  const SyncAllButton(
    this.journal, {
    super.key,
    required this.wide,
    required this.onSync,
  });
  final Journal journal;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final running = journal.sync.syncingAll || journal.hasSyncingRecords;
    final count = journal.pending;
    final color = count == 0 ? const Color(0xffb8dfcf) : straw;
    return Tooltip(
      message: running
          ? 'Sync in progress'
          : count == 0
          ? 'Everything is synced'
          : 'Sync all pending changes across stores',
      child: TextButton.icon(
        key: const ValueKey('sync-all'),
        style: TextButton.styleFrom(
          backgroundColor: color.withValues(alpha: .10),
          foregroundColor: color,
          disabledForegroundColor: color,
          minimumSize: const Size(48, 48),
          padding: EdgeInsets.symmetric(horizontal: wide ? 14 : 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: color.withValues(alpha: .35)),
          ),
        ),
        icon: running
            ? SizedBox.square(
                dimension: 15,
                child: CircularProgressIndicator(strokeWidth: 2, color: color),
              )
            : Icon(
                count == 0 ? LucideIcons.circleCheck : LucideIcons.refreshCw,
                size: 16,
              ),
        label: Text(
          running ? 'Syncing…' : '$count pending sync',
          style: label(wide ? 15 : 13, color: color),
        ),
        onPressed: running || journal.sync.busy || count == 0 ? null : onSync,
      ),
    );
  }
}

class _SyncSummary extends StatelessWidget {
  const _SyncSummary(this.journal, this.report);
  final Journal journal;
  final BatchReport report;
  @override
  Widget build(BuildContext context) {
    final summary = [
      '${report.succeeded} synced',
      if (report.failed > 0) '${report.failed} failed',
      if (report.interrupted > 0) '${report.interrupted} interrupted',
    ];
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PanelTitle('Sync results'),
          const SizedBox(height: 8),
          Text(summary.join('  ·  '), style: heading(19)),
          const SizedBox(height: 12),
          for (final entry in report.groups.entries)
            _ResultRow(
              entry.key == null
                  ? 'Shared records'
                  : journal.shop(entry.key!).name,
              entry.value,
            ),
          const SizedBox(height: 10),
          Text(
            'Demo sync only. Your data stays on this device. Retry sends only pending changes.',
            style: label(14, color: context.sub),
          ),
          const SizedBox(height: 20),
          JournalButton(
            'Retry pending',
            LucideIcons.refreshCw,
            () => Navigator.pop(context, true),
            primary: true,
          ),
        ],
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow(this.name, this.report);
  final String name;
  final Report report;
  @override
  Widget build(BuildContext context) {
    final ok = report.code == 200;
    final tone = ok ? context.success : context.signal;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Icon(
            ok ? LucideIcons.circleCheck : LucideIcons.circleAlert,
            color: tone,
            size: 21,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: label(15)),
                Text(
                  '${report.count} ${report.count == 1 ? 'record' : 'records'}',
                  style: label(13, color: context.sub),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            report.code == null ? 'Interrupted' : 'HTTP ${report.code}',
            style: mono(13, color: tone),
          ),
        ],
      ),
    );
  }
}
