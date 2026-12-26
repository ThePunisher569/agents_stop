import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/journal.dart';
import '../../core/models.dart';
import '../../core/network/sync_service.dart';
import '../../core/theme.dart';
import '../../core/widgets/artwork.dart';
import '../../core/widgets/common.dart';
import '../visit_form/visit_form.dart';
import 'history.dart';
import 'inspector.dart';

class Details extends StatefulWidget {
  const Details(this.journal, this.id, {super.key, this.resumeDraft = false});
  final Journal journal;
  final int id;
  final bool resumeDraft;
  @override
  State<Details> createState() => _DetailsState();
}

class _DetailsState extends State<Details> {
  Journal get journal => widget.journal;
  int get id => widget.id;
  Shop get shop => journal.shop(id);
  bool opening = false;

  @override
  void initState() {
    super.initState();
    if (widget.resumeDraft) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) logVisit();
      });
    }
  }

  Future<void> logVisit() async {
    if (opening) return;
    opening = true;
    try {
      final draft = await journal.store.draft(id);
      if (!mounted) return;
      final saved = await panel<bool>(
        context,
        VisitForm(journal.store, shop, draft),
      );
      await journal.refresh(id);
      if (mounted && saved == true) notice(context, 'Saved offline to device');
    } catch (_) {
      if (mounted) {
        notice(context, 'Unable to read local visits. Try again.', error: true);
      }
    } finally {
      opening = false;
    }
  }

  Future<void> edit(Visit visit) async {
    if (!mounted) return;
    final updated = await panel<String>(context, EditNote(visit));
    if (!mounted || updated == null) return;
    try {
      await journal.store.editNote(visit.uuid, updated);
      await journal.refresh(id);
      if (mounted) await sync();
    } catch (_) {
      if (mounted) {
        notice(
          context,
          'Could not edit the visit. Refresh and try again.',
          error: true,
        );
      }
    }
  }

  Future<void> sync() async {
    if (!mounted) return;
    try {
      final result = await journal.syncVisits(
        id,
        started: () {
          if (mounted) notice(context, 'Syncing visits…');
        },
      );
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      switch (result.result) {
        case SyncResult.busy:
          return;
        case SyncResult.empty:
          notice(context, 'All visits are already synced.');
        case SyncResult.offline:
          notice(
            context,
            'No signal · Visits remain safely stored locally',
            action: 'Retry',
            onTap: sync,
          );
        case SyncResult.done:
          final code = result.code!;
          if (code == 200) {
            final count = result.count;
            notice(
              context,
              'Demo sync successful (200 OK) · $count ${count == 1 ? 'visit' : 'visits'}',
            );
          } else {
            final failed = journal
                .history(id)
                .where((v) => v.status == SyncState.failed && v.code == code)
                .firstOrNull;
            final fix = code < 500 && failed != null;
            notice(
              context,
              'Demo sync failed ($code) · Visits saved locally',
              error: true,
              action: fix ? 'Edit & retry' : 'Retry',
              onTap: fix ? () => edit(failed) : sync,
            );
          }
      }
    } catch (_) {
      if (mounted) {
        notice(
          context,
          'Sync interrupted. Visits are still on this device.',
          error: true,
        );
      }
    }
  }

  Widget _shopInfo(bool wide) {
    final busy = shop.sync == SyncState.syncing;
    return Container(
      padding: const EdgeInsets.all(19),
      decoration: surface(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ShopStamp(id, size: 65),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(shop.name, style: heading(23)),
                    const SizedBox(height: 5),
                    Text(
                      '${shop.area}  ·  ${shop.distance}',
                      style: label(14, color: muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          for (final (icon, value) in [
            (LucideIcons.userRound, shop.owner),
            (LucideIcons.mapPin, shop.address),
          ]) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 18, color: muted),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    value,
                    style: label(14.5, weight: FontWeight.w500),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFE4F4EB),
              borderRadius: BorderRadius.circular(10),
            ),
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
            child: Row(
              children: [
                const Icon(LucideIcons.mapPinCheck, size: 19, color: emerald),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Checked in · ${clockText(shop.checkedIn!)}',
                    style: label(15, color: emerald),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: JournalButton(
                  busy
                      ? 'Syncing…'
                      : 'Sync visits${shop.pending == 0 ? '' : ' (${shop.pending})'}',
                  LucideIcons.refreshCw,
                  sync,
                  busy: busy,
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: 'Sync inspector',
                icon: const Icon(LucideIcons.info, size: 21),
                onPressed: () async {
                  final reset = await panel<bool>(
                    context,
                    Inspector(journal, id),
                  );
                  if (reset == true && mounted) Navigator.pop(context);
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Demo sync · Your data stays on this device',
            style: label(12.5, color: muted),
            textAlign: TextAlign.center,
          ),
          if (wide) ...[const SizedBox(height: 18), _addButton()],
        ],
      ),
    );
  }

  Widget _addButton() => JournalButton(
    shop.draft ? 'Resume draft' : 'Log new visit',
    shop.draft ? LucideIcons.pencilLine : LucideIcons.plus,
    logVisit,
    primary: true,
  );

  Widget _list(bool wide) {
    final history = journal.history(id);
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
        wide ? 4 : 16,
        wide ? 29 : 18,
        wide ? 20 : 16,
        44 + MediaQuery.paddingOf(context).bottom,
      ),
      itemCount: 1 + (history.isEmpty ? 1 : history.length),
      itemBuilder: (context, index) {
        if (index == 0) {
          return Column(
            children: [
              if (!wide) ...[_shopInfo(false), const SizedBox(height: 26)],
              Row(
                children: [
                  Expanded(child: Text('Visit history', style: heading(24))),
                  Text(
                    '${history.length} ${history.length == 1 ? 'entry' : 'entries'}',
                    style: mono(13),
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],
          );
        }
        if (history.isEmpty) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 35),
            decoration: surface(shadow: false),
            child: Column(
              children: [
                const Icon(LucideIcons.notebookPen, color: muted, size: 31),
                const SizedBox(height: 12),
                Text('No visits yet', style: heading(19)),
                const SizedBox(height: 5),
                Text(
                  'Log your first visit to start this shop’s history.',
                  textAlign: TextAlign.center,
                  style: label(14, color: muted, weight: FontWeight.w400),
                ),
              ],
            ),
          );
        }
        final v = history[index - 1];
        return VisitCard(
          key: ValueKey(v.uuid),
          store: journal.store,
          visit: v,
          onEdit: () => edit(v),
          onRetry: sync,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: journal,
    builder: (context, _) {
      if (shop.checkedIn == null) return const Scaffold();
      final wide =
          MediaQuery.sizeOf(context).width > 800 &&
          MediaQuery.textScalerOf(context).scale(14) < 18;
      return Shell(
        journal: journal,
        detail: true,
        bottom: wide
            ? null
            : SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 9, 16, 12),
                  child: _addButton(),
                ),
              ),
        child: wide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 41,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 26, 22, 24),
                      child: _shopInfo(true),
                    ),
                  ),
                  Expanded(flex: 59, child: _list(true)),
                ],
              )
            : _list(false),
      );
    },
  );
}
