import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/cardio_providers.dart';
import '../../app/gear_providers.dart';
import '../../app/privacy.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/cardio/activity.dart';
import '../../core/cardio/efforts.dart';
import '../../core/cardio/fueling.dart';
import '../../core/cardio/gear.dart';
import '../../l10n/l10n.dart';
import '../../ui/rpe.dart';
import '../../ui/widgets.dart';
import 'cardio_widgets.dart';
import 'fueling_widgets.dart';
import 'gear_page.dart';

/// Al terminar: título, descripción y disciplina antes de guardar.
class SaveActivityPage extends ConsumerStatefulWidget {
  const SaveActivityPage({super.key});

  @override
  ConsumerState<SaveActivityPage> createState() => _SaveActivityPageState();
}

class _SaveActivityPageState extends ConsumerState<SaveActivityPage> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  int? _rpe;
  bool _saving = false;

  /// Lo comido en la ruta (se inicia con lo respondido en los avisos).
  FuelRecord? _fuel;
  bool _logFuel = true;

  /// Equipo elegido, si se tocó: «Ninguna» es `(null,)`. Sin tocar vale el que se propone.
  (String?,)? _gear;

  String? _gearFor(Discipline d) => _gear == null ? ref.read(gearProvider).suggested(d)?.id : _gear!.$1;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    CardioActivity? saved;
    final gearId = _gearFor(ref.read(recordingProvider)!.recording.discipline);
    final ok = await runGuarded(context, () async {
      saved = await ref.read(recordingProvider.notifier).save(title: _title.text, description: _description.text, rpe: _rpe, fueling: _fuel, logFuel: _logFuel, gearId: gearId);
    }, success: l10n.cardio.activitySaved);
    if (!mounted) return;
    if (ok && saved != null) {
      _congratulate(saved!);
      context.go('/cardio/historial/${saved!.id}');
    } else {
      setState(() => _saving = false);
    }
  }

  /// Una marca mejorada o un equipo que pasó su límite, en el mismo aviso de «guardada».
  void _congratulate(CardioActivity a) {
    final better = [for (final b in brokenEfforts(a, ref.read(cardioActivitiesProvider).value ?? const [])) if (b.before != null) b];
    if (better.isNotEmpty) {
      final list = [for (final b in better) '${l10n.route.effort(b.meters)} ${formatClockDuration(b.seconds.toDouble())}'].join(', ');
      showToast(context, '${l10n.route.newBests(better.length)}: $list', icon: Icons.emoji_events_outlined);
      return;
    }
    final gear = ref.read(gearProvider).byId(a.gearId);
    if (gear == null) return;
    final km = ref.read(gearKmProvider)[gear.id] ?? 0;
    if (gearWorn(gear, km) && !gearWorn(gear, km - a.stats.distanceM / 1000)) showToast(context, l10n.route.gearWornToast(gear.name), icon: Icons.info_outline);
  }

  Future<void> _discard() async {
    if (!await confirm(context, l10n.cardio.discardAsk, accept: l10n.common.discard, destructive: true)) return;
    await ref.read(recordingProvider.notifier).discard();
    if (mounted) context.go('/cardio');
  }

  void _continue() {
    ref.read(recordingProvider.notifier).resume();
    context.pushReplacement('/cardio/grabar');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final snap = ref.watch(recordingProvider);
    if (snap == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_saving) context.go('/cardio');
      });
      return const Scaffold(body: LoadingView());
    }
    final r = snap.recording;
    final stats = r.stats(r.pausedAt ?? DateTime.now().millisecondsSinceEpoch);
    final kg = ref.watch(weightsProvider).value?.lastOrNull?.kg;
    if (r.fuel case final f? when _fuel == null) _fuel = FuelRecord(plan: f.plan, events: [...f.events]);
    final bonus = ref.watch(routeBonusEnabledProvider) ? estimateNetKcal(r.discipline, stats, kg) : null;
    final longWithoutFuel = r.fuel == null && stats.durationS >= 75 * 60;

    return Scaffold(
      appBar: AppBar(
        title: BarTitle(l10n.cardio.saveActivity),
        automaticallyImplyLeading: false,
        actions: [
          TextButton(
            onPressed: _saving ? null : _discard,
            child: Text(l10n.common.discard, style: TextStyle(color: c.danger)),
          ),
        ],
      ),
      body: PageBody(
        gap: 12,
        children: [
          TextField(
            controller: _title,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: l10n.common.title, hintText: defaultTitle(r.discipline, r.startedAt)),
          ),
          TextField(
            controller: _description,
            textCapitalization: TextCapitalization.sentences,
            minLines: 2,
            maxLines: 5,
            decoration: InputDecoration(labelText: l10n.common.description, hintText: l10n.cardio.notesHint),
          ),
          Center(
            child: DisciplinePicker(
              value: r.discipline,
              onChanged: (d) {
                // Las zapatillas elegidas no sirven para la bici.
                setState(() => _gear = null);
                ref.read(recordingProvider.notifier).setDiscipline(d);
              },
            ),
          ),
          AppCard(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(l10n.cardio.howHard, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong)),
              const SizedBox(height: 2),
              Text(l10n.cardio.effortHint,
                  style: TextStyle(fontSize: 12, color: c.muted)),
              const SizedBox(height: 10),
              RpePicker(value: _rpe, onChanged: (v) => setState(() => _rpe = v)),
            ]),
          ),
          if (ref.watch(gearProvider).of(r.discipline).isNotEmpty)
            AppCard(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l10n.route.whichGear, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong)),
                const SizedBox(height: 10),
                GearPicker(discipline: r.discipline, selected: _gearFor(r.discipline), onChanged: (id) => setState(() => _gear = (id,))),
              ]),
            ),
          if (_fuel case final fuel?)
            FuelSaveCard(
              record: fuel,
              durationS: stats.durationS,
              bonusKcal: bonus,
              log: _logFuel,
              onChanged: (f) => setState(() => _fuel = f),
              onLogChanged: (v) => setState(() => _logFuel = v),
            )
          else if (longWithoutFuel)
            AppCard(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                Icon(Icons.restaurant_outlined, color: c.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.cardio.nextTimeFuel + (bonus != null && bonus > 0 && shown.kcal ? l10n.cardio.targetRaised(bonus) : ''),
                    style: TextStyle(fontSize: 12, color: c.muted, height: 1.4),
                  ),
                ),
              ]),
            ),
          RouteMap(
            segments: [
              for (final s in r.segments) [for (final p in s) p.latLng],
            ],
            height: 200,
          ),
          MetricGrid(activityMetrics(r.discipline, stats, kcal: estimateKcal(r.discipline, stats, kg))),
          if (stats.distanceM < 50)
            Text(
              l10n.cardio.veryShort(formatMeters(stats.distanceM)),
              style: TextStyle(fontSize: 12, color: c.warning),
            ),
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.check),
            label: Text(l10n.common.save),
          ),
          OutlinedButton.icon(onPressed: _saving ? null : _continue, icon: const Icon(Icons.play_arrow), label: Text(l10n.cardio.keepRecording)),
          Text(
            l10n.cardio.savedOffline,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: c.faint),
          ),
        ],
      ),
    );
  }
}
