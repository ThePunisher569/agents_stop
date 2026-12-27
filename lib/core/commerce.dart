import 'dart:convert';

import 'package:intl/intl.dart';

import 'models.dart';

final _rupees = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 2,
);
String money(int paise) =>
    _rupees.format(paise / 100).replaceFirst(RegExp(r'\.00$'), '');

class Product {
  const Product(this.sku, this.name, this.unit, this.paise);
  final String sku, name, unit;
  final int paise;
}

// Stable SKUs, with prices in paise. Catalogs are available without a network.
const catalogs = <int, List<Product>>{
  1: [
    Product('rice', 'Basmati rice', '1 kg bag', 14500),
    Product('tea', 'Assam tea', '250 g pack', 12000),
    Product('oil', 'Sunflower oil', '1 L bottle', 16800),
    Product('cookies', 'Butter biscuits', '200 g pack', 4500),
  ],
  2: [
    Product('milk', 'Fresh milk', '500 ml pouch', 3200),
    Product('bread', 'Whole wheat bread', '400 g loaf', 5500),
    Product('tea', 'Masala tea', '100 g box', 6800),
    Product('soap', 'Bath soap', 'Pack of 3', 11500),
  ],
  3: [
    Product('paper', 'A4 copier paper', '500 sheets', 31500),
    Product('pen', 'Blue gel pens', 'Box of 10', 12000),
    Product('book', 'Ruled notebook', '180 pages', 8500),
    Product('clip', 'Binder clips', 'Pack of 12', 5400),
  ],
  4: [
    Product('bread', 'Milk bread', '400 g loaf', 4800),
    Product('croissant', 'Butter croissant', '1 piece', 8500),
    Product('cookies', 'Choco chip cookies', 'Box of 6', 16000),
    Product('cake', 'Vanilla sponge', '250 g cake', 18000),
  ],
  5: [
    Product('plant', 'Coriander seeds', '50 g pouch', 4500),
    Product('flower', 'Marigold seeds', '20 g pack', 6500),
    Product('water', 'Watering can', '5 L', 29500),
    Product('tool', 'Garden trowel', 'Stainless steel', 21000),
  ],
  6: [
    Product('aid', 'First aid kit', 'Travel size', 32500),
    Product('bandage', 'Adhesive bandages', 'Pack of 20', 8000),
    Product('soap', 'Hand wash', '200 ml pump', 9900),
    Product('thermometer', 'Digital thermometer', '1 unit', 24500),
  ],
  7: [
    Product('paint', 'Wall paint', '1 L · Ivory', 42000),
    Product('brush', 'Paint brush', '2 inch', 9500),
    Product('hammer', 'Claw hammer', '450 g', 37500),
    Product('tool', 'Adjustable wrench', '8 inch', 29000),
  ],
};

class BasketLine {
  BasketLine(RowData row)
    : revision = row['revision'] as String,
      shopId = row['shop_id'] as int,
      storeName = row['store_name'] as String,
      product = Product(
        row['sku'] as String,
        row['name'] as String,
        row['unit'] as String,
        row['paise'] as int,
      ),
      quantity = row['quantity'] as int;
  final Product product;
  final int shopId, quantity;
  final String revision, storeName;
  int get subtotal => quantity * product.paise;
}

extension Totals on List<BasketLine> {
  int get total => fold(0, (sum, line) => sum + line.subtotal);
  int get units => fold(0, (sum, line) => sum + line.quantity);
  Map<int, List<BasketLine>> get byStore {
    final groups = <int, List<BasketLine>>{};
    for (final line in this) {
      (groups[line.shopId] ??= []).add(line);
    }
    return groups;
  }
}

enum PaymentMethod {
  cash('Cash'),
  upi('UPI'),
  card('Card');

  const PaymentMethod(this.label);
  final String label;
}

class Receipt {
  Receipt(RowData row)
    : id = row['id'] as int,
      method = row['method'] as String,
      time = fromMillis(row['paid_at'])!,
      total = row['amount'] as int,
      lines = (jsonDecode(row['items'] as String) as List)
          .map((item) => BasketLine(item as RowData))
          .toList();
  final int id, total;
  final String method;
  final DateTime time;
  final List<BasketLine> lines;
}

class StaleSession implements Exception {
  const StaleSession();
}

class BasketChanged implements Exception {
  const BasketChanged();
}
