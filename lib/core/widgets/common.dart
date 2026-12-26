import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../journal.dart';
import '../models.dart';
import '../theme.dart';
import 'artwork.dart';

String clockText(DateTime time) => DateFormat('HH:mm').format(time);
String dayTime(DateTime time) {
  final now = DateTime.now();
  final day = DateUtils.isSameDay(now, time)
      ? 'Today'
      : DateUtils.isSameDay(DateTime(now.year, now.month, now.day - 1), time)
      ? 'Yesterday'
      : DateFormat(now.year == time.year ? 'd MMM' : 'd MMM y').format(time);
  return '$day · ${clockText(time)}';
}

void notice(
  BuildContext context,
  String text, {
  String? action,
  VoidCallback? onTap,
  bool error = false,
}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.clearSnackBars();
  messenger.showSnackBar(
    SnackBar(
      width: MediaQuery.sizeOf(context).width > 600 ? 510 : null,
      duration: Duration(seconds: action == null ? 3 : 6),
      backgroundColor: error ? const Color(0xFF762A25) : forest,
      content: Text(text),
      action: action == null
          ? null
          : SnackBarAction(label: action, onPressed: onTap!),
    ),
  );
}

class Shell extends StatelessWidget {
  const Shell({
    super.key,
    required this.journal,
    required this.child,
    this.bottom,
    this.detail = false,
  });
  final Journal journal;
  final Widget child;
  final Widget? bottom;
  final bool detail;
  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width > 650;
    final online = journal.sync.online;
    return Scaffold(
      bottomNavigationBar: bottom,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Container(
              decoration: const BoxDecoration(
                color: paper,
                border: Border(bottom: BorderSide(color: Color(0xFFD9D7CD))),
              ),
              alignment: Alignment.center,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 1000),
                padding: EdgeInsets.symmetric(
                  horizontal: wide ? 20 : 14,
                  vertical: wide ? 11 : 6,
                ),
                child: Row(
                  children: [
                    if (detail) ...[
                      IconButton(
                        tooltip: 'Back to shops',
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(LucideIcons.arrowLeft),
                      ),
                      Expanded(
                        child: Text(
                          'Shop details',
                          style: heading(wide ? 23 : 19),
                        ),
                      ),
                    ] else ...[
                      CustomPaint(
                        size: Size.square(wide ? 40 : 34),
                        painter: const Mark(),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Field Journal',
                            style: heading(wide ? 26 : 22),
                          ),
                        ),
                      ),
                    ],
                    if (wide) ...[
                      const Icon(
                        LucideIcons.shieldCheck,
                        size: 17,
                        color: emerald,
                      ),
                      const SizedBox(width: 6),
                      Text('Saved locally', style: label(13, color: emerald)),
                      Container(
                        height: 23,
                        width: 1,
                        color: const Color(0xFFCCCFC7),
                        margin: const EdgeInsets.symmetric(horizontal: 20),
                      ),
                    ],
                    Tooltip(
                      message: 'Simulate network availability',
                      child: Semantics(
                        toggled: online,
                        button: true,
                        child: InkWell(
                          onTap: journal.toggle,
                          borderRadius: radius,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 48),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(width: 5),
                                Icon(
                                  online
                                      ? LucideIcons.wifi
                                      : LucideIcons.wifiOff,
                                  color: online ? emerald : brick,
                                  size: 18,
                                ),
                                const SizedBox(width: 7),
                                Text(
                                  online ? 'Online' : 'No signal',
                                  style: label(14),
                                ),
                                const SizedBox(width: 10),
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  width: 40,
                                  height: 24,
                                  padding: const EdgeInsets.all(3),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(20),
                                    color: online ? emerald : muted,
                                  ),
                                  child: AnimatedAlign(
                                    duration: const Duration(milliseconds: 180),
                                    alignment: online
                                        ? Alignment.centerRight
                                        : Alignment.centerLeft,
                                    child: const DecoratedBox(
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: white,
                                      ),
                                      child: SizedBox.square(dimension: 18),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1000),
                  child: child,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill(this.state, {super.key, this.code});
  final SyncState? state;
  final int? code;
  @override
  Widget build(BuildContext context) {
    final (fg, bg, icon) = switch (state) {
      SyncState.synced => (
        emerald,
        const Color(0xFFE2F4EA),
        LucideIcons.circleCheck,
      ),
      SyncState.saved => (
        const Color(0xFF935200),
        const Color(0xFFFFF0D4),
        LucideIcons.cloudOff,
      ),
      SyncState.failed => (
        const Color(0xFFB82825),
        const Color(0xFFFDE9E6),
        LucideIcons.circleAlert,
      ),
      SyncState.syncing => (
        const Color(0xFF1D4ED8),
        const Color(0xFFEFF6FF),
        LucideIcons.refreshCw,
      ),
      null => (muted, const Color(0xFFF0F1EE), LucideIcons.circleDashed),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (state == SyncState.syncing)
            SizedBox.square(
              dimension: 13,
              child: CircularProgressIndicator(strokeWidth: 1.6, color: fg),
            )
          else
            Icon(icon, color: fg, size: 14),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              state == SyncState.failed && code != null
                  ? 'Failed $code'
                  : state?.label ?? 'Not visited',
              style: label(12.5, color: fg),
            ),
          ),
        ],
      ),
    );
  }
}

class JournalButton extends StatelessWidget {
  const JournalButton(
    this.text,
    this.icon,
    this.action, {
    super.key,
    this.primary = false,
    this.busy = false,
  });
  final String text;
  final IconData icon;
  final VoidCallback? action;
  final bool primary, busy;
  @override
  Widget build(BuildContext context) {
    final bg = primary ? brick : forest;
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        onPressed: busy ? null : action,
        style: FilledButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: white,
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: label(16, weight: FontWeight.w700),
        ),
        icon: busy
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(icon, size: 19),
        label: Text(text),
      ),
    );
  }
}

Future<T?> panel<T>(
  BuildContext context,
  Widget child, {
  double maxWidth = 550,
}) {
  if (MediaQuery.sizeOf(context).width > 650) {
    return showDialog<T>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: white,
        insetPadding: const EdgeInsets.all(24),
        clipBehavior: Clip.antiAlias,
        shape: const RoundedRectangleBorder(
          borderRadius: radius,
          side: cardEdge,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: child,
        ),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: white,
    showDragHandle: false,
    builder: (context) => Padding(
      padding: MediaQuery.viewInsetsOf(context),
      child: SafeArea(top: false, child: child),
    ),
  );
}

class PanelTitle extends StatelessWidget {
  const PanelTitle(this.title, {super.key, this.disabled = false});
  final String title;
  final bool disabled;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(title, style: heading(23))),
      IconButton(
        tooltip: 'Close',
        onPressed: disabled ? null : () => Navigator.pop(context),
        icon: const Icon(LucideIcons.x, size: 21),
      ),
    ],
  );
}
