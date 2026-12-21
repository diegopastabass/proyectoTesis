import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../ui/widgets.dart';
import 'set_options.dart';

/// Edita la nota propia de un ejercicio ("asiento en 4", "agarre cerrado"). Se
/// guarda en la cuenta y aparece cada vez que se hace el ejercicio.
Future<void> editExerciseNote(BuildContext context, WidgetRef ref, {required String exerciseId, required String name}) async {
  final current = ref.read(exerciseNotesProvider).value?[exerciseId] ?? '';
  final actions = ref.read(strengthActionsProvider);
  final saved = await compactSheet<String>(context, title: 'Nota de $name', children: (sheet) => [_NoteEditor(initial: current)]);
  if (saved == null || saved.trim() == current.trim() || !context.mounted) return;
  await runGuarded(context, () => actions.saveExerciseNote(exerciseId, saved), success: saved.trim().isEmpty ? 'Nota borrada' : 'Nota guardada');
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
        Text('Aparece cada vez que hagas este ejercicio. Sirve para el ajuste de la máquina, el agarre o lo que quieras recordar.',
            style: TextStyle(fontSize: 13, color: c.muted, height: 1.3)),
        const SizedBox(height: 10),
        TextField(
          controller: _controller,
          autofocus: true,
          minLines: 2,
          maxLines: 5,
          maxLength: 280,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'Ej.: asiento en 4, agarre cerrado'),
        ),
        const SizedBox(height: 4),
        FilledButton(onPressed: () => Navigator.pop(context, _controller.text), child: const Text('Guardar')),
        if (widget.initial.isNotEmpty)
          TextButton(
            style: TextButton.styleFrom(foregroundColor: c.danger),
            onPressed: () => Navigator.pop(context, ''),
            child: const Text('Borrar nota'),
          ),
      ]),
    );
  }
}
