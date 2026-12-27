import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme.dart';
import '../journal.dart';
import '../commerce.dart';
import '../../features/basket/basket.dart';
import 'artwork.dart';
import 'common.dart';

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
    final width = MediaQuery.sizeOf(context).width;
    final wide = width > 700;
    final online = journal.sync.online;
    final count = journal.basket.units;
    final text = online ? 'Online' : 'No signal';
    final tone = online ? context.success : context.signal;
    final dark = context.dark;
    return Scaffold(
      bottomNavigationBar: bottom,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: context.line)),
              ),
              child: Center(
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 1024),
                  padding: EdgeInsets.symmetric(
                    horizontal: wide ? 22 : 10,
                    vertical: wide ? 12 : 7,
                  ),
                  child: Row(
                    children: [
                      if (detail)
                        IconButton(
                          tooltip: 'Back to shops',
                          onPressed: () => Navigator.maybePop(context),
                          icon: const Icon(LucideIcons.arrowLeft),
                        )
                      else ...[
                        CustomPaint(
                          size: Size.square(wide ? 42 : 32),
                          painter: const Mark(),
                        ),
                        const SizedBox(width: 7),
                      ],
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            detail ? 'Shop details' : 'Field Journal',
                            style: heading(wide ? 26 : 21),
                          ),
                        ),
                      ),
                      if (wide) ...[
                        Icon(
                          LucideIcons.shieldCheck,
                          color: context.success,
                          size: 17,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          'Saved locally',
                          style: label(13, color: context.success),
                        ),
                        const SizedBox(width: 18),
                      ],
                      if (width >= 480)
                        Tooltip(
                          message: 'Simulate network availability',
                          child: TextButton.icon(
                            onPressed: journal.toggle,
                            icon: Icon(
                              online ? LucideIcons.wifi : LucideIcons.wifiOff,
                              size: 19,
                              color: tone,
                            ),
                            label: Text(text, style: label(14, color: tone)),
                          ),
                        )
                      else
                        IconButton(
                          tooltip: text,
                          onPressed: journal.toggle,
                          icon: Icon(
                            online ? LucideIcons.wifi : LucideIcons.wifiOff,
                            size: 20,
                            color: tone,
                          ),
                        ),
                      IconButton(
                        tooltip: dark ? 'Use light mode' : 'Use dark mode',
                        onPressed: () async {
                          try {
                            await journal.setTheme(
                              dark ? ThemeMode.light : ThemeMode.dark,
                            );
                          } catch (_) {
                            if (context.mounted) {
                              notice(
                                context,
                                'Could not save appearance.',
                                error: true,
                              );
                            }
                          }
                        },
                        icon: Icon(
                          dark ? LucideIcons.sun : LucideIcons.moon,
                          size: 20,
                        ),
                      ),
                      if (wide)
                        Container(
                          height: 24,
                          width: 1,
                          color: context.line,
                          margin: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                      Tooltip(
                        message: 'Open basket',
                        child: TextButton(
                          key: const ValueKey('basket'),
                          onPressed: () => panel<void>(
                            context,
                            BasketPanel(journal),
                            maxWidth: 610,
                          ),
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.symmetric(
                              horizontal: wide ? 17 : 8,
                            ),
                            backgroundColor: wide
                                ? context.selected
                                : Colors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Badge(
                                isLabelVisible: !wide && count > 0,
                                backgroundColor: brick,
                                textColor: white,
                                label: Text(count > 99 ? '99+' : '$count'),
                                child: Icon(
                                  LucideIcons.shoppingBasket,
                                  size: 22,
                                  color: wide ? white : context.accent,
                                ),
                              ),
                              if (wide) ...[
                                const SizedBox(width: 9),
                                Text('Basket', style: label(14, color: white)),
                                const SizedBox(width: 9),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xff426b5e),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '$count',
                                    style: label(12, color: white),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (!online)
              Container(
                width: double.infinity,
                color: context.signal.withValues(alpha: .1),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                child: Text(
                  'No signal · Visits and basket changes are saved locally',
                  style: label(13, color: context.signal),
                  textAlign: TextAlign.center,
                ),
              ),
            Expanded(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1024),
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
