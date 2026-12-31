/// Elegir la carrera (CU-46): distancia, fecha y días. Mientras se cambia, la app dice si el tiempo
/// alcanza y muestra las semanas que saldrían.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/cardio_providers.dart';
import '../../app/plan_providers.dart';
import '../../app/providers.dart';
import '../../app/race_providers.dart';
import '../../app/theme.dart';
import '../../core/common/date.dart';
import '../../core/common/numbers.dart';
import '../../core/suggestions/race.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/sim_widgets.dart';
import '../../ui/widgets.dart';
import 'race_widgets.dart';

/// Semanas que se proponen al abrir, según la distancia.
const _usualWeeks = {RaceDistance.k5: 9, RaceDistance.k10: 10, RaceDistance.half: 14, RaceDistance.marathon: 20};

class RaceFormPage extends ConsumerStatefulWidget {
  const RaceFormPage({super.key, this.fixing = false});

  /// Se abre para corregir lo que corre hoy.
  final bool fixing;

  @override
  ConsumerState<RaceFormPage> createState() => _RaceFormPageState();
}

class _RaceFormPageState extends ConsumerState<RaceFormPage> {
  RaceDistance? _distance;
  String? _date;
  int? _days;
  int? _time;
  bool _timeSet = false;
  final _name = TextEditingController();
  bool _nameSet = false;
  final _week = TextEditingController();
  final _long = TextEditingController();
  late bool _fixing = widget.fixing;

  @override
  void dispose() {
    _name.dispose();
    _week.dispose();
    _long.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = l10n.race;
    final c = context.colors;
    final activities = ref.watch(cardioActivitiesProvider).value;
    final plan = ref.watch(weeklyPlanProvider);
    if (activities == null || !plan.hasValue) return Scaffold(appBar: AppBar(title: BarTitle(t.prepare)), body: const LoadingView());

    final old = ref.watch(raceGoalProvider);
    final before = ref.watch(racePlanProvider);
    final today = ref.watch(todayProvider);
    if (old != null && !_nameSet) {
      _nameSet = true;
      _name.text = old.name;
    }
    final base = raceBase(runDays(activities), addDays(today, 1));
    final distance = _distance ?? old?.distance ?? RaceDistance.k10;
    // Al retomar o al abrir por primera vez, una fecha que ya pasó no sirve.
    final kept = old == null || old.date.compareTo(today) <= 0 ? null : old.date;
    final date = _date ?? kept ?? addDays(raceStart(today, addDays(today, 60)), 7 * _usualWeeks[distance]! - 1);
    final days = (_days ?? old?.days ?? math.max(3, base.runs.round())).clamp(distance.minDays, maxRaceDays);
    final goal = continueRace(
      RaceGoal(
        distance: distance,
        date: date,
        days: days,
        start: raceStart(today, date),
        timeMin: _timeSet ? _time : old?.timeMin,
        baseKm: parseNum(_week.text),
        baseLong: parseNum(_long.text),
        // Con otros días, los que había fijado ya no calzan.
        fixed: days == old?.days ? old!.fixed : const {},
      ),
      before,
    );
    final next = buildRace(goal, activities: activities, strength: plan.value?.strength ?? const [], weeks: ref.watch(savedWeeksProvider), today: today);
    final o = next.outlook;

    return Scaffold(
      appBar: AppBar(title: BarTitle(old == null ? t.prepare : t.edit)),
      bottomNavigationBar: BottomActions(children: [
        // El nombre se escribe sin volver a dibujar: se lee al guardar.
        FilledButton(onPressed: () => _accept(goal.copyWith(name: _name.text.trim()), old), child: Text(old == null ? t.start : t.save)),
      ]),
      body: PageBody(children: [
        _Field(
          t.distanceLabel,
          ChoicePills<RaceDistance>(
            options: RaceDistance.values,
            selected: distance,
            label: t.distance,
            onSelected: (d) => setState(() => _distance = d),
          ),
        ),
        CardList(children: [
          _Row(Icons.event_outlined, t.date, weekdayDateYear(date), () async {
            final picked = await pickDate(context, initial: fromDateKey(date), first: fromDateKey(addDays(today, 1)), last: fromDateKey(addDays(today, 7 * maxRaceWeeks)), title: t.date);
            if (picked != null && mounted) setState(() => _date = toDateKey(picked));
          }),
          _Row(Icons.schedule, t.startTime, goal.timeMin == null ? t.noTime : l10n.format.clock(goal.timeMin!), () async {
            final picked = await pickTime(context, minutes: goal.timeMin ?? 8 * 60, title: t.startTime);
            if (picked != null && mounted) {
              setState(() {
                _time = picked;
                _timeSet = true;
              });
            }
          }),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
            child: TextField(
              controller: _name,
              maxLength: 40,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(labelText: t.name, hintText: t.nameHint, counterText: ''),
            ),
          ),
        ]),
        _Field(
          t.daysLabel,
          ChoicePills<int>(
            options: [for (var n = distance.minDays; n <= maxRaceDays; n++) n],
            selected: days,
            label: (n) => '$n',
            onSelected: (n) => setState(() => _days = n),
          ),
        ),
        AppCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t.youRun, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
            const SizedBox(height: 4),
            Text(base.longKm == 0 ? t.noRuns : t.base(base.km.roundToDouble(), base.longKm), style: TextStyle(fontSize: 14, height: 1.35, color: c.fg)),
            if (base.longKm == 0 || _fixing) ...[
              const SizedBox(height: 12),
              ButtonRow(children: [
                NumberField(controller: _week, label: t.perWeek, onChanged: (_) => setState(() {})),
                NumberField(controller: _long, label: t.longest, onChanged: (_) => setState(() {})),
              ]),
              const SizedBox(height: 6),
              Text(t.fieldsHint, style: TextStyle(fontSize: 13, height: 1.35, color: c.muted)),
            ] else
              Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: () => setState(() => _fixing = true), child: Text(t.fix))),
          ]),
        ),
        if (!o.enough)
          RaceShort(plan: next, onDate: (d) => setState(() => _date = d), onDistance: (d) => setState(() => _distance = d))
        else
          InfoNote(
            icon: Icons.check_circle_outline,
            color: c.success,
            title: t.enoughTitle,
            text: o.onlyStart ? t.onlyStartText(next.weeks.length) : t.enoughText(next.weeks.length, next.top.km.roundToDouble(), next.top.long),
          ),
        if (next.base.step != null) InfoNote(icon: Icons.directions_walk, text: t.walkNote) else if (next.base.returning) InfoNote(icon: Icons.restart_alt, text: t.returningNote),
        RaceWeeks(plan: next, today: today),
        InfoNote(
          icon: Icons.swap_horiz,
          text: [
            t.replacesNote,
            for (final m in next.moved) t.moved(m.session.title.isEmpty ? l10n.nav.strength : m.session.title, m.from, m.to),
          ].join(' '),
        ),
        Text(t.health, style: TextStyle(fontSize: 13, height: 1.4, color: c.muted)),
      ]),
    );
  }

  Future<void> _accept(RaceGoal goal, RaceGoal? old) async {
    final t = l10n.race;
    if (goal.date.compareTo(ref.read(todayProvider)) <= 0) return showToast(context, t.tooSoon, error: true);
    final actions = ref.read(raceActionsProvider);
    // Con otro nombre u otra hora, el plan sigue siendo el mismo.
    final same = old != null && old.pausedAt == null && old.distance == goal.distance && old.date == goal.date && old.days == goal.days && _week.text.isEmpty && _long.text.isEmpty && !ref.read(raceStalledProvider);
    final ok = same
        ? await runGuarded(context, () => actions.describe(name: goal.name, timeMin: () => goal.timeMin), success: l10n.gym.workoutSaved)
        : await runGuarded(context, () => actions.accept(goal), success: t.started(longDate(goal.start)));
    if (!ok) return;
    if (!mounted) return;
    // Al crearla se llega desde la portada de la carrera; al cambiarla, también.
    context.canPop() ? context.pop() : context.go('/carrera');
  }
}

class _Field extends StatelessWidget {
  const _Field(this.title, this.child);

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: context.colors.fgStrong)),
          const SizedBox(height: 10),
          child,
        ]),
      );
}

class _Row extends StatelessWidget {
  const _Row(this.icon, this.label, this.value, this.onTap);

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(children: [
            Icon(icon, size: 20, color: c.muted),
            const SizedBox(width: 12),
            Expanded(
              child: SideBySide(
                Text(label, style: TextStyle(fontSize: 15, color: c.fgStrong)),
                Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: c.primary, fontFeatures: tabular)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
