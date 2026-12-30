/// Alertas de fatiga cruzada e interferencia (CU-05, R03, RNF-03).
///
/// Reglas de la Tabla de definiciones operativas (cap. 3) y de los requisitos
/// específicos del motor de fatiga (cap. 6):
///
/// | Alerta | Se dispara cuando |
/// |---|---|
/// | Fatiga cruzada | La razón ATL/CTL total supera el umbral (1,3 por defecto, configurable), hay al menos 28 días de historial y el plan tiene una sesión de la otra disciplina en las próximas 24 horas |
/// | Aumento brusco | La razón supera el umbral, pero no hay una sesión de la otra disciplina cerca (o no hay plan) |
/// | Poca separación | Una sesión de fuerza y una de cardio con menos de 6 horas entre el fin de una y el inicio de la otra |
/// | Patrón repetido | Poca separación en dos o más días seguidos de la última semana: sugerir reorganizar |
/// | Comer poco | La ingesta promedio de los últimos 7 días está más de un 20 % bajo el gasto estimado. También se suma como razón a la de fatiga cruzada |
///
/// Si la mayoría de las sesiones de la última semana tienen el esfuerzo (RPE)
/// estimado, las alertas de carga bajan un nivel y lo dicen (RNF-03: confianza).
/// Son señales de apoyo y no diagnósticos: el usuario decide.
library;

import '../../l10n/l10n.dart';
import '../activity/calendar.dart';
import '../activity/reminders.dart';
import '../cardio/activity.dart';
import '../common/date.dart';
import '../common/numbers.dart';
import '../strength/models.dart';
import '../training/load.dart';
import 'reason.dart';
import 'weekly_plan.dart';

enum AlertKind { crossFatigue, loadSpike, shortGap, repeatedShortGaps, lowEnergy }

enum Severity { info, warning, important }

/// Separación mínima recomendada entre una sesión de fuerza y una de cardio.
const minGapHours = 6;

/// Días hacia atrás en que se revisa la separación entre sesiones.
const gapLookbackDays = 7;

/// Una sesión de poca separación se avisa sola solo si es reciente (hasta 3 días).
const recentGapDays = 3;

/// Déficit desde el cual se menciona que se está comiendo poco (20 % bajo el gasto).
const lowEnergyShare = 0.2;

/// Días con registros que se piden en la última semana para hablar de déficit.
const minIntakeDays = 4;

class FatigueAlert {
  const FatigueAlert({
    required this.id,
    required this.kind,
    required this.severity,
    required this.title,
    required this.text,
    required this.why,
    this.suggestion,
    this.session,
    this.sessionDate,
    this.since,
  });

  /// Identifica a la alerta en su aviso y en las respuestas (ver [isAnswered]).
  final String id;
  final AlertKind kind;
  final Severity severity;
  final String title;
  final String text;
  final List<Reason> why;

  /// Qué hacer, en una frase. null si la alerta es solo informativa.
  final String? suggestion;

  /// Sesión planificada a la que se refiere (fatiga cruzada).
  final PlannedSession? session;
  final String? sessionDate;

  /// Día en que empezó la situación, en las alertas que siguen vigentes varios días.
  final String? since;

  /// Texto corto para la notificación.
  String get notificationBody => suggestion == null ? text : '$title. $suggestion';

  @override
  String toString() => 'FatigueAlert(${kind.name}, ${severity.name}, $title)';
}

class AlertContext {
  const AlertContext({
    required this.now,
    this.workouts = const [],
    this.cardio = const [],
    this.plan,
    this.days = const [],
    this.dailyExpenditure,
    this.ratioThreshold = defaultRatioThreshold,
  });

  final DateTime now;

  /// Sesiones de fuerza y rutas de cardio registradas.
  final List<Workout> workouts;
  final List<CardioActivity> cardio;

  /// Plan semanal aceptado (para saber qué viene en las próximas 24 horas).
  final WeeklyPlan? plan;

  /// Resumen del diario por día (calorías ingeridas).
  final List<LoggedDay> days;

  /// Gasto diario estimado (con los registros o con la fórmula); null si no se sabe.
  final int? dailyExpenditure;

  /// Razón ATL/CTL desde la que se avisa.
  final double ratioThreshold;
}

/// Días seguidos sin la causa que hacen falta para darla por terminada: que la razón
/// baje un día del umbral y vuelva a pasarlo es la misma situación.
const _calmDays = 3;

/// Hasta dónde se busca hacia atrás el inicio de una situación.
const _maxEpisodeDays = 60;

/// Primer día de la situación que sigue vigente hoy: retrocede mientras `active` se cumpla.
String _episodeStart(String today, bool Function(String date) active) {
  var since = today;
  var calm = 0;
  for (var i = 1; i <= _maxEpisodeDays && calm < _calmDays; i++) {
    final date = addDays(today, -i);
    if (active(date)) {
      since = date;
      calm = 0;
    } else {
      calm++;
    }
  }
  return since;
}

/// ¿El usuario ya respondió esta alerta? Una que se descarta no vuelve mientras dure
/// su causa, aunque al día siguiente las cifras sean un poco distintas.
bool isAnswered(FatigueAlert alert, Iterable<SuggestionResponse> responses) {
  final since = alert.since;
  // El aumento de carga es también la causa de la fatiga cruzada: responder una vale por ambas.
  final kinds = {alert.kind.name, if (alert.kind == AlertKind.loadSpike) AlertKind.crossFatigue.name};
  return responses.any((r) => r.id == alert.id || since != null && kinds.contains(r.kind) && r.date.compareTo(since) >= 0);
}

String _ratio(double r) => formatFixed(r, 2);

String _clock(DateTime d) => l10n.format.clock(d.hour * 60 + d.minute);

String _gap(Duration d) => formatDuration(d.inMinutes < 0 ? 0 : d.inMinutes);

String _dayName(String date, String today) {
  final diff = daysBetween(date, today);
  if (diff == 0) return l10n.format.today;
  if (diff == 1) return l10n.format.yesterday;
  return l10n.format.onWeekday(fromDateKey(date).weekday);
}

// ---------------------------------------------------------------------------
// Carga: fatiga cruzada y aumento brusco
// ---------------------------------------------------------------------------

/// Próxima sesión del plan de la disciplina `kind` en las próximas 24 horas: lo
/// que queda de hoy (si aún no se registró una de ese tipo) y mañana.
({PlannedSession session, String date})? _upcoming(AlertContext c, SessionKind kind, {required bool trainedTodayOfKind}) {
  final plan = c.plan;
  if (plan == null) return null;
  final today = toDateKey(c.now);
  final candidates = <({PlannedSession session, String date})>[
    if (!trainedTodayOfKind)
      for (final s in plan.on(c.now.weekday))
        if (s.kind == kind) (session: s, date: today),
    for (final s in plan.on(c.now.weekday % 7 + 1))
      if (s.kind == kind) (session: s, date: addDays(today, 1)),
  ];
  return candidates.firstOrNull;
}

String _suggestionFor(PlannedSession s) => switch (s.kind) {
      SessionKind.strength => l10n.load.easeStrength(s.title),
      SessionKind.cardio => switch (s.intensity) {
          CardioIntensity.intervals => l10n.load.easeIntervals,
          CardioIntensity.long => l10n.load.easeLong,
          _ => l10n.load.easeCardio,
        },
    };

String _sessionName(PlannedSession s) => s.kind == SessionKind.strength ? l10n.load.strengthSession(s.title) : s.title.toLowerCase();

List<FatigueAlert> _loadAlerts(AlertContext c, Reason? energy) {
  final today = toDateKey(c.now);
  final sessions = [
    for (final w in c.workouts) strengthSessionLoad(w),
    for (final a in c.cardio) cardioSessionLoad(a),
  ];
  final series = loadSeries(sessions, to: today);
  final last = series.last;
  final ratio = last?.total.ratio;
  if (last == null || ratio == null || !series.reliable || ratio <= c.ratioThreshold) return const [];

  // De dónde viene la fatiga: la disciplina con más carga aguda.
  final fromCardio = last.cardio.atl > last.strength.atl;
  final source = fromCardio ? l10n.load.theCardio : l10n.load.theStrength;
  final opposite = fromCardio ? SessionKind.strength : SessionKind.cardio;
  final trainedToday = fromCardio ? c.workouts.any((w) => w.date == today) : c.cardio.any((a) => a.date == today);

  final week = sessions.where((s) => daysBetween(s.date, today) < 7).toList();
  final estimated = week.isNotEmpty && week.where((s) => s.estimated).length * 2 > week.length;

  final why = <Reason>[
    Reason(
      l10n.load.whyRatio(_ratio(ratio), _ratio(c.ratioThreshold), source),
      source: Sources.workloadRatio,
    ),
    Reason(l10n.load.whyLoad, source: Sources.sessionRpe),
    if (estimated) Reason(l10n.load.whyEstimated, source: Sources.design),
    ?energy,
    Reason(l10n.load.whyNotDiagnosis, source: Sources.ratioLimits),
  ];

  final next = _upcoming(c, opposite, trainedTodayOfKind: trainedToday);
  if (next != null) {
    final isToday = next.date == today;
    return [
      FatigueAlert(
        id: 'fatiga-${next.date}-${next.session.kind.name}',
        kind: AlertKind.crossFatigue,
        severity: estimated ? Severity.warning : Severity.important,
        title: l10n.load.crossFatigueTitle(_sessionName(next.session), today: isToday),
        text: l10n.load.crossFatigueText,
        why: [
          ...why.take(1),
          Reason(l10n.load.whyCrossFatigue(_sessionName(next.session), today: isToday), source: Sources.concurrent),
          ...why.skip(1),
        ],
        suggestion: _suggestionFor(next.session),
        session: next.session,
        sessionDate: next.date,
      ),
    ];
  }
  final ratios = {for (final d in series.days) d.date: d.total.ratio ?? 0};
  final since = _episodeStart(today, (date) => (ratios[date] ?? 0) > c.ratioThreshold);
  return [
    FatigueAlert(
      id: 'carga-$since',
      since: since,
      kind: AlertKind.loadSpike,
      severity: estimated ? Severity.info : Severity.warning,
      title: l10n.load.loadSpikeTitle,
      text: l10n.load.loadSpikeText,
      why: why,
      suggestion: l10n.load.loadSpikeAdvice,
    ),
  ];
}

// ---------------------------------------------------------------------------
// Separación entre fuerza y cardio
// ---------------------------------------------------------------------------

class _Gap {
  const _Gap(this.first, this.second, this.firstName, this.secondName, this.date);

  /// Inicio y fin de la primera sesión y de la segunda (ms).
  final (int, int) first;
  final (int, int) second;
  final String firstName;
  final String secondName;

  /// Día de la segunda sesión.
  final String date;

  Duration get between => Duration(milliseconds: second.$1 - first.$2);
}

/// Pares fuerza–cardio con menos de 6 horas entre el fin de una y el inicio de la otra.
List<_Gap> _shortGaps(List<Workout> workouts, List<CardioActivity> cardio, DateTime now) {
  final from = now.millisecondsSinceEpoch - gapLookbackDays * Duration.millisecondsPerDay;
  final limit = minGapHours * Duration.millisecondsPerHour;
  final out = <_Gap>[];
  for (final w in workouts.where((w) => w.finishedAt >= from)) {
    for (final a in cardio.where((a) => a.finishedAt >= from)) {
      final strengthFirst = w.startedAt <= a.startedAt;
      final (first, second) = strengthFirst ? ((w.startedAt, w.finishedAt), (a.startedAt, a.finishedAt)) : ((a.startedAt, a.finishedAt), (w.startedAt, w.finishedAt));
      if (second.$1 - first.$2 >= limit) continue;
      final strengthName = l10n.load.strengthSession(w.name);
      final cardioName = a.title.isEmpty ? a.discipline.label.toLowerCase() : a.title;
      out.add(_Gap(first, second, strengthFirst ? strengthName : cardioName, strengthFirst ? cardioName : strengthName,
          toDateKey(DateTime.fromMillisecondsSinceEpoch(second.$1))));
    }
  }
  out.sort((x, y) => x.second.$1.compareTo(y.second.$1));
  return out;
}

List<FatigueAlert> _gapAlerts(AlertContext c) {
  final today = toDateKey(c.now);
  final gaps = _shortGaps(c.workouts, c.cardio, c.now);
  if (gaps.isEmpty) return const [];
  final why6h = Reason(l10n.load.whySixHours, source: Sources.concurrent);

  final days = {for (final g in gaps) g.date}.toList()..sort();
  var consecutive = false;
  for (var i = 1; i < days.length; i++) {
    if (daysBetween(days[i - 1], days[i]) == 1) consecutive = true;
  }
  if (consecutive) {
    return [
      FatigueAlert(
        id: 'patron-${days.last}',
        kind: AlertKind.repeatedShortGaps,
        severity: Severity.warning,
        title: l10n.load.gapsTitle,
        text: l10n.load.gapsText(l10n.format.list([for (final d in days) _dayName(d, today)])),
        why: [
          why6h,
          Reason(l10n.load.whyGaps, source: Sources.interference),
        ],
        suggestion: l10n.load.gapsAdvice,
      ),
    ];
  }
  final g = gaps.last;
  if (daysBetween(g.date, today) >= recentGapDays) return const [];
  final start1 = DateTime.fromMillisecondsSinceEpoch(g.first.$1);
  final start2 = DateTime.fromMillisecondsSinceEpoch(g.second.$1);
  return [
    FatigueAlert(
      id: 'separacion-${g.date}-${g.second.$1}',
      kind: AlertKind.shortGap,
      severity: Severity.warning,
      title: l10n.load.gapTitle,
      text: l10n.load.gapText(_dayName(g.date, today), g.firstName, _clock(start1), g.secondName, _clock(start2), _gap(g.between)),
      why: [why6h],
      suggestion: l10n.load.gapAdvice,
    ),
  ];
}

// ---------------------------------------------------------------------------
// Energía: comer bastante menos de lo que se gasta
// ---------------------------------------------------------------------------

/// Ingesta promedio de los últimos 7 días (sin hoy, que aún no termina) y cuántos
/// días se usaron. Los días anotados a medias (bajo la mitad de la mediana) no cuentan.
({int avg, int days})? recentIntake(List<LoggedDay> days, String today) {
  final from = addDays(today, -7);
  final week = days.where((d) => d.entries > 0 && d.kcal > 0 && d.date.compareTo(from) >= 0 && d.date.compareTo(today) < 0).toList();
  if (week.isEmpty) return null;
  final sorted = week.map((d) => d.kcal).toList()..sort();
  final median = sorted[sorted.length ~/ 2];
  final used = week.where((d) => d.kcal >= median / 2).toList();
  return (avg: jsRound(used.fold<double>(0, (a, d) => a + d.kcal) / used.length), days: used.length);
}

({int avg, int tdee, int pct})? _deficit(AlertContext c, String date) {
  final tdee = c.dailyExpenditure;
  if (tdee == null || tdee <= 0) return null;
  final intake = recentIntake(c.days, date);
  if (intake == null || intake.days < minIntakeDays) return null;
  final share = 1 - intake.avg / tdee;
  if (share <= lowEnergyShare) return null;
  return (avg: intake.avg, tdee: tdee, pct: jsRound(share * 100));
}

/// Todas las alertas vigentes, de la más importante a la menos.
List<FatigueAlert> fatigueAlerts(AlertContext c) {
  final today = toDateKey(c.now);
  final deficit = _deficit(c, today);
  final energyReason = deficit == null
      ? null
      : Reason(l10n.load.whyDeficit(deficit.pct),
          source: Sources.design);
  final load = _loadAlerts(c, energyReason);
  final deficitSince = deficit != null && load.isEmpty ? _episodeStart(today, (date) => _deficit(c, date) != null) : null;
  final out = <FatigueAlert>[
    ...load,
    ..._gapAlerts(c),
    if (deficit != null && deficitSince != null)
      FatigueAlert(
        id: 'energia-$deficitSince',
        since: deficitSince,
        kind: AlertKind.lowEnergy,
        severity: Severity.info,
        title: l10n.load.lowEnergyTitle,
        text: l10n.load.lowEnergyText(formatKcal(deficit.avg), deficit.pct, formatKcal(deficit.tdee)),
        why: [
          Reason(l10n.load.whyLowEnergy, source: Sources.design),
          Reason(l10n.load.whyExpenditure, source: Sources.mifflin),
        ],
        suggestion: l10n.load.lowEnergyAdvice,
      ),
  ];
  out.sort((a, b) => b.severity.index.compareTo(a.severity.index));
  return out;
}

String formatKcal(int kcal) => '${formatNumber(kcal, maxFractionDigits: 0)} kcal';

/// Hora del aviso de una alerta de fatiga cruzada: dos horas antes de la hora de
/// entrenar (de los recordatorios), y no antes de las 8:00, el día de la sesión.
DateTime fatigueNoticeTime(String sessionDate, int trainingAt) {
  final minutes = trainingAt - 120 < 8 * 60 ? 8 * 60 : trainingAt - 120;
  final d = fromDateKey(sessionDate);
  return DateTime(d.year, d.month, d.day, minutes ~/ 60, minutes % 60);
}

/// Avisos locales de las alertas de fatiga cruzada sin responder (las demás se
/// ven en la app). Solo los que aún no pasan.
List<PlannedReminder> fatigueReminders(List<FatigueAlert> alerts, {required DateTime now, required int trainingAt}) => [
      for (final a in alerts)
        if (a.kind == AlertKind.crossFatigue && a.sessionDate != null)
          if (fatigueNoticeTime(a.sessionDate!, trainingAt) case final at when at.isAfter(now))
            PlannedReminder(kind: ReminderKind.fatigue, at: at, title: l10n.load.fatigueAlert, body: a.notificationBody, route: '/carga/alerta/${a.id}'),
    ];
