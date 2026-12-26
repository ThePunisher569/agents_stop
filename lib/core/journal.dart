import 'package:material_ui/material_ui.dart';

import 'database/journal_db.dart';
import 'models.dart';
import 'network/sync_service.dart';

class Journal extends ChangeNotifier {
  Journal(this.store, {OutcomeProvider? respond, this.resetDemo})
    : sync = SyncService(store, respond: respond);
  final Future<void> Function()? resetDemo;
  final JournalDb store;
  final SyncService sync;
  int? lastOpenedId;
  List<Shop> shops = const [];
  final _history = <int, List<Visit>>{};
  List<Visit> history(int id) => _history[id] ?? const [];
  Shop shop(int id) => shops.firstWhere((s) => s.id == id);
  int get pending => shops.fold(0, (sum, shop) => sum + shop.pending);
  int get today => shops.where((s) => s.today).length;

  Future<void> refresh([int? id]) async {
    final result = await store.shops(DateTime.now());
    if (id != null) _history[id] = await store.history(id);
    shops = result;
    notifyListeners();
  }

  Future<void> checkIn(int id) async {
    await store.checkIn(id, DateTime.now());
    lastOpenedId = id;
    await refresh(id);
  }

  // Finish updating the dashboard even if the agent has left the shop.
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
