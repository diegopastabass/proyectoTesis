import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/body_providers.dart';
import '../../app/privacy.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/body/progress.dart';
import '../../core/common/date.dart';
import '../../core/common/numbers.dart';
import '../../core/nutrition/models.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/trend_chart.dart';
import '../../ui/widgets.dart';
import 'measurements_card.dart';
import 'progress_photos.dart';
import 'review_page.dart';
import 'weight_sheet.dart';

String _kg(num n) => formatNumber(n, maxFractionDigits: 1);

String _signed(num n) => '${n > 0 ? '+' : n < 0 ? '−' : ''}${_kg(n.abs())}';

class _GoalMeta {
  const _GoalMeta(this.type, this.icon);

  final GoalType type;
  final IconData icon;

  String get label => l10n.body.goalName(type);
  String get short => l10n.body.goalShort(type);
  String get hint => l10n.body.goalHint(type);
}

const _goalMeta = {
  GoalType.lose: _GoalMeta(GoalType.lose, Icons.trending_down),
  GoalType.maintain: _GoalMeta(GoalType.maintain, Icons.drag_handle),
  GoalType.gain: _GoalMeta(GoalType.gain, Icons.trending_up),
};

enum _Period { d30, d90, all }

/// Meta corporal, registro de peso y tendencia.
class ProgressPage extends ConsumerStatefulWidget {
  const ProgressPage({super.key});

  @override
  ConsumerState<ProgressPage> createState() => _ProgressPageState();
}

class _ProgressPageState extends ConsumerState<ProgressPage> {
  _Period _period = _Period.all;
  bool _editingGoal = false;

  /// Pasa a mantener el peso de la meta lograda y reajusta las calorías.
  Future<void> _maintain(BodyGoal goal, ProgressStats stats) => maintainWeight(context, ref, goal, stats);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final weights = ref.watch(weightsProvider);
    final goal = ref.watch(bodyGoalProvider);
    return AsyncView(
      combineAsync([weights, goal], () => (weights.requireValue, goal.requireValue)),
      builder: (data) {
        final (entries, goal) = data;
        final stats = progressStats(entries, goal);
        final days = switch (_period) {
          _Period.d30 => 30,
          _Period.d90 => 90,
          _Period.all => null,
        };
        final visible = days == null ? entries : entries.where((e) => e.date.compareTo(addDays(todayKey(), -days)) >= 0).toList();
        final history = entries.reversed.take(60).toList();

        final trend = ref.watch(weightTrendProvider);
        final smooth = {for (final p in trend) p.date: p.trend};
        final goalCard = goal == null || _editingGoal
            ? _GoalForm(goal: goal, currentKg: stats.current?.kg, onDone: () => setState(() => _editingGoal = false))
            : stats.reached
                ? _GoalReachedCard(goal: goal, stats: stats, onMaintain: () => _maintain(goal, stats), onChange: () => setState(() => _editingGoal = true))
                : _GoalCard(goal: goal, stats: stats, onEdit: () => setState(() => _editingGoal = true));
        final form = _WeightForm(entries: entries, onSaved: (entry) => afterWeight(context, ref, entries, goal, entry, onNewGoal: () => setState(() => _editingGoal = true)));
        final body = [
          if (ref.watch(bodyLockProvider)) const _LockedBody() else ...const [MeasurementsCard(), ProgressPhotosCard()],
        ];
        final review = ref.watch(weeklyReviewProvider);
        final reviewCard = [if (review != null && !review.empty) const ReviewCard()];

        // Sin ver el número: se sigue anotando, y el resto de la pantalla funciona igual.
        if (!shown.weight) return PageBody(children: [...reviewCard, const _HiddenWeight(), form, ...body]);

        return PageBody(children: [
          ...reviewCard,
          goalCard,
          if (entries.isNotEmpty) _StatTiles(stats: stats, goal: goal, trend: trend.lastOrNull?.trend),
          AppCard(
            padding: const EdgeInsets.fromLTRB(14, 6, 6, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Text(l10n.common.weight, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong))),
                IconButton(
                  tooltip: l10n.tracking.trendInfo,
                  onPressed: () => showSheet<void>(
                    context,
                    title: l10n.tracking.trend,
                    builder: (_) => PageBody(children: [Text(l10n.tracking.trendWhy, style: TextStyle(fontSize: 15, height: 1.5, color: c.fg))]),
                  ),
                  icon: Icon(Icons.info_outline, size: 20, color: c.muted),
                ),
              ]),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (entries.length > 1) ...[
                    ChoicePills<_Period>(
                      options: _Period.values,
                      selected: _period,
                      onSelected: (p) => setState(() => _period = p),
                      label: (p) => switch (p) {
                        _Period.d30 => '30 d',
                        _Period.d90 => '90 d',
                        _Period.all => l10n.common.everything,
                      },
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (entries.isEmpty)
                    EmptyState(
                      icon: Icons.monitor_weight_outlined,
                      title: l10n.body.noWeightYet,
                      message: l10n.body.noWeightHint,
                    )
                  else if (visible.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32),
                      child: Text(l10n.body.noRecordsInPeriod, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: c.muted)),
                    )
                  else
                    TrendChart<WeightEntry>(
                      points: [for (final e in visible) TrendPoint(date: e.date, value: e.kg, data: e)],
                      unit: 'kg',
                      label: l10n.body.weightChart,
                      smooth: [for (final e in visible) smooth[e.date] ?? e.kg],
                      detail: (e) => smooth[e.date] == null ? null : capitalize(l10n.tracking.trendOf('${_kg(smooth[e.date]!)} kg')),
                      reference: goal?.targetKg == null ? null : ChartReference(goal!.targetKg!, l10n.body.targetKg(_kg(goal.targetKg!))),
                    ),
                  if (entries.length == 1) Text(l10n.body.secondWeight, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: c.muted)),
                ]),
              ),
            ]),
          ),
          form,
          ...body,
          if (history.isNotEmpty)
            CardList(header: CardHeader(l10n.nav.history), children: [
              for (var i = 0; i < history.length; i++)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 4, 2, 4),
                  child: Row(children: [
                    Expanded(
                      child: SideBySide(
                        Text(capitalize(weekdayDateYear(history[i].date)), style: TextStyle(fontSize: 14, color: c.fg)),
                        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Text.rich(
                            TextSpan(children: [
                              if (i + 1 < history.length && round1(history[i].kg - history[i + 1].kg) != 0)
                                TextSpan(text: '${_signed(round1(history[i].kg - history[i + 1].kg))}  ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w400, color: c.muted)),
                              TextSpan(text: '${_kg(history[i].kg)} kg'),
                            ]),
                            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: c.fgStrong, fontFeatures: tabular),
                          ),
                          if (smooth[history[i].date] case final t?) Text(l10n.tracking.trendOf(_kg(t)), style: TextStyle(fontSize: 12, color: c.muted, fontFeatures: tabular)),
                        ]),
                        gap: 8,
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.body.deleteWeight(shortDate(history[i].date)),
                      onPressed: () async {
                        final entry = history[i];
                        final actions = ref.read(nutritionActionsProvider);
                        if (await runGuarded(context, () => actions.deleteWeight(entry.date)) && context.mounted) {
                          showUndo(context, l10n.body.weightDeleted(shortDate(entry.date)), () => actions.saveWeight(entry).ignore());
                        }
                      },
                      icon: Icon(Icons.delete_outline, size: 20, color: c.danger),
                    ),
                  ]),
                ),
            ]),
        ]);
      },
    );
  }
}

/// En lugar del peso cuando la persona prefiere no verlo.
class _HiddenWeight extends ConsumerWidget {
  const _HiddenWeight();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.tracking;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Row(children: [
        Icon(Icons.visibility_off_outlined, color: c.muted),
        const SizedBox(width: 12),
        Expanded(
          child: SideBySide(
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.weightHidden, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong)),
              Text(t.weightHiddenHint, style: TextStyle(fontSize: 13, height: 1.35, color: c.muted)),
            ]),
            TextButton(onPressed: () => ref.read(localFlagProvider(UiFlag.weightHidden).notifier).set(false), child: Text(t.show)),
            gap: 8,
          ),
        ),
      ]),
    );
  }
}

/// Fotos y medidas detrás de Face ID (R25.7).
class _LockedBody extends ConsumerWidget {
  const _LockedBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(children: [
        Icon(Icons.lock_outline, size: 34, color: c.primary),
        const SizedBox(height: 10),
        Text(l10n.tracking.locked, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong)),
        const SizedBox(height: 12),
        FilledButton(onPressed: () => runGuarded(context, () => ref.read(bodyLockProvider.notifier).unlock()), child: Text(l10n.tracking.unlock)),
      ]),
    );
  }
}

/// Al registrar un peso que cruza la meta, pregunta qué sigue (una sola vez: después queda
/// la tarjeta de meta lograda hasta que se decida).
Future<void> afterWeight(BuildContext context, WidgetRef ref, List<WeightEntry> before, BodyGoal? goal, WeightEntry entry, {required VoidCallback onNewGoal}) async {
  final last = sortByDate(before).lastOrNull;
  // Un peso de un día anterior no cambia el peso actual.
  if (goal == null || (last != null && entry.date.compareTo(last.date) < 0)) return;
  if (goalReached(goal, last?.kg) || !goalReached(goal, entry.kg)) return;
  final choice = await showAdaptiveDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog.adaptive(
      title: Text(l10n.body.goalReached),
      content: Text(l10n.body.goalReachedAsk(_kg(entry.kg), _kg(goal.targetKg!))),
      actions: [
        adaptiveDialogAction(ctx, l10n.body.maintain, () => Navigator.pop(ctx, true), primary: true),
        adaptiveDialogAction(ctx, l10n.body.newGoal, () => Navigator.pop(ctx, false)),
        adaptiveDialogAction(ctx, l10n.common.notNow, () => Navigator.pop(ctx)),
      ],
    ),
  );
  if (!context.mounted || choice == null) return;
  choice ? await maintainWeight(context, ref, goal, progressStats([...before, entry], goal)) : onNewGoal();
}

/// Pasa a mantener el peso de la meta lograda y reajusta las calorías.
Future<void> maintainWeight(BuildContext context, WidgetRef ref, BodyGoal goal, ProgressStats stats) =>
    saveGoalAndRetarget(context, ref, BodyGoal(type: GoalType.maintain, targetKg: goal.targetKg ?? stats.current?.kg, startDate: todayKey()));

/// Guarda la meta corporal y ajusta los objetivos diarios a ella, con opción de deshacer el ajuste.
Future<bool> saveGoalAndRetarget(BuildContext context, WidgetRef ref, BodyGoal goal) async {
  ({Goals? previous, Goals? next})? result;
  final ok = await runGuarded(context, () async => result = await ref.read(nutritionActionsProvider).saveBodyGoalAndRetarget(goal));
  if (!ok || !context.mounted) return ok;
  final r = result!;
  final next = r.next;
  if (next == null || r.previous == null) {
    showToast(context, l10n.body.goalSavedNoProfile, icon: Icons.info_outline);
  } else {
    final kcal = next.range(MacroKey.kcal);
    showUndo(
      context,
      shown.kcal ? l10n.body.goalSavedAdjusted(formatNumber(kcal.min), formatNumber(kcal.max)) : l10n.tracking.goalsChanged,
      () => ref.read(nutritionActionsProvider).saveGoals(r.previous!).ignore(),
      icon: Icons.track_changes,
    );
  }
  return true;
}

/// Meta de perder o ganar cumplida: felicita y pregunta si mantener o cambiar la meta.
class _GoalReachedCard extends StatelessWidget {
  const _GoalReachedCard({required this.goal, required this.stats, required this.onMaintain, required this.onChange});

  final BodyGoal goal;
  final ProgressStats stats;
  final VoidCallback onMaintain;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final target = goal.targetKg!;
    return AppCard(
      borderColor: c.success.withValues(alpha: 0.5),
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const GradientIcon(Icons.emoji_events_outlined),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l10n.body.goalAchieved, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.fgStrong)),
              Text('${_goalMeta[goal.type]!.label}: ${_kg(target)} kg', style: TextStyle(fontSize: 12, color: c.muted)),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        Text(
          l10n.body.goalAchievedHint,
          style: TextStyle(fontSize: 13, color: c.fg, height: 1.4),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: FilledButton(onPressed: onMaintain, child: Text(l10n.body.maintainKg(_kg(target))))),
          const SizedBox(width: 8),
          Expanded(child: OutlinedButton(onPressed: onChange, child: Text(l10n.body.newGoal))),
        ]),
      ]),
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({required this.goal, required this.stats, required this.onEdit});

  final BodyGoal goal;
  final ProgressStats stats;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final meta = _goalMeta[goal.type]!;
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(children: [
        Row(children: [
          GradientIcon(meta.icon),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(meta.label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
              Text(
                [
                  goal.targetKg == null ? l10n.body.noTarget : l10n.body.targetKg(_kg(goal.targetKg!)),
                  if (stats.percent != null) l10n.body.percentDone(stats.percent!),
                ].join(' · '),
                style: TextStyle(fontSize: 12, color: c.muted),
              ),
            ]),
          ),
          IconButton(tooltip: l10n.body.editGoal, onPressed: onEdit, icon: const Icon(Icons.edit_outlined)),
        ]),
        if (stats.percent != null) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: stats.percent! / 100),
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => LinearProgressIndicator(value: v, minHeight: 8, backgroundColor: c.bgHard, color: c.primary),
            ),
          ),
        ],
      ]),
    );
  }
}

class _GoalForm extends ConsumerStatefulWidget {
  const _GoalForm({required this.goal, required this.currentKg, required this.onDone});

  final BodyGoal? goal;
  final double? currentKg;
  final VoidCallback onDone;

  @override
  ConsumerState<_GoalForm> createState() => _GoalFormState();
}

class _GoalFormState extends ConsumerState<_GoalForm> {
  late GoalType _type = widget.goal?.type ?? GoalType.lose;
  late final _target = TextEditingController(text: widget.goal?.targetKg == null ? '' : plainNumber(widget.goal!.targetKg!));
  late String _startDate = widget.goal?.startDate ?? todayKey();
  bool _saving = false;

  @override
  void dispose() {
    _target.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await pickDate(context, title: l10n.body.goalStart, initial: fromDateKey(_startDate), first: DateTime(2015), last: DateTime.now());
    if (picked != null) setState(() => _startDate = toDateKey(picked));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kg = parseNum(_target.text);
    final hasTarget = _target.text.trim().isNotEmpty;
    final targetInvalid = hasTarget && !(kg != null && kg >= minWeightKg && kg <= maxWeightKg);
    final current = widget.currentKg;
    final wrongDirection = hasTarget &&
        !targetInvalid &&
        current != null &&
        ((_type == GoalType.lose && kg! >= current) || (_type == GoalType.gain && kg! <= current));
    final missingTarget = _type != GoalType.maintain && !hasTarget;

    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.flag_outlined, size: 18, color: c.primary),
          const SizedBox(width: 8),
          Text(widget.goal != null ? l10n.body.editGoal : l10n.body.whatsYourGoal, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
        ]),
        const SizedBox(height: 12),
        AppSegmented<GoalType>(
          value: _type,
          segments: {
            for (final t in GoalType.values)
              t: Row(mainAxisSize: MainAxisSize.min, children: [Icon(_goalMeta[t]!.icon), const SizedBox(width: 4), Text(_goalMeta[t]!.short)]),
          },
          onChanged: (t) => setState(() => _type = t),
        ),
        const SizedBox(height: 6),
        Text('${_goalMeta[_type]!.label}. ${_goalMeta[_type]!.hint}.', style: TextStyle(fontSize: 11, color: c.faint)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: NumberField(
              controller: _target,
              label: l10n.body.targetWeight(optional: _type == GoalType.maintain),
              hint: current != null ? plainNumber(round1(current)) : l10n.body.targetExample,
              error: targetInvalid,
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.event, size: 18),
              label: Text(l10n.body.since(shortDate(_startDate))),
            ),
          ),
        ]),
        if (targetInvalid) ...[
          const SizedBox(height: 6),
          Text(l10n.body.weightRangeError(plainNumber(minWeightKg), plainNumber(maxWeightKg)), style: TextStyle(fontSize: 12, color: c.danger)),
        ],
        if (wrongDirection) ...[
          const SizedBox(height: 6),
          Text(
            l10n.body.goalDirection(_kg(current), _goalMeta[_type]!.short.toLowerCase(), lower: _type == GoalType.lose),
            style: TextStyle(fontSize: 11, color: c.warning),
          ),
        ],
        const SizedBox(height: 8),
        Text(l10n.body.goalAdjustHint, style: TextStyle(fontSize: 11, color: c.faint)),
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          if (widget.goal != null) TextButton(onPressed: widget.onDone, child: Text(l10n.common.cancel)),
          const SizedBox(width: 6),
          FilledButton(
            onPressed: _saving || targetInvalid || missingTarget
                ? null
                : () async {
                    setState(() => _saving = true);
                    final goal = BodyGoal(type: _type, targetKg: hasTarget ? kg : null, startDate: _startDate);
                    final ok = await saveGoalAndRetarget(context, ref, goal);
                    if (!mounted) return;
                    setState(() => _saving = false);
                    if (ok) widget.onDone();
                  },
            child: Text(l10n.common.save),
          ),
        ]),
      ]),
    );
  }
}

class _StatTiles extends StatelessWidget {
  const _StatTiles({required this.stats, required this.goal, required this.trend});

  final ProgressStats stats;
  final BodyGoal? goal;

  /// Tendencia de hoy.
  final double? trend;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final change = stats.change;
    // Si el cambio va hacia la meta se muestra con ✓; si se aleja, con aviso (nunca solo color).
    bool? good;
    if (goal != null && change != null && change != 0) {
      good = switch (goal!.type) {
        GoalType.lose => change < 0,
        GoalType.gain => change > 0,
        GoalType.maintain => change.abs() <= 1,
      };
    }
    final target = goal?.targetKg;
    return TileGrid(children: [
      StatTile(
        icon: Icons.monitor_weight_outlined,
        label: l10n.body.currentWeight,
        value: stats.current != null ? '${_kg(stats.current!.kg)} kg' : '—',
        caption: stats.current == null ? null : [shortDate(stats.current!.date), if (trend != null) l10n.tracking.trendOf(_kg(trend!))].join(' · '),
      ),
      StatTile(
        icon: Icons.speed,
        label: goal != null ? l10n.body.changeSinceStart : l10n.body.totalChange,
        value: change != null ? '${_signed(change)} kg' : '—',
        caption: stats.ratePerWeek != null ? l10n.body.kgPerWeek(_signed(stats.ratePerWeek!)) : null,
        trailing: good == null
            ? null
            : Tooltip(
                message: good ? l10n.body.towardGoal : l10n.body.awayFromGoal,
                child: Icon(good ? Icons.check_circle : Icons.warning_amber, size: 16, color: good ? c.success : c.warning),
              ),
      ),
      if (target != null) ...[
        if (stats.reached)
          StatTile(
            icon: Icons.emoji_events_outlined,
            label: l10n.body.goalDone,
            value: '${_kg(target)} kg',
            caption: stats.remaining == null || stats.remaining == 0
                ? l10n.body.exactlyAtGoal
                : l10n.body.fromGoal(_kg(stats.remaining!.abs()), below: stats.remaining! > 0),
            trailing: Icon(Icons.check_circle, size: 16, color: c.success),
          )
        else
          StatTile(
            icon: Icons.flag_outlined,
            label: goal!.type == GoalType.maintain ? l10n.body.differenceToGoal : l10n.body.toReachGoal,
            value: stats.remaining != null ? '${_signed(stats.remaining!)} kg' : '—',
            caption: l10n.body.targetKg(_kg(target)),
          ),
        if (!stats.reached && goal!.type != GoalType.maintain) StatTile(
          icon: Icons.event_available,
          label: l10n.body.estimatedArrival,
          value: stats.eta != null ? shortDate(stats.eta!) : '—',
          caption: stats.eta != null ? l10n.body.basedOnTrend : l10n.body.noTrend,
          tooltip: l10n.body.projectionHint,
        ),
      ],
    ]);
  }
}

class _WeightForm extends ConsumerStatefulWidget {
  const _WeightForm({required this.entries, required this.onSaved});

  final List<WeightEntry> entries;
  final ValueChanged<WeightEntry> onSaved;

  @override
  ConsumerState<_WeightForm> createState() => _WeightFormState();
}

class _WeightFormState extends ConsumerState<_WeightForm> {
  String _date = todayKey();
  final _kgField = TextEditingController();
  bool _invalid = false;
  bool _saving = false;

  @override
  void dispose() {
    _kgField.dispose();
    super.dispose();
  }

  Future<void> _submit(WeightEntry? existing) async {
    final value = parseNum(_kgField.text);
    if (value == null || value < minWeightKg || value > maxWeightKg) {
      setState(() => _invalid = true);
      return;
    }
    setState(() => _saving = true);
    final entry = WeightEntry(date: _date, kg: round1(value));
    final ok = await runGuarded(
      context,
      () => ref.read(nutritionActionsProvider).saveWeight(entry),
      success: existing != null ? l10n.body.weightUpdated : l10n.body.weightLogged,
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (ok) _kgField.clear();
    });
    if (ok) widget.onSaved(entry);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final last = widget.entries.lastOrNull;
    final existing = widget.entries.where((e) => e.date == _date).firstOrNull;
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.monitor_weight_outlined, size: 18, color: c.primary),
          const SizedBox(width: 8),
          Text(l10n.body.logWeight, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
        ]),
        const SizedBox(height: 10),
        () {
          final large = largeText(context);
          final date = OutlinedButton.icon(
            onPressed: () async {
              final picked = await pickDate(context, title: l10n.body.recordDate, initial: fromDateKey(_date), first: DateTime(2015), last: DateTime.now());
              if (picked != null) setState(() => _date = toDateKey(picked));
            },
            icon: const Icon(Icons.event, size: 18),
            label: Text(capitalize(_date == todayKey() ? l10n.format.today : weekdayDate(_date))),
          );
          final kg = NumberField(
            controller: _kgField,
            spoken: l10n.body.weightKg,
            width: large ? null : 100,
            hint: last != null && shown.weight ? plainNumber(round1(last.kg)) : 'kg',
            error: _invalid,
            onChanged: (_) => setState(() => _invalid = false),
            onSubmitted: (_) => _submit(existing),
          );
          final save = IconButton.filled(
            tooltip: existing != null ? l10n.body.updateThatDay : l10n.body.logWeight,
            onPressed: _saving || _kgField.text.trim().isEmpty ? null : () => _submit(existing),
            icon: const Icon(Icons.add),
          );
          return large
              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  date,
                  const SizedBox(height: 8),
                  Row(children: [Expanded(child: kg), const SizedBox(width: 8), save]),
                ])
              : Row(children: [Expanded(child: date), const SizedBox(width: 8), kg, const SizedBox(width: 8), save]);
        }(),
        if (_invalid) ...[
          const SizedBox(height: 6),
          Text(l10n.body.weightRange(plainNumber(minWeightKg), plainNumber(maxWeightKg)), style: TextStyle(fontSize: 12, color: c.danger)),
        ],
        if (existing != null && !_invalid) ...[
          const SizedBox(height: 6),
          Text(shown.weight ? l10n.body.willReplace(_kg(existing.kg)) : l10n.body.updateThatDay, style: TextStyle(fontSize: 11, color: c.faint)),
        ],
      ]),
    );
  }
}
