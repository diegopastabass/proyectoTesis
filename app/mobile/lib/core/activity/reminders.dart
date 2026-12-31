/// Recordatorios locales: registrar comidas, entrenar, tomar agua, pesarse, no perder la
/// racha y ver el resumen de lo que cerró (R32.1). Lo que ya se hizo no avisa.
///
/// Las notificaciones locales no pueden revisar los datos al momento de sonar,
/// así que se programan los próximos días por adelantado y se vuelven a calcular
/// cada vez que cambia algo (al registrar una comida se quita el aviso de esa
/// comida de hoy) y al volver a abrir la app.
library;

import '../../l10n/l10n.dart';
import '../common/date.dart';
import '../nutrition/models.dart';
import '../progress/period.dart';

enum ReminderKind { meal, training, cardio, water, weigh, streak, fatigue, recap, group }

/// Hora del día en minutos desde medianoche.
String formatClock(int minutes) => l10n.format.clock(minutes);

const defaultMealTimes = {
  MealSlot.desayuno: 10 * 60,
  MealSlot.almuerzo: 15 * 60,
  MealSlot.once: 18 * 60 + 30,
  MealSlot.cena: 21 * 60 + 30,
  MealSlot.snack: 17 * 60,
};

/// Preferencias de recordatorios (viven en el dispositivo).
class ReminderSettings {
  const ReminderSettings({
    this.meals = const {},
    this.training = false,
    this.trainingAt = defaultTrainingAt,
    this.cardio = false,
    this.cardioAt = defaultCardioAt,
    this.cardioDays = const {},
    this.water = false,
    this.waterEvery = 3,
    this.weigh = false,
    this.weighAt = 8 * 60,
    this.weighDays = const {1},
    this.streak = false,
    this.streakAt = 21 * 60,
    this.fatigue = true,
    this.recap = true,
    this.groups = true,
    this.configured = false,
  });

  factory ReminderSettings.fromJson(Map<String, dynamic> j) => ReminderSettings(
        meals: {
          for (final e in (j['meals'] as Map? ?? const {}).entries)
            if (MealSlot.values.where((m) => m.name == e.key).firstOrNull case final slot? when e.value is num) slot: (e.value as num).toInt(),
        },
        training: j['training'] == true,
        trainingAt: (j['trainingAt'] as num?)?.toInt() ?? defaultTrainingAt,
        cardio: j['cardio'] == true,
        cardioAt: (j['cardioAt'] as num?)?.toInt() ?? defaultCardioAt,
        cardioDays: _days(j['cardioDays']) ?? const {},
        water: j['water'] == true,
        waterEvery: waterIntervals.contains(j['waterEvery']) ? j['waterEvery'] as int : 3,
        weigh: j['weigh'] == true,
        weighAt: (j['weighAt'] as num?)?.toInt() ?? 8 * 60,
        weighDays: _days(j['weighDays']) ?? const {1},
        streak: j['streak'] == true,
        streakAt: (j['streakAt'] as num?)?.toInt() ?? 21 * 60,
        fatigue: j['fatigue'] != false,
        recap: j['recap'] != false,
        groups: j['groups'] != false,
        configured: true,
      );

  static Set<int>? _days(Object? data) => data is List ? {for (final d in data) if (d is num && d >= 1 && d <= 7) d.toInt()} : null;

  static const defaultTrainingAt = 18 * 60, defaultCardioAt = 8 * 60;

  /// Comidas con recordatorio y su hora.
  final Map<MealSlot, int> meals;
  final bool training;
  final int trainingAt;
  final bool cardio;
  final int cardioAt;

  /// Días de cardio de quien no tiene un plan semanal que los diga.
  final Set<int> cardioDays;
  final bool water;

  /// Cada cuántas horas, de 9:00 a 21:00.
  final int waterEvery;
  final bool weigh;
  final int weighAt;
  final Set<int> weighDays;
  final bool streak;
  final int streakAt;

  /// Avisar las alertas de fatiga cruzada el día de la sesión (activado por defecto).
  final bool fatigue;

  /// Avisar que ya está el resumen de la semana, el mes o el año (activado por defecto).
  final bool recap;

  /// La víspera de que termine un reto en grupo.
  final bool groups;

  /// El usuario ya eligió sus avisos en este teléfono (aunque los haya apagado todos).
  final bool configured;

  /// Hay algo que avisar.
  bool get any => reminds || fatigue || recap || groups;

  /// Algún recordatorio para registrar o entrenar (los de fatiga y resúmenes vienen activados).
  bool get reminds => meals.isNotEmpty || training || cardio || water || weigh || streak;

  /// Lo que se activa con un toque: almuerzo y cena, entrenamiento y racha.
  static const suggested = ReminderSettings(
    meals: {MealSlot.almuerzo: 15 * 60, MealSlot.cena: 21 * 60 + 30},
    training: true,
    cardio: true,
    streak: true,
    configured: true,
  );

  ReminderSettings copyWith({
    Map<MealSlot, int>? meals,
    bool? training,
    int? trainingAt,
    bool? cardio,
    int? cardioAt,
    Set<int>? cardioDays,
    bool? water,
    int? waterEvery,
    bool? weigh,
    int? weighAt,
    Set<int>? weighDays,
    bool? streak,
    int? streakAt,
    bool? fatigue,
    bool? recap,
    bool? groups,
  }) =>
      ReminderSettings(
        meals: meals ?? this.meals,
        training: training ?? this.training,
        trainingAt: trainingAt ?? this.trainingAt,
        cardio: cardio ?? this.cardio,
        cardioAt: cardioAt ?? this.cardioAt,
        cardioDays: cardioDays ?? this.cardioDays,
        water: water ?? this.water,
        waterEvery: waterEvery ?? this.waterEvery,
        weigh: weigh ?? this.weigh,
        weighAt: weighAt ?? this.weighAt,
        weighDays: weighDays ?? this.weighDays,
        streak: streak ?? this.streak,
        streakAt: streakAt ?? this.streakAt,
        fatigue: fatigue ?? this.fatigue,
        recap: recap ?? this.recap,
        groups: groups ?? this.groups,
        configured: true,
      );

  ReminderSettings withMeal(MealSlot slot, int? minutes) =>
      copyWith(meals: {for (final e in meals.entries) if (e.key != slot) e.key: e.value, slot: ?minutes});

  Map<String, dynamic> toJson() => {
        'meals': {for (final e in meals.entries) e.key.name: e.value},
        'training': training,
        'trainingAt': trainingAt,
        'cardio': cardio,
        'cardioAt': cardioAt,
        'cardioDays': [...cardioDays]..sort(),
        'water': water,
        'waterEvery': waterEvery,
        'weigh': weigh,
        'weighAt': weighAt,
        'weighDays': [...weighDays]..sort(),
        'streak': streak,
        'streakAt': streakAt,
        'fatigue': fatigue,
        'recap': recap,
        'groups': groups,
      };
}

/// Cada cuántas horas se puede recordar el agua.
const waterIntervals = [2, 3, 4];
const _waterFrom = 9 * 60, _waterTo = 21 * 60;

/// Horas del agua. Las dos primeras horas del día quedan libres.
List<int> waterTimes(int every) => [for (var m = _waterFrom + every * 60; m <= _waterTo; m += every * 60) m];

/// Agua que ya debería llevar a esa hora, repartida pareja entre las 9:00 y las 21:00.
double waterBy(int minutes, num goalMl) => goalMl * ((minutes - _waterFrom) / (_waterTo - _waterFrom)).clamp(0.0, 1.0);

/// Media hora antes de la hora en que suele entrenar, según sus últimas sesiones; null si
/// son menos de tres.
int? usualNotice(Iterable<int> startedAt) {
  final times = ([...startedAt]..sort((a, b) => b.compareTo(a))).take(10).map((ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return d.hour * 60 + d.minute;
  }).toList()
    ..sort();
  if (times.length < 3) return null;
  final notice = ((times[times.length ~/ 2] - 30) / 15).round() * 15;
  return notice.clamp(6 * 60, 22 * 60);
}

/// Una sesión que el plan pide un día: su nombre y si es de cardio.
typedef DueSession = ({String name, bool cardio, int minutes});

/// Estado actual con que se decide qué avisos siguen teniendo sentido.
class ReminderContext {
  const ReminderContext({
    required this.now,
    this.mealsLoggedToday = const {},
    this.trainedToday = false,
    this.cardioToday = false,
    this.trainingWeekdays = const {},
    this.nextRoutine,
    this.sessions,
    this.waterMl = 0,
    this.waterGoalMl = 0,
    this.weighedToday = false,
    this.streak = 0,
    this.activeToday = false,
    this.restWeekdays = const {},
    this.recaps = const {},
    this.groupEnds = const [],
  });

  final DateTime now;
  final Set<MealSlot> mealsLoggedToday;

  /// Ya hizo fuerza hoy.
  final bool trainedToday;
  final bool cardioToday;

  /// 1 = lunes … 7 = domingo.
  final Set<int> trainingWeekdays;

  /// Rutina que toca, si se sigue un programa.
  final String? nextRoutine;

  /// Con un plan semanal, lo que falta de los próximos siete días por día de la semana. Manda
  /// sobre `trainingWeekdays`.
  final Map<int, List<DueSession>>? sessions;
  final double waterMl;
  final int waterGoalMl;
  final bool weighedToday;
  final int streak;
  final bool activeToday;

  /// Días de descanso de la racha: sin avisos de comidas ni de racha.
  final Set<int> restWeekdays;

  /// Día en que se puede ver cada resumen por abrir.
  final Map<String, Period> recaps;

  /// La víspera del final de cada reto en grupo.
  final List<({String date, String code, String name})> groupEnds;
}

class PlannedReminder {
  const PlannedReminder({required this.kind, required this.at, required this.title, required this.body, required this.route});

  final ReminderKind kind;

  /// Hora local.
  final DateTime at;
  final String title;
  final String body;

  /// Pantalla que abre al tocarla.
  final String route;

  @override
  String toString() => 'PlannedReminder(${kind.name}, $at, $title)';
}

/// Días programados por adelantado.
const reminderDaysAhead = 7;

/// iOS guarda hasta 64 avisos pendientes; se dejan libres los del descanso entre series y los
/// de la ruta en curso.
const maxReminders = 56;

/// Hora en que se avisa de un resumen listo.
const recapAt = 10 * 60;

/// Hora en que se avisa que mañana termina un reto: queda tarde para sumar algo.
const groupEndsAt = 18 * 60;

/// Avisos de los próximos días, en orden.
List<PlannedReminder> planReminders(ReminderSettings s, ReminderContext c, {int days = reminderDaysAhead}) {
  final out = <PlannedReminder>[];
  final today = toDateKey(c.now);
  for (var i = 0; i < days; i++) {
    final date = addDays(today, i);
    final isToday = i == 0;
    final day = fromDateKey(date);
    DateTime at(int minutes) => DateTime(day.year, day.month, day.day, minutes ~/ 60, minutes % 60);
    final rest = c.restWeekdays.contains(day.weekday);

    for (final slot in MealSlot.values) {
      final minutes = s.meals[slot];
      if (rest || minutes == null || (isToday && c.mealsLoggedToday.contains(slot))) continue;
      final keepsStreak = isToday && c.streak > 0 && !c.activeToday;
      out.add(PlannedReminder(
        kind: ReminderKind.meal,
        at: at(minutes),
        title: l10n.notices.mealTitle(slot),
        body: keepsStreak ? l10n.notices.mealKeepsStreak(c.streak + 1) : l10n.notices.mealBody,
        route: '/registrar?d=$date&m=${slot.name}',
      ));
    }

    final due = c.sessions?[day.weekday] ?? const <DueSession>[];
    final strength = [for (final x in due) if (!x.cardio) x.name];
    if (s.training && (c.sessions == null ? c.trainingWeekdays.contains(day.weekday) : strength.isNotEmpty) && !(isToday && c.trainedToday)) {
      out.add(PlannedReminder(
        kind: ReminderKind.training,
        at: at(s.trainingAt),
        title: l10n.notices.trainToday,
        body: switch (c.sessions == null ? (isToday ? c.nextRoutine : null) : l10n.format.list(strength)) {
          final name? => l10n.notices.trainRoutine(name),
          null => l10n.notices.trainAny,
        },
        route: '/fuerza',
      ));
    }

    final outings = [for (final x in due) if (x.cardio) x];
    if (s.cardio && (c.sessions == null ? s.cardioDays.contains(day.weekday) : outings.isNotEmpty) && !(isToday && c.cardioToday)) {
      out.add(PlannedReminder(
        kind: ReminderKind.cardio,
        at: at(s.cardioAt),
        title: l10n.notices.cardioToday,
        body: outings.isEmpty ? l10n.notices.cardioAny : l10n.notices.cardioSession(outings.first.name, outings.first.minutes),
        route: '/cardio',
      ));
    }

    // Solo hoy y mañana: a quien dejó de abrir la app no se le insiste. Hoy, si ya lleva lo
    // que correspondería a esa hora, no suena.
    if (s.water && i < 2 && c.waterGoalMl > 0) {
      for (final m in waterTimes(s.waterEvery)) {
        if (isToday && c.waterMl >= waterBy(m, c.waterGoalMl)) continue;
        out.add(PlannedReminder(
          kind: ReminderKind.water,
          at: at(m),
          title: l10n.notices.waterTitle,
          body: isToday && c.waterMl > 0 ? l10n.notices.waterSoFar(c.waterMl.round(), c.waterGoalMl) : l10n.notices.waterBody,
          route: '/diario?d=$date',
        ));
      }
    }

    if (s.weigh && s.weighDays.contains(day.weekday) && !(isToday && c.weighedToday)) {
      out.add(PlannedReminder(kind: ReminderKind.weigh, at: at(s.weighAt), title: l10n.notices.weighTitle, body: l10n.notices.weighBody, route: '/progreso/cuerpo'));
    }

    if (s.groups) {
      for (final g in c.groupEnds) {
        if (g.date == date) out.add(PlannedReminder(kind: ReminderKind.group, at: at(groupEndsAt), title: l10n.groups.endsTomorrow(g.name), body: l10n.groups.endsBody, route: '/retos/${g.code}'));
      }
    }

    if (c.recaps[date] case final period? when s.recap) {
      out.add(PlannedReminder(kind: ReminderKind.recap, at: at(recapAt), title: l10n.notices.recapTitle(period), body: l10n.notices.recapBody, route: '/progreso/resumen/${period.kind.name}/${period.from}'));
    }

    // Sin racha no hay nada que perder; hoy no avisa si ya sumó. Un día de descanso no la corta.
    if (s.streak && !rest && c.streak > 0 && !(isToday && c.activeToday)) {
      out.add(PlannedReminder(
        kind: ReminderKind.streak,
        at: at(s.streakAt),
        title: isToday ? l10n.notices.streakAtRisk(c.streak) : l10n.notices.keepStreak,
        body: l10n.notices.streakBody,
        route: '/progreso/calendario',
      ));
    }
  }
  return [for (final r in out) if (r.at.isAfter(c.now)) r]..sort((a, b) => a.at.compareTo(b.at));
}
