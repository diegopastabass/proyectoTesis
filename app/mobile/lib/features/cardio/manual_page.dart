/// CU-17 y R26.6: anotar una sesión sin GPS. Cuenta igual que una grabada para la carga, la
/// recuperación, la racha, las medallas y la meta del día.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/cardio_providers.dart';
import '../../app/gear_providers.dart';
import '../../app/navigation.dart';
import '../../app/privacy.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/cardio/activity.dart';
import '../../core/common/date.dart';
import '../../core/common/numbers.dart';
import '../../core/training/load.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/rpe.dart';
import '../../ui/sim_widgets.dart' show BottomActions;
import '../../ui/widgets.dart';
import 'cardio_widgets.dart';
import 'gear_page.dart';

/// Deportes en que tiene sentido anotar una distancia.
const _withDistance = {OtherSport.elliptical, OtherSport.rowing, OtherSport.swimming, OtherSport.walking, OtherSport.another};

class ManualCardioPage extends ConsumerStatefulWidget {
  const ManualCardioPage({super.key, this.example = false, this.id});

  /// Rellena el formulario con un ejemplo (lo usa el modo de capturas).
  final bool example;

  /// Sesión que se edita; null = una nueva.
  final String? id;

  @override
  ConsumerState<ManualCardioPage> createState() => _ManualCardioPageState();
}

class _ManualCardioPageState extends ConsumerState<ManualCardioPage> {
  late final CardioActivity? _old = widget.id == null ? null : ref.read(cardioActivitiesProvider).value?.where((a) => a.id == widget.id).firstOrNull;
  late Discipline _discipline = _old?.discipline ?? (widget.example ? Discipline.cycling : Discipline.from(ref.read(localStoreProvider).cardioDiscipline));
  late OtherSport _sport = _old?.sport ?? OtherSport.elliptical;

  /// Inicio elegido; null = hasta que se toque, se supone que terminó recién.
  final _dataKey = GlobalKey(), _effortKey = GlobalKey();
  late DateTime? _start = _old == null ? null : DateTime.fromMillisecondsSinceEpoch(_old.startedAt);
  late final _hours = _field((s) => s ~/ 3600);
  late final _minutes = _field((s) => s % 3600 ~/ 60, example: '75');
  late final _seconds = _field((s) => s % 60);
  late final _km = TextEditingController(text: _old == null ? (widget.example ? '32,5' : '') : _text(_old.stats.distanceM / 1000));
  late final _climb = TextEditingController(text: _old == null ? '' : _text(_old.stats.gainM));
  late final _title = TextEditingController(text: _old?.title ?? '');
  late final _notes = TextEditingController(text: _old?.description ?? '');
  late int? _rpe = _old?.rpe ?? (widget.example ? 6 : null);
  late String? _gearId = _old == null ? ref.read(gearProvider).suggested(_discipline)?.id : _old.gearId;
  bool _tried = false;
  bool _saving = false;

  TextEditingController _field(int Function(int seconds) part, {String example = ''}) {
    final old = _old;
    if (old == null) return TextEditingController(text: widget.example ? example : '');
    final v = part(old.stats.durationS.round());
    return TextEditingController(text: v == 0 ? '' : '$v');
  }

  static String _text(double v) => v <= 0 ? '' : plainNumber(round2(v));

  @override
  void dispose() {
    for (final c in [_hours, _minutes, _seconds, _km, _climb, _title, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  int get _duration => (int.tryParse(_hours.text) ?? 0) * 3600 + (int.tryParse(_minutes.text) ?? 0) * 60 + (int.tryParse(_seconds.text) ?? 0);

  bool get _hasDistance => _discipline != Discipline.other || _withDistance.contains(_sport);

  double get _distance => _hasDistance ? parseNum(_km.text) ?? 0 : 0;

  DateTime _startOr(DateTime now) => _start ?? now.subtract(Duration(seconds: _duration == 0 ? 3600 : _duration));

  /// Más rápido que esto (km/h) hay un dato mal escrito.
  double get _maxSpeed => switch (_discipline) { Discipline.running => 25, Discipline.cycling => 60, Discipline.trekking => 12, Discipline.other => 25 };

  double get _kmh => _duration == 0 ? 0 : _distance / _duration * 3600;

  CardioActivity _build(DateTime now) => manualActivity(
        id: _old?.id,
        discipline: _discipline,
        sport: _sport,
        startedAt: _startOr(now).millisecondsSinceEpoch,
        seconds: _duration,
        km: _distance,
        gainM: _discipline == Discipline.other ? 0 : parseNum(_climb.text) ?? 0,
        rpe: _rpe ?? 5,
        title: _title.text,
        description: _notes.text,
        gearId: _discipline == Discipline.other ? null : _gearId,
        now: now.millisecondsSinceEpoch,
      );

  String? _problem(DateTime now) {
    if (_duration < 60) return l10n.cardio.enterMinutes;
    if (_kmh > _maxSpeed) return l10n.route.tooFast(formatSpeed(_kmh / 3.6));
    if (_startOr(now).isAfter(now)) return l10n.route.inTheFuture;
    if (_rpe == null) return l10n.cardio.pickEffort;
    return null;
  }

  Future<void> _save() async {
    setState(() => _tried = true);
    final now = DateTime.now();
    if (_problem(now) case final problem?) {
      HapticFeedback.heavyImpact();
      // Lo que falta puede haber quedado fuera de la vista.
      final at = (problem == l10n.cardio.pickEffort ? _effortKey : _dataKey).currentContext;
      if (at != null) Scrollable.ensureVisible(at, duration: Motion.medium, alignment: 0.1);
      return;
    }
    setState(() => _saving = true);
    final a = _build(now);
    final actions = ref.read(cardioActivitiesProvider.notifier);
    final ok = await runGuarded(context, () => _old == null ? actions.add(a) : actions.edit(a), success: l10n.route.manualSaved(cardioSessionLoad(a).load.round()));
    if (!mounted) return;
    setState(() => _saving = false);
    if (!ok) return;
    _old == null ? context.go('/cardio/historial/${a.id}') : context.backOr('/cardio/historial/${a.id}');
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final at = _startOr(now);
    final day = await pickDate(context, initial: at, first: DateTime(now.year - 10), last: now);
    if (day != null && mounted) setState(() => _start = DateTime(day.year, day.month, day.day, at.hour, at.minute));
  }

  Future<void> _pickTime() async {
    final at = _startOr(DateTime.now());
    final minutes = await pickTime(context, minutes: at.hour * 60 + at.minute, title: l10n.route.startTime);
    if (minutes != null && mounted) setState(() => _start = DateTime(at.year, at.month, at.day, minutes ~/ 60, minutes % 60));
  }

  void _pickDiscipline(Discipline d) => setState(() {
        _discipline = d;
        _gearId = ref.read(gearProvider).suggested(d)?.id;
      });

  Widget _card(String title, List<Widget> children, {Key? key}) => AppCard(
        key: key,
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: context.colors.fgStrong)),
          const SizedBox(height: 10),
          ...children,
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.route;
    final now = DateTime.now();
    final at = _startOr(now);
    final problem = _problem(now);
    final kg = ref.watch(weightsProvider).value?.lastOrNull?.kg;
    final preview = _duration >= 60 && _rpe != null ? _build(now) : null;
    final bonus = preview != null && ref.watch(routeBonusEnabledProvider) && ref.watch(shownProvider).kcal ? activityNetKcal(preview, kg) : null;
    final gear = ref.watch(gearProvider);
    return Scaffold(
      appBar: AppBar(title: BarTitle(_old == null ? l10n.cardio.logByHand : t.editByHand)),
      bottomNavigationBar: BottomActions(children: [
        if (_tried && problem != null)
          Semantics(liveRegion: true, child: Text(problem, textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, height: 1.35, color: c.danger))),
        FilledButton(onPressed: _saving ? null : _save, child: Text(l10n.cardio.saveSession)),
      ]),
      body: PageBody(gap: 12, children: [
        if (_old == null) Text(t.byHandHint, style: TextStyle(fontSize: 13.5, height: 1.4, color: c.muted)),
        _card(t.sportLabel, [
          ChoicePills<Discipline>(options: Discipline.values, selected: _discipline, label: (d) => d == Discipline.other ? t.otherSport : d.label, onSelected: _pickDiscipline),
          if (_discipline == Discipline.other) ...[
            const SizedBox(height: 12),
            ChoicePills<OtherSport>(options: OtherSport.values, selected: _sport, label: (s) => s.label, onSelected: (s) => setState(() => _sport = s)),
          ],
        ]),
        _card(key: _dataKey, l10n.cardio.sessionData, [
          // Con letra grande, uno bajo otro: lado a lado no se leen sus nombres.
          ButtonRow(children: [
            NumberField(controller: _hours, label: t.hoursLabel, decimal: false, onChanged: (_) => setState(() {})),
            NumberField(controller: _minutes, label: t.minutesLabel, decimal: false, error: _tried && _duration < 60, onChanged: (_) => setState(() {})),
            NumberField(controller: _seconds, label: t.secondsLabel, decimal: false, onChanged: (_) => setState(() {})),
          ]),
          if (_hasDistance) ...[
            const SizedBox(height: 12),
            NumberField(controller: _km, label: t.distanceOptional, error: _kmh > _maxSpeed, onChanged: (_) => setState(() {})),
          ],
          if (_discipline != Discipline.other) ...[
            const SizedBox(height: 12),
            NumberField(controller: _climb, label: t.climbOptional, decimal: false, onChanged: (_) => setState(() {})),
          ],
          const SizedBox(height: 12),
          Text(t.when, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.muted)),
          const SizedBox(height: 6),
          ButtonRow(children: [
            OutlinedButton.icon(onPressed: _pickDate, icon: const Icon(Icons.event_outlined, size: 18), label: Text(capitalize(relativeDay(toDateKey(at))))),
            OutlinedButton.icon(onPressed: _pickTime, icon: const Icon(Icons.schedule, size: 18), label: Text(l10n.format.clock(at.hour * 60 + at.minute))),
          ]),
        ]),
        _card(key: _effortKey, l10n.cardio.howHardDidItFeel, [
          Text(_rpe == null ? l10n.cardio.effortScale : rpeLabel(_rpe!), style: TextStyle(fontSize: 13, color: _rpe == null ? c.muted : c.primary)),
          const SizedBox(height: 10),
          RpePicker(value: _rpe, onChanged: (v) => setState(() => _rpe = v)),
          if (preview != null) ...[
            const SizedBox(height: 8),
            Text([t.loadPreview(cardioSessionLoad(preview).load.round()), if (bonus != null && bonus > 0) t.goalBonus(bonus)].join('. '), style: TextStyle(fontSize: 13, height: 1.35, color: c.muted)),
          ],
        ]),
        if (_discipline != Discipline.other && gear.of(_discipline).isNotEmpty) _card(t.whichGear, [GearPicker(discipline: _discipline, selected: _gearId, onChanged: (id) => setState(() => _gearId = id))]),
        TextField(controller: _title, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: t.titleOptional)),
        TextField(controller: _notes, textCapitalization: TextCapitalization.sentences, minLines: 2, maxLines: 5, decoration: InputDecoration(labelText: t.notesOptional)),
      ]),
    );
  }
}
