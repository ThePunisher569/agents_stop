import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/journal.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';

class Inspector extends StatefulWidget {
  const Inspector(this.journal, this.id, {super.key});
  final Journal journal;
  final int id;
  @override
  State<Inspector> createState() => _InspectorState();
}

class _InspectorState extends State<Inspector> {
  late Future<List<RowData>> history;
  @override
  void initState() {
    super.initState();
    history = widget.journal.store.attempts(widget.id);
    widget.journal.addListener(_refresh);
  }

  void _refresh() {
    if (!busy) {
      setState(() => history = widget.journal.store.attempts(widget.id));
    }
  }

  @override
  void dispose() {
    widget.journal.removeListener(_refresh);
    super.dispose();
  }

  bool busy = false;
  String? error;
  Future<void> reset() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Reset demo data?', style: heading(22)),
        content: const Text(
          'This permanently removes all visits, drafts, photos, store sessions, basket items and payment logs on this device and restores the sample route.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Reset data', style: label(14, color: context.signal)),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || widget.journal.sync.busy) return;
    setState(() => busy = true);
    try {
      await widget.journal.resetDemo!();
      await widget.journal.refresh(widget.id);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          error = 'Could not reset the data. Please retry.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PanelTitle('Sync inspector', disabled: busy),
          Text(widget.journal.shop(widget.id).name, style: heading(17)),
          const SizedBox(height: 7),
          Text(
            'Simulated HTTP responses. No data is uploaded.',
            style: label(14, color: context.sub),
          ),
          const SizedBox(height: 20),
          Text('Recent attempts', style: label(15, weight: FontWeight.w700)),
          const SizedBox(height: 12),
          FutureBuilder<List<RowData>>(
            future: history,
            builder: (context, snapshot) {
              if (snapshot.hasError) return const Text('Cannot load attempts.');
              if (!snapshot.hasData) return const LinearProgressIndicator();
              final rows = snapshot.data!;
              if (rows.isEmpty) return const Text('No sync attempts yet.');
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final row in rows) ...[
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 12,
                      runSpacing: 6,
                      children: [
                        Text(dayTime(fromMillis(row['at'])!), style: mono(12)),
                        Text(
                          row['code'] == null
                              ? 'No signal'
                              : 'HTTP ${row['code']}',
                          style: mono(
                            13,
                            color: row['code'] == 200
                                ? context.success
                                : context.signal,
                          ),
                        ),
                        Text('${row['latency']} ms', style: mono(12)),
                        Text('× ${row['quantity']}', style: mono(12)),
                      ],
                    ),
                    Divider(height: 28, color: context.line),
                  ],
                ],
              );
            },
          ),
          if (error != null)
            Text(error!, style: label(14, color: context.signal)),
          if (widget.journal.resetDemo != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: busy || widget.journal.sync.busy ? null : reset,
                icon: const Icon(LucideIcons.rotateCcw, size: 16),
                label: const Text('Reset demo data'),
              ),
            ),
        ],
      ),
    ),
  );
}
