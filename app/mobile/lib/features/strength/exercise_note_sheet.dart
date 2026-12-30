import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../l10n/l10n.dart';
import '../../ui/widgets.dart';
import 'set_options.dart';

/// Edita la nota propia de un ejercicio ("asiento en 4", "agarre cerrado"). Se
/// guarda en la cuenta y aparece cada vez que se hace el ejercicio.
Future<void> editExerciseNote(BuildContext context, WidgetRef ref, {required String exerciseId, required String name}) async {
  final current = ref.read(exerciseNotesProvider).value?[exerciseId] ?? '';
  final actions = ref.read(strengthActionsProvider);
  final saved = await compactSheet<String>(context, title: l10n.strength.noteOf(name), children: (sheet) => [_NoteEditor(initial: current)]);
  if (saved == null || saved.trim() == current.trim() || !context.mounted) return;
  await runGuarded(context, () => actions.saveExerciseNote(exerciseId, saved), success: saved.trim().isEmpty ? l10n.strength.noteDeleted : l10n.strength.noteSaved);
}

class _NoteEditor extends StatefulWidget {
  const _NoteEditor({required this.initial});

  final String initial;

  @override
  State<_NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<_NoteEditor> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 8 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(l10n.strength.noteHint,
            style: TextStyle(fontSize: 13, color: c.muted, height: 1.3)),
        const SizedBox(height: 10),
        TextField(
          controller: _controller,
          autofocus: true,
          minLines: 2,
          maxLines: 5,
          maxLength: 280,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(hintText: l10n.strength.noteExample),
        ),
        const SizedBox(height: 4),
        FilledButton(onPressed: () => Navigator.pop(context, _controller.text), child: Text(l10n.common.save)),
        if (widget.initial.isNotEmpty)
          TextButton(
            style: TextButton.styleFrom(foregroundColor: c.danger),
            onPressed: () => Navigator.pop(context, ''),
            child: Text(l10n.strength.deleteNote),
          ),
      ]),
    );
  }
}
