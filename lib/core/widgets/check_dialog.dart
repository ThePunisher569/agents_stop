import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models.dart';
import '../theme.dart';
import 'artwork.dart';
import 'common.dart';

Future<bool> confirmStore(
  BuildContext context, {
  Shop? current,
  Shop? next,
}) async {
  final shop = next ?? current!;
  final leaving = next == null;
  final switching = next != null && current != null;
  final title = leaving
      ? 'Check out?'
      : switching
      ? 'Switch stores?'
      : 'Check in?';
  final action = leaving
      ? 'Check out'
      : switching
      ? 'Check out & switch'
      : 'Check in';
  final explanation = leaving
      ? 'End this check-in? Your visit history, drafts and basket will stay on this device.'
      : switching
      ? 'This will check you out of ${current.name} and check you in here. Your basket and drafts will be kept.'
      : 'Start a visit here to log outcomes, view history and add products to your basket.';
  return await showDialog<bool>(
        context: context,
        builder: (ctx) => Dialog(
          insetPadding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 414),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(26, 26, 26, 17),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ShopStamp(shop.id, size: 82),
                  const SizedBox(height: 19),
                  Text(title, style: heading(27)),
                  const SizedBox(height: 9),
                  Text(
                    shop.name,
                    style: label(
                      18,
                      color: ctx.accent,
                      weight: FontWeight.w700,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${shop.area} · ${shop.distance}',
                    style: label(14, color: ctx.sub),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    explanation,
                    style: label(
                      15,
                      color: ctx.sub,
                      weight: FontWeight.w500,
                    ).copyWith(height: 1.5),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  JournalButton(
                    action,
                    leaving ? LucideIcons.logOut : LucideIcons.mapPinCheck,
                    () => Navigator.pop(ctx, true),
                    primary: true,
                    key: const ValueKey('confirm-store'),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ) ??
      false;
}
