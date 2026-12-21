/// Alimentación en ruta: la tarjeta para activarla al iniciar, la hoja para
/// ajustar el plan, el aviso en la pantalla de grabación y el resumen al guardar.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/cardio_providers.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/cardio/activity.dart';
import '../../core/cardio/fueling.dart';
import '../../core/nutrition/macros.dart';
import '../../core/nutrition/models.dart';
import '../../platform/capability.dart';
import '../../platform/platform_providers.dart';
import '../../ui/widgets.dart';
import '../nutrition/food_picker.dart';

/// Intervalos que se pueden elegir (minutos).
const _intervals = [15, 20, 30, 45, 60];

/// Pide el permiso de notificaciones la primera vez que se activa (los avisos lo necesitan).
Future<void> _ensureNotifications(BuildContext context, WidgetRef ref) async {
  var status = await ref.read(notificationStatusProvider.future);
  if (status == CapabilityStatus.notDetermined) status = await requestNotifications(ref);
  if (context.mounted && status == CapabilityStatus.denied) {
    showToast(context, 'Las notificaciones están desactivadas: verás los avisos solo en la pantalla de la ruta.', icon: Icons.notifications_off_outlined);
  }
}

/// En el inicio de cardio: activar los recordatorios de comer y ver el plan.
class FuelStartCard extends ConsumerWidget {
  const FuelStartCard({super.key, required this.discipline});

  final Discipline discipline;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final prefs = ref.watch(fuelPrefsProvider(discipline));
    final s = ref.watch(fuelSuggestionProvider(discipline));
    final ctrl = ref.read(fuelPrefsProvider(discipline).notifier);
    final long = s.duration != PlannedDuration.under1h;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
      onTap: () => showFuelPlanSheet(context, discipline: discipline),
      child: Row(children: [
        Icon(Icons.restaurant_outlined, color: prefs.enabled ? c.primary : c.faint),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Alimentación en ruta', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
            Text(
              prefs.enabled
                  ? '${s.plan.summary} · ${s.duration.label}'
                  : long
                      ? 'En rutas de más de 1 h conviene comer. Te recordamos cuándo.'
                      : 'Recordatorios para comer mientras entrenas',
              style: TextStyle(fontSize: 12, color: c.muted),
            ),
          ]),
        ),
        Switch.adaptive(
          value: prefs.enabled,
          onChanged: (on) async {
            HapticFeedback.selectionClick();
            ctrl.set(prefs.copyWith(enabled: on));
            if (on) await _ensureNotifications(context, ref);
          },
        ),
      ]),
    );
  }
}

/// Hoja para ajustar el plan. Antes de empezar guarda las preferencias de la
/// disciplina; durante la ruta (`live`) cambia el plan de la grabación en curso.
Future<void> showFuelPlanSheet(BuildContext context, {required Discipline discipline, bool live = false}) =>
    showSheet<void>(context, title: 'Alimentación en ruta', builder: (_) => _FuelPlanEditor(discipline: discipline, live: live));

class _FuelPlanEditor extends ConsumerStatefulWidget {
  const _FuelPlanEditor({required this.discipline, required this.live});

  final Discipline discipline;
  final bool live;

  @override
  ConsumerState<_FuelPlanEditor> createState() => _FuelPlanEditorState();
}

class _FuelPlanEditorState extends ConsumerState<_FuelPlanEditor> {
  late PlannedDuration _duration;
  late FuelPlan _plan;
  late bool _custom;

  @override
  void initState() {
    super.initState();
    final s = ref.read(fuelSuggestionProvider(widget.discipline));
    final current = widget.live ? ref.read(recordingProvider)?.recording.fuel?.plan : null;
    _duration = s.duration;
    _plan = current ?? s.plan;
    _custom = current != null ? current != s.suggestion.plan : ref.read(fuelPrefsProvider(widget.discipline)).custom != null;
  }

  FuelSuggestion get _suggestion => suggestFuelPlan(widget.discipline, _duration, history: ref.read(fuelHistoryProvider(widget.discipline)), item: _plan.item);

  void _setDuration(PlannedDuration d) => setState(() {
        _duration = d;
        if (!_custom) _plan = _suggestion.plan;
      });

  void _edit(FuelPlan p) => setState(() {
        _plan = p;
        _custom = p != _suggestion.plan;
      });

  void _reset() => setState(() {
        _plan = _suggestion.plan;
        _custom = false;
      });

  Future<void> _pickItem() async {
    final data = ref.read(nutritionDataProvider).value;
    if (data == null) return;
    final result = await showFoodPicker(context, matcher: data.ctx.matcher, ctx: data.ctx, title: '¿Qué llevas?', allowCreate: false);
    if (result is! Picked || !mounted) return;
    final item = fuelItemFor(result.candidate.kind, result.candidate.id, data.ctx.foods, data.ctx.recipes);
    if (item == null) return;
    if (item.unitCarbs < 1) {
      showToast(context, '${item.name} casi no tiene carbohidratos: elige otro o deja los gramos genéricos.', icon: Icons.info_outline);
      return;
    }
    setState(() => _plan = _plan.copyWith(item: item));
  }

  void _apply() {
    final prefsCtrl = ref.read(fuelPrefsProvider(widget.discipline).notifier);
    final prefs = ref.read(fuelPrefsProvider(widget.discipline));
    prefsCtrl.set(prefs.copyWith(enabled: true, duration: _duration, custom: _custom ? _plan : null, clearCustom: !_custom, item: _plan.item));
    if (widget.live) ref.read(recordingProvider.notifier).setFuelPlan(_plan);
    _ensureNotifications(context, ref);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final suggestion = _suggestion;
    final item = _plan.item;
    return PageBody(gap: 12, children: [
      Text('¿Cuánto planeas que dure?', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.fgStrong)),
      ChoicePills<PlannedDuration>(
        options: PlannedDuration.values,
        selected: _duration,
        scrollable: true,
        label: (d) => d.label,
        onSelected: _setDuration,
      ),
      AppCard(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.lightbulb_outline, size: 18, color: c.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text('Sugerencia: ${suggestion.plan.summary}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.fgStrong)),
            ),
            if (_custom) TextButton(onPressed: _reset, child: const Text('Usar')),
          ]),
          const SizedBox(height: 4),
          for (final r in suggestion.reasons)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(r, style: TextStyle(fontSize: 12, color: c.muted, height: 1.4)),
            ),
        ]),
      ),
      Text('Carbohidratos por hora', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.fgStrong)),
      Row(children: [
        IconButton.outlined(
          tooltip: 'Menos',
          onPressed: _plan.carbsPerHour <= 10 ? null : () => _edit(_plan.copyWith(carbsPerHour: _plan.carbsPerHour - 5)),
          icon: const Icon(Icons.remove),
        ),
        Expanded(
          child: Text('${_plan.carbsPerHour} g/h',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: c.fgStrong, fontFeatures: tabular)),
        ),
        IconButton.outlined(
          tooltip: 'Más',
          onPressed: _plan.carbsPerHour >= maxCarbsPerHour ? null : () => _edit(_plan.copyWith(carbsPerHour: _plan.carbsPerHour + 5)),
          icon: const Icon(Icons.add),
        ),
      ]),
      if (_plan.carbsPerHour > maxSuggestedCarbsPerHour)
        Text('Sobre 90 g/h solo conviene si ya lo has practicado: el intestino necesita acostumbrarse.', style: TextStyle(fontSize: 11, color: c.warning)),
      Text('Avisar cada', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.fgStrong)),
      ChoicePills<int>(
        options: _intervals,
        selected: _plan.intervalMin,
        label: (m) => '$m min',
        onSelected: (m) => _edit(_plan.copyWith(intervalMin: m)),
      ),
      Text('Primer aviso a los ${_plan.firstAtMin} min. En cada aviso: ${_plan.doseText}.', style: TextStyle(fontSize: 12, color: c.muted)),
      CardList(header: const CardHeader('¿Qué llevas?'), children: [
        ListTile(
          leading: Icon(item.isGeneric ? Icons.grain : Icons.restaurant, color: c.primary),
          title: Text(item.isGeneric ? 'Carbohidratos (gramos)' : item.name, style: TextStyle(fontSize: 14, color: c.fgStrong)),
          subtitle: Text(
            item.isGeneric ? 'Geles, barras, bebida, fruta… lo anotas en gramos de carbohidratos' : '${item.unitCarbs.round()} g de carbohidratos por ${item.unitLabel ?? 'porción'}',
            style: TextStyle(fontSize: 12, color: c.muted),
          ),
          trailing: TextButton(onPressed: _pickItem, child: const Text('Cambiar')),
        ),
        if (!item.isGeneric)
          ListTile(
            dense: true,
            onTap: () => setState(() => _plan = _plan.copyWith(item: FuelItem.generic)),
            title: Text('Volver a gramos genéricos', style: TextStyle(fontSize: 13, color: c.primary)),
          ),
      ]),
      FilledButton.icon(
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        onPressed: _apply,
        icon: const Icon(Icons.check),
        label: Text(widget.live ? 'Aplicar a esta ruta' : 'Guardar y activar'),
      ),
      if (widget.live && ref.watch(recordingProvider)?.recording.fuel != null)
        TextButton(
          onPressed: () {
            ref.read(recordingProvider.notifier).setFuelPlan(null);
            Navigator.pop(context);
          },
          child: Text('Quitar los avisos en esta ruta', style: TextStyle(color: c.danger)),
        ),
      Text(
        'Las cantidades siguen las guías del ACSM: se cuentan por hora y no por peso, porque el límite es lo que el intestino alcanza a absorber. '
        'Con tus respuestas al terminar, la próxima sugerencia se ajusta.',
        style: TextStyle(fontSize: 11, color: c.faint, height: 1.5),
      ),
    ]);
  }
}

/// Lo que se lleva, a partir de un alimento o receta del catálogo (una porción por unidad).
FuelItem? fuelItemFor(EntryKind kind, String id, Map<String, Food> foods, Map<String, Recipe> recipes) {
  if (kind == EntryKind.recipe) {
    final r = recipes[id];
    if (r == null || r.servings <= 0) return null;
    return FuelItem(kind: EntryKind.recipe, refId: r.id, name: r.name, unitGrams: r.totalGrams / r.servings, unitMacros: r.perServing, unitLabel: 'porción');
  }
  final f = foods[id];
  if (f == null) return null;
  final portion = f.portions.firstOrNull;
  final grams = portion?.grams ?? 50;
  return FuelItem(refId: f.id, name: f.name, unitGrams: grams, unitMacros: macrosForGrams(f.per100g, grams), unitLabel: portion?.name ?? 'porción de ${grams.round()} g');
}

/// En la pantalla de grabación: cuánto falta para comer y el botón "Comí".
class FuelLiveBar extends ConsumerWidget {
  const FuelLiveBar({super.key, required this.session, required this.activeS, required this.discipline});

  final FuelSession session;
  final int activeS;
  final Discipline discipline;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final ctrl = ref.read(recordingProvider.notifier);
    final left = session.nextDueS - activeS;
    final due = left <= 0;
    final eaten = session.events.where((e) => e.eaten).length;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
      decoration: BoxDecoration(
        color: due ? c.primary.withValues(alpha: 0.16) : c.surface2,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: due ? c.primary : c.border),
      ),
      child: Row(children: [
        Icon(Icons.restaurant, size: 18, color: due ? c.primary : c.muted),
        const SizedBox(width: 10),
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => showFuelPlanSheet(context, discipline: discipline, live: true),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                due ? 'Hora de comer' : 'Comer en ${_clock(left)}',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.fgStrong, fontFeatures: tabular),
              ),
              Text(
                '${capitalizeFirst(session.plan.doseText)}${eaten > 0 ? ' · $eaten ${eaten == 1 ? 'vez' : 'veces'}' : ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: c.muted),
              ),
            ]),
          ),
        ),
        if (due) ...[
          IconButton(tooltip: 'Recordar en $fuelSnoozeMin min', onPressed: ctrl.fuelSnooze, icon: Icon(Icons.snooze, color: c.muted)),
          IconButton(tooltip: 'Omitir', onPressed: ctrl.fuelSkip, icon: Icon(Icons.close, color: c.muted)),
        ],
        FilledButton(
          style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
          onPressed: () {
            HapticFeedback.mediumImpact();
            ctrl.fuelEat();
          },
          child: const Text('Comí'),
        ),
      ]),
    );
  }
}

String _clock(int seconds) {
  final s = math.max(0, seconds);
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// Al guardar: qué se comió (editable), cómo cayó y si se suma al registro.
class FuelSaveCard extends StatelessWidget {
  const FuelSaveCard({
    super.key,
    required this.record,
    required this.durationS,
    required this.bonusKcal,
    required this.log,
    required this.onChanged,
    required this.onLogChanged,
  });

  final FuelRecord record;
  final double durationS;

  /// Lo que sube la meta del día (null sin peso o con el ajuste desactivado).
  final int? bonusKcal;
  final bool log;
  final ValueChanged<FuelRecord> onChanged;
  final ValueChanged<bool> onLogChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final item = record.plan.item;
    final eaten = record.eaten.length;
    final total = record.totalMacros;
    final step = item.isGeneric ? 5.0 : 0.5;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.restaurant, size: 18, color: c.primary),
          const SizedBox(width: 8),
          Expanded(child: Text('Alimentación en ruta', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.fgStrong))),
          Text('${total.carbs.round()} g carbos', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.fgStrong, fontFeatures: tabular)),
        ]),
        const SizedBox(height: 2),
        Text(
          record.events.isEmpty
              ? 'No respondiste avisos. Si comiste algo, anótalo aquí.'
              : 'Comiste $eaten de ${record.events.length} veces · ${record.carbsPerHourEaten(durationS).round()} g/h (plan: ${record.plan.carbsPerHour} g/h)',
          style: TextStyle(fontSize: 12, color: c.muted),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: Text(item.isGeneric ? 'Carbohidratos (g)' : '${item.name} (${item.unitLabel ?? 'porciones'})', style: TextStyle(fontSize: 13, color: c.fg)),
          ),
          IconButton(
            tooltip: 'Menos',
            onPressed: record.totalUnits <= 0 ? null : () => onChanged(_withTotal(record, math.max(0, record.totalUnits - step))),
            icon: const Icon(Icons.remove_circle_outline),
          ),
          SizedBox(
            width: 48,
            child: Text(item.isGeneric ? '${record.totalUnits.round()}' : formatUnits(record.totalUnits),
                textAlign: TextAlign.center, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.fgStrong, fontFeatures: tabular)),
          ),
          IconButton(
            tooltip: 'Más',
            onPressed: () => onChanged(_withTotal(record, record.totalUnits + step)),
            icon: const Icon(Icons.add_circle_outline),
          ),
        ]),
        const SizedBox(height: 6),
        Text('¿Cómo te cayó lo que comiste?', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.fgStrong)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 6, children: [
          for (final f in FuelFeeling.values)
            ChoiceChip(
              label: Text(f.label),
              selected: record.feeling == f,
              onSelected: (on) => onChanged(on ? record.copyWith(feeling: f) : record.copyWith(clearFeeling: true)),
            ),
        ]),
        Text('Con esto ajustamos la sugerencia de tu próxima ruta.', style: TextStyle(fontSize: 11, color: c.faint)),
        const Divider(height: 20),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          value: log && record.totalUnits > 0,
          onChanged: record.totalUnits > 0 ? onLogChanged : null,
          title: Text('Sumar a mi registro (recomendado)', style: TextStyle(fontSize: 14, color: c.fgStrong)),
          subtitle: Text(
            bonusKcal != null && bonusKcal! > 0
                ? 'No se descuenta de tu día: tu meta de hoy sube +$bonusKcal kcal por la ruta, y lo que comiste ya está contado ahí.'
                : 'Queda en tu diario, en «En ruta».',
            style: TextStyle(fontSize: 12, color: c.muted),
          ),
        ),
      ]),
    );
  }

  /// Ajusta el total comido: cambia la última toma o agrega una (sin hora exacta).
  static FuelRecord _withTotal(FuelRecord r, double total) {
    final events = [...r.events];
    final otherUnits = r.totalUnits - (events.lastWhere((e) => e.eaten, orElse: () => const FuelEvent(atS: -1, status: FuelEventStatus.eaten)).units);
    final lastEaten = events.lastIndexWhere((e) => e.eaten);
    if (lastEaten >= 0) {
      final rest = total - otherUnits;
      if (rest > 0) {
        events[lastEaten] = events[lastEaten].copyWith(units: rest);
      } else {
        // Bajó de lo anotado en la última toma: se quitan tomas desde el final.
        events.removeAt(lastEaten);
        return _withTotal(r.copyWith(events: events), total);
      }
    } else if (total > 0) {
      events.add(FuelEvent(atS: events.lastOrNull?.atS ?? 0, status: FuelEventStatus.eaten, units: total));
    }
    return r.copyWith(events: events);
  }
}
