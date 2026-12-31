/// Lo que se elige antes de salir: la meta o los intervalos (R26.4), la voz (R26.3), la pausa
/// automática (R26.1) y los avisos de comer.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/cardio_providers.dart';
import '../../app/language.dart';
import '../../app/theme.dart';
import '../../core/cardio/activity.dart';
import '../../core/cardio/coach.dart';
import '../../core/cardio/fueling.dart';
import '../../core/cardio/route_plan.dart';
import '../../core/common/normalize.dart';
import '../../core/common/numbers.dart';
import '../../l10n/l10n.dart';
import '../../platform/platform_providers.dart';
import '../../ui/widgets.dart';
import 'fueling_widgets.dart';

/// Cuatro casillas sobre el botón de iniciar, con lo elegido a la vista.
class OutingOptions extends ConsumerWidget {
  const OutingOptions({super.key, required this.discipline});

  final Discipline discipline;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.route;
    final plan = ref.watch(nextPlanProvider(discipline));
    final voice = ref.watch(voicePrefsProvider);
    final auto = ref.watch(autoPauseProvider(discipline));
    final fuel = ref.watch(fuelPrefsProvider(discipline));
    final suggestion = ref.watch(fuelSuggestionProvider(discipline));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TileGrid(children: [
        _OptionTile(
          icon: Icons.flag_outlined,
          label: t.goal,
          value: plan?.summary(discipline) ?? t.noGoal,
          active: plan != null,
          onTap: () async {
            final choice = await showGoalSheet(context, discipline: discipline, current: plan);
            if (choice != null) ref.read(nextPlanProvider(discipline).notifier).set(choice.plan);
          },
        ),
        _OptionTile(icon: Icons.volume_up_outlined, label: t.voice, value: voiceSummary(voice), active: voice.enabled, onTap: () => showVoiceSheet(context)),
        _OptionTile(
          icon: Icons.motion_photos_paused_outlined,
          label: t.autoPause,
          value: auto ? t.autoPauseOn : t.autoPauseOff,
          active: auto,
          toggle: true,
          onTap: () {
            HapticFeedback.selectionClick();
            ref.read(autoPauseProvider(discipline).notifier).set(!auto);
            showToast(context, t.autoPauseChanged(!auto), icon: Icons.motion_photos_paused_outlined);
          },
        ),
        _OptionTile(
          icon: Icons.restaurant_outlined,
          label: t.eating,
          value: fuel.enabled ? suggestion.plan.summary : t.eatingOff,
          active: fuel.enabled,
          onTap: () => showFuelPlanSheet(context, discipline: discipline),
        ),
      ]),
      if (!fuel.enabled && suggestion.duration != PlannedDuration.under1h)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(l10n.cardio.fuelingPitch, textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, height: 1.35, color: c.muted)),
        ),
    ]);
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({required this.icon, required this.label, required this.value, required this.active, required this.onTap, this.toggle = false});

  final IconData icon;
  final String label;
  final String value;
  final bool active;
  final VoidCallback onTap;

  /// Tocarla la prende o la apaga (sin abrir nada).
  final bool toggle;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      button: true,
      enabled: true,
      toggled: toggle ? active : null,
      label: '$label: $value',
      excludeSemantics: true,
      onTap: onTap,
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
        onTap: onTap,
        child: Row(children: [
          Icon(icon, size: 21, color: active ? c.primary : c.faint),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.muted)),
              ShortText(value, style: TextStyle(fontSize: 14, height: 1.25, fontWeight: FontWeight.w600, color: active ? c.fgStrong : c.fg)),
            ]),
          ),
        ]),
      ),
    );
  }
}

// --- Voz ---

/// "Cada 1 km", "Cada 5 min" o "Apagada".
String voiceSummary(VoicePrefs p) {
  final t = l10n.route;
  if (!p.enabled) return t.voiceOff;
  final parts = [if (p.everyM != null) t.meters(p.everyM!), if (p.everyMin != null) t.minutes(p.everyMin!)];
  return parts.isEmpty ? t.voiceOnly : t.every(parts.join(' · '));
}

Future<void> showVoiceSheet(BuildContext context) => showSheet<void>(context, title: l10n.route.voiceTitle, builder: (_) => const _VoiceSheet());

class _VoiceSheet extends ConsumerWidget {
  const _VoiceSheet();

  static const _meters = [null, 500, 1000, 2000, 5000];
  static const _minutes = [null, 5, 10, 15, 30];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = l10n.route;
    final p = ref.watch(voicePrefsProvider);
    final ctrl = ref.read(voicePrefsProvider.notifier);
    Widget title(String text) => Text(text, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong));
    return PageBody(gap: 12, children: [
      AppCard(
        padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
        child: MergeSemantics(
            child: Row(children: [
          Expanded(child: Text(t.voiceSwitch, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong))),
          Switch.adaptive(value: p.enabled, onChanged: (on) => ctrl.set(p.copyWith(enabled: on))),
        ])),
      ),
      Text(t.voiceHint, style: TextStyle(fontSize: 13.5, height: 1.4, color: c.muted)),
      if (p.enabled) ...[
        title(t.voiceByDistance),
        ChoicePills<int?>(options: _meters, selected: p.everyM, label: (m) => m == null ? t.never : t.meters(m), onSelected: (m) => ctrl.set(VoicePrefs(enabled: true, everyM: m, everyMin: p.everyMin))),
        title(t.voiceByTime),
        ChoicePills<int?>(options: _minutes, selected: p.everyMin, label: (m) => m == null ? t.never : t.minutes(m), onSelected: (m) => ctrl.set(VoicePrefs(enabled: true, everyM: p.everyM, everyMin: m))),
      ],
      OutlinedButton.icon(
        onPressed: () => runGuarded(
          context,
          () => ref.read(deviceServiceProvider).speak(
                [t.sayDistance(3000), t.sayTime(990), t.sayLastKm(318), t.sayPace(330)].join(' '),
                language: voiceLanguage(ref.read(languageProvider)),
              ),
        ),
        icon: const Icon(Icons.play_arrow),
        label: Text(t.tryVoice),
      ),
    ]);
  }
}

// --- Meta e intervalos ---

/// Elige la meta. null si se cerró sin elegir; `plan` null si se quitó.
Future<({RoutePlan? plan})?> showGoalSheet(BuildContext context, {required Discipline discipline, RoutePlan? current}) =>
    showSheet<({RoutePlan? plan})>(context, title: l10n.route.goalTitle, builder: (_) => _GoalSheet(discipline: discipline, current: current));

class _GoalSheet extends ConsumerStatefulWidget {
  const _GoalSheet({required this.discipline, required this.current});

  final Discipline discipline;
  final RoutePlan? current;

  @override
  ConsumerState<_GoalSheet> createState() => _GoalSheetState();
}

class _GoalSheetState extends ConsumerState<_GoalSheet> {
  late final RoutePlan? _last = ref.read(nextPlanProvider(widget.discipline).notifier).last;
  late GoalKind _kind = (widget.current ?? _last)?.kind ?? GoalKind.distance;
  late final _km = TextEditingController(text: _start(GoalKind.distance, (p) => plainNumber(p.meters! / 1000), '5'));
  late final _minutes = TextEditingController(text: _start(GoalKind.time, (p) => '${p.seconds! ~/ 60}', '30'));
  late final _pace = TextEditingController(text: _start(GoalKind.pace, (p) => _bike ? plainNumber(round1(3600 / p.paceS!)) : _clock(p.paceS!.round()), _bike ? '25' : '6:00'));
  late RoutePlan _intervals = [widget.current, _last].where((p) => p?.kind == GoalKind.intervals).firstOrNull ?? intervalPresets(widget.discipline).first;
  late bool _custom = !_presets.contains(_intervals);
  bool _tried = false;

  bool get _bike => widget.discipline == Discipline.cycling;

  late final List<RoutePlan> _presets = intervalPresets(widget.discipline);

  static String _clock(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

  String _start(GoalKind kind, String Function(RoutePlan p) text, String fallback) {
    final p = [widget.current, _last].where((p) => p?.kind == kind).firstOrNull;
    return p == null ? fallback : text(p);
  }

  @override
  void dispose() {
    for (final c in [_km, _minutes, _pace]) {
      c.dispose();
    }
    super.dispose();
  }

  /// "5:30" o "5" en segundos por kilómetro; en bici, km/h.
  double? get _paceS {
    if (_bike) {
      final v = parseNum(_pace.text) ?? 0;
      return v >= 5 && v <= 80 ? 3600 / v : null;
    }
    final parts = _pace.text.split(':');
    final m = int.tryParse(parts.first), s = parts.length > 1 ? int.tryParse(parts[1]) : 0;
    if (m == null || s == null || s > 59) return null;
    final total = m * 60 + s;
    return total >= 120 && total <= 1200 ? total.toDouble() : null;
  }

  RoutePlan? get _plan => switch (_kind) {
        GoalKind.distance => switch (((parseNum(_km.text) ?? 0) * 1000).round()) { final m when m >= 100 && m <= 1000000 => RoutePlan.distance(m), _ => null },
        GoalKind.time => switch (int.tryParse(_minutes.text) ?? 0) { final m when m > 0 && m <= 1440 => RoutePlan.time(m * 60), _ => null },
        GoalKind.pace => _paceS == null ? null : RoutePlan.pace(_paceS!),
        GoalKind.intervals => _intervals,
      };

  String get _error => switch (_kind) {
        GoalKind.distance => l10n.route.enterDistance,
        GoalKind.time => l10n.route.enterTime,
        _ => _bike ? l10n.route.enterSpeed : l10n.route.enterPace,
      };

  void _use() {
    final plan = _plan;
    if (plan == null) {
      setState(() => _tried = true);
      return;
    }
    Navigator.pop(context, (plan: plan));
  }

  Widget _number(TextEditingController controller, String label, List<(String text, String label)> quick, {List<TextInputFormatter>? formatters, bool decimal = true}) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ChoicePills<String>(
            options: [for (final (text, _) in quick) text],
            selected: controller.text,
            label: (v) => quick.firstWhere((q) => q.$1 == v).$2,
            onSelected: (v) => setState(() => controller.text = v),
          ),
          const SizedBox(height: 14),
          NumberField(controller: controller, label: label, decimal: decimal, formatters: formatters, error: _tried && _plan == null, onChanged: (_) => setState(() {}), onSubmitted: (_) => _use()),
          if (_tried && _plan == null) ...[
            const SizedBox(height: 6),
            Text(_error, style: TextStyle(fontSize: 13, color: context.colors.danger)),
          ],
        ],
      );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.route;
    final d = widget.discipline;
    return Column(children: [
      Expanded(
        child: PageBody(gap: 14, children: [
          ChoicePills<GoalKind>(
            options: GoalKind.values,
            selected: _kind,
            label: (k) => k == GoalKind.pace && _bike ? t.goalSpeed : t.goalKind(k),
            onSelected: (k) => setState(() {
              _kind = k;
              _tried = false;
            }),
          ),
          Text(t.goalHint(_kind), style: TextStyle(fontSize: 13.5, height: 1.4, color: c.muted)),
          switch (_kind) {
            GoalKind.distance => _number(_km, l10n.cardio.distanceKm, [
                for (final km in switch (d) {
                  Discipline.cycling => const [20.0, 40.0, 60.0, 100.0],
                  Discipline.trekking => const [5.0, 8.0, 12.0, 20.0],
                  _ => const [3.0, 5.0, 10.0, 21.1, 42.2],
                })
                  (plainNumber(km), '${plainNumber(km)} km'),
              ]),
            GoalKind.time => _number(_minutes, t.minutesLabel, [for (final m in const [20, 30, 45, 60, 90, 120]) ('$m', t.minutes(m))], decimal: false),
            GoalKind.pace => _bike
                ? _number(_pace, 'km/h', [for (final v in const ['20', '25', '28', '30']) (v, '$v km/h')])
                : _number(_pace, 'min/km', [for (final v in const ['4:30', '5:00', '5:30', '6:00', '6:30', '7:00']) (v, v)],
                    formatters: [FilteringTextInputFormatter.allow(RegExp('[0-9:]'))]),
            GoalKind.intervals => _intervalEditor(context),
          },
        ]),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            FilledButton(onPressed: _use, child: Text(t.useGoal)),
            if (widget.current != null)
              TextButton(onPressed: () => Navigator.pop(context, (plan: null)), child: Text(t.removeGoal, style: TextStyle(color: c.danger))),
          ]),
        ),
      ),
    ]);
  }

  Widget _intervalEditor(BuildContext context) {
    final c = context.colors;
    final t = l10n.route;
    final d = widget.discipline;
    final last = _last != null && _last.kind == GoalKind.intervals && !_presets.contains(_last) ? _last : null;
    final options = [?last, ..._presets];
    void set(RoutePlan p) => setState(() => _intervals = p);
    RoutePlan change({int? reps, StepTarget? work, (StepTarget?,)? rest, (StepTarget?,)? warmup, (StepTarget?,)? cooldown}) => RoutePlan.intervals(
          reps: reps ?? _intervals.reps,
          work: work ?? _intervals.work!,
          rest: rest == null ? _intervals.rest : rest.$1,
          warmup: warmup == null ? _intervals.warmup : warmup.$1,
          cooldown: cooldown == null ? _intervals.cooldown : cooldown.$1,
        );
    Widget label(String text) => Padding(padding: const EdgeInsets.only(top: 14, bottom: 8), child: Text(text, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)));
    // Siempre se ve el valor elegido, aunque no sea uno de los de siempre.
    List<StepTarget?> withCurrent(List<StepTarget?> list, StepTarget? current) => list.contains(current) ? list : [...list, current];
    StepTarget? s(int? seconds) => seconds == null ? null : StepTarget.seconds(seconds);
    final byDistance = _intervals.work!.meters != null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final p in options)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _PlanOption(
            title: p.summary(d),
            detail: p == last ? '${t.lastUsed} · ${t.planDetail(p, d)}' : capitalize(t.planDetail(p, d)),
            selected: _intervals == p,
            onTap: () => setState(() {
              _intervals = p;
              _custom = false;
            }),
          ),
        ),
      if (!_custom)
        TextButton.icon(onPressed: () => setState(() => _custom = true), icon: const Icon(Icons.tune, size: 18), label: Text(t.customize))
      else ...[
        label(t.reps),
        Row(children: [
          IconButton.filledTonal(
            style: IconButton.styleFrom(backgroundColor: c.surface2, foregroundColor: c.fgStrong),
            tooltip: l10n.common.less,
            onPressed: _intervals.reps <= 1 ? null : () => set(change(reps: _intervals.reps - 1)),
            icon: const Icon(Icons.remove),
          ),
          Expanded(
            child: Text('${_intervals.reps}', textAlign: TextAlign.center, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: c.fgStrong, fontFeatures: tabular)),
          ),
          IconButton.filledTonal(
            style: IconButton.styleFrom(backgroundColor: c.surface2, foregroundColor: c.fgStrong),
            tooltip: l10n.common.more,
            onPressed: _intervals.reps >= 40 ? null : () => set(change(reps: _intervals.reps + 1)),
            icon: const Icon(Icons.add),
          ),
        ]),
        label(t.work),
        AppSegmented<bool>(
          value: byDistance,
          segments: {true: Text(t.byDistance), false: Text(t.byTime)},
          onChanged: (v) => set(change(work: v ? StepTarget.meters(_bike ? 1000 : 400) : const StepTarget.seconds(60))),
        ),
        const SizedBox(height: 10),
        ChoicePills<StepTarget?>(
          options: [
            ...withCurrent(byDistance ? const [StepTarget.meters(200), StepTarget.meters(400), StepTarget.meters(800), StepTarget.meters(1000), StepTarget.meters(2000), StepTarget.meters(5000)] : [for (final v in const [30, 60, 120, 180, 240, 300, 600, 1200]) StepTarget.seconds(v)], _intervals.work),
            null,
          ],
          selected: _intervals.work,
          label: (v) => v == null ? t.other : t.target(v),
          onSelected: (v) async {
            final target = v ?? await _askTarget(context, byDistance: byDistance);
            if (target != null && mounted) set(change(work: target));
          },
        ),
        label(t.rest),
        ChoicePills<StepTarget?>(
          options: withCurrent([for (final v in const [null, 30, 60, 90, 120, 180, 300]) s(v)], _intervals.rest),
          selected: _intervals.rest,
          label: (v) => v == null ? t.none : t.target(v),
          onSelected: (v) => set(change(rest: (v,))),
        ),
        label(t.warmup),
        ChoicePills<StepTarget?>(
          options: withCurrent([for (final v in const [null, 300, 600, 900, 1200]) s(v)], _intervals.warmup),
          selected: _intervals.warmup,
          label: (v) => v == null ? t.none : t.target(v),
          onSelected: (v) => set(change(warmup: (v,))),
        ),
        label(t.cooldown),
        ChoicePills<StepTarget?>(
          options: withCurrent([for (final v in const [null, 300, 600, 900]) s(v)], _intervals.cooldown),
          selected: _intervals.cooldown,
          label: (v) => v == null ? t.none : t.target(v),
          onSelected: (v) => set(change(cooldown: (v,))),
        ),
      ],
    ]);
  }
}

/// Un valor a medida para el esfuerzo: metros, o minutos y segundos.
Future<StepTarget?> _askTarget(BuildContext context, {required bool byDistance}) async {
  final first = TextEditingController(), second = TextEditingController();
  final t = l10n.route;
  final target = await showDialog<StepTarget>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(t.work),
      content: byDistance
          ? NumberField(controller: first, label: t.metersLabel, decimal: false)
          : Row(children: [
              Expanded(child: NumberField(controller: first, label: t.minutesLabel, decimal: false)),
              const SizedBox(width: 10),
              Expanded(child: NumberField(controller: second, label: t.secondsLabel, decimal: false)),
            ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.common.cancel)),
        FilledButton(
          onPressed: () {
            final a = int.tryParse(first.text) ?? 0, b = int.tryParse(second.text) ?? 0;
            final v = byDistance ? a : a * 60 + b;
            Navigator.pop(ctx, v < 10 ? null : (byDistance ? StepTarget.meters(v) : StepTarget.seconds(v)));
          },
          child: Text(l10n.common.use),
        ),
      ],
    ),
  );
  first.dispose();
  second.dispose();
  return target;
}

class _PlanOption extends StatelessWidget {
  const _PlanOption({required this.title, required this.detail, required this.selected, required this.onTap});

  final String title;
  final String detail;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(14, 11, 12, 11),
        borderColor: selected ? c.primary : null,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.fgStrong)),
              const SizedBox(height: 2),
              Text(detail, style: TextStyle(fontSize: 13, height: 1.35, color: c.muted)),
            ]),
          ),
          const SizedBox(width: 8),
          Icon(selected ? Icons.check_circle : Icons.circle_outlined, size: 22, color: selected ? c.primary : c.faint),
        ]),
      ),
    );
  }
}
