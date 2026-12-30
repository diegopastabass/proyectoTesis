import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/body/energy.dart';
import '../../core/strength/muscles.dart';
import '../../l10n/l10n.dart';
import '../../ui/body_map.dart';
import '../../ui/widgets.dart';

/// Las tres figuras del mapa de músculos, dibujadas, para elegir la que represente a la
/// persona (R18.10).
class FigurePicker extends StatelessWidget {
  const FigurePicker({super.key, required this.value, required this.onChanged});

  final BodyFigure value;
  final ValueChanged<BodyFigure> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(children: [
      for (final (i, f) in BodyFigure.values.indexed) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(
          child: Semantics(
            button: true,
            selected: f == value,
            child: AppCard(
              onTap: () => onChanged(f),
              borderColor: f == value ? c.primary : null,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
              child: Column(children: [
                BodyMap(figure: f, side: BodySide.front, sets: const MuscleSets(), height: 118),
                const SizedBox(height: 8),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  if (f == value) ...[Icon(Icons.check_circle, size: 16, color: c.primary), const SizedBox(width: 4)],
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(l10n.terms.figure(f), style: TextStyle(fontSize: 14, fontWeight: f == value ? FontWeight.w600 : FontWeight.w400, color: c.fgStrong)),
                    ),
                  ),
                ]),
              ]),
            ),
          ),
        ),
      ],
    ]);
  }
}
