/// Alimentación en ruta: cuánto comer, cada cuánto y cómo se ajusta según cómo
/// le fue a la persona la vez anterior (lógica pura).
///
/// Referencias:
/// - ACSM, Academy of Nutrition and Dietetics y Dietitians of Canada (2016):
///   sin carbohidratos en menos de ~1 h; 30–60 g/h entre 1 y 2,5 h; hasta 90 g/h
///   en esfuerzos más largos (mezcla glucosa + fructosa).
/// - Jeukendrup (2014): la cantidad es absoluta (g/h), no por kilo de peso: el
///   límite es lo que el intestino absorbe. Mejor dosis pequeñas y frecuentes.
/// - Cox et al. (2010) y Jeukendrup (2017): el intestino se entrena; con práctica
///   se tolera más y con menos molestias. Por eso se sube de a poco y solo si va bien.
/// - Correr tolera menos que pedalear (impacto); el trekking es de intensidad baja
///   a moderada y admite comida real.
library;

import 'dart:math' as math;

import '../common/numbers.dart';
import '../nutrition/models.dart';
import 'activity.dart';

/// Duración que se planea (se elige al iniciar).
enum PlannedDuration {
  under1h('Menos de 1 h', 45),
  h1to2('1–2 h', 90),
  h2to3('2–3 h', 150),
  over3h('Más de 3 h', 210);

  const PlannedDuration(this.label, this.minutes);

  final String label;

  /// Minutos representativos del tramo.
  final int minutes;

  static PlannedDuration from(Object? name) => values.where((d) => d.name == name).firstOrNull ?? h1to2;

  /// Tramo al que corresponde una duración en minutos.
  static PlannedDuration forMinutes(double minutes) =>
      minutes < 60 ? under1h : (minutes < 120 ? h1to2 : (minutes < 180 ? h2to3 : over3h));
}

/// Cómo cayó lo que se comió (se pregunta al terminar).
enum FuelFeeling {
  heavy('Me cayó pesado'),
  good('Bien'),
  lowEnergy('Me faltó energía');

  const FuelFeeling(this.label);

  final String label;

  static FuelFeeling? from(Object? name) => values.where((f) => f.name == name).firstOrNull;
}

/// Lo que se lleva para comer. Sin `refId` es genérico: gramos de carbohidratos.
class FuelItem {
  const FuelItem({this.kind = EntryKind.food, this.refId, required this.name, required this.unitGrams, required this.unitMacros, this.unitLabel});

  factory FuelItem.fromJson(Object? data) {
    if (data is! Map) return generic;
    return FuelItem(
      kind: data['kind'] == 'recipe' ? EntryKind.recipe : EntryKind.food,
      refId: data['refId'] as String?,
      name: data['name'] as String? ?? generic.name,
      unitGrams: (data['unitGrams'] as num?)?.toDouble() ?? 1,
      unitMacros: data['unitMacros'] == null ? generic.unitMacros : Macros.fromMap(data['unitMacros']),
      unitLabel: data['unitLabel'] as String?,
    );
  }

  /// 1 g de carbohidratos (4 kcal).
  static const generic = FuelItem(name: 'Carbohidratos en ruta', unitGrams: 1, unitMacros: Macros(kcal: 4, carbs: 1));

  final EntryKind kind;
  final String? refId;
  final String name;

  /// Gramos de alimento de una unidad (un gel, un plátano…).
  final double unitGrams;
  final Macros unitMacros;

  /// Nombre de la porción ("unidad", "sobre"…), si tiene.
  final String? unitLabel;

  bool get isGeneric => refId == null;

  /// Carbohidratos de una unidad.
  double get unitCarbs => unitMacros.carbs;

  Map<String, dynamic> toJson() => {
        'kind': kind.name,
        'refId': refId,
        'name': name,
        'unitGrams': round1(unitGrams),
        'unitMacros': unitMacros.toMap(),
        'unitLabel': unitLabel,
      };

  @override
  bool operator ==(Object other) => other is FuelItem && other.refId == refId && other.kind == kind && other.name == name && other.unitGrams == unitGrams;

  @override
  int get hashCode => Object.hash(refId, kind, name, unitGrams);
}

/// Plan de alimentación de una ruta.
class FuelPlan {
  const FuelPlan({required this.carbsPerHour, required this.intervalMin, required this.firstAtMin, this.item = FuelItem.generic});

  factory FuelPlan.fromJson(Object? data) {
    final m = data is Map ? data : const {};
    return FuelPlan(
      carbsPerHour: (m['carbsPerHour'] as num?)?.toInt() ?? 40,
      intervalMin: (m['intervalMin'] as num?)?.toInt() ?? 30,
      firstAtMin: (m['firstAtMin'] as num?)?.toInt() ?? 30,
      item: FuelItem.fromJson(m['item']),
    );
  }

  final int carbsPerHour;
  final int intervalMin;

  /// Minutos activos hasta el primer aviso.
  final int firstAtMin;
  final FuelItem item;

  /// Carbohidratos de cada toma.
  double get carbsPerDose => carbsPerHour * intervalMin / 60;

  /// Unidades del alimento por toma (de a media unidad, mínimo media).
  double get unitsPerDose {
    if (item.isGeneric || item.unitCarbs <= 0) return carbsPerDose;
    return math.max(0.5, (carbsPerDose / item.unitCarbs * 2).round() / 2);
  }

  /// "20 g de carbohidratos" o "1 plátano (~23 g de carbohidratos)".
  String get doseText {
    if (item.isGeneric) return '${carbsPerDose.round()} g de carbohidratos';
    final units = unitsPerDose;
    final carbs = (units * item.unitCarbs).round();
    final label = item.unitLabel == null ? '' : ' ${item.unitLabel}';
    return '${formatUnits(units)}$label de ${item.name} (~$carbs g de carbohidratos)';
  }

  /// "40 g/h · cada 20 min".
  String get summary => '$carbsPerHour g/h · cada $intervalMin min';

  FuelPlan copyWith({int? carbsPerHour, int? intervalMin, int? firstAtMin, FuelItem? item}) => FuelPlan(
        carbsPerHour: carbsPerHour ?? this.carbsPerHour,
        intervalMin: intervalMin ?? this.intervalMin,
        firstAtMin: firstAtMin ?? this.firstAtMin,
        item: item ?? this.item,
      );

  Map<String, dynamic> toJson() => {'carbsPerHour': carbsPerHour, 'intervalMin': intervalMin, 'firstAtMin': firstAtMin, 'item': item.toJson()};

  @override
  bool operator ==(Object other) =>
      other is FuelPlan && other.carbsPerHour == carbsPerHour && other.intervalMin == intervalMin && other.firstAtMin == firstAtMin && other.item == item;

  @override
  int get hashCode => Object.hash(carbsPerHour, intervalMin, firstAtMin, item);
}

/// "1", "1½", "½".
String formatUnits(double u) {
  final whole = u.floor();
  final half = u - whole >= 0.5;
  if (whole == 0) return half ? '½' : '0';
  return half ? '$whole½' : '$whole';
}

enum FuelEventStatus { eaten, skipped }

/// Un aviso respondido: comió o lo omitió, a los `atS` segundos activos.
class FuelEvent {
  const FuelEvent({required this.atS, required this.status, this.units = 0});

  factory FuelEvent.fromJson(Object? data) {
    final m = data is Map ? data : const {};
    return FuelEvent(
      atS: (m['atS'] as num?)?.toInt() ?? 0,
      status: m['status'] == 'skipped' ? FuelEventStatus.skipped : FuelEventStatus.eaten,
      units: (m['units'] as num?)?.toDouble() ?? 0,
    );
  }

  final int atS;
  final FuelEventStatus status;

  /// Unidades del alimento (o gramos de carbohidratos si es genérico).
  final double units;

  bool get eaten => status == FuelEventStatus.eaten;

  FuelEvent copyWith({double? units, FuelEventStatus? status}) => FuelEvent(atS: atS, status: status ?? this.status, units: units ?? this.units);

  Map<String, dynamic> toJson() => {'atS': atS, 'status': status.name, 'units': round1(units)};
}

/// Minutos que se posterga un aviso con "Más tarde".
const fuelSnoozeMin = 5;

/// Alimentación durante una grabación: el plan, lo respondido y el próximo aviso.
/// Mutable, como la grabación.
class FuelSession {
  FuelSession({required this.plan, List<FuelEvent>? events, int? nextDueS}) : events = events ?? [], nextDueS = nextDueS ?? plan.firstAtMin * 60;

  factory FuelSession.fromJson(Object? data) {
    final m = data is Map ? data : const {};
    final plan = FuelPlan.fromJson(m['plan']);
    return FuelSession(
      plan: plan,
      events: [for (final e in m['events'] as List? ?? const []) FuelEvent.fromJson(e)],
      nextDueS: (m['nextDueS'] as num?)?.toInt(),
    );
  }

  FuelPlan plan;
  final List<FuelEvent> events;

  /// Segundos activos del próximo aviso.
  int nextDueS;

  /// Comió (aunque sea antes del aviso): el siguiente aviso se cuenta desde ahora.
  void eat(int activeS, {double? units}) {
    events.add(FuelEvent(atS: activeS, status: FuelEventStatus.eaten, units: units ?? plan.unitsPerDose));
    nextDueS = activeS + plan.intervalMin * 60;
  }

  void skip(int activeS) {
    events.add(FuelEvent(atS: activeS, status: FuelEventStatus.skipped));
    nextDueS = activeS + plan.intervalMin * 60;
  }

  void snooze(int activeS) => nextDueS = activeS + fuelSnoozeMin * 60;

  /// Cambia el plan a mitad de ruta: el próximo aviso respeta el intervalo nuevo.
  void replan(FuelPlan next, int activeS) {
    final last = events.lastOrNull?.atS;
    plan = next;
    nextDueS = last == null ? math.max(activeS, next.firstAtMin * 60) : math.max(activeS, last + next.intervalMin * 60);
  }

  /// Próximos avisos (segundos activos), para dejarlos programados.
  List<int> upcoming({int count = 12}) => [for (var i = 0; i < count; i++) nextDueS + i * plan.intervalMin * 60];

  Map<String, dynamic> toJson() => {'plan': plan.toJson(), 'events': [for (final e in events) e.toJson()], 'nextDueS': nextDueS};
}

/// Alimentación guardada con la actividad.
class FuelRecord {
  const FuelRecord({required this.plan, this.events = const [], this.feeling, this.logged = false});

  factory FuelRecord.fromMap(Object? data) {
    final m = data is Map ? data : const {};
    return FuelRecord(
      plan: FuelPlan.fromJson(m['plan']),
      events: [for (final e in m['events'] as List? ?? const []) FuelEvent.fromJson(e)],
      feeling: FuelFeeling.from(m['feeling']),
      logged: m['logged'] == true,
    );
  }

  final FuelPlan plan;
  final List<FuelEvent> events;
  final FuelFeeling? feeling;

  /// Se sumó al registro de comidas.
  final bool logged;

  Iterable<FuelEvent> get eaten => events.where((e) => e.eaten);

  /// Unidades comidas (o gramos de carbohidratos si es genérico).
  double get totalUnits => eaten.fold(0, (s, e) => s + e.units);

  Macros get totalMacros => Macros.generate((k) => plan.item.unitMacros[k] * totalUnits);

  /// Carbohidratos por hora que se comieron de verdad.
  double carbsPerHourEaten(double durationS) => durationS <= 0 ? 0 : totalMacros.carbs / (durationS / 3600);

  /// Avisos respondidos que se comieron (0–1); null si no hubo avisos.
  double? get adherence => events.isEmpty ? null : eaten.length / events.length;

  FuelRecord copyWith({List<FuelEvent>? events, FuelFeeling? feeling, bool clearFeeling = false, bool? logged}) => FuelRecord(
        plan: plan,
        events: events ?? this.events,
        feeling: clearFeeling ? null : (feeling ?? this.feeling),
        logged: logged ?? this.logged,
      );

  Map<String, dynamic> toMap() => {
        'plan': plan.toJson(),
        'events': [for (final e in events) e.toJson()],
        'feeling': feeling?.name,
        'logged': logged,
      };
}

/// Entrada del diario con lo comido en la ruta (null si no comió nada).
NewDiaryEntry? fuelDiaryEntry(FuelRecord r, {required String activityId, required String title}) {
  final units = r.totalUnits;
  if (units <= 0) return null;
  final item = r.plan.item;
  return NewDiaryEntry(
    kind: item.kind,
    refId: item.refId ?? '',
    name: item.isGeneric ? item.name : '${item.name} (en ruta)',
    grams: round1(units * item.unitGrams),
    servings: item.isGeneric ? null : units,
    macros: r.totalMacros,
    meal: MealSlot.snack,
    rawInput: title,
    source: EntrySource.route,
    activityId: activityId,
  );
}

/// Lo que se recomienda sin historial (g/h según disciplina y duración).
int baseCarbsPerHour(Discipline d, PlannedDuration p) => switch (d) {
      Discipline.cycling => const {PlannedDuration.under1h: 30, PlannedDuration.h1to2: 40, PlannedDuration.h2to3: 60, PlannedDuration.over3h: 75}[p]!,
      Discipline.running => const {PlannedDuration.under1h: 30, PlannedDuration.h1to2: 30, PlannedDuration.h2to3: 45, PlannedDuration.over3h: 60}[p]!,
      Discipline.trekking => const {PlannedDuration.under1h: 30, PlannedDuration.h1to2: 30, PlannedDuration.h2to3: 40, PlannedDuration.over3h: 50}[p]!,
    };

/// Cada cuánto avisar: en bici se come fácil y seguido; corriendo, un gel cada
/// media hora; caminando, cada 45 min.
int baseIntervalMin(Discipline d) => switch (d) {
      Discipline.cycling => 20,
      Discipline.running => 30,
      Discipline.trekking => 45,
    };

int baseFirstAtMin(Discipline d) => switch (d) {
      Discipline.cycling => 30,
      Discipline.running => 40,
      Discipline.trekking => 45,
    };

/// Tope que se sugiere: 90 g/h solo en esfuerzos largos y con historial bueno.
const maxSuggestedCarbsPerHour = 90;
const minSuggestedCarbsPerHour = 20;

/// Tope de lo que el usuario puede elegir a mano (deportistas de élite llegan a 120 g/h).
const maxCarbsPerHour = 120;

/// Una ruta anterior con alimentación, de la más reciente a la más antigua.
class FuelHistory {
  const FuelHistory({required this.record, required this.durationS});

  final FuelRecord record;
  final double durationS;
}

class FuelSuggestion {
  const FuelSuggestion({required this.plan, required this.reasons});

  final FuelPlan plan;

  /// Por qué se sugiere esto (se muestra tal cual).
  final List<String> reasons;
}

/// Sugerencia de plan para la ruta que empieza. `history`: rutas anteriores de la
/// misma disciplina, de la más reciente a la más antigua.
FuelSuggestion suggestFuelPlan(Discipline d, PlannedDuration duration, {List<FuelHistory> history = const [], FuelItem item = FuelItem.generic}) {
  final reasons = <String>[];
  var carbs = baseCarbsPerHour(d, duration);
  var interval = baseIntervalMin(d);
  final cap = duration == PlannedDuration.over3h ? maxSuggestedCarbsPerHour : 60;

  if (duration == PlannedDuration.under1h) {
    reasons.add('En menos de una hora no hace falta comer: basta con agua. Si igual quieres, te recordamos.');
  } else {
    reasons.add('Para ${duration.label.toLowerCase()} se recomiendan ${_rangeText(duration)} de carbohidratos por hora.');
  }

  final rated = history.where((h) => h.record.feeling != null).toList();
  final last = rated.firstOrNull;
  if (last != null) {
    final lastRate = last.record.plan.carbsPerHour;
    switch (last.record.feeling!) {
      case FuelFeeling.heavy:
        carbs = math.max(minSuggestedCarbsPerHour, math.min(carbs, lastRate - 10));
        reasons.add('La última vez te cayó pesado con $lastRate g/h: bajamos a $carbs g/h. Prueba porciones más chicas, geles o bebida.');
      case FuelFeeling.lowEnergy:
        carbs = math.min(maxSuggestedCarbsPerHour, math.max(carbs, lastRate + 10));
        reasons.add('La última vez te faltó energía con $lastRate g/h: subimos a $carbs g/h.');
      case FuelFeeling.good:
        final goodStreak = rated.takeWhile((h) => h.record.feeling == FuelFeeling.good).length;
        // Lo que ya le funciona se respeta (aunque supere la tabla).
        carbs = math.max(carbs, math.min(lastRate, maxCarbsPerHour));
        if (goodStreak >= 3 && carbs < cap) {
          reasons.add('Te ha ido bien $goodStreak veces seguidas. Si quieres entrenar tu intestino, puedes probar ${carbs + 10} g/h.');
        } else if (lastRate >= carbs) {
          reasons.add('La última vez te fue bien con $lastRate g/h: lo mantenemos.');
        }
    }
  }

  // Muchos avisos omitidos: mejor menos avisos con más cantidad.
  final recent = history.take(2).map((h) => h.record.adherence).whereType<double>().toList();
  if (recent.isNotEmpty && recent.every((a) => a < 0.5)) {
    final wider = math.min(60, interval + 10);
    if (wider != interval) {
      interval = wider;
      reasons.add('Omitiste varios avisos en tus últimas rutas: los espaciamos cada $interval min.');
    }
  }

  return FuelSuggestion(
    plan: FuelPlan(carbsPerHour: carbs, intervalMin: interval, firstAtMin: duration == PlannedDuration.under1h ? 40 : baseFirstAtMin(d), item: item),
    reasons: reasons,
  );
}

String _rangeText(PlannedDuration p) => switch (p) {
      PlannedDuration.under1h => '0 g',
      PlannedDuration.h1to2 => '30–60 g',
      PlannedDuration.h2to3 => '30–60 g',
      PlannedDuration.over3h => '60–90 g',
    };

/// Duración típica de la disciplina (mediana de las últimas rutas), para preelegir el tramo.
PlannedDuration typicalDuration(Iterable<CardioActivity> activities, Discipline d) {
  final mins = [for (final a in activities.where((a) => a.discipline == d).take(10)) a.stats.durationS / 60]..sort();
  if (mins.isEmpty) return PlannedDuration.h1to2;
  return PlannedDuration.forMinutes(mins[mins.length ~/ 2]);
}

/// Respuesta a un aviso desde fuera de la pantalla de grabación (botón de la
/// notificación o de la isla dinámica). `atMs`: cuándo se tocó.
enum FuelActionKind {
  eat,
  snooze,
  skip;

  static FuelActionKind? from(Object? name) => values.where((k) => k.name == name).firstOrNull;
}

class FuelAction {
  const FuelAction(this.kind, this.atMs);

  factory FuelAction.fromJson(Object? data) {
    final m = data is Map ? data : const {};
    return FuelAction(FuelActionKind.from(m['kind']) ?? FuelActionKind.eat, (m['atMs'] as num?)?.toInt() ?? 0);
  }

  final FuelActionKind kind;
  final int atMs;

  Map<String, dynamic> toJson() => {'kind': kind.name, 'atMs': atMs};
}

/// Aviso programado durante la ruta.
class FuelNotice {
  const FuelNotice({required this.at, required this.title, required this.body, this.actions = true});

  final DateTime at;
  final String title;
  final String body;

  /// Con botones Comí / Más tarde / Omitir (no en la sugerencia de comer).
  final bool actions;
}

/// Minutos activos a los que se sugiere comer si no se activó la alimentación.
const fuelHintAtMin = 60;
