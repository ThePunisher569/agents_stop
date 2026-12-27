import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/journal.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../core/widgets/artwork.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/shell.dart';
import '../../core/widgets/check_dialog.dart';
import '../../core/commerce.dart';
import '../shop_detail/details.dart';
import 'sync_all.dart';

class Dashboard extends StatefulWidget {
  const Dashboard(this.journal, {super.key, this.restoredShopId});
  final Journal journal;
  final int? restoredShopId;
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  final query = TextEditingController();
  final focus = FocusNode();
  final scroll = ScrollController();
  bool opening = false;
  int filter = 0;
  Journal get journal => widget.journal;
  @override
  void initState() {
    super.initState();
    final id = widget.restoredShopId;
    if (id == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // The original check-in survived the camera activity.
      _showDetails(id, resumeDraft: true);
    });
  }

  Future<void> _showDetails(int id, {bool resumeDraft = false}) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ScaffoldMessenger(
          child: Details(journal, id, resumeDraft: resumeDraft),
        ),
      ),
    );
  }

  @override
  void dispose() {
    query.dispose();
    focus.dispose();
    scroll.dispose();
    super.dispose();
  }

  void change(int index) {
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() => filter = index);
  }

  Future<void> open(Shop shop) async {
    if (opening) return;
    opening = true;
    focus.unfocus();
    try {
      final current = journal.active;
      if (current?.id != shop.id) {
        final confirmed = await confirmStore(
          context,
          current: current,
          next: shop,
        );
        if (!mounted || !confirmed) return;
      }
      await journal.checkIn(shop.id, replacing: current?.sessionId);
      if (!mounted) return;
      if (journal.active?.id != shop.id) throw const StaleSession();
      await _showDetails(shop.id);
    } on StaleSession {
      if (mounted) {
        notice(
          context,
          'The active store changed. Please review your check-in.',
          error: true,
        );
      }
    } catch (_) {
      if (mounted) {
        notice(
          context,
          'Could not check in. Check device storage and try again.',
          error: true,
        );
      }
    } finally {
      opening = false;
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: journal,
    builder: (context, _) {
      final width = MediaQuery.sizeOf(context).width;
      final roomy =
          width > 800 && MediaQuery.textScalerOf(context).scale(14) < 18;
      final term = query.text.toLowerCase().trim();
      final shops = journal.shops
          .where(
            (s) =>
                (filter == 0 || (filter == 1 ? s.today : s.totalPending > 0)) &&
                '${s.name} ${s.area}'.toLowerCase().contains(term),
          )
          .toList();
      final search = TextField(
        controller: query,
        focusNode: focus,
        onChanged: (_) => change(filter),
        style: label(15, weight: FontWeight.w500),
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Search shops or areas',
          prefixIcon: Icon(LucideIcons.search, size: 19, color: context.sub),
          suffixIcon: query.text.isNotEmpty
              ? IconButton(
                  tooltip: 'Clear search',
                  icon: Icon(LucideIcons.x, size: 18),
                  onPressed: () {
                    query.clear();
                    change(filter);
                  },
                )
              : roomy
              ? Center(
                  widthFactor: 1,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(color: context.line),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text('/', style: mono(13)),
                  ),
                )
              : null,
        ),
      );
      final tabs = _Filters(filter, change);
      final count = roomy ? 2 : 1;
      final next =
          journal.active ?? shops.where((shop) => !shop.today).firstOrNull;
      final showNext =
          width <= 700 &&
          (journal.active != null || (filter == 0 && term.isEmpty)) &&
          MediaQuery.viewInsetsOf(context).bottom == 0 &&
          MediaQuery.sizeOf(context).height > 550;
      return CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.slash): () {
            if (!focus.hasFocus) focus.requestFocus();
          },
          const SingleActivator(LogicalKeyboardKey.escape): () {
            query.clear();
            change(filter);
            focus.unfocus();
          },
        },
        child: Focus(
          autofocus: true,
          child: Shell(
            journal: journal,
            bottom: showNext && next != null
                ? _NextStop(next, () => open(next))
                : null,
            child: ListView.builder(
              controller: scroll,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                width > 650 ? 20 : 16,
                width > 650 ? 26 : 17,
                width > 650 ? 20 : 16,
                42 + MediaQuery.paddingOf(context).bottom,
              ),
              itemCount: shops.isEmpty ? 2 : 1 + (shops.length / count).ceil(),
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _RouteHeader(
                        journal,
                        () => syncDashboard(this.context, journal),
                      ),
                      if (width > 700 && journal.active != null) ...[
                        const SizedBox(height: 20),
                        _NextStop(next!, () => open(next)),
                      ],
                      SizedBox(height: roomy ? 30 : 22),
                      if (roomy)
                        Row(
                          children: [
                            Expanded(
                              child: Text('Nearby shops', style: heading(28)),
                            ),
                            SizedBox(width: 320, child: search),
                          ],
                        )
                      else
                        search,
                      SizedBox(height: roomy ? 16 : 12),
                      Row(
                        children: [
                          Expanded(child: tabs),
                          if (roomy) ...[
                            const SizedBox(width: 20),
                            Icon(
                              LucideIcons.arrowDownWideNarrow,
                              size: 16,
                              color: context.sub,
                            ),
                            const SizedBox(width: 7),
                            Text(
                              'Nearest first',
                              style: label(13, color: context.sub),
                            ),
                          ],
                        ],
                      ),
                      SizedBox(height: roomy ? 20 : 15),
                    ],
                  );
                }
                if (shops.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 48),
                    child: Column(
                      children: [
                        Icon(LucideIcons.searchX, size: 34, color: context.sub),
                        const SizedBox(height: 16),
                        Text(
                          term.isNotEmpty
                              ? 'No matching shops'
                              : filter == 2
                              ? 'All caught up'
                              : 'No visits today',
                          style: heading(21),
                        ),
                        TextButton(
                          onPressed: () {
                            query.clear();
                            change(0);
                          },
                          child: const Text('Show all nearby shops'),
                        ),
                      ],
                    ),
                  );
                }
                final start = (index - 1) * count;
                Widget card(int i) => _ShopCard(shops[i], () => open(shops[i]));
                return Padding(
                  padding: EdgeInsets.only(bottom: roomy ? 22 : 17),
                  child: roomy
                      ? IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(child: card(start)),
                              const SizedBox(width: 18),
                              Expanded(
                                child: start + 1 < shops.length
                                    ? card(start + 1)
                                    : const SizedBox.shrink(),
                              ),
                            ],
                          ),
                        )
                      : card(start),
                );
              },
            ),
          ),
        ),
      );
    },
  );
}

class _NextStop extends StatelessWidget {
  const _NextStop(this.shop, this.onTap);
  final Shop shop;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 360;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(compact ? 0 : 16),
        border: Border.all(color: context.line),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shop.checkedIn != null
                          ? 'Checked in · ${clockText(shop.checkedIn!)}'
                          : 'Next stop · ${shop.distance}',
                      style: mono(11.5, color: context.sub),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      shop.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: heading(compact ? 15 : 16.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 125,
                child: JournalButton(
                  shop.checkedIn != null ? 'Resume' : 'Check in',
                  shop.checkedIn != null
                      ? LucideIcons.arrowRight
                      : LucideIcons.mapPinCheck,
                  onTap,
                  primary: true,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RouteHeader extends StatelessWidget {
  const _RouteHeader(this.journal, this.onSync);
  final VoidCallback onSync;
  final Journal journal;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final wide = box.maxWidth > 640;
      final tiny = box.maxWidth < 340;
      final largeType = MediaQuery.textScalerOf(context).scale(14) > 17;
      final total = journal.shops.length;
      return DecoratedBox(
        decoration: context.surface(
          color: context.dark ? const Color(0xFF1A3831) : forest,
          corner: 22,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(19),
          child: Stack(
            children: [
              if (!largeType)
                Positioned(
                  right: wide
                      ? 0
                      : tiny
                      ? -15
                      : -9,
                  top: wide ? null : 4,
                  bottom: wide ? 0 : null,
                  width: wide
                      ? box.maxWidth * .49
                      : (box.maxWidth * .48).clamp(114, 205),
                  child: AspectRatio(
                    aspectRatio: 470 / 180,
                    child: const RepaintBoundary(
                      child: CustomPaint(painter: StreetArt()),
                    ),
                  ),
                ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  wide ? 29 : 18,
                  wide ? 23 : 17,
                  wide ? 26 : 18,
                  wide ? 24 : 16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(LucideIcons.calendarDays, color: straw, size: 15),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            DateFormat(wide ? 'EEEE, d MMMM y' : 'EEE, d MMM y')
                                .format(DateTime.now())
                                .toUpperCase(),
                            style: mono(
                              tiny ? 10.5 : 12,
                              color: const Color(0xFFFFD196),
                            ).copyWith(letterSpacing: .7),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Today’s route',
                      style: heading(
                        wide
                            ? 39
                            : tiny
                            ? 23
                            : 27,
                        color: white,
                      ),
                    ),
                    SizedBox(height: wide ? 12 : 10),
                    Wrap(
                      spacing: wide
                          ? 18
                          : tiny
                          ? 8
                          : 12,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: '${journal.today} / $total',
                                style: label(
                                  wide ? 17 : 15,
                                  color: white,
                                  weight: FontWeight.w800,
                                ),
                              ),
                              TextSpan(
                                text: tiny ? '  visited' : '  shops visited',
                                style: label(
                                  wide ? 15 : 13,
                                  color: white,
                                  weight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        SyncAllButton(journal, wide: wide, onSync: onSync),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: wide ? box.maxWidth * .42 : null,
                      child: Row(
                        spacing: 5,
                        children: List.generate(
                          total,
                          (i) => Expanded(
                            child: Container(
                              height: 7,
                              decoration: BoxDecoration(
                                color: i < journal.today
                                    ? const Color(0xFFFF8556)
                                    : const Color(0xFF4D6961),
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (MediaQuery.sizeOf(context).width <= 650) ...[
                      const SizedBox(height: 11),
                      Row(
                        children: [
                          Icon(
                            LucideIcons.shieldCheck,
                            size: 14,
                            color: Color(0xFFB8DFCF),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Saved locally',
                            style: label(12, color: const Color(0xFFB8DFCF)),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _Filters extends StatelessWidget {
  const _Filters(this.selected, this.onChanged);
  final int selected;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final small = box.maxWidth < 485;
      final tiny = box.maxWidth < 355;
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 0; i < 3; i++)
            Flexible(
              fit: small ? FlexFit.tight : FlexFit.loose,
              child: Padding(
                padding: EdgeInsets.only(
                  right: i == 2
                      ? 0
                      : small
                      ? 5
                      : 9,
                ),
                child: Semantics(
                  selected: selected == i,
                  button: true,
                  child: Material(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: selected == i ? context.selected : context.line,
                        width: 1.15,
                      ),
                    ),
                    color: selected == i ? context.selected : context.card,
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => onChanged(i),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        padding: EdgeInsets.symmetric(
                          horizontal: small ? 2 : 14,
                          vertical: 8,
                        ),
                        child: Row(
                          mainAxisSize: small
                              ? MainAxisSize.max
                              : MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (!small) ...[
                              Icon(
                                [
                                  LucideIcons.mapPin,
                                  LucideIcons.circleCheck,
                                  LucideIcons.refreshCw,
                                ][i],
                                size: 16,
                                color: selected == i ? white : context.accent,
                              ),
                              const SizedBox(width: 8),
                            ],
                            Flexible(
                              child: Text(
                                [
                                  'All nearby',
                                  'Visited today',
                                  'Pending sync',
                                ][i],
                                textAlign: TextAlign.center,
                                style: label(
                                  tiny
                                      ? 11.8
                                      : small
                                      ? 12.8
                                      : 14,
                                  color: selected == i ? white : context.accent,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _ShopCard extends StatelessWidget {
  const _ShopCard(this.shop, this.onTap);
  final Shop shop;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final small = MediaQuery.sizeOf(context).width < 412;
    final narrow = MediaQuery.sizeOf(context).width < 362;
    return Semantics(
      button: true,
      hint: 'Check in and view visit history',
      child: DecoratedBox(
        decoration: context.surface(active: shop.checkedIn != null),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            hoverColor: const Color(0x0F1E3A34),
            child: Padding(
              padding: EdgeInsets.all(small ? 17 : 23),
              child: Row(
                children: [
                  ShopStamp(
                    shop.id,
                    size: narrow
                        ? 51
                        : small
                        ? 64
                        : 78,
                  ),
                  SizedBox(width: small ? 14 : 20),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(shop.name, style: heading(small ? 18 : 20.5)),
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            Icon(
                              LucideIcons.mapPin,
                              size: 14,
                              color: context.signal,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                '${shop.area}  ·  ${shop.distance}',
                                style: label(
                                  13.5,
                                  color: context.sub,
                                  weight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 9,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (shop.checkedIn != null)
                              Text(
                                'Checked in',
                                style: label(13, color: context.success),
                              ),
                            StatusPill(shop.dashboardStatus),
                            if (shop.draft)
                              Text(
                                'Draft',
                                style: label(12, color: context.signal),
                              )
                            else if (shop.visited != null)
                              Text(
                                shop.today
                                    ? clockText(shop.visited!)
                                    : DateFormat('d MMM').format(shop.visited!),
                                style: mono(11.5),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    LucideIcons.chevronRight,
                    size: 20,
                    color: context.accent,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
