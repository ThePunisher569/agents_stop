import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/commerce.dart';
import '../../core/journal.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';

class ProductIcon extends StatelessWidget {
  const ProductIcon(this.product, {super.key, this.size = 54});
  final Product product;
  final double size;
  @override
  Widget build(BuildContext context) {
    final icon = switch (product.sku) {
      'tea' => LucideIcons.coffee,
      'oil' => LucideIcons.droplet,
      'cookies' => LucideIcons.cookie,
      'rice' => LucideIcons.wheat,
      'milk' => LucideIcons.milk,
      'bread' => LucideIcons.sandwich,
      'soap' => LucideIcons.bubbles,
      'paper' => LucideIcons.files,
      'pen' => LucideIcons.penLine,
      'book' => LucideIcons.notebook,
      'clip' => LucideIcons.paperclip,
      'croissant' => LucideIcons.croissant,
      'cake' => LucideIcons.cakeSlice,
      'plant' => LucideIcons.sprout,
      'flower' => LucideIcons.flower2,
      'water' => LucideIcons.droplets,
      'aid' => LucideIcons.briefcaseMedical,
      'bandage' => LucideIcons.bandage,
      'thermometer' => LucideIcons.thermometer,
      'paint' => LucideIcons.paintBucket,
      'brush' => LucideIcons.paintbrush,
      'hammer' => LucideIcons.hammer,
      _ => LucideIcons.wrench,
    };
    final colors = context.dark
        ? const [
            Color(0xff9ae4c6),
            Color(0xffffb68f),
            Color(0xffbcb5ff),
            Color(0xffffd17f),
          ]
        : const [
            Color(0xff136750),
            Color(0xffb54121),
            Color(0xff6452a4),
            Color(0xff935508),
          ];
    final color = colors[product.sku.codeUnits.reduce((a, b) => a + b) % 4];
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: context.dark ? 0.16 : .10),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Icon(icon, size: size * .50, color: color),
    );
  }
}

class QuantityControl extends StatelessWidget {
  const QuantityControl(
    this.line,
    this.onChange, {
    super.key,
    required this.disabled,
  });
  final BasketLine line;
  final bool disabled;
  final ValueChanged<int> onChange;
  @override
  Widget build(BuildContext context) {
    final q = line.quantity;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.soft,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: q == 1
                ? 'Remove ${line.product.name}'
                : 'Decrease ${line.product.name}',
            onPressed: disabled ? null : () => onChange(q - 1),
            icon: Icon(
              q == 1 ? LucideIcons.trash2 : LucideIcons.minus,
              size: 18,
              color: q == 1 ? context.signal : context.accent,
            ),
          ),
          Text('$q', style: label(16, weight: FontWeight.w700)),
          IconButton(
            tooltip: 'Increase ${line.product.name}',
            onPressed: disabled || q >= 999 ? null : () => onChange(q + 1),
            icon: const Icon(LucideIcons.plus, size: 18),
          ),
        ],
      ),
    );
  }
}

class ProductCard extends StatelessWidget {
  const ProductCard(this.journal, this.shop, this.product, {super.key});
  final Journal journal;
  final Shop shop;
  final Product product;
  @override
  Widget build(BuildContext context) {
    final line = journal.line(shop.id, product.sku);
    Future<void> update(int? q) async {
      try {
        if (line == null) {
          await journal.add(shop, product);
        } else {
          await journal.updateLine(line, q!);
        }
      } catch (_) {
        if (context.mounted) {
          notice(
            context,
            'Could not update the basket. Review the current quantity and try again.',
            error: true,
          );
        }
      }
    }

    final control = line == null
        ? FilledButton.icon(
            key: ValueKey('add-${product.sku}'),
            onPressed: journal.updatingBasket ? null : () => update(null),
            style: FilledButton.styleFrom(
              minimumSize: const Size(98, 48),
              backgroundColor: context.selected,
              foregroundColor: white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(LucideIcons.plus, size: 17),
            label: const Text('Add'),
          )
        : QuantityControl(line, update, disabled: journal.updatingBasket);
    return Container(
      margin: const EdgeInsets.only(bottom: 17),
      padding: const EdgeInsets.all(19),
      decoration: context.surface(),
      child: LayoutBuilder(
        builder: (context, box) {
          final stack =
              box.maxWidth < 325 ||
              MediaQuery.textScalerOf(context).scale(14) > 17;
          return Column(
            children: [
              Row(
                children: [
                  ProductIcon(product),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(product.name, style: heading(18)),
                        const SizedBox(height: 5),
                        Text(
                          product.unit,
                          style: label(14, color: context.sub),
                        ),
                        if (!stack) ...[
                          const SizedBox(height: 7),
                          Text(
                            money(product.paise),
                            style: label(
                              17,
                              color: context.accent,
                              weight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (!stack) ...[const SizedBox(width: 10), control],
                ],
              ),
              if (stack) ...[
                const SizedBox(height: 15),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        money(product.paise),
                        style: label(18, weight: FontWeight.w800),
                      ),
                    ),
                    control,
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
