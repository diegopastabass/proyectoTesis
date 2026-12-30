/// Menú del «+» (R17.2): registrar comida, agua, peso, una sesión o una actividad desde
/// cualquier pantalla, en dos toques. Crece desde el botón, que se convierte en una × para
/// cerrarlo, y lo más usado queda más cerca del dedo.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/cardio_providers.dart';
import '../../app/dock.dart';
import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../app/today_providers.dart';
import '../../core/cardio/activity.dart';
import '../../core/common/numbers.dart';
import '../../core/suggestions/today.dart';
import '../../data/ai/ai_service.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';
import '../cardio/cardio_widgets.dart';
import '../nutrition/weight_sheet.dart';
import '../strength/strength_home_page.dart';
import '../today/training_card.dart';

/// Abre el menú. `from` es el botón «+» y `location` la pantalla abierta, a la que se
/// vuelve después de registrar una comida.
Future<void> showQuickAdd(BuildContext context, WidgetRef ref, {required GlobalKey from, required String location}) async {
  final box = from.currentContext?.findRenderObject() as RenderBox?;
  if (box == null) return;
  HapticFeedback.lightImpact();
  final navigator = Navigator.of(context, rootNavigator: true);
  final button = box.localToGlobal(Offset.zero, ancestor: navigator.context.findRenderObject()) & box.size;
  final act = await showGeneralDialog<VoidCallback>(
    context: context,
    barrierDismissible: true,
    barrierLabel: l10n.nav.close,
    barrierColor: Colors.black.withValues(alpha: 0.32),
    transitionDuration: const Duration(milliseconds: 380),
    pageBuilder: (_, a, _) => _QuickMenu(button: button, animation: a, host: context, hostRef: ref, location: location),
    transitionBuilder: (_, _, _, child) => child,
  );
  // Se actúa con el menú ya cerrado: lo que se abre no queda debajo de él.
  if (context.mounted) act?.call();
}

class _QuickMenu extends ConsumerWidget {
  const _QuickMenu({required this.button, required this.animation, required this.host, required this.hostRef, required this.location});

  final Rect button;
  final Animation<double> animation;

  /// La pantalla que abrió el menú: sobre ella se hacen las acciones.
  final BuildContext host;
  final WidgetRef hostRef;
  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final media = MediaQuery.of(context);
    final grow = CurvedAnimation(parent: animation, curve: Motion.reduced(context) ? Curves.linear : const SpringCurve(damping: 0.86, response: 0.34, seconds: 0.38), reverseCurve: Curves.easeIn);
    final fade = CurvedAnimation(parent: animation, curve: const Interval(0, 0.5, curve: Curves.easeOut));
    final width = math.min(360.0, media.size.width - 32);
    final right = media.size.width - button.right;
    final bottom = media.size.height - button.top + 10;

    final panel = Material(
      type: MaterialType.transparency,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: button.top - media.padding.top - 24),
        child: Glass(
          radius: 26,
          solid: true,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: _rows(context, ref)),
          ),
        ),
      ),
    );

    return Stack(children: [
      Positioned(
        right: right,
        bottom: bottom,
        width: width,
        child: AnimatedBuilder(
          animation: animation,
          builder: (_, child) => Opacity(
            opacity: fade.value,
            child: Motion.reduced(context) ? child : Transform.scale(scale: 0.55 + 0.45 * grow.value, alignment: const Alignment(0.86, 1), child: child),
          ),
          child: panel,
        ),
      ),
      Positioned.fromRect(
        rect: button,
        child: AnimatedBuilder(animation: animation, builder: (_, _) => AddButton(turned: animation.value, onPressed: () => Navigator.pop(context))),
      ),
    ]);
  }

  List<Widget> _rows(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.quick;
    final today = ref.watch(todayProvider);
    void then(VoidCallback act) => Navigator.pop(context, act);

    // Peso
    final last = ref.watch(weightsProvider).value?.lastOrNull;
    final weight = _QuickRow(
      icon: Icons.monitor_weight_outlined,
      title: t.weight,
      detail: last == null ? t.firstWeight : t.lastWeight('${formatKgValue(last.kg)} kg', relativeDay(last.date)),
      onTap: () => then(() => showWeightSheet(host, hostRef)),
    );

    // Cardio
    final recording = ref.watch(recordingProvider);
    final discipline = recording?.recording.discipline ?? Discipline.from(ref.read(localStoreProvider).cardioDiscipline);
    final cardio = _QuickRow(
      icon: disciplineIcon(discipline),
      title: t.cardio,
      detail: recording != null ? t.backToActivity : discipline.label,
      onTap: () => then(() => recording != null ? host.push('/cardio/grabar') : host.go('/cardio')),
    );

    // Fuerza: la rutina que toca empieza directo; las demás, a un botón de distancia.
    final live = ref.watch(activeWorkoutProvider.select((w) => w != null));
    final routine = ref.watch(todaySuggestionsProvider).value?.where((s) => s.kind == TodayKind.strength).firstOrNull;
    final workout = _QuickRow(
      icon: Icons.fitness_center,
      title: t.workout,
      detail: live ? t.backToWorkout : routine?.title ?? t.chooseWorkout,
      onTap: () => then(() {
        if (live) {
          host.push('/fuerza/entrenar');
        } else if (routine != null) {
          openSuggestion(host, hostRef, routine);
        } else {
          _chooseWorkout(host, hostRef);
        }
      }),
      trailing: live || routine == null
          ? null
          : IconButton(
              tooltip: t.otherWorkout,
              style: IconButton.styleFrom(minimumSize: const Size(44, 44), backgroundColor: c.surface2, foregroundColor: c.fg),
              onPressed: () => then(() => _chooseWorkout(host, hostRef)),
              icon: const Icon(Icons.format_list_bulleted, size: 20),
            ),
    );

    // Agua: se guarda aquí mismo.
    final ml = ref.watch(waterProvider(today)).value ?? 0;
    String liters(num v) => '${formatNumber(v / 1000, maxFractionDigits: 2)} L';
    Widget amount(double add) => Padding(
          padding: const EdgeInsets.only(left: 6),
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(52, 44), padding: const EdgeInsets.symmetric(horizontal: 10)),
            onPressed: () => then(() => _addWater(host, hostRef, today, add)),
            child: Text('+${add.round()} ml', maxLines: 1, style: const TextStyle(fontSize: 14)),
          ),
        );
    final stacked = largeText(context);
    final amounts = [for (final add in const [250.0, 500.0]) amount(add)];
    final water = _QuickRow(
      icon: Icons.water_drop_outlined,
      title: t.water,
      detail: t.waterSoFar(liters(ml), liters(ref.watch(waterGoalProvider))),
      trailing: stacked ? null : Row(mainAxisSize: MainAxisSize.min, children: amounts),
      below: stacked ? Wrap(runSpacing: 6, children: amounts) : null,
    );

    // Comida
    final meal = mealForNow();
    final food = _QuickRow(
      icon: Icons.restaurant,
      title: t.food,
      detail: t.mealToday(meal.label),
      onTap: () => then(() => host.openLog(date: today, meal: meal, returnTo: location.startsWith('/registrar') ? null : location)),
    );

    final rows = [weight, cardio, workout, water, food];
    return [for (final (i, row) in rows.indexed) ...[if (i > 0) const Divider(indent: 68, endIndent: 14), row]];
  }
}

Future<void> _addWater(BuildContext context, WidgetRef ref, String date, double ml) async {
  final actions = ref.read(nutritionActionsProvider);
  if (await runGuarded(context, () => actions.addWater(date, ml)) && context.mounted) {
    showUndo(context, l10n.quick.waterAdded('${ml.round()} ml'), () => actions.addWater(date, -ml).ignore(), icon: Icons.water_drop_outlined);
  }
}

/// Hoja con las rutinas en su orden, el entrenamiento libre y contar la sesión.
Future<void> _chooseWorkout(BuildContext context, WidgetRef ref) {
  final t = l10n.quick;
  final options = [
    for (final s in ref.read(todaySuggestionsProvider).value ?? const <TodaySuggestion>[])
      if (s.kind case TodayKind.strength || TodayKind.program || TodayKind.newRoutine) s,
  ];
  final ai = ref.read(aiServiceProvider).mode != AiMode.off;
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (sheet) {
      final c = sheet.colors;
      void then(VoidCallback act) {
        Navigator.pop(sheet);
        act();
      }

      final rows = [
        for (final s in options) SuggestionRow(s, onTap: () => then(() => openSuggestion(context, ref, s))),
        SuggestionRow(TodaySuggestion(TodayKind.free, title: t.free, detail: t.freeText), onTap: () => then(() => startWorkout(context, ref))),
        if (ai)
          SuggestionRow(
            TodaySuggestion(TodayKind.questionnaire, title: t.describeWorkout, detail: t.describeWorkoutText),
            onTap: () => then(() => context.push('/ia/fuerza')),
          ),
      ];
      return SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t.workout, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: c.fgStrong)),
            const SizedBox(height: 6),
            for (final (i, row) in rows.indexed) ...[if (i > 0) const Divider(), row],
          ]),
        ),
      );
    },
  );
}

class _QuickRow extends StatelessWidget {
  const _QuickRow({required this.icon, required this.title, required this.detail, this.onTap, this.trailing, this.below});

  final IconData icon;
  final String title;
  final String detail;

  /// null si la fila solo tiene botones (el agua).
  final VoidCallback? onTap;
  final Widget? trailing;
  final Widget? below;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onTap!();
            },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
        child: Row(children: [
          GradientIcon(icon, size: 42),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: -0.3, color: c.fgStrong)),
              Text(detail, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, height: 1.25, color: c.muted)),
              if (below != null) ...[const SizedBox(height: 6), below!],
            ]),
          ),
          ?trailing,
        ]),
      ),
    );
  }
}
