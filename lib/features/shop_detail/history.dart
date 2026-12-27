import 'dart:typed_data';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/journal_db.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';

class VisitCard extends StatefulWidget {
  const VisitCard({
    super.key,
    required this.store,
    required this.visit,
    required this.onEdit,
    required this.onRetry,
  });
  final JournalDb store;
  final Visit visit;
  final VoidCallback onEdit, onRetry;
  @override
  State<VisitCard> createState() => _VisitCardState();
}

class _VisitCardState extends State<VisitCard> {
  Visit get v => widget.visit;
  late final photo = widget.store.photo(v.uuid);
  void view(Uint8List bytes) {
    showDialog<void>(
      context: context,
      useSafeArea: false,
      builder: (context) => Dialog.fullscreen(
        backgroundColor: ink,
        child: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  tooltip: 'Close photo',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(LucideIcons.x, color: white),
                ),
              ),
              Expanded(
                child: InteractiveViewer(
                  maxScale: 6,
                  child: Center(
                    child: Image.memory(bytes, fit: BoxFit.contain),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  children: [
                    Text(v.outcome, style: heading(22, color: white)),
                    Text(dayTime(v.time), style: mono(13, color: white)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _thumb() {
    final empty = ColoredBox(
      color: context.soft,
      child: Center(
        child: Icon(LucideIcons.image, size: 24, color: context.sub),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(11),
      child: SizedBox.square(
        dimension: 65,
        child: !v.photo
            ? empty
            : FutureBuilder<Uint8List?>(
                future: photo,
                builder: (context, snapshot) {
                  final bytes = snapshot.data;
                  if (bytes == null) return empty;
                  return Semantics(
                    button: true,
                    label: 'View shopfront photo',
                    child: GestureDetector(
                      onTap: () => view(bytes),
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: Image.memory(
                          bytes,
                          cacheWidth: 180,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => empty,
                        ),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final failed = v.status == SyncState.failed;
    final fix = failed && (v.code ?? 500) < 500;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(21),
      decoration: context.surface(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _thumb(),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(6),
                        color: context.soft,
                      ),
                      child: Text(
                        v.outcome,
                        style: label(
                          14.5,
                          color: context.accent,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(dayTime(v.time), style: mono(12)),
                  ],
                ),
              ),
            ],
          ),
          if (v.note.isNotEmpty) ...[
            const SizedBox(height: 13),
            Text(
              v.note,
              style: label(15, weight: FontWeight.w400).copyWith(height: 1.5),
            ),
          ],
          Divider(height: 34, color: context.line),
          Wrap(
            spacing: 10,
            runSpacing: 5,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              StatusPill(v.status, code: v.code),
              if (v.synced != null) Text(dayTime(v.synced!), style: mono(11.5)),
              if (failed) ...[
                Text(
                  'Retry #${v.retries}',
                  style: mono(12, color: context.signal),
                ),
                TextButton.icon(
                  onPressed: fix ? widget.onEdit : widget.onRetry,
                  icon: Icon(
                    fix ? LucideIcons.pencil : LucideIcons.refreshCw,
                    size: 16,
                  ),
                  label: Text(fix ? 'Edit & retry' : 'Retry'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class EditNote extends StatefulWidget {
  const EditNote(this.visit, {super.key});
  final Visit visit;
  @override
  State<EditNote> createState() => _EditNoteState();
}

class _EditNoteState extends State<EditNote> {
  late final note = TextEditingController(text: widget.visit.note);
  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(20),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const PanelTitle('Edit & retry'),
        Text(
          '${widget.visit.outcome} · ${dayTime(widget.visit.time)}',
          style: label(14, color: context.sub),
        ),
        const SizedBox(height: 18),
        TextField(
          controller: note,
          minLines: 3,
          maxLines: 6,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Note'),
        ),
        const SizedBox(height: 16),
        JournalButton(
          'Save & retry pending visits',
          LucideIcons.refreshCw,
          () => Navigator.pop(context, note.text),
          primary: true,
        ),
      ],
    ),
  );
}
