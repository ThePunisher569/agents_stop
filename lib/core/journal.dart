import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'commerce.dart';
import 'database/journal_db.dart';
import 'database/store_operations.dart';
import 'models.dart';
import 'network/sync_service.dart';

class Journal extends ChangeNotifier {
  Journal(this.store, {OutcomeProvider? respond, this.resetDemo})
    : sync = SyncService(store, respond: respond);
  final Future<void> Function()? resetDemo;
  final JournalDb store;
  final SyncService sync;
  final appearance = ValueNotifier<ThemeMode>(ThemeMode.system);
  int? lastOpenedId;
  List<Shop> shops = const [];
  Shop? get active => shops.where((s) => s.sessionId != null).firstOrNull;
  final _history = <int, List<Visit>>{};
  List<Visit> history(int id) => _history[id] ?? const [];
  Shop shop(int id) => shops.firstWhere((s) => s.id == id);
  int _sharedPending = 0;
  bool _sharedSyncing = false;
  int get pending =>
      shops.fold(_sharedPending, (sum, shop) => sum + shop.totalPending);
  bool get hasSyncingRecords =>
      _sharedSyncing ||
      shops.any((s) => s.dashboardStatus == SyncState.syncing);
  int get today => shops.where((s) => s.today).length;
  List<BasketLine> basket = const [];
  bool updatingBasket = false;
  BasketLine? line(int id, String sku) =>
      basket.where((v) => v.shopId == id && v.product.sku == sku).firstOrNull;

  // Serialize reloads so a slow read cannot overwrite a more recent session.
  Future<void>? _tail;
  Future<void> refresh([int? id]) => _reload(id);
  Future<void> _reload(int? id, {bool allHistory = false}) async {
    final previous = _tail;
    final done = Completer<void>();
    _tail = done.future;
    try {
      if (previous != null) await previous;
      final result = await store.shops(DateTime.now());
      final lines = await store.basketLines();
      final shared = await store.unassignedChanges();
      final ids = <int>{?id, if (allHistory) ..._history.keys};
      for (final shop in ids) {
        _history[shop] = await store.history(shop);
      }
      _sharedPending = shared.count;
      _sharedSyncing = shared.syncing;
      shops = result;
      basket = lines;
      notifyListeners();
    } finally {
      if (identical(_tail, done.future)) _tail = null;
      done.complete();
    }
  }

  Future<void> checkIn(int id, {String? replacing}) async {
    try {
      await store.checkIn(id, DateTime.now(), replacing: replacing);
      lastOpenedId = id;
    } finally {
      await refresh(id);
    }
  }

  Future<void> checkOut(Shop current) async {
    try {
      await store.checkOut(current);
      lastOpenedId = null;
    } finally {
      await refresh();
    }
  }

  Future<void> setTheme(ThemeMode mode) async {
    await store.saveTheme(mode.name);
    appearance.value = mode;
  }

  Future<T> _changeBasket<T>(Future<T> Function() change) async {
    if (updatingBasket) throw const BasketChanged();
    updatingBasket = true;
    notifyListeners();
    try {
      return await change();
    } finally {
      try {
        await refresh();
      } finally {
        updatingBasket = false;
        notifyListeners();
      }
    }
  }

  Future<void> add(Shop shop, Product product) =>
      _changeBasket(() => store.addProduct(shop, product.sku));
  Future<void> updateLine(BasketLine line, int count) =>
      _changeBasket(() => store.setQuantity(line, count));
  Future<Receipt> pay(List<BasketLine> reviewed, PaymentMethod method) =>
      _changeBasket(() => store.pay(reviewed, method));

  Future<BatchReport> syncAll() async {
    if (sync.busy) return const BatchReport(SyncResult.busy);
    try {
      final result = sync.syncAll(
        onClaim: () => _reload(null, allHistory: true),
      );
      notifyListeners();
      return await result;
    } finally {
      await _reload(null, allHistory: true);
    }
  }

  Future<Report> syncVisits(int id, {VoidCallback? started}) async {
    final report = await sync.sync(
      id,
      onClaim: () async {
        await refresh(id);
        started?.call();
      },
    );
    await refresh(id);
    return report;
  }

  void toggle() {
    sync.online = !sync.online;
    notifyListeners();
  }
}
