/// Cuestionario inicial y plan semanal sugerido (CU-12): se guardan en el perfil, y el
/// plan lo arma el motor de sugerencias de `core/suggestions/`. Son parte del primer
/// recorrido (`welcome`, CU-29) y se vuelven a abrir desde Ajustes.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/body/energy.dart';
import '../../core/cardio/activity.dart';
import '../../core/common/date.dart';
import '../../core/common/numbers.dart';
import '../../core/strength/programs.dart';
import '../../core/suggestions/profile.dart';
import '../../core/suggestions/reason.dart';
import '../../core/suggestions/weekly_plan.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/sim_widgets.dart';
import '../../ui/widgets.dart';
import '../strength/strength_home_page.dart';
import '../today/reminders_card.dart';
import 'figure_picker.dart';

/// CU-12: cuestionario inicial, en tres pasos y 10 preguntas.
class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key, this.step = 0, this.example = false, this.missing = false, this.welcome = false});

  final int step;

  /// Rellena las respuestas con el perfil de ejemplo (lo usa el modo de capturas).
  final bool example;

  /// Muestra el aviso de pregunta sin responder (lo usa el modo de capturas).
  final bool missing;

  /// Primer recorrido: se puede dejar para después y sigue con el primer registro.
  final bool welcome;

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  late int _step = widget.step;
  late bool _showMissing = widget.missing;
  bool _saving = false;

  Experience? _experience;
  AthleteGoal? _goal;
  int? _days;
  int _minutes = 60;
  Equipment? _equipment;
  final Set<Discipline> _disciplines = {};
  Sex? _sex;

  /// Figura elegida a mano; si no, se propone la que corresponde al sexo.
  BodyFigure? _figure;
  final _age = TextEditingController();
  final _height = TextEditingController();
  final _weight = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Parte con lo que ya se sabe: el cuestionario anterior, el perfil corporal y el último peso.
    final saved = widget.example ? exampleAthlete : ref.read(athleteProfileProvider).value;
    if (saved != null && !widget.missing) {
      _experience = saved.experience;
      _goal = saved.goal;
      _days = saved.days;
      _minutes = saved.minutes;
      _equipment = saved.equipment;
      _disciplines.addAll(saved.disciplines);
    }
    final body = ref.read(bodyProfileProvider).value ?? const BodyProfile();
    final weight = ref.read(weightsProvider).value?.lastOrNull?.kg;
    if (widget.example) {
      _sex = Sex.male;
      _age.text = '29';
      _height.text = '178';
      _weight.text = '82';
    } else if (!widget.missing) {
      _sex = body.sex;
      _figure = body.chosenFigure;
      if (body.birthDate != null) _age.text = '${ageOn(body.birthDate!, todayKey())}';
      if (body.heightCm != null) _height.text = plainNumber(body.heightCm!);
      if (weight != null) _weight.text = plainNumber(round1(weight));
    }
  }

  @override
  void dispose() {
    _age.dispose();
    _height.dispose();
    _weight.dispose();
    super.dispose();
  }

  int? get _ageValue => switch (parseNum(_age.text)) { final v? when BodyLimits.age.has(v) => v.round(), _ => null };

  double? get _heightValue => switch (parseNum(_height.text)) { final v? when BodyLimits.heightCm.has(v) => v, _ => null };

  double? get _weightValue => switch (parseNum(_weight.text)) { final v? when BodyLimits.weightKg.has(v) => v, _ => null };

  BodyFigure get _shownFigure => _figure ?? BodyProfile(sex: _sex).figure;

  bool get _complete => switch (_step) {
        0 => _experience != null && _goal != null,
        1 => _days != null && _equipment != null,
        _ => _sex != null && _ageValue != null && _heightValue != null && _weightValue != null,
      };

  Future<void> _next() async {
    if (!_complete) {
      setState(() => _showMissing = true);
      return;
    }
    if (_step < 2) {
      setState(() {
        _step++;
        _showMissing = false;
      });
      return;
    }
    setState(() => _saving = true);
    final today = todayKey();
    final body = ref.read(bodyProfileProvider).value ?? const BodyProfile();
    // Se conserva la fecha de nacimiento si calza con la edad; si no, se aproxima (se corrige en Perfil corporal).
    final age = _ageValue!;
    final keepBirth = body.birthDate != null && ageOn(body.birthDate!, today) == age;
    final now = DateTime.now();
    final profile = AthleteProfile(
      experience: _experience!,
      goal: _goal!,
      days: _days!,
      minutes: _minutes,
      equipment: _equipment!,
      disciplines: {..._disciplines},
    );
    final ok = await runGuarded(
      context,
      () => ref.read(nutritionActionsProvider).saveAthleteAnswers(
            profile,
            body: BodyProfile(
              heightCm: _heightValue,
              birthDate: keepBirth ? body.birthDate : toDateKey(DateTime(now.year - age, now.month, now.day)),
              sex: _sex,
              activity: body.activity,
              chosenFigure: _shownFigure,
            ),
            weightKg: round1(_weightValue!),
          ),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) context.push(widget.welcome ? '/bienvenida/plan?nuevo=1' : '/bienvenida/plan');
  }

  void _back() => setState(() {
        _step--;
        _showMissing = false;
      });

  Widget _question(String title, [String? help]) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: context.colors.fgStrong)),
        if (help != null) ...[const SizedBox(height: 2), Text(help, style: TextStyle(fontSize: 12, color: context.colors.muted))],
      ]);

  Widget _options<T>(List<T> options, T? value, String Function(T) label, ValueChanged<T> onTap) => CardList(children: [
        for (final o in options) OptionTile(title: label(o), selected: value == o, onTap: () => onTap(o)),
      ]);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.welcome;
    final content = switch (_step) {
      0 => <Widget>[
          _question(t.experience),
          _options(Experience.values, _experience, (e) => e.label, (v) => setState(() => _experience = v)),
          _question(t.goal),
          _options(AthleteGoal.values, _goal, (g) => g.label, (v) => setState(() => _goal = v)),
        ],
      1 => <Widget>[
          _question(t.days, t.daysHelp),
          ChoicePills<int>(scrollable: true, options: const [2, 3, 4, 5, 6, 7], selected: _days ?? 0, label: t.dayCount, onSelected: (d) => setState(() => _days = d)),
          _question(t.minutes),
          ChoicePills<int>(options: const [45, 60, 90], selected: _minutes, label: (m) => m == 90 ? t.minutesMore : t.minutesUpTo(m), onSelected: (m) => setState(() => _minutes = m)),
          _question(t.equipment),
          _options(Equipment.values, _equipment, (e) => e.label, (v) => setState(() => _equipment = v)),
          _question(t.sports, t.sportsHelp),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final d in Discipline.routes)
              FilterChip(
                label: Text(d.label, style: TextStyle(color: _disciplines.contains(d) ? c.onPrimary : c.fg)),
                selected: _disciplines.contains(d),
                onSelected: (on) => setState(() => on ? _disciplines.add(d) : _disciplines.remove(d)),
              ),
          ]),
        ],
      _ => <Widget>[
          _question(t.you, t.youHelp),
          AppCard(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              NumberField(controller: _age, label: t.age, decimal: false, error: _showMissing && _ageValue == null, onChanged: (_) => setState(() {})),
              const SizedBox(height: 10),
              NumberField(controller: _height, label: t.height, decimal: false, error: _showMissing && _heightValue == null, onChanged: (_) => setState(() {})),
              const SizedBox(height: 10),
              NumberField(controller: _weight, label: t.weight, error: _showMissing && _weightValue == null, onChanged: (_) => setState(() {})),
            ]),
          ),
          _question(t.sex, t.sexHelp),
          _options(Sex.values, _sex, l10n.terms.sex, (v) => setState(() => _sex = v)),
          _question(t.figure, t.figureHelp),
          FigurePicker(value: _shownFigure, onChanged: (f) => setState(() => _figure = f)),
        ],
    };
    // Volver retrocede un paso y conserva las respuestas.
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          title: BarTitle(t.step(_step + 1, 3)),
          automaticallyImplyLeading: context.canPop(),
          leading: _step > 0 && !context.canPop() ? BackButton(onPressed: _back) : null,
        ),
        bottomNavigationBar: BottomActions(children: [
          FilledButton(onPressed: _saving ? null : _next, child: Text(_step == 2 ? t.seePlan : t.next)),
          if (widget.welcome) TextButton(onPressed: _saving ? null : () => context.go('/bienvenida/listo'), child: Text(t.later)),
        ]),
        body: PageBody(key: ValueKey(_step), children: [
          ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: (_step + 1) / 3, minHeight: 6, backgroundColor: c.surface2, color: c.primary)),
          ...content,
          if (_showMissing && !_complete)
            InfoNote(
              icon: Icons.error_outline,
              color: c.danger,
              text: _step == 2 ? t.checkData('${BodyLimits.age}', '${BodyLimits.heightCm}', '${BodyLimits.weightKg}') : t.answerAll,
            ),
        ]),
      ),
    );
  }
}

IconData _sessionIcon(PlannedSession s) => switch (s.kind) {
      SessionKind.strength => Icons.fitness_center,
      SessionKind.cardio => switch (s.discipline) {
          Discipline.cycling => Icons.directions_bike,
          Discipline.trekking => Icons.terrain,
          _ => Icons.directions_run,
        },
    };

/// CU-12: plan de la semana sugerido por el motor, que se puede aceptar, cambiar o ignorar.
class WeeklyPlanPage extends ConsumerStatefulWidget {
  const WeeklyPlanPage({super.key, this.accepted = false, this.welcome = false});

  /// Muestra el plan como aceptado (lo usa el modo de capturas).
  final bool accepted;

  /// Primer recorrido: al decidir se sigue con el primer registro.
  final bool welcome;

  @override
  ConsumerState<WeeklyPlanPage> createState() => _WeeklyPlanPageState();
}

class _WeeklyPlanPageState extends ConsumerState<WeeklyPlanPage> {
  bool _saving = false;

  Future<void> _accept(WeeklyPlan plan) async {
    setState(() => _saving = true);
    var created = 0;
    final ok = await runGuarded(context, () async => created = await ref.read(strengthActionsProvider).acceptWeeklyPlan(plan));
    if (!mounted) return;
    setState(() => _saving = false);
    if (!ok) return;
    ref.read(localFlagProvider(UiFlag.weeklyPlanCardHidden).notifier).set(false);
    showToast(context, created > 0 ? l10n.welcome.planDoneWith(created) : l10n.welcome.planDone);
    if (widget.welcome) context.go('/bienvenida/listo');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.welcome;
    final profile = ref.watch(athleteProfileProvider);
    final saved = ref.watch(weeklyPlanProvider).value;
    final plan = ref.watch(suggestedPlanProvider);

    if (!profile.hasValue) return const Scaffold(body: LoadingView());
    if (plan == null) {
      return Scaffold(
        appBar: AppBar(title: BarTitle(t.plan)),
        body: PageBody(children: [
          AppCard(
            child: EmptyState(
              icon: Icons.insights,
              title: t.planEmpty,
              message: t.planEmptyText,
            ),
          ),
          FilledButton(onPressed: () => context.push('/bienvenida/cuestionario'), child: Text(t.answerQuestions)),
        ]),
      );
    }

    final isCurrent = widget.accepted || (saved != null && _sameSessions(saved, plan));
    final program = programById(plan.programId);
    final strengthCount = plan.strength.length;
    final cardioCount = plan.cardio.length;
    final cardioNames = l10n.format.list([...{for (final s in plan.cardio) s.discipline!.label.toLowerCase()}]);

    return Scaffold(
      appBar: AppBar(title: BarTitle(t.plan)),
      bottomNavigationBar: BottomActions(children: [
        if (isCurrent) ...[
          FilledButton(onPressed: () => context.go('/fuerza'), child: Text(t.start)),
          ButtonRow(children: [
            if (ref.watch(localFlagProvider(UiFlag.weeklyPlanCardHidden)))
              TextButton(
                onPressed: () => ref.read(localFlagProvider(UiFlag.weeklyPlanCardHidden).notifier).set(false),
                child: Text(t.showInStrength),
              ),
            if (saved != null)
              TextButton(
                onPressed: () async {
                  if (await confirmDeclineWeeklyPlan(context, ref, saved) && context.mounted) context.go('/fuerza');
                },
                child: Text(t.leavePlan, style: TextStyle(color: c.danger)),
              ),
          ]),
        ] else ...[
          FilledButton(onPressed: _saving ? null : () => _accept(plan), child: Text(saved == null ? t.acceptPlan : t.replacePlan)),
          ButtonRow(children: [
            OutlinedButton(onPressed: () => widget.welcome && context.canPop() ? context.pop() : context.push('/bienvenida/cuestionario'), child: Text(t.myAnswers)),
            OutlinedButton(
              onPressed: () => widget.welcome
                  ? context.go('/bienvenida/listo')
                  : context.canPop()
                      ? context.pop()
                      : context.go('/fuerza'),
              child: Text(t.notNow),
            ),
          ]),
        ],
      ]),
      body: PageBody(children: [
        if (isCurrent)
          InfoNote(icon: Icons.check_circle, color: c.success, title: t.currentPlan, text: t.currentPlanText)
        else if (saved != null)
          InfoNote(icon: Icons.update, color: c.warning, title: t.newPlan, text: t.newPlanText),
        if (isCurrent && ref.watch(remindersOfferProvider)) const RemindersCard(),
        AppCard(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            const GradientIcon(Icons.insights),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t.planProfile(plan.level, plan.orientation),
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong)),
                const SizedBox(height: 2),
                Text(
                  '${t.planSessions(strengthCount, cardioCount, cardioNames)}${program == null ? '' : ' · ${program.name}'}',
                  style: TextStyle(fontSize: 13, height: 1.3, color: c.muted),
                ),
                const SizedBox(height: 4),
                Tooltip(
                  message: t.plannedLoadHint,
                  child: Text(t.plannedLoad(formatNumber(plan.plannedLoad, maxFractionDigits: 0)), style: TextStyle(fontSize: 11, color: c.faint)),
                ),
              ]),
            ),
          ]),
        ),
        CardList(children: [
          for (var day = 1; day <= 7; day++)
            ...() {
              final sessions = plan.on(day);
              if (sessions.isEmpty) {
                return [
                  ListTile(
                    dense: true,
                    leading: SizedBox(width: MediaQuery.textScalerOf(context).scale(34), child: Text(capitalize(l10n.format.weekdaysShort[day - 1]), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.faint))),
                    title: Text(t.rest, style: TextStyle(fontSize: 14, color: c.muted)),
                    subtitle: Text(t.restText, style: TextStyle(fontSize: 12, color: c.faint)),
                    trailing: Icon(Icons.bedtime_outlined, size: 20, color: c.faint),
                  ),
                ];
              }
              return [
                for (final (i, s) in sessions.indexed)
                  ListTile(
                    dense: true,
                    leading: SizedBox(
                      width: MediaQuery.textScalerOf(context).scale(34),
                      child: Text(i == 0 ? capitalize(l10n.format.weekdaysShort[day - 1]) : '', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.primary)),
                    ),
                    title: Text(s.kind == SessionKind.strength ? t.strengthSession(s.title) : s.title,
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
                    subtitle: Text(sessionDetail(s), style: TextStyle(fontSize: 12, color: c.muted)),
                    trailing: Icon(_sessionIcon(s), size: 20, color: c.primary),
                  ),
              ];
            }(),
        ]),
        CardList(header: CardHeader(t.whyPlan, icon: Icons.help_outline), children: [
          for (final r in plan.why) _ReasonTile(r),
        ]),
        Text(
          t.planNotice,
          style: TextStyle(fontSize: 11, color: c.faint, height: 1.4),
        ),
        if (!isCurrent)
          TextButton.icon(
            onPressed: () => context.go('/fuerza/programas'),
            icon: const Icon(Icons.swap_horiz, size: 18),
            label: Text(t.otherPrograms),
          ),
      ]),
    );
  }
}

/// El plan guardado es el mismo que el sugerido (mismas sesiones el mismo día).
bool _sameSessions(WeeklyPlan a, WeeklyPlan b) {
  if (a.programId != b.programId || a.sessions.length != b.sessions.length) return false;
  for (var i = 0; i < a.sessions.length; i++) {
    final x = a.sessions[i];
    final y = b.sessions[i];
    if (x.weekday != y.weekday || x.kind != y.kind || x.title != y.title || x.minutes != y.minutes) return false;
  }
  return true;
}

class _ReasonTile extends StatelessWidget {
  const _ReasonTile(this.reason);

  final Reason reason;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(top: 2), child: Icon(Icons.check, size: 16, color: c.primary)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(reason.text, style: TextStyle(fontSize: 13, height: 1.35, color: c.fg)),
            if (reason.source != null) Text(Sources.label(reason.source!), style: TextStyle(fontSize: 10, color: c.faint)),
          ]),
        ),
      ]),
    );
  }
}
