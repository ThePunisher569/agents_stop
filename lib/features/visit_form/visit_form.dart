import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/journal_db.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';

Future<int?> recoverCamera(JournalDb db) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
  final id = await db.interruptedPicker();
  if (id == null) return null;
  final result = await ImagePicker().retrieveLostData();
  final file = result.files?.firstOrNull;
  if (file != null) {
    final draft = await db.draft(id);
    await db.writeDraft(
      id,
      Draft(
        note: draft.note,
        outcome: draft.outcome,
        image: await file.readAsBytes(),
      ),
    );
  }
  await db.markPicker(null);
  return file == null ? null : id;
}

class VisitForm extends StatefulWidget {
  const VisitForm(this.db, this.shop, this.initial, {super.key});
  final JournalDb db;
  final Shop shop;
  final Draft initial;
  @override
  State<VisitForm> createState() => _VisitFormState();
}

class _VisitFormState extends State<VisitForm> {
  late final note = TextEditingController(text: widget.initial.note);
  late String? outcome = widget.initial.outcome;
  late Uint8List? image = widget.initial.image;
  String? error;
  bool saving = false, picking = false, writeFailed = false;
  Future<void> writes = Future.value();
  Draft? pending;
  bool imageDirty = false;
  bool writing = false;
  Draft get draft => Draft(note: note.text, outcome: outcome, image: image);
  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  void changed({bool imageChanged = false}) {
    pending = draft;
    imageDirty |= imageChanged;
    setState(() => error = null);
    if (writing) return;
    writing = true;
    writes = _flush(widget.db, widget.shop.id);
  }

  // Save immediately. While SQLite is busy, only the latest edit needs a
  // follow-up write. Keep the photo flag even if the next change is text.
  Future<void> _flush(JournalDb db, int id) async {
    while (pending != null) {
      final value = pending!;
      pending = null;
      final updateImage = imageDirty || writeFailed;
      imageDirty = false;
      try {
        await db.writeDraft(id, value, updateImage: updateImage);
        writeFailed = false;
      } catch (_) {
        writeFailed = true;
      }
    }
    writing = false;
    if (mounted) setState(() {});
  }

  Future<void> pick(ImageSource source) async {
    final db = widget.db;
    setState(() {
      picking = true;
      error = null;
    });
    try {
      // The web file input needs the user's original activation.
      if (!kIsWeb) {
        await writes;
        await db.markPicker(widget.shop.id);
      }
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 1200,
        imageQuality: 70,
        requestFullMetadata: false,
      );
      if (file != null) {
        final bytes = await file.readAsBytes();
        if (!mounted) return;
        image = bytes;
        changed(imageChanged: true);
        await writes;
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Could not open the photo. Try choosing an image from your files.',
        );
      }
    } finally {
      if (!kIsWeb) {
        try {
          await db.markPicker(null);
        } catch (_) {
          if (mounted) {
            setState(() => error = 'Check device storage before continuing.');
          }
        }
      }
      if (mounted) setState(() => picking = false);
    }
  }

  Future<void> submit() async {
    if (saving || picking) return;
    if (outcome == null) {
      setState(() => error = 'Choose a visit outcome to continue.');
      return;
    }
    setState(() => saving = true);
    try {
      await writes;
      if (!mounted) return;
      await widget.db.submit(widget.shop, draft);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          saving = false;
          error =
              'Unable to save the visit. Check device storage and try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = saving || picking;
    return PopScope(
      canPop: !busy && !writing,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PanelTitle('Log new visit', disabled: busy || writing),
            Flexible(
              child: SingleChildScrollView(
                child: AbsorbPointer(
                  absorbing: busy,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            LucideIcons.store,
                            size: 17,
                            color: forest,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              widget.shop.name,
                              style: label(15, color: forest),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Outcome',
                        style: label(15, weight: FontWeight.w700),
                      ),
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 8,
                        runSpacing: 2,
                        children: [
                          for (final choice in outcomes)
                            ChoiceChip(
                              label: Text(choice),
                              selected: choice == outcome,
                              labelStyle: label(
                                13.5,
                                color: choice == outcome ? white : forest,
                              ),
                              backgroundColor: white,
                              selectedColor: forest,
                              checkmarkColor: white,
                              side: BorderSide(
                                color: choice == outcome
                                    ? forest
                                    : const Color(0xFFBFC4BD),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 10,
                              ),
                              onSelected: (selected) {
                                outcome = selected ? choice : null;
                                changed();
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text('Note', style: label(15, weight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      TextField(
                        controller: note,
                        enabled: !saving,
                        onChanged: (_) => changed(),
                        minLines: 3,
                        maxLines: 6,
                        decoration: const InputDecoration(
                          hintText: 'Add observations or a next step…',
                        ),
                      ),
                      const SizedBox(height: 17),
                      Text(
                        'Shopfront photo (optional)',
                        style: label(15, weight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      if (image != null)
                        Stack(
                          children: [
                            ClipRRect(
                              borderRadius: radius,
                              child: Image.memory(
                                image!,
                                height: 150,
                                width: double.infinity,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => const Text(
                                  'Cannot preview this image. Choose another file.',
                                ),
                              ),
                            ),
                            Positioned(
                              right: 6,
                              top: 6,
                              child: IconButton.filled(
                                tooltip: 'Remove photo',
                                onPressed: () {
                                  image = null;
                                  changed(imageChanged: true);
                                },
                                icon: const Icon(LucideIcons.trash2, size: 19),
                              ),
                            ),
                          ],
                        ),
                      Wrap(
                        spacing: 10,
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          TextButton.icon(
                            icon: const Icon(LucideIcons.camera, size: 19),
                            onPressed: () => pick(ImageSource.camera),
                            label: Text(
                              image == null ? 'Open camera' : 'Retake',
                            ),
                          ),
                          TextButton.icon(
                            icon: const Icon(LucideIcons.image, size: 19),
                            onPressed: () => pick(ImageSource.gallery),
                            label: Text(kIsWeb ? 'Choose file' : 'Gallery'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (error != null || writeFailed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  error ?? 'Draft could not be saved. Check available storage.',
                  style: label(14, color: brick),
                ),
              )
            else if (!draft.empty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  picking
                      ? 'Preparing photo…'
                      : writing
                      ? 'Saving draft…'
                      : 'Draft saved locally',
                  style: label(12, color: emerald),
                ),
              ),
            JournalButton(
              'Save visit',
              LucideIcons.check,
              submit,
              primary: true,
              busy: busy,
            ),
          ],
        ),
      ),
    );
  }
}
