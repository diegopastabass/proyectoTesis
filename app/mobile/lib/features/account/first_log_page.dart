import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/sim_widgets.dart';
import '../../ui/widgets.dart';
import '../nutrition/weight_sheet.dart';

/// Último paso de la bienvenida: qué registrar primero. Al guardar se llega a «Hoy».
class FirstLogPage extends ConsumerWidget {
  const FirstLogPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.welcome;
    final today = ref.watch(todayProvider);
    // El cuestionario ya pidió el peso: no se ofrece de nuevo.
    final weighed = ref.watch(weightsProvider).value?.lastOrNull?.date == today;
    final options = [
      (Icons.restaurant, t.logFood, t.logFoodText, () => context.openLog(date: today, meal: mealForNow(), returnTo: '/')),
      (Icons.fitness_center, t.logWorkout, t.logWorkoutText, () => context.go('/fuerza')),
      (Icons.directions_run, t.logCardio, t.logCardioText, () => context.go('/cardio')),
      if (!weighed)
        (Icons.monitor_weight_outlined, t.logWeight, t.logWeightText, () async {
          final before = ref.read(weightsProvider).value?.lastOrNull;
          await showWeightSheet(context, ref);
          if (context.mounted && ref.read(weightsProvider).value?.lastOrNull != before) context.go('/');
        }),
    ];
    return Scaffold(
      appBar: AppBar(title: BarTitle(t.ready), automaticallyImplyLeading: false),
      bottomNavigationBar: BottomActions(children: [OutlinedButton(onPressed: () => context.go('/'), child: Text(t.goToday))]),
      body: PageBody(children: [
        const SizedBox(height: 4),
        Text(t.firstLog, style: TextStyle(fontSize: 24, height: 1.15, fontWeight: FontWeight.w700, letterSpacing: -0.6, color: c.fgStrong)),
        Text(t.firstLogText, style: TextStyle(fontSize: 15, height: 1.4, color: c.fg)),
        CardList(children: [
          for (final (icon, title, text, act) in options)
            TapArea(
              onTap: act,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(children: [
                  GradientIcon(icon, size: 42),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: -0.3, color: c.fgStrong)),
                      Text(text, style: TextStyle(fontSize: 13, height: 1.3, color: c.muted)),
                    ]),
                  ),
                  Icon(Icons.chevron_right, color: c.faint),
                ]),
              ),
            ),
        ]),
      ]),
    );
  }
}
