/// Retos entre personas (R36): un grupo privado al que se entra con un código. Cada teléfono calcula
/// su avance y sube solo esa cifra, con el nombre que la persona eligió.
library;

import 'dart:math' as math;

import '../../l10n/l10n.dart';
import '../activity/calendar.dart';
import '../cardio/activity.dart';
import '../common/date.dart';
import '../strength/calendar.dart';
import '../strength/models.dart';

/// Metas que no dependen del cuerpo (R36.2). Los nombres se guardan: no se cambian.
enum GroupMetric {
  /// Sesiones de fuerza o cardio.
  sessions,

  /// Kilómetros de cardio.
  km,

  /// Días con comida anotada.
  loggedDays,

  /// Semanas en que se cumplió el plan propio.
  fullWeeks;

  static GroupMetric? from(Object? name) => values.where((m) => m.name == name).firstOrNull;
}

/// Hasta dónde llega cada campo; las reglas de la base piden lo mismo.
const maxGroupName = 40, maxMemberName = 24, maxGroupTarget = 10000;

/// Sin plan, una semana completa es entrenar estos días.
const fullWeekDays = 3;

/// Días después del final en que todavía se corrige una cifra: lo que se anota tarde también cuenta.
const _graceDays = 2;

/// Un reto. No cambia desde que se crea: nadie acepta una meta y se encuentra con otra.
class GroupChallenge {
  const GroupChallenge({required this.code, required this.name, required this.metric, required this.target, required this.from, required this.to, required this.owner, this.together = true});

  /// null si faltan datos o no calzan.
  static GroupChallenge? fromMap(String code, Map<String, dynamic>? m) {
    if (m == null) return null;
    final metric = GroupMetric.from(m['metric']);
    final {'name': name, 'target': target, 'from': from, 'to': to, 'owner': owner} = {'name': null, 'target': null, 'from': null, 'to': null, 'owner': null, ...m};
    if (metric == null || name is! String || target is! num || target <= 0 || from is! String || to is! String || owner is! String) return null;
    if (!isDateKey(from) || !isDateKey(to) || to.compareTo(from) < 0) return null;
    return GroupChallenge(code: code, name: name, metric: metric, target: target.toInt(), from: from, to: to, owner: owner, together: m['together'] != false);
  }

  /// Ocho letras y números, sin guion (ver [formatCode]).
  final String code;
  final String name;
  final GroupMetric metric;

  /// Entre todos o de cada persona, según [together].
  final int target;

  /// Primer y último día, incluidos.
  final String from;
  final String to;

  /// Quien lo creó: puede terminarlo para todos.
  final String owner;

  /// La meta se suma entre todos; si no, la cumple cada persona.
  final bool together;

  Map<String, dynamic> toMap() => {'name': name, 'metric': metric.name, 'target': target, 'from': from, 'to': to, 'owner': owner, 'together': together};

  int get days => daysBetween(from, to) + 1;

  bool started(String today) => today.compareTo(from) >= 0;

  bool ended(String today) => today.compareTo(to) > 0;

  /// Días que quedan, con hoy; 0 si ya terminó.
  int daysLeft(String today) => math.max(0, daysBetween(today, to) + 1);

  /// Todavía se sube la cifra.
  bool open(String today) => started(today) && daysBetween(to, today) <= _graceDays;

  String get goalText => l10n.groups.goal(metric, target, together: together);
}

/// Lo único que el grupo ve de una persona (R36.3): el nombre que eligió y su cifra.
class GroupMember {
  const GroupMember({required this.id, required this.name, required this.value});

  static GroupMember fromMap(String id, Map<String, dynamic> m) {
    final name = m['name'], value = m['value'];
    return GroupMember(id: id, name: name is String && name.trim().isNotEmpty ? name.trim() : '?', value: value is num && value.isFinite && value > 0 ? value.toDouble() : 0);
  }

  final String id;
  final String name;
  final double value;

  Map<String, dynamic> toMap() => {'name': name, 'value': value};
}

/// Cómo va el grupo.
class GroupProgress {
  const GroupProgress(this.challenge, this.members);

  final GroupChallenge challenge;
  final List<GroupMember> members;

  double get total => members.fold(0, (a, m) => a + m.value);

  /// Qué parte de su meta lleva cada persona; con la meta en común, su aporte.
  double shareOf(GroupMember m) => (m.value / challenge.target).clamp(0, 1).toDouble();

  /// Quienes ya cumplieron, si la meta es de cada persona.
  int get reached => members.where((m) => m.value >= challenge.target).length;

  /// Avance del grupo, de 0 a 1.
  double get share => members.isEmpty ? 0 : (challenge.together ? (total / challenge.target).clamp(0, 1).toDouble() : members.fold(0.0, (a, m) => a + shareOf(m)) / members.length);

  /// El grupo cumplió (R36.7). Una persona sola también puede.
  bool get done => members.isNotEmpty && (challenge.together ? total >= challenge.target : reached == members.length);

  /// Primero yo y después por nombre: el orden no dice quién va mejor ni peor.
  List<GroupMember> ordered(String me) => [...members]..sort((a, b) {
      if (a.id == me || b.id == me) return a.id == b.id ? 0 : (a.id == me ? -1 : 1);
      final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
      return byName != 0 ? byName : a.id.compareTo(b.id);
    });
}

/// La cifra de una persona en un reto, con lo que tiene en su teléfono (R36.4). `fullWeek` dice si
/// cumplió su plan en la semana de un lunes; null si esa semana no tenía plan.
double groupValue(
  GroupChallenge g, {
  required String today,
  required Iterable<Workout> workouts,
  required Iterable<CardioActivity> cardio,
  required Iterable<LoggedDay> days,
  required bool? Function(String monday) fullWeek,
}) {
  final last = today.compareTo(g.to) < 0 ? today : g.to;
  bool inside(String date) => date.compareTo(g.from) >= 0 && date.compareTo(last) <= 0;
  switch (g.metric) {
    case GroupMetric.sessions:
      return (workouts.where((w) => inside(w.date)).length + cardio.where((a) => inside(a.date)).length).toDouble();
    case GroupMetric.km:
      final km = cardio.where((a) => inside(a.date)).fold(0.0, (a, x) => a + x.stats.distanceM / 1000);
      return (km * 10).round() / 10;
    case GroupMetric.loggedDays:
      return days.where((d) => d.entries > 0 && inside(d.date)).length.toDouble();
    case GroupMetric.fullWeeks:
      final trained = {for (final w in workouts) w.date, for (final a in cardio) a.date};
      var n = 0;
      // Solo semanas enteras dentro del reto.
      for (var monday = weekStart(addDays(g.from, 6)); addDays(monday, 6).compareTo(g.to) <= 0 && monday.compareTo(last) <= 0; monday = addDays(monday, 7)) {
        final sunday = addDays(monday, 6);
        final done = fullWeek(monday) ?? trained.where((d) => d.compareTo(monday) >= 0 && d.compareTo(sunday) <= 0).length >= fullWeekDays;
        if (done) n++;
      }
      return n.toDouble();
  }
}

// ---------------------------------------------------------------------------
// Código para entrar
// ---------------------------------------------------------------------------

/// Sin las que se confunden al leerlas o dictarlas: I, L, O, 0 y 1.
const codeAlphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
const codeLength = 8;

/// Un código al azar: hay más de 800 mil millones, así que no se puede adivinar probando.
String newCode([math.Random? random]) {
  final r = random ?? math.Random.secure();
  return [for (var i = 0; i < codeLength; i++) codeAlphabet[r.nextInt(codeAlphabet.length)]].join();
}

/// "ABCD-2345".
String formatCode(String code) => code.length == codeLength ? '${code.substring(0, 4)}-${code.substring(4)}' : code;

/// El código escrito a mano o pegado con su invitación; null si no tiene uno.
String? parseCode(String text) {
  final upper = text.toUpperCase();
  final plain = upper.replaceAll(RegExp('[^A-Z0-9]'), '');
  bool valid(String s) => s.length == codeLength && s.split('').every(codeAlphabet.contains);
  if (valid(plain)) return plain;
  // Dentro de un mensaje va con su guion y al final: antes está el nombre del reto, que es libre.
  return [
    for (final m in RegExp('(?<![A-Z0-9])([A-Z0-9]{4})[-–—]([A-Z0-9]{4})(?![A-Z0-9])').allMatches(upper))
      if (valid('${m[1]}${m[2]}')) '${m[1]}${m[2]}',
  ].lastOrNull;
}

/// Lo que la persona escribió como nombre, listo para compartir.
String cleanName(String text, int max) {
  final t = text.trim().replaceAll(RegExp(r'\s+'), ' ');
  final runes = t.runes;
  return runes.length <= max ? t : String.fromCharCodes(runes.take(max)).trim();
}

// ---------------------------------------------------------------------------
// En qué retos está (lo sabe solo su cuenta)
// ---------------------------------------------------------------------------

/// Un reto en el que la persona participa.
class JoinedGroup {
  const JoinedGroup({required this.code, required this.joinedAt, this.muted = false, this.celebrated = false});

  static JoinedGroup? fromMap(Object? data) {
    if (data is! Map) return null;
    final code = data['code'], at = data['joinedAt'];
    if (code is! String || code.length != codeLength) return null;
    return JoinedGroup(code: code, joinedAt: at is String && isDateKey(at) ? at : '1970-01-01', muted: data['muted'] == true, celebrated: data['celebrated'] == true);
  }

  final String code;
  final String joinedAt;

  /// Sin avisos ni tarjeta en «Hoy» (R36.5).
  final bool muted;

  /// Ya vio la celebración del grupo.
  final bool celebrated;

  JoinedGroup copyWith({bool? muted, bool? celebrated}) => JoinedGroup(code: code, joinedAt: joinedAt, muted: muted ?? this.muted, celebrated: celebrated ?? this.celebrated);

  Map<String, dynamic> toMap() => {'code': code, 'joinedAt': joinedAt, if (muted) 'muted': true, if (celebrated) 'celebrated': true};
}
