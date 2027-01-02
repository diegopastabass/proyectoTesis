import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/theme.dart';
import '../core/training/load.dart';
import '../l10n/l10n.dart';
import 'widgets.dart';

/// Color de un valor de la escala: verde (suave) → amarillo → rojo (máximo).
Color rpeColor(AppColors c, int rpe) => rpe <= 3 ? c.success : (rpe <= 6 ? c.warning : c.danger);

/// Escala de esfuerzo percibido 1–10: un toque elige el valor.
class RpePicker extends StatelessWidget {
  const RpePicker({super.key, required this.value, required this.onChanged});

  final int? value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final v = value;
    // Con letra grande, dos filas de cinco: en una sola, el 10 no cabe.
    final perRow = largeText(context) ? 5 : 10;
    final height = largeText(context) ? 52.0 : 44.0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var from = 1; from <= 10; from += perRow) ...[
        if (from > 1) const SizedBox(height: 6),
        Row(children: [
          for (var i = from; i < from + perRow; i++) ...[
            if (i > from) const SizedBox(width: 4),
            Expanded(
              child: Semantics(
                container: true,
                button: true,
                selected: v == i,
                label: l10n.common.effortLevel(i, rpeLabel(i)),
                excludeSemantics: true,
                child: Pressable(
                  scale: 0.9,
                  child: GestureDetector(
                    onTap: () {
                      if (v != i) HapticFeedback.selectionClick();
                      onChanged(i);
                    },
                    child: AnimatedContainer(
                      duration: Motion.standardDuration,
                      curve: Motion.standard,
                      height: height,
                      alignment: Alignment.center,
                      decoration: ShapeDecoration(
                        color: v == i ? rpeColor(c, i) : c.surface2.withValues(alpha: 0.7),
                        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: Text(
                        '$i',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: v == i ? c.onPrimary : c.fg, fontFeatures: tabular),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ]),
      ],
      const SizedBox(height: 6),
      Row(children: [
        Text(l10n.common.veryEasy, style: TextStyle(fontSize: 11, color: c.faint)),
        Expanded(
          child: Text(
            v == null ? '' : '$v · ${rpeLabel(v)}',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: v == null ? c.faint : rpeColor(c, v)),
          ),
        ),
        Text(l10n.common.maximum, style: TextStyle(fontSize: 11, color: c.faint)),
      ]),
    ]);
  }
}

/// Pregunta el esfuerzo de una sesión en una hoja breve. Devuelve null si se cierra
/// sin responder; `(rpe: null)` si se elige continuar sin indicarlo.
Future<({int? rpe})?> askSessionRpe(BuildContext context, {required String title, int? initial, bool allowSkip = true}) {
  final c = context.colors;
  return showModalBottomSheet<({int? rpe})>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: c.fgStrong)),
        const SizedBox(height: 4),
        Text(
          l10n.common.effortHelp,
          style: TextStyle(fontSize: 13, color: c.muted, height: 1.35),
        ),
        const SizedBox(height: 16),
        RpePicker(value: initial, onChanged: (v) => Navigator.pop(ctx, (rpe: v))),
        if (allowSkip) ...[
          const SizedBox(height: 8),
          TextButton(onPressed: () => Navigator.pop(ctx, (rpe: null)), child: Text(l10n.common.saveWithoutEffort)),
        ],
      ]),
    ),
  );
}

/// "420 pts": puntos de carga (esfuerzo × minutos).
String formatLoad(double load) => l10n.common.points(load.round());
