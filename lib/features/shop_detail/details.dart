import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/journal.dart';
import '../../core/commerce.dart';
import '../../core/widgets/shell.dart';
import '../../core/widgets/tabs.dart';
import '../../core/widgets/check_dialog.dart';
import '../basket/products.dart';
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
  bool checkingOut = false;
  int selected = 0;

  Future<void> leave() async {
    if (checkingOut || opening) return;
    final current = shop;
    checkingOut = true;
    try {
      if (!await confirmStore(context, current: current) || !mounted) return;
      await journal.checkOut(current);
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.pop(context);
      }
    } on StaleSession {
      if (mounted) {
        notice(context, 'This check-in has already ended.', error: true);
      }
    } catch (_) {
      if (mounted) {
        notice(context, 'Could not check out. Please try again.', error: true);
      }
    } finally {
      checkingOut = false;
    }
  }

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
    if (opening || checkingOut || shop.sessionId == null) return;
    opening = true;
    try {
      final current = shop;
      final draft = await journal.store.draft(id);
      if (!mounted ||
          ModalRoute.of(context)?.isCurrent != true ||
          current.sessionId != shop.sessionId) {
        return;
      }
      final saved = await panel<bool>(
        context,
        VisitForm(journal.store, shop, draft),
        enableDrag: false,
      );
      if (!mounted) return;
      await journal.refresh(id);
      if (mounted && saved == true) {
        setState(() => selected = 0);
        notice(context, 'Saved offline to device');
      }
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
    final busy = journal.sync.syncingAll || shop.sync == SyncState.syncing;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: context.surface(),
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
                      style: label(14, color: context.sub),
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
                Icon(icon, size: 18, color: context.sub),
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
              color: context.positiveBg,
              borderRadius: BorderRadius.circular(14),
            ),
            padding: EdgeInsets.fromLTRB(
              14,
              wide ? 7 : 14,
              wide ? 7 : 16,
              wide ? 7 : 14,
            ),
            child: Row(
              children: [
                Icon(LucideIcons.mapPinCheck, size: 20, color: context.success),
                const SizedBox(width: 10),
                Expanded(
                  child: Wrap(
                    direction: wide ? Axis.vertical : Axis.horizontal,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: wide
                        ? WrapCrossAlignment.start
                        : WrapCrossAlignment.center,
                    spacing: wide ? 1 : 8,
                    children: [
                      Text(
                        'Checked in',
                        style: label(14, color: context.success),
                      ),
                      Text(
                        clockText(shop.checkedIn!),
                        style: label(
                          15,
                          color: context.success,
                          weight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                if (wide)
                  Flexible(
                    child: TextButton.icon(
                      onPressed: leave,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 13,
                        ),
                        foregroundColor: context.success,
                      ),
                      icon: const Icon(LucideIcons.logOut, size: 17),
                      label: const Text(
                        'Check out',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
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
            style: label(12.5, color: context.sub),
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
    final products = catalogs[id] ?? const <Product>[];
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
        wide ? 4 : 16,
        wide ? 29 : 18,
        wide ? 20 : 16,
        44 + MediaQuery.paddingOf(context).bottom,
      ),
      itemCount:
          1 +
          (selected == 1
              ? products.length
              : history.isEmpty
              ? 1
              : history.length),
      itemBuilder: (context, index) {
        if (index == 0) {
          return Column(
            children: [
              if (!wide) ...[_shopInfo(false), const SizedBox(height: 26)],
              JournalTabs(
                labels: const ['Visit history', 'Products'],
                icons: const [LucideIcons.history, LucideIcons.packageOpen],
                selected: selected,
                onSelect: (i) => setState(() => selected = i),
              ),
              const SizedBox(height: 18),
            ],
          );
        }
        if (selected == 1) {
          final product = products[index - 1];
          return ProductCard(
            journal,
            shop,
            product,
            key: ValueKey(product.sku),
          );
        }
        if (history.isEmpty) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 35),
            decoration: context.surface(shadow: false),
            child: Column(
              children: [
                Icon(LucideIcons.notebookPen, color: context.sub, size: 31),
                const SizedBox(height: 12),
                Text('No visits yet', style: heading(19)),
                const SizedBox(height: 5),
                Text(
                  'Log your first visit to start this shop’s history.',
                  textAlign: TextAlign.center,
                  style: label(14, color: context.sub, weight: FontWeight.w400),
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
      if (shop.checkedIn == null) {
        return Shell(
          journal: journal,
          detail: true,
          child: Center(
            child: checkingOut
                ? const CircularProgressIndicator()
                : const Text('This check-in has ended.'),
          ),
        );
      }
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
                  child: Row(
                    children: [
                      Flexible(
                        flex: 2,
                        fit: FlexFit.tight,
                        child: OutlinedButton.icon(
                          onPressed: leave,
                          icon: MediaQuery.sizeOf(context).width < 370
                              ? null
                              : const Icon(LucideIcons.logOut, size: 17),
                          label: const Text(
                            'Check out',
                            textAlign: TextAlign.center,
                          ),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(48, 52),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 12,
                            ),
                            side: BorderSide(color: context.accent),
                            textStyle: label(15, weight: FontWeight.w700),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(flex: 3, child: _addButton()),
                    ],
                  ),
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
