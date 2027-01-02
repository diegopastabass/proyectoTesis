/// Las hojas de una sesión de la semana: moverla, cambiarla, saltarla o agregar otra (R29.1).
/// Al elegir un día que junta cargas exigentes, se avisa y se propone otro mejor.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/plan_providers.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/cardio/activity.dart';
import '../../core/common/date.dart';
import '../../core/common/normalize.dart';
import '../../core/common/numbers.dart';
import '../../core/strength/models.dart';
import '../../core/suggestions/week_plan.dart';
import '../../core/suggestions/weekly_plan.dart';
import '../../l10n/l10n.dart';
import '../../ui/widgets.dart';
import 'start_session.dart';
import 'week_page.dart';

/// Abre una sesión: si ya se hizo, su registro; si no, lo que se puede hacer con ella.
void showPlanSession(BuildContext context, WidgetRef ref, {required String monday, required String id}) {
  final progress = ref.read(weekProgressProvider(monday));
  if (progress?.done[id] case final by?) return openRecord(context, by);
  final session = progress?.week.byId(id);
  if (session == null) return;
  showSheet<void>(context, title: ref.read(weekNamesProvider(monday))[id] ?? session.session.title, builder: (_) => _SessionSheet(monday: monday, id: id));
}

/// Agrega una sesión a esa semana.
Future<void> showAddSession(BuildContext context, {required String monday}) =>
    showSheet<void>(context, title: l10n.adapt.addSession, builder: (_) => _SessionForm(monday: monday));

/// Ejecuta un cambio con su aviso y la opción de deshacerlo. `close`: cierra la hoja desde donde
/// se hizo.
Future<void> applyPlanChange(
  BuildContext context,
  WidgetRef ref,
  String message,
  Future<void> Function(PlanActions a) change, {
  IconData icon = Icons.event_available_outlined,
  bool close = true,
}) async {
  final actions = ref.read(planActionsProvider);
  final messenger = ScaffoldMessenger.of(context);
  final colors = context.colors;
  late final Future<void> Function() undo;
  final ok = await runGuarded(context, () async {
    undo = await actions.snapshot();
    await change(actions);
  });
  if (!ok) return;
  if (close && context.mounted) Navigator.pop(context);
  showUndoOn(messenger, colors, message, () => undo().ignore(), icon: icon);
}

class _SessionSheet extends ConsumerStatefulWidget {
  const _SessionSheet({required this.monday, required this.id});

  final String monday;
  final String id;

  @override
  ConsumerState<_SessionSheet> createState() => _SessionSheetState();
}

class _SessionSheetState extends ConsumerState<_SessionSheet> {
  int? _day0;
  bool _every = false;
  bool _changing = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.adapt;
    final progress = ref.watch(weekProgressProvider(widget.monday));
    final s = progress?.week.byId(widget.id);
    if (progress == null || s == null) return const SizedBox.shrink();
    if (_changing) return _SessionForm(monday: widget.monday, replaces: s);

    final week = progress.week;
    final tuned = week.tuned(s);
    final status = progress.statusOf(s);
    final current = widget.monday == ref.watch(thisMondayProvider);
    final today = fromDateKey(progress.today).weekday;
    final from = current ? today : 1;
    final others = [for (final o in week.sessions) if (!o.skipped && o.id != s.id) o.session];
    final best = bestDay(s.session, others, from: from);
    final day = _day0 ?? s.weekday;
    final moving = day != s.weekday || status == SessionStatus.late && _day0 != null;
    final conflicts = moving ? conflictsOn(s.session, day, others) : const <({PlanConflict kind, PlannedSession other})>[];
    final joins = conflicts.any((x) => x.kind.warns);
    final better = joins && best != null && best != day ? best : null;
    // De una salida de la carrera se puede fijar el día; lo demás lo decide su plan.
    final run = s.session.race;
    final inPlan = run || (ref.watch(weeklyPlanProvider).value?.sessions.any((x) => x.id == s.id) ?? false);
    final event = s.session.intensity == CardioIntensity.race;

    void move(int to) => applyPlanChange(context, ref, t.moved(to), (a) => a.move(widget.monday, s.id, to, everyWeek: _every && inPlan));

    return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
      Row(children: [
        Icon(sessionIcon(tuned), size: 20, color: c.primary),
        const SizedBox(width: 8),
        Expanded(child: Text(sessionDetail(tuned), style: TextStyle(fontSize: 15, height: 1.3, color: c.fg))),
      ]),
      if (status != SessionStatus.pending) ...[
        const SizedBox(height: 6),
        Text(status == SessionStatus.skipped ? t.skipped : t.late, style: TextStyle(fontSize: 14, color: c.muted)),
      ],
      const SizedBox(height: 16),
      if (status == SessionStatus.skipped)
        FilledButton.icon(
          onPressed: () => applyPlanChange(context, ref, t.resumed, (a) => a.skip(widget.monday, s.id, skipped: false)),
          icon: const Icon(Icons.undo, size: 20),
          label: Text(t.resume),
        )
      else if (current)
        () {
          final now = s.weekday <= today;
          void start() {
            // Se toma antes de cerrar la hoja: después ya no hay dónde abrir.
            final router = Navigator.of(context, rootNavigator: true).context;
            Navigator.pop(context);
            startSession(router, ref, tuned, routineId: ref.read(weekRoutinesProvider(widget.monday))[s.id]);
          }

          final icon = const Icon(Icons.play_arrow_rounded, size: 22);
          return now ? FilledButton.icon(onPressed: start, icon: icon, label: Text(t.start)) : OutlinedButton.icon(onPressed: start, icon: icon, label: Text(t.startToday));
        }(),
      if (event) ...[
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: () {
            final router = GoRouter.of(context);
            Navigator.pop(context);
            router.push('/carrera');
          },
          child: Text(l10n.race.seeRace),
        ),
      ] else ...[
        const SizedBox(height: 22),
        Text(t.move, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: c.fgStrong)),
        const SizedBox(height: 10),
        DayPicker(
          monday: widget.monday,
          value: day,
          from: from,
          best: best,
          joins: (d) => d != s.weekday && conflictsOn(s.session, d, others).any((x) => x.kind.warns),
          onChanged: (d) => setState(() => _day0 = d),
        ),
        ConflictNotes(conflicts),
        if (inPlan) ...[
          const SizedBox(height: 6),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: _every,
            onChanged: (v) => setState(() => _every = v),
            title: Text(t.everyWeek, style: TextStyle(fontSize: 15, color: c.fgStrong)),
            subtitle: Text(t.everyWeekHint, style: TextStyle(fontSize: 13, color: c.muted)),
          ),
        ],
        if (moving) ...[
          const SizedBox(height: 10),
          if (better != null) ...[
            // Si donde está es lo mejor, lo que se propone es no moverla.
            better == s.weekday && status == SessionStatus.pending
                ? FilledButton(onPressed: () => Navigator.pop(context), child: Text(t.leaveOn(better)))
                : FilledButton(onPressed: () => move(better), child: Text(t.betterOn(better))),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: () => move(day), child: Text(t.moveAnyway)),
          ] else
            FilledButton(onPressed: () => move(day), child: Text(t.moveTo(day, today: current ? today : null))),
        ],
        const SizedBox(height: 14),
        const Divider(),
        _Action(Icons.swap_horiz, t.change, () => setState(() => _changing = true)),
        if (status != SessionStatus.skipped)
          _Action(Icons.remove_circle_outline, t.skip, () => applyPlanChange(context, ref, t.sessionSkipped, (a) => a.skip(widget.monday, s.id), icon: Icons.remove_circle_outline)),
        if (s.added || _every && !run)
          _Action(Icons.delete_outline, s.added && !_every ? t.remove : t.removeEvery, () => applyPlanChange(context, ref, t.sessionRemoved, (a) => a.remove(widget.monday, s.id, everyWeek: _every && inPlan), icon: Icons.delete_outline), danger: true),
      ],
    ]);
  }
}

class _Action extends StatelessWidget {
  const _Action(this.icon, this.label, this.onTap, {this.danger = false});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = danger ? c.danger : c.fgStrong;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, size: 22, color: danger ? c.danger : c.muted),
      title: Text(label, style: TextStyle(fontSize: 16, color: color)),
      onTap: onTap,
    );
  }
}

/// Los siete días de la semana. Marca el que mejor calza y los que juntan cargas exigentes.
class DayPicker extends StatelessWidget {
  const DayPicker({super.key, required this.monday, required this.value, required this.onChanged, required this.joins, this.from = 1, this.best});

  final String monday;
  final int value;
  final int from;
  final int? best;
  final bool Function(int day) joins;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.adapt;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var day = 1; day <= 7; day++)
          Expanded(
            child: () {
              final off = day < from;
              final on = day == value;
              final star = day == best && !off;
              final warn = !off && !star && joins(day);
              return Semantics(
                container: true,
                button: !off,
                selected: on,
                enabled: !off,
                label: [l10n.format.weekdays[day - 1], if (star) t.bestDay, if (warn) t.joinsLoads].join(', '),
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: off
                      ? null
                      : () {
                          HapticFeedback.selectionClick();
                          onChanged(day);
                        },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      AnimatedContainer(
                        duration: Motion.standardDuration,
                        curve: Motion.standard,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(color: on ? c.primary : (off ? null : c.surface2.withValues(alpha: 0.7)), borderRadius: BorderRadius.circular(12)),
                        alignment: Alignment.center,
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          FitText(l10n.format.weekdayInitials[day - 1], style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: on ? c.onPrimary : (off ? c.faint : c.muted))),
                          FitText('${fromDateKey(addDays(monday, day - 1)).day}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: on ? c.onPrimary : (off ? c.faint : c.fgStrong))),
                        ]),
                      ),
                      const SizedBox(height: 4),
                      SizedBox(height: 16, child: star ? Icon(Icons.star_rounded, size: 16, color: c.primary) : (warn ? Icon(Icons.warning_amber_rounded, size: 15, color: c.warning) : null)),
                    ]),
                  ),
                ),
              );
            }(),
          ),
      ]),
      Wrap(spacing: 14, runSpacing: 4, children: [
        if (best != null) _Mark(Icons.star_rounded, c.primary, t.bestDay),
        if ([for (var d = from; d <= 7; d++) d].any((d) => d != best && joins(d))) _Mark(Icons.warning_amber_rounded, c.warning, t.joinsLoads),
      ]),
    ]);
  }
}

class _Mark extends StatelessWidget {
  const _Mark(this.icon, this.color, this.text);

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 4),
        Flexible(child: Text(text, style: TextStyle(fontSize: 12.5, color: context.colors.muted))),
      ]);
}

/// Qué se juntaría en el día elegido.
class ConflictNotes extends StatelessWidget {
  const ConflictNotes(this.conflicts, {super.key});

  final List<({PlanConflict kind, PlannedSession other})> conflicts;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AnimatedSize(
      duration: Motion.reduced(context) ? Duration.zero : Motion.medium,
      curve: Motion.standard,
      alignment: Alignment.topCenter,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final x in conflicts)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(x.kind.warns ? Icons.warning_amber_rounded : Icons.info_outline, size: 18, color: x.kind.warns ? c.warning : c.muted),
              const SizedBox(width: 8),
              Expanded(child: Text(l10n.adapt.conflict(x.kind, x.other.title), style: TextStyle(fontSize: 14, height: 1.35, color: c.fg))),
            ]),
          ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Elegir una sesión
// ---------------------------------------------------------------------------

/// Arma una sesión de fuerza (con una rutina propia) o de cardio, para agregarla o para
/// ponerla en el lugar de otra.
class _SessionForm extends ConsumerStatefulWidget {
  const _SessionForm({required this.monday, this.replaces});

  final String monday;
  final WeekSession? replaces;

  @override
  ConsumerState<_SessionForm> createState() => _SessionFormState();
}

class _SessionFormState extends ConsumerState<_SessionForm> {
  late SessionKind _kind = widget.replaces?.session.kind ?? SessionKind.strength;
  String? _routine;
  late Discipline _discipline = Discipline.from(ref.read(localStoreProvider).cardioDiscipline);
  CardioIntensity _intensity = CardioIntensity.easy;
  int _minutes = 40;
  int? _day0;
  bool _every = false;

  /// Lo elegido; null si falta la rutina.
  PlannedSession? _build(StrengthData? data) {
    if (_kind == SessionKind.cardio) {
      final d = Discipline.routes.contains(_discipline) ? _discipline : Discipline.running;
      return PlannedSession(kind: _kind, weekday: 1, minutes: _minutes, rpe: _intensity.rpe, discipline: d, intensity: _intensity);
    }
    final r = data?.routines.where((r) => r.id == _routine).firstOrNull;
    return r == null || data == null ? null : sessionFromRoutine(r, data);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.adapt;
    final data = ref.watch(strengthDataProvider).value;
    final week = ref.watch(planWeekProvider(widget.monday));
    if (week == null) return const LoadingView();
    final replaces = widget.replaces;
    final session = _build(data);
    final today = fromDateKey(ref.watch(todayProvider)).weekday;
    final from = widget.monday == ref.watch(thisMondayProvider) ? today : 1;
    final others = [for (final o in week.sessions) if (!o.skipped && o.id != replaces?.id) o.session];
    final best = session == null || replaces != null ? null : bestDay(session, others, from: from);
    final day = replaces?.weekday ?? _day0 ?? best ?? from;
    final conflicts = session == null ? const <({PlanConflict kind, PlannedSession other})>[] : conflictsOn(session, day, others);
    final routines = data?.routines ?? const <Routine>[];

    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 16), children: [
          AppSegmented<SessionKind>(
            value: _kind,
            segments: {SessionKind.strength: Text(l10n.nav.strength), SessionKind.cardio: Text(l10n.nav.cardio)},
            onChanged: (k) => setState(() => _kind = k),
          ),
          const SizedBox(height: 14),
          if (_kind == SessionKind.strength) ...[
            if (routines.isEmpty) EmptyState(icon: Icons.playlist_add, title: l10n.strength.firstRoutine, message: l10n.strength.firstRoutineHint),
            if (routines.isNotEmpty)
              CardList(children: [
                for (final r in routines)
                  ListTile(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _routine = r.id);
                    },
                    selected: r.id == _routine,
                    title: Text(r.name, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong)),
                    subtitle: Text(sessionDetail(sessionFromRoutine(r, data!)), style: TextStyle(fontSize: 13, color: c.muted)),
                    trailing: Icon(r.id == _routine ? Icons.radio_button_checked : Icons.radio_button_unchecked, color: r.id == _routine ? c.primary : c.faint),
                  ),
              ]),
          ] else ...[
            ChoicePills<Discipline>(
              options: Discipline.routes,
              selected: Discipline.routes.contains(_discipline) ? _discipline : Discipline.running,
              label: (d) => d.label,
              onSelected: (d) => setState(() => _discipline = d),
            ),
            const SizedBox(height: 12),
            ChoicePills<CardioIntensity>(
              options: CardioIntensity.choices,
              selected: _intensity,
              label: t.intensityName,
              onSelected: (i) => setState(() {
                _intensity = i;
                _minutes = switch (i) { CardioIntensity.long => 75, CardioIntensity.intervals => 45, _ => 40 };
              }),
            ),
            const SizedBox(height: 6),
            Text(capitalize(_intensity.hint), style: TextStyle(fontSize: 13, color: c.muted)),
            const SizedBox(height: 12),
            _Minutes(_minutes, (m) => setState(() => _minutes = m)),
          ],
          if (replaces == null && session != null) ...[
            const SizedBox(height: 18),
            Text(t.chooseDay, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: c.fgStrong)),
            const SizedBox(height: 10),
            DayPicker(
              monday: widget.monday,
              value: day,
              from: from,
              best: best,
              joins: (d) => conflictsOn(session, d, others).any((x) => x.kind.warns),
              onChanged: (d) => setState(() => _day0 = d),
            ),
          ],
          ConflictNotes(conflicts),
          const SizedBox(height: 6),
          if (!(replaces?.session.race ?? false)) SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: _every,
            onChanged: (v) => setState(() => _every = v),
            title: Text(replaces == null ? t.addEveryWeek : t.everyWeek, style: TextStyle(fontSize: 15, color: c.fgStrong)),
            subtitle: Text(t.everyWeekHint, style: TextStyle(fontSize: 13, color: c.muted)),
          ),
        ]),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: session == null
                  ? null
                  : () => replaces == null
                      ? applyPlanChange(context, ref, t.sessionAdded, (a) => a.add(widget.monday, session.copyWith(weekday: day), everyWeek: _every))
                      : applyPlanChange(context, ref, t.sessionChanged, (a) => a.replace(widget.monday, replaces.id, session, everyWeek: _every), icon: Icons.swap_horiz),
              child: Text(replaces == null ? t.addTo(day) : t.useThis),
            ),
          ),
        ),
      ),
    ]);
  }
}

class _Minutes extends StatelessWidget {
  const _Minutes(this.value, this.onChanged);

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget step(IconData icon, String tooltip, int delta) {
      final next = value + delta;
      return IconButton.filledTonal(
        tooltip: tooltip,
        style: IconButton.styleFrom(minimumSize: const Size(44, 44), backgroundColor: c.primarySoft, foregroundColor: c.primary),
        onPressed: next < 10 || next > 360
            ? null
            : () {
                HapticFeedback.selectionClick();
                onChanged(next);
              },
        icon: Icon(icon, size: 22),
      );
    }

    return Row(children: [
      Expanded(child: Text(l10n.adapt.duration, style: TextStyle(fontSize: 15, color: c.fgStrong))),
      step(Icons.remove, l10n.adapt.lessMinutes, -5),
      SizedBox(
        width: MediaQuery.textScalerOf(context).scale(84),
        child: Text(formatDuration(value), textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.fgStrong, fontFeatures: tabular)),
      ),
      step(Icons.add, l10n.adapt.moreMinutes, 5),
    ]);
  }
}
