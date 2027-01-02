/// Ejercicios propios (R23.7): crear, corregir, unir con otro y borrar.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/strength/models.dart';
import '../../l10n/l10n.dart';
import '../../ui/widgets.dart';

/// Formulario de un ejercicio propio: privado, sin imagen y con uno o más músculos.
class CustomExerciseForm extends ConsumerStatefulWidget {
  const CustomExerciseForm({super.key, this.initialName = '', this.exercise, required this.onCancel, required this.onSaved});

  final String initialName;

  /// El que se corrige; null = uno nuevo.
  final Exercise? exercise;
  final VoidCallback onCancel;
  final ValueChanged<Exercise> onSaved;

  @override
  ConsumerState<CustomExerciseForm> createState() => _CustomExerciseFormState();
}

class _CustomExerciseFormState extends ConsumerState<CustomExerciseForm> {
  late final _name = TextEditingController(text: widget.exercise?.name ?? widget.initialName);
  late final _primary = {...?widget.exercise?.primary};
  late final _secondary = {...?widget.exercise?.secondary};
  late String? _equipment = widget.exercise == null ? 'barbell' : widget.exercise!.equipment;
  bool _saving = false;

  bool get _valid => _name.text.trim().isNotEmpty && _primary.isNotEmpty;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_valid) return;
    setState(() => _saving = true);
    final actions = ref.read(strengthActionsProvider);
    final old = widget.exercise;
    final name = _name.text.trim();
    try {
      final Exercise e;
      if (old == null) {
        e = await actions.createCustomExercise(name: name, equipment: _equipment, primary: _primary.toList(), secondary: _secondary.toList());
      } else {
        e = Exercise(id: old.id, name: name, equipment: _equipment, primary: _primary.toList(), secondary: _secondary.toList(), custom: true);
        await actions.saveCustomExercise(e);
      }
      if (!mounted) return;
      showToast(context, old == null ? l10n.strength.exerciseCreated : l10n.gym.exerciseSaved);
      widget.onSaved(e);
    } on Object catch (e) {
      if (!mounted) return;
      showToast(context, errorMessage(e), error: true);
      setState(() => _saving = false);
    }
  }

  /// Un toque: principal; otro: secundario; otro: ninguno.
  void _cycle(String muscle) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_primary.remove(muscle)) {
        _secondary.add(muscle);
      } else if (!_secondary.remove(muscle)) {
        _primary.add(muscle);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.gym;
    final muscles = l10n.terms.muscles.entries.toList()..sort((a, b) => a.value.compareTo(b.value));
    return ListView(padding: EdgeInsets.only(bottom: 16 + MediaQuery.viewInsetsOf(context).bottom), children: [
      TextField(
        controller: _name,
        autofocus: widget.exercise == null,
        maxLength: 80,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(labelText: l10n.common.name, hintText: l10n.strength.exerciseNameExample, counterText: ''),
      ),
      const SizedBox(height: 12),
      DropdownButtonFormField<String?>(
        initialValue: _equipment,
        decoration: InputDecoration(labelText: l10n.strength.equipment),
        items: [
          DropdownMenuItem(value: null, child: Text(l10n.terms.noEquipment)),
          for (final e in l10n.terms.equipment.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
        ],
        onChanged: (v) => setState(() => _equipment = v),
      ),
      const SizedBox(height: 16),
      Text(t.musclesOfExercise, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
      const SizedBox(height: 2),
      Text(t.musclesOfExerciseHint, style: TextStyle(fontSize: 12, height: 1.35, color: c.muted)),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final m in muscles)
          () {
            final primary = _primary.contains(m.key), secondary = _secondary.contains(m.key);
            return Semantics(
              container: true,
              button: true,
              enabled: true,
              label: '${m.value}. ${primary ? t.primaryMuscle : (secondary ? t.secondaryMuscle : t.notWorked)}',
              excludeSemantics: true,
              child: Material(
                color: primary ? c.primary : (secondary ? c.primarySoft : c.surface2.withValues(alpha: 0.7)),
                shape: const StadiumBorder(),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: () => _cycle(m.key),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(
                          m.value,
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: primary ? c.onPrimary : (secondary ? c.primary : c.fg)),
                        ),
                        if (primary || secondary) ...[
                          const SizedBox(width: 6),
                          Text(primary ? '1' : '2', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: primary ? c.onPrimary : c.primary)),
                        ],
                      ]),
                    ),
                  ),
                ),
              ),
            );
          }(),
      ]),
      const SizedBox(height: 12),
      Text(l10n.strength.ownExerciseHint, style: TextStyle(fontSize: 11, color: c.faint)),
      const SizedBox(height: 12),
      ButtonRow(children: [
        OutlinedButton(onPressed: widget.onCancel, child: Text(l10n.common.cancel)),
        FilledButton(onPressed: _saving || !_valid ? null : _submit, child: Text(l10n.common.save)),
      ]),
    ]);
  }
}

/// Abre el formulario en una hoja. Devuelve el ejercicio guardado.
Future<Exercise?> showExerciseForm(BuildContext context, {Exercise? exercise, String name = ''}) => showSheet<Exercise>(
      context,
      title: exercise == null ? l10n.strength.newExercise : l10n.gym.editExercise,
      builder: (sheet) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: CustomExerciseForm(initialName: name, exercise: exercise, onCancel: () => Navigator.pop(sheet), onSaved: (e) => Navigator.pop(sheet, e)),
      ),
    );
