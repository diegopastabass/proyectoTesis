import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/privacy.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/body/energy.dart';
import '../../core/body/progress.dart';
import '../../core/common/date.dart';
import '../../core/common/numbers.dart';
import '../../core/nutrition/models.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/macros.dart';
import '../../ui/widgets.dart';
import '../account/figure_picker.dart';

/// Estatura, edad, sexo y actividad: estiman el gasto calórico y sugieren objetivos.
class BodyProfilePage extends ConsumerWidget {
  const BodyProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(bodyProfileProvider);
    final weights = ref.watch(weightsProvider);
    return Scaffold(
      appBar: AppBar(title: BarTitle(l10n.body.bodyProfile)),
      body: AsyncView(
        combineAsync([profile, weights], () => (profile.requireValue, weights.requireValue.lastOrNull)),
        builder: (data) => _ProfileEditor(
          key: ValueKey('${data.$1.toMap()}${data.$2?.kg}'),
          profile: data.$1,
          latestWeight: data.$2,
        ),
      ),
    );
  }
}

class _ProfileEditor extends ConsumerStatefulWidget {
  const _ProfileEditor({super.key, required this.profile, required this.latestWeight});

  final BodyProfile profile;
  final WeightEntry? latestWeight;

  @override
  ConsumerState<_ProfileEditor> createState() => _ProfileEditorState();
}

enum _Source { formula, observed }

class _ProfileEditorState extends ConsumerState<_ProfileEditor> {
  late final _height = TextEditingController(text: widget.profile.heightCm == null ? '' : plainNumber(widget.profile.heightCm));
  late final double? _latestKg = widget.latestWeight == null ? null : round1(widget.latestWeight!.kg);
  /// Vacío si la persona no quiere ver su peso: se sigue usando el último.
  late final _weight = TextEditingController(text: shown.weight ? plainNumber(_latestKg) : '');
  late String? _birthDate = widget.profile.birthDate;
  late Sex? _sex = widget.profile.sex;
  late ActivityLevel _activity = widget.profile.activity;
  late BodyFigure? _figure = widget.profile.chosenFigure;
  _Source? _source;
  bool _saving = false;

  @override
  void dispose() {
    _height.dispose();
    _weight.dispose();
    super.dispose();
  }

  BodyProfile get _draft => BodyProfile(heightCm: _validHeight, birthDate: _birthDate, sex: _sex, activity: _activity, chosenFigure: _figure);

  double? get _validHeight {
    final v = parseNum(_height.text);
    return v != null && BodyLimits.heightCm.has(v) ? v : null;
  }

  double? get _validWeight {
    if (!shown.weight && _weight.text.trim().isEmpty) return _latestKg;
    final v = parseNum(_weight.text);
    return v != null && BodyLimits.weightKg.has(v) ? v : null;
  }

  bool get _heightError => _height.text.trim().isNotEmpty && _validHeight == null;

  bool get _weightError => _weight.text.trim().isNotEmpty && _validWeight == null;

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final picked = await pickDate(
      context,
      title: l10n.body.birthDate,
      initial: _birthDate != null ? fromDateKey(_birthDate!) : DateTime(now.year - 30, 1, 1),
      first: DateTime(now.year - BodyLimits.age.max),
      last: DateTime(now.year - BodyLimits.age.min, now.month, now.day),
    );
    if (picked != null) setState(() => _birthDate = toDateKey(picked));
  }

  Future<void> _save() async {
    final actions = ref.read(nutritionActionsProvider);
    final kg = _validWeight;
    setState(() => _saving = true);
    await runGuarded(context, () async {
      await actions.saveBodyProfile(_draft);
      // Un peso nuevo queda en el registro de hoy (el mismo de Progreso).
      if (kg != null && kg != _latestKg) await actions.saveWeight(WeightEntry(date: todayKey(), kg: kg));
    }, success: l10n.body.profileSaved);
    if (mounted) setState(() => _saving = false);
  }

  Future<void> _apply(Goals goals) async {
    if (!await confirm(context, l10n.body.rangesReplaced, accept: l10n.body.apply)) return;
    if (!mounted) return;
    final ok = await runGuarded(context, () => ref.read(nutritionActionsProvider).saveGoals(goals), success: l10n.body.goalsUpdated);
    if (ok && mounted) context.go('/objetivos');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final today = todayKey();
    final kg = _validWeight;
    final formula = formulaEnergy(_draft, kg, today);
    final days = ref.watch(loggedDaysProvider).value ?? const [];
    final weights = ref.watch(weightsProvider).value ?? const [];
    final observed = observedEnergy(days, weights, today, routeKcal: ref.watch(routeWindowKcalProvider), restingKcal: formula?.bmr);
    final progress = observedProgress(days, weights, today);
    final goal = ref.watch(bodyGoalProvider).value?.type ?? GoalType.maintain;
    final current = ref.watch(goalsProvider).value;

    // Por defecto se prefiere el gasto medido con los registros: se ajusta a la persona.
    final source = _source ?? (observed != null ? _Source.observed : _Source.formula);
    final tdee = source == _Source.observed ? observed?.tdee : formula?.tdee;
    final suggestion = tdee != null && kg != null && current != null ? suggestGoals(tdee: tdee, kg: kg, goal: goal, current: current, restingKcal: formula?.bmr) : null;

    return PageBody(gap: 12, children: [
      SectionTitle(l10n.body.yourData),
      AppCard(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          () {
            final height = NumberField(controller: _height, label: l10n.body.heightCm, hint: '175', error: _heightError, onChanged: (_) => setState(() {}));
            final weight = NumberField(controller: _weight, label: l10n.body.weightKg, hint: '75', error: _weightError, onChanged: (_) => setState(() {}));
            return largeText(context)
                ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [height, const SizedBox(height: 8), weight])
                : Row(children: [Expanded(child: height), const SizedBox(width: 12), Expanded(child: weight)]);
          }(),
          if (_heightError || _weightError)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                [
                  if (_heightError) l10n.body.heightRange(BodyLimits.heightCm.min, BodyLimits.heightCm.max),
                  if (_weightError) l10n.body.weightLimits(BodyLimits.weightKg.min, BodyLimits.weightKg.max),
                ].join(' '),
                style: TextStyle(fontSize: 12, color: c.danger),
              ),
            ),
          if (widget.latestWeight != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(l10n.body.lastWeight(shortDate(widget.latestWeight!.date)), style: TextStyle(fontSize: 11, color: c.faint)),
            ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _pickBirthDate,
            icon: const Icon(Icons.cake_outlined, size: 18),
            label: Text(_birthDate == null ? l10n.body.birthDate : l10n.body.bornOn(longDate(_birthDate!), ageOn(_birthDate!, today))),
          ),
          const SizedBox(height: 12),
          Text(l10n.body.sexHint, style: TextStyle(fontSize: 12, color: c.muted)),
          const SizedBox(height: 6),
          AppSegmented<Sex>(
            value: _sex,
            segments: {for (final s in [Sex.female, Sex.male]) s: Text(l10n.terms.sex(s))},
            onChanged: (s) => setState(() => _sex = s),
          ),
        ]),
      ),
      SectionTitle(l10n.body.mapFigure),
      FigurePicker(value: _draft.figure, onChanged: (f) => setState(() => _figure = f)),
      SectionTitle(l10n.body.normalWeek),
      CardList(children: [
        for (final level in ActivityLevel.values)
          ListTile(
            onTap: () => setState(() => _activity = level),
            leading: Icon(_activity == level ? Icons.radio_button_checked : Icons.radio_button_unchecked, color: _activity == level ? c.primary : c.faint),
            title: Text(l10n.body.activity(level).$1, style: TextStyle(fontSize: 14, color: c.fgStrong)),
            subtitle: Text(l10n.body.activity(level).$2, style: TextStyle(fontSize: 12, color: c.muted)),
            trailing: Text('× ${plainNumber(level.factor)}', style: TextStyle(fontSize: 12, color: c.faint, fontFeatures: tabular)),
          ),
      ]),
      Text(
        ref.watch(routeBonusEnabledProvider)
            ? l10n.body.activityWithoutRoutes
            : l10n.body.activityWithRoutes,
        style: TextStyle(fontSize: 11, color: c.faint, height: 1.4),
      ),
      FilledButton(onPressed: _saving || _heightError || _weightError ? null : _save, child: Text(l10n.body.saveProfile)),
      if (shown.kcal) ...[
        SectionTitle(l10n.body.estimatedExpenditure),
        TileGrid(children: [
          StatTile(
            icon: Icons.calculate_outlined,
            label: l10n.body.withFormula,
            value: formula == null ? '–' : '${formatNumber(formula.tdee)} kcal',
            caption: formula == null ? l10n.body.completeYourData : l10n.body.atRest(formatNumber(formula.bmr)),
          ),
          StatTile(
            icon: Icons.insights,
            label: l10n.body.withYourLogs,
            value: observed == null ? '–' : '${formatNumber(observed.tdee)} kcal',
            caption: observed == null
                ? l10n.body.daysLogged(progress.loggedDays, minObservedDays)
                : l10n.body.observedLine(observed.days, observed.ratePerWeek > 0 ? '+' : '', formatNumber(observed.ratePerWeek, maxFractionDigits: 2)),
          ),
        ]),
        Text(
          observed == null
              ? l10n.body.expenditureNeeds(minObservedDays, minWeightSpanDays, progress.weighIns, progress.weightSpanDays)
              : l10n.body.expenditureHow(formatNumber(observed.avgIntake)),
          style: TextStyle(fontSize: 11, color: c.faint, height: 1.5),
        ),
      ],
      SectionTitle(l10n.body.suggestedGoals),
      if (formula != null && observed != null)
        ChoicePills<_Source>(
          options: _Source.values,
          selected: source,
          label: (s) => s == _Source.formula ? l10n.body.basedOnFormula : l10n.body.basedOnLogs,
          onSelected: (s) => setState(() => _source = s),
        ),
      if (suggestion == null)
        AppCard(
          child: EmptyState(
            icon: Icons.track_changes,
            title: l10n.body.missingData,
            message: l10n.body.missingDataHint,
          ),
        )
      else ...[
        CardList(
          header: CardHeader(
            shown.kcal ? l10n.body.toGoal(goal, formatNumber(jsRound(tdee! * goalFactor[goal]! / 10) * 10)) : l10n.tracking.forGoal(l10n.body.goalVerb(goal)),
            icon: Icons.track_changes,
          ),
          children: [
            for (final k in shownMacros)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(children: [
                  Container(width: 10, height: 10, decoration: BoxDecoration(color: c.macro(k), shape: BoxShape.circle)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(k.label, style: TextStyle(fontSize: 14, color: c.fg))),
                  Text(_range(suggestion.range(k), k), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong, fontFeatures: tabular)),
                  SizedBox(
                    width: 92,
                    child: Text(l10n.body.todayRange(_range(current!.range(k), k)), textAlign: TextAlign.right, style: TextStyle(fontSize: 11, color: c.faint, fontFeatures: tabular)),
                  ),
                ]),
              ),
          ],
        ),
        FilledButton.tonalIcon(
          onPressed: () => _apply(suggestion),
          icon: const Icon(Icons.check, size: 18),
          label: Text(l10n.body.applyToGoals),
        ),
        Text(
          l10n.body.suggestionHelp(goal),
          style: TextStyle(fontSize: 11, color: c.faint, height: 1.5),
        ),
      ],
    ]);
  }

  String _range(Range r, MacroKey k) => '${formatMacro(k, r.min)}–${formatMacro(k, r.max)}';
}
