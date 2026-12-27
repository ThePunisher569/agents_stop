import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../theme.dart';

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

class StatusPill extends StatelessWidget {
  const StatusPill(this.state, {super.key, this.code});
  final SyncState? state;
  final int? code;
  @override
  Widget build(BuildContext context) {
    final (base, tint, icon) = switch (state) {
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
    final fg = context.dark
        ? switch (state) {
            SyncState.synced => context.success,
            SyncState.saved => straw,
            SyncState.failed => const Color(0xFFFFA69A),
            SyncState.syncing => const Color(0xFF9CBFFF),
            null => context.sub,
          }
        : base;
    final bg = context.dark ? fg.withValues(alpha: .12) : tint;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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
    final bg = primary ? brick : context.selected;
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
  bool enableDrag = true,
}) {
  if (MediaQuery.sizeOf(context).width > 650) {
    return showDialog<T>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: context.card,
        insetPadding: const EdgeInsets.all(24),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: context.line),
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
    enableDrag: enableDrag,
    useSafeArea: true,
    backgroundColor: context.card,
    showDragHandle: false,
    builder: (context) => Padding(
      padding: MediaQuery.viewInsetsOf(context),
      child: SafeArea(top: false, child: child),
    ),
  );
}

class PanelTitle extends StatelessWidget {
  const PanelTitle(
    this.title, {
    super.key,
    this.disabled = false,
    this.onClose,
  });
  final VoidCallback? onClose;
  final String title;
  final bool disabled;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(title, style: heading(24))),
      IconButton(
        tooltip: 'Close',
        onPressed: disabled ? null : onClose ?? () => Navigator.pop(context),
        icon: const Icon(LucideIcons.x, size: 21),
      ),
    ],
  );
}
