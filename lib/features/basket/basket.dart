import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/commerce.dart';
import '../../core/database/store_operations.dart';
import '../../core/journal.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/tabs.dart';
import 'products.dart';

class BasketPanel extends StatefulWidget {
  const BasketPanel(this.journal, {super.key});
  final Journal journal;
  @override
  State<BasketPanel> createState() => _BasketPanelState();
}

class _BasketPanelState extends State<BasketPanel> {
  Journal get journal => widget.journal;
  bool log = false;
  String? error;
  Receipt? latest;
  late Future<List<Receipt>> payments;
  Future<void> change(BasketLine line, int quantity) async {
    setState(() => error = null);
    try {
      await journal.updateLine(line, quantity);
    } catch (_) {
      if (mounted) {
        setState(
          () => error =
              'Could not change this item. Review the basket and try again.',
        );
      }
    }
  }

  Future<void> checkout() async {
    final reviewed = journal.basket;
    final method = await showDialog<PaymentMethod>(
      context: context,
      builder: (_) => _PaymentDialog(reviewed),
    );
    if (!mounted || method == null) return;
    setState(() => error = null);
    try {
      final receipt = await journal.pay(reviewed, method);
      if (!mounted) return;
      setState(() {
        latest = receipt;
        payments = journal.store.receipts();
        log = true;
      });
    } on BasketChanged {
      if (mounted) {
        setState(
          () => error =
              'The basket changed. Review the new total before confirming.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Could not save the payment. Check the payment log before retrying.',
        );
      }
    }
  }

  Widget empty(IconData icon, String title, String message) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 46, horizontal: 18),
    child: Column(
      children: [
        Icon(icon, size: 40, color: context.accent),
        const SizedBox(height: 18),
        Text(title, style: heading(22), textAlign: TextAlign.center),
        const SizedBox(height: 10),
        Text(
          message,
          style: label(15, color: context.sub),
          textAlign: TextAlign.center,
        ),
      ],
    ),
  );

  Widget _history() => FutureBuilder<List<Receipt>>(
    future: payments,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return empty(
          LucideIcons.circleAlert,
          'Unable to read payments',
          'Please reopen the basket.',
        );
      }
      if (!snapshot.hasData) {
        return const LinearProgressIndicator();
      }
      final receipts = snapshot.requireData;
      if (receipts.isEmpty) {
        return empty(
          LucideIcons.receiptText,
          'No payments yet',
          'Your confirmed mock payments will appear here.',
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (latest != null)
            Container(
              padding: const EdgeInsets.all(18),
              margin: const EdgeInsets.only(top: 6, bottom: 12),
              decoration: BoxDecoration(
                color: context.positiveBg,
                borderRadius: radius,
              ),
              child: Row(
                children: [
                  Icon(LucideIcons.circleCheck, color: context.success),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Mock payment logged · ${money(latest!.total)}',
                      style: label(15, color: context.success),
                    ),
                  ),
                ],
              ),
            ),
          for (final item in receipts)
            _ReceiptTile(item, expanded: item.id == latest?.id),
        ],
      );
    },
  );

  Widget _item(BasketLine line, bool busy) => Container(
    key: ValueKey('${line.shopId}-${line.product.sku}'),
    padding: const EdgeInsets.all(15),
    margin: const EdgeInsets.only(bottom: 12),
    decoration: context.surface(shadow: false),
    child: Column(
      children: [
        Row(
          children: [
            ProductIcon(line.product, size: 46),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    line.product.name,
                    style: label(16, weight: FontWeight.w700),
                  ),
                  Text(
                    '${line.product.unit} · ${money(line.product.paise)}',
                    style: label(13, color: context.sub),
                  ),
                ],
              ),
            ),
            if (line.quantity > 1)
              IconButton(
                tooltip: 'Remove ${line.product.name}',
                onPressed: busy ? null : () => change(line, 0),
                icon: Icon(LucideIcons.trash2, color: context.signal, size: 18),
              ),
          ],
        ),
        const SizedBox(height: 13),
        Row(
          children: [
            QuantityControl(line, (n) => change(line, n), disabled: busy),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                money(line.subtotal),
                style: heading(18),
                textAlign: TextAlign.right,
              ),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _items(List<BasketLine> lines, bool busy) => lines.isEmpty
      ? empty(
          LucideIcons.shoppingBasket,
          'Your basket is empty',
          'Check in to a store and add items from Products.',
        )
      : Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final group in lines.byStore.values) ...[
              Padding(
                padding: const EdgeInsets.only(top: 13, bottom: 10),
                child: Row(
                  children: [
                    Icon(LucideIcons.store, color: context.accent, size: 18),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(group.first.storeName, style: heading(17)),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      money(group.total),
                      style: label(15, color: context.accent),
                    ),
                  ],
                ),
              ),
              for (final line in group) _item(line, busy),
            ],
          ],
        );

  Widget _body(BuildContext context, BoxConstraints constraints) {
    final busy = journal.updatingBasket;
    final lines = journal.basket;
    final compact = constraints.maxWidth < 450;
    // On short landscape displays the fixed controls would crowd out the list.
    final scrollAll =
        constraints.maxHeight < 460 ||
        MediaQuery.textScalerOf(context).scale(14) > 20;
    final body = log ? _history() : _items(lines, busy);
    final panel = Padding(
      padding: EdgeInsets.fromLTRB(
        compact ? 17 : 26,
        15,
        compact ? 17 : 26,
        20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PanelTitle('Agent basket', disabled: busy),
          const SizedBox(height: 12),
          JournalTabs(
            labels: ['Items (${lines.units})', 'Payment log'],
            icons: const [LucideIcons.shoppingBasket, LucideIcons.receiptText],
            selected: log ? 1 : 0,
            onSelect: (i) => setState(() {
              if (!log && i == 1) payments = journal.store.receipts();
              log = i == 1;
              error = null;
            }),
          ),
          const SizedBox(height: 12),
          if (scrollAll)
            body
          else
            Flexible(
              child: SingleChildScrollView(key: ValueKey(log), child: body),
            ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(error!, style: label(14, color: context.signal)),
            ),
          if (!log && lines.isNotEmpty) ...[
            Divider(height: 22, color: context.line),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Total · ${lines.units} ${lines.units == 1 ? 'item' : 'items'}',
                    style: label(16),
                  ),
                ),
                Text(money(lines.total), style: heading(24)),
              ],
            ),
            const SizedBox(height: 14),
            JournalButton(
              'Basket checkout',
              LucideIcons.shoppingBag,
              busy ? null : checkout,
              primary: true,
            ),
          ],
          if (log || lines.isEmpty)
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Done'),
            ),
        ],
      ),
    );
    return PopScope(
      canPop: !busy,
      child: scrollAll ? SingleChildScrollView(child: panel) : panel,
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: journal,
    builder: (_, _) => LayoutBuilder(builder: _body),
  );
}

class _PaymentDialog extends StatefulWidget {
  const _PaymentDialog(this.lines);
  final List<BasketLine> lines;
  @override
  State<_PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<_PaymentDialog> {
  PaymentMethod selected = PaymentMethod.cash;
  @override
  Widget build(BuildContext context) => Dialog(
    insetPadding: const EdgeInsets.all(18),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 450),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(23),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Confirm basket checkout', style: heading(24)),
            const SizedBox(height: 14),
            Text(
              'This will save a mock payment and empty your basket. No money will move. Store check-ins are unaffected.',
              style: label(15, color: context.sub),
            ),
            const SizedBox(height: 16),
            for (final group in widget.lines.byStore.values)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(group.first.storeName, style: label(14)),
                    ),
                    const SizedBox(width: 8),
                    Text(money(group.total), style: label(15)),
                  ],
                ),
              ),
            Divider(height: 28, color: context.line),
            Text(
              'Total  ${money(widget.lines.total)}',
              style: heading(23, color: context.accent),
            ),
            const SizedBox(height: 23),
            Text('Mock payment method', style: label(15)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 9,
              runSpacing: 6,
              children: [
                for (final method in PaymentMethod.values)
                  ChoiceChip(
                    label: Text(method.label),
                    selected: method == selected,
                    showCheckmark: false,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 12,
                    ),
                    selectedColor: context.selected,
                    labelStyle: label(
                      14,
                      color: method == selected ? white : context.accent,
                    ),
                    avatar: Icon(
                      method == selected
                          ? LucideIcons.circleCheck
                          : [
                              LucideIcons.banknote,
                              LucideIcons.qrCode,
                              LucideIcons.creditCard,
                            ][method.index],
                      color: method == selected ? white : context.accent,
                      size: 17,
                    ),
                    onSelected: (_) => setState(() => selected = method),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            JournalButton(
              'Confirm mock payment',
              LucideIcons.receiptText,
              () => Navigator.pop(context, selected),
              primary: true,
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ReceiptTile extends StatelessWidget {
  const _ReceiptTile(this.payment, {required this.expanded});
  final Receipt payment;
  final bool expanded;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    decoration: context.surface(shadow: false),
    child: ExpansionTile(
      initiallyExpanded: expanded,
      shape: const Border(),
      collapsedShape: const Border(),
      tilePadding: const EdgeInsets.symmetric(horizontal: 17, vertical: 7),
      title: Text(
        '${money(payment.total)} · ${payment.method}',
        style: heading(18),
      ),
      subtitle: Text(
        'Mock #${payment.id} · ${dayTime(payment.time)}',
        style: mono(12, color: context.sub),
      ),
      childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final group in payment.lines.byStore.values) ...[
          Divider(color: context.line, height: 24),
          Text(group.first.storeName, style: label(15, color: context.accent)),
          for (final line in group)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text('${line.quantity} × ${line.product.name}'),
                  ),
                  Text(money(line.subtotal)),
                ],
              ),
            ),
        ],
      ],
    ),
  );
}
