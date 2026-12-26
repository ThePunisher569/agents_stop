import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'core/database/journal_db.dart';
import 'core/journal.dart';
import 'core/models.dart';
import 'core/seed/mock_data_seeder.dart';
import 'core/theme.dart';
import 'core/widgets/artwork.dart';
import 'features/shops/dashboard.dart';
import 'features/visit_form/visit_form.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FieldJournal());
}

Future<Journal> startJournal() async {
  final db = await JournalDb.open();
  final seeder = MockDataSeeder(db);
  await seeder.seed();
  final journal = Journal(db, resetDemo: () => seeder.seed(reset: true));
  try {
    journal.lastOpenedId = await recoverCamera(db);
  } catch (error) {
    debugPrint('Camera recovery unavailable: $error');
  }
  await journal.refresh(journal.lastOpenedId);
  return journal;
}

class FieldJournal extends StatefulWidget {
  const FieldJournal({super.key});
  @override
  State<FieldJournal> createState() => _FieldJournalState();
}

class _FieldJournalState extends State<FieldJournal>
    with WidgetsBindingObserver {
  late Future<Journal> startup = _load();
  Journal? journal;
  Timer? timer;

  Future<Journal> _load() async {
    final result = await startJournal();
    if (mounted) {
      journal = result;
      result.addListener(_scheduleRefresh);
      _scheduleRefresh();
    }
    return result;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  // Wake at the next local day boundary. Only poll when a batch might
  // have been interrupted, including work claimed in another web tab.
  void _scheduleRefresh() {
    timer?.cancel();
    final now = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day + 1);
    var delay = midnight.difference(now);
    if (journal!.shops.any((shop) => shop.sync == SyncState.syncing) &&
        delay > const Duration(seconds: 16)) {
      delay = const Duration(seconds: 16);
    }
    timer = Timer(delay, refresh);
  }

  Future<void> refresh() async {
    final current = journal;
    if (current == null) return;
    try {
      await current.store.recoverInterrupted();
      await current.refresh(current.lastOpenedId);
    } catch (error) {
      debugPrint('Could not refresh local journal: $error');
      if (mounted) _scheduleRefresh();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  @override
  void dispose() {
    timer?.cancel();
    journal?.removeListener(_scheduleRefresh);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Field Journal',
    theme: journalTheme(),
    home: FutureBuilder<Journal>(
      future: startup,
      builder: (context, result) {
        if (result.hasData) {
          final journal = result.requireData;
          return Dashboard(journal, restoredShopId: journal.lastOpenedId);
        }
        return Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CustomPaint(size: Size.square(64), painter: Mark()),
                const SizedBox(height: 16),
                Text('Field Journal', style: heading(30)),
                const SizedBox(height: 20),
                if (result.hasError) ...[
                  const Text(
                    'Cannot open local storage. Allow site storage or free some space.',
                    textAlign: TextAlign.center,
                  ),
                  TextButton(
                    onPressed: () => setState(() => startup = _load()),
                    child: const Text('Try again'),
                  ),
                ] else
                  const CircularProgressIndicator(),
              ],
            ),
          ),
        );
      },
    ),
  );
}
