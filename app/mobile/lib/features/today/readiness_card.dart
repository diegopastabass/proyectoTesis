/// Preparación del día (R29.5, R35, CU-47): se pregunta cómo amaneció, se dice qué pesó y qué
/// falta, y la persona elige si hoy sigue igual, va más suave o descansa.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/plan_providers.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/common/date.dart';
import '../../core/suggestions/readiness.dart';
import '../../core/suggestions/reason.dart';
import '../../core/suggestions/week_plan.dart';
import '../../l10n/l10n.dart';
import '../../platform/capability.dart';
import '../../platform/platform_providers.dart';
import '../../ui/widgets.dart';
import '../plan/session_sheet.dart';
import 'today_page.dart';

IconData feelIcon(Feel f) => switch (f) {
      Feel.bad => Icons.sentiment_very_dissatisfied,
      Feel.fair => Icons.sentiment_neutral,
      Feel.good => Icons.sentiment_satisfied_alt,
      Feel.great => Icons.sentiment_very_satisfied,
    };

class ReadinessCard extends ConsumerStatefulWidget {
  const ReadinessCard({super.key});

  @override
  ConsumerState<ReadinessCard> createState() => _ReadinessCardState();
}

class _ReadinessCardState extends ConsumerState<ReadinessCard> {
  /// Muestra las opciones aunque se proponga seguir igual.
  bool _choosing = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.adapt;
    final checkin = ref.watch(todayCheckinProvider);
    final r = ref.watch(readinessProvider);
    void details() => showSheet<void>(context, title: t.readiness, builder: (_) => const ReadinessSheet());
    if (checkin.feel == null) {
      return AppCard(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TodayHeader(Icons.self_improvement, t.howDoYouFeel, link: false),
          const SizedBox(height: 10),
          FeelPicker(selected: null, onSelected: _feel),
          if (r != null) ...[
            const SizedBox(height: 4),
            TapArea(
              onTap: details,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Row(children: [
                  LevelMeter(r.level),
                  const SizedBox(width: 8),
                  Expanded(child: Text('${t.level(r.level)}. ${t.estimated}', style: TextStyle(fontSize: 13, height: 1.3, color: c.muted))),
                  Icon(Icons.chevron_right, size: 20, color: c.faint),
                ]),
              ),
            ),
          ],
        ]),
      );
    }

    final demand = ref.watch(todayDemandProvider);
    final level = r?.level ?? ReadinessLevel.high;
    final advised = advisedChoice(level, demanding: demand.demanding);
    final choice = checkin.choice;
    final options = demand.due && choice == null && (_choosing || advised != DayChoice.same);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      onTap: details,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TodayHeader(Icons.self_improvement, t.readiness),
        const SizedBox(height: 8),
        Row(children: [
          LevelMeter(level),
          const SizedBox(width: 10),
          Text(t.level(level), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: c.fgStrong)),
        ]),
        if (r?.notes.where((n) => n.points < 0).firstOrNull case final note?) ...[
          const SizedBox(height: 3),
          Text('${note.text}.', style: TextStyle(fontSize: 14, height: 1.35, color: c.fg)),
        ],
        if (choice != null) ...[
          const SizedBox(height: 4),
          Row(children: [
            Icon(Icons.check_circle_outline, size: 18, color: c.primary),
            const SizedBox(width: 8),
            Expanded(child: Text(t.chosen(choice), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong))),
            TextButton(onPressed: () => _choose(null), child: Text(t.chooseAgain)),
          ]),
          if (choice == DayChoice.rest) const _RestOffer(),
        ] else if (options) ...[
          const SizedBox(height: 3),
          Text(t.advised(advised), style: TextStyle(fontSize: 14, height: 1.35, color: c.fg)),
          const SizedBox(height: 10),
          ButtonRow(children: [
            for (final o in DayChoice.values)
              () {
                final text = Text(t.choice(o), textAlign: TextAlign.center, maxLines: 2);
                const style = ButtonStyle(padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 6, vertical: 10)));
                return o == advised ? FilledButton(style: style, onPressed: () => _choose(o), child: text) : OutlinedButton(style: style, onPressed: () => _choose(o), child: text);
              }(),
          ]),
        ] else if (demand.due) ...[
          const SizedBox(height: 2),
          Row(children: [
            Expanded(child: Text(t.advised(advised), style: TextStyle(fontSize: 14, height: 1.35, color: c.fg))),
            TextButton(onPressed: () => setState(() => _choosing = true), child: Text(t.chooseAgain)),
          ]),
        ],
      ]),
    );
  }

  void _feel(Feel f) {
    HapticFeedback.selectionClick();
    setState(() => _choosing = false);
    runGuarded(context, () => ref.read(planActionsProvider).feel(f));
  }

  void _choose(DayChoice? choice) {
    HapticFeedback.selectionClick();
    setState(() => _choosing = choice == null);
    runGuarded(context, () => ref.read(planActionsProvider).choose(choice));
  }
}

/// Las cuatro caras, con su palabra debajo.
class FeelPicker extends StatelessWidget {
  const FeelPicker({super.key, required this.selected, required this.onSelected});

  final Feel? selected;
  final ValueChanged<Feel> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget option(Feel f) {
      final on = f == selected;
      return Semantics(
        container: true,
        button: true,
        selected: on,
        child: Pressable(
          child: Material(
            color: on ? c.primarySoft : c.surface2.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => onSelected(f),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                child: Flex(
                  direction: largeText(context) ? Axis.horizontal : Axis.vertical,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(feelIcon(f), size: 28, color: c.primary),
                    const SizedBox(height: 4, width: 10),
                    Text(l10n.adapt.feel(f), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.fgStrong)),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return ButtonRow(children: [for (final f in Feel.values) option(f)]);
  }
}

/// Tres barras: una es baja y tres, alta.
class LevelMeter extends StatelessWidget {
  const LevelMeter(this.level, {super.key});

  final ReadinessLevel level;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ExcludeSemantics(
      child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (var i = 0; i < 3; i++)
          Container(
            width: 7,
            height: 9 + i * 5,
            margin: const EdgeInsets.only(right: 3),
            decoration: BoxDecoration(color: i <= level.index ? c.primary : c.bgHard, borderRadius: BorderRadius.circular(2.5)),
          ),
      ]),
    );
  }
}

/// Quien descansa hoy decide qué pasa con lo que tocaba.
class _RestOffer extends ConsumerWidget {
  const _RestOffer();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final due = ref.watch(dueTodayProvider);
    if (due.isEmpty) return const SizedBox.shrink();
    final monday = ref.watch(thisMondayProvider);
    final week = ref.watch(planWeekProvider(monday));
    final s = due.first;
    if (week == null || week.byId(s.id) == null) return const SizedBox.shrink();
    final today = fromDateKey(ref.watch(todayProvider)).weekday;
    final to = today == 7 ? null : bestDay(s, [for (final o in week.sessions) if (!o.skipped && o.id != s.id) o.session], from: today + 1);
    final c = context.colors;
    final t = l10n.adapt;
    final name = ref.watch(upcomingNamesProvider)[s.id] ?? s.title;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 4),
      Text(to == null ? t.skipSession(name) : t.moveSession(name, to), style: TextStyle(fontSize: 14, height: 1.35, color: c.fg)),
      const SizedBox(height: 10),
      ButtonRow(children: [
        if (to != null) FilledButton(onPressed: () => applyPlanChange(context, ref, t.moved(to), (a) => a.move(monday, s.id, to), close: false), child: Text(t.moveTo(to, today: today), textAlign: TextAlign.center)),
        OutlinedButton(
          onPressed: () => applyPlanChange(context, ref, t.sessionSkipped, (a) => a.skip(monday, s.id), icon: Icons.remove_circle_outline, close: false),
          child: Text(t.skipShort, textAlign: TextAlign.center),
        ),
      ]),
    ]);
  }
}

/// Qué pesó, qué falta y cómo se calcula (R35.2).
class ReadinessSheet extends ConsumerWidget {
  const ReadinessSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.adapt;
    final r = ref.watch(readinessProvider);
    final feel = ref.watch(todayCheckinProvider).feel;
    final sleepOn = ref.watch(localFlagProvider(UiFlag.sleepConnected));
    final health = ref.watch(healthStatusProvider).value;
    final canSleep = health != null && health != CapabilityStatus.unsupported && health != CapabilityStatus.notImplemented;
    Widget row(IconData icon, String text, {Color? color, Widget? below}) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 20, color: color ?? c.muted),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(text, style: TextStyle(fontSize: 15, height: 1.35, color: c.fgStrong)),
                ?below,
              ]),
            ),
          ]),
        );
    return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
      if (r != null) ...[
        Row(children: [
          LevelMeter(r.level),
          const SizedBox(width: 10),
          Expanded(child: Text(t.level(r.level), style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.6, color: c.fgStrong))),
        ]),
        if (r.estimated) ...[const SizedBox(height: 4), Text(t.estimated, style: TextStyle(fontSize: 14, color: c.muted))],
        const SizedBox(height: 16),
      ],
      Text(t.howDoYouFeel, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong)),
      const SizedBox(height: 10),
      FeelPicker(
        selected: feel,
        onSelected: (f) {
          HapticFeedback.selectionClick();
          runGuarded(context, () => ref.read(planActionsProvider).feel(f));
        },
      ),
      const SizedBox(height: 16),
      if (r != null)
        CardList(header: CardHeader(t.whatWeighed), children: [
          for (final n in r.notes)
            row(
              n.points < 0 ? Icons.arrow_downward : (n.points > 0 ? Icons.arrow_upward : Icons.remove),
              n.text,
              color: n.points < 0 ? c.warning : (n.points > 0 ? c.success : c.muted),
            ),
          for (final f in r.missing)
            if (f != ReadinessFactor.feel && !(f == ReadinessFactor.sleep && !canSleep))
              row(
                Icons.radio_button_unchecked,
                f == ReadinessFactor.sleep && sleepOn ? t.noSleepData : t.missing(f),
                below: f != ReadinessFactor.sleep || sleepOn
                    ? null
                    : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const SizedBox(height: 4),
                        Text(t.useSleepHint, style: TextStyle(fontSize: 13, height: 1.35, color: c.muted)),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: () => runGuarded(context, () async => connectSleep(ref)),
                          icon: const Icon(Icons.bedtime_outlined, size: 18),
                          label: Text(t.useSleep),
                        ),
                      ]),
              ),
        ]),
      const SizedBox(height: 16),
      Text(t.howItWorks, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong)),
      const SizedBox(height: 4),
      Text(t.rule, style: TextStyle(fontSize: 14, height: 1.4, color: c.fg)),
      const SizedBox(height: 8),
      Text([Sources.selfReport, Sources.workloadRatio, Sources.sleep].map(Sources.label).join('\n'), style: TextStyle(fontSize: 12, height: 1.4, color: c.muted)),
    ]);
  }
}
