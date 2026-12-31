/// Cuánto duró una sesión y a qué hora fue, según lo que se escribió (R32.3): "ayer, 50
/// minutos", "de 18:00 a 19:10", "terminé a las 8 de la noche".
library;

import '../common/normalize.dart' show stripAccents;
import '../common/numbers.dart' show parseNum;

/// Las horas van en minutos desde la medianoche.
class SessionTime {
  const SessionTime({this.minutes, this.start, this.end});

  final int? minutes;
  final int? start;
  final int? end;

  bool get isEmpty => minutes == null && start == null && end == null;

  /// Hora de término, con `estimate` si no se dijo cuánto duró. Pasa de 1440 si terminó
  /// después de la medianoche.
  int? endWith(int estimate) => end ?? (start == null ? null : start! + (minutes ?? estimate));
}

const _amounts = {
  'un': 1.0, 'una': 1.0, 'dos': 2.0, 'tres': 3.0,
  'a': 1.0, 'an': 1.0, 'one': 1.0, 'two': 2.0, 'three': 3.0,
};
const _amount = r'\d+(?:[.,]\d+)?|una?|dos|tres|an?|one|two|three';
const _hour = r'(?:horas?|hours?|hrs?|hs?)\b';
const _minute = r"(?:minutos?|minutes?|mins?\b|')";

/// Formas de decir una duración, de la más larga a la más corta.
final _durations = <(RegExp, double Function(RegExpMatch))>[
  // "1:20 h", "1 h 20", "1h20min", "una hora y 20 minutos"
  (RegExp('\\b(\\d):([0-5]\\d) ?$_hour'), (m) => int.parse(m[1]!) * 60 + double.parse(m[2]!)),
  (RegExp('\\b(?:($_amount) ?)?hora y media\\b'), (m) => _number(m[1]) * 60 + 30),
  (RegExp('\\b(?:($_amount) ?)?hora y cuarto\\b'), (m) => _number(m[1]) * 60 + 15),
  (RegExp('\\b($_amount) (?:hours?|and a half hours?)(?: and a half)\\b'), (m) => _number(m[1]) * 60 + 30),
  (RegExp('\\b($_amount) ?(?:horas?|hours?|hrs?|hs?) ?(?:y |and |con )?([0-5]?\\d) ?(?:$_minute)?(?![\\d:xX])'), (m) => _number(m[1]) * 60 + double.parse(m[2]!)),
  (RegExp(r'\btres cuartos de hora\b|\bthree quarters of an hour\b'), (_) => 45),
  (RegExp(r'\bmedia hora\b|\bhalf an hour\b|\bhalf hour\b'), (_) => 30),
  (RegExp('\\b($_amount) ?$_hour'), (m) => _number(m[1]) * 60),
  (RegExp('\\b(\\d{1,3}) ?$_minute'), (m) => double.parse(m[1]!)),
];

double _number(String? s) => s == null ? 1 : _amounts[s] ?? parseNum(s) ?? 0;

/// Lo que dura algo que no es la sesión entera.
final _partial = RegExp(
  r'\b(descans\w*|rest\w*|pausa\w*|entre|between|cada|every|each|planchas?|planks?|isometr\w*|holds?|aguant\w*|calent\w*|warm\w*|estir\w*|stretch\w*|bici\w*|bikes?|cycling|trot\w*|trote|corr\w*|cinta|trotadora|treadmill|elipt\w*|ellip\w*|cardio|camin\w*|walk\w*|run\w*|saltar|cuerda|rope)\b',
);

/// Dice claramente que habla de la sesión.
final _whole = RegExp(r'\b(total|duro|duracion|sesion|entren\w*|estuve|gym|gimnasio|lasted|took|session|workout|trained)\b');

/// Series y repeticiones: "3x1 min" es un ejercicio.
final _sets = RegExp(r'\d ?[x×] ?\d');

/// Palabras que acompañan a la duración sin cambiar de qué se habla.
final _filler = RegExp(
  r'\b(ayer|anteayer|anoche|hoy|hace|dias?|el|la|los|las|de|en|por|durante|unos|unas|como|aprox\w*|casi|mas|o|menos|y|lunes|martes|miercoles|jueves|viernes|sabado|domingo|manana|tarde|noche|pasado|hice|fue|fueron|pesas|fuerza|yesterday|today|days?|ago|the|for|about|around|almost|on|last|night|morning|evening|afternoon|weights|in|was|it|some|roughly|i|did|monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b|[\d\W]+',
);

const _period = r'(?: de la (manana|tarde|noche)| in the (morning|afternoon|evening)| at (night))?';
const _mark = r'(?: ?(am|pm|a\.m\.?|p\.m\.?|hrs?|h)\b)?';
const _clock = '(\\d{1,2})(?::([0-5]\\d))?$_mark$_period';

final _range = RegExp('\\b(?:de|desde|from)(?: las?)? $_clock ?(?:a|hasta|to|until|till|-)(?: las?)? $_clock');
final _ends = RegExp('\\b(?:termine|acabe|sali|hasta|finished|ended|until|done)(?: (?:como|around|at|about))?(?: a)?(?: las?)? $_clock');
final _starts = RegExp('\\b(?:a las?|desde las?|at) $_clock');

/// Hora de un reconocimiento; null si no se sabe si es de la mañana o de la tarde.
int? _clockAt(RegExpMatch m, int from, {bool sure = false}) {
  final h = int.parse(m[from]!);
  final minutes = int.parse(m[from + 1] ?? '0');
  final mark = m[from + 2]?.replaceAll('.', '');
  final period = m[from + 3] ?? m[from + 4] ?? m[from + 5];
  if (h > 23) return null;
  final pm = mark == 'pm' || const {'tarde', 'noche', 'afternoon', 'evening', 'night'}.contains(period);
  final am = mark == 'am' || const {'manana', 'morning'}.contains(period);
  if (!pm && !am && !sure && m[from + 1] == null && mark == null && h < 13) return null;
  final hour = pm && h < 12 ? h + 12 : (am && h == 12 ? 0 : h);
  return hour * 60 + minutes;
}

/// Duración y hora que dice el texto. Lo que no queda claro no se supone.
SessionTime mentionedTime(String text) {
  final t = stripAccents(text.toLowerCase());
  final range = _range.firstMatch(t);
  // Basta que una de las dos sea claramente una hora: "de 18 a 19:10".
  if (range != null && (range[2] != null || range[3] != null || range[8] != null || range[9] != null || range[10] != null)) {
    var end = _clockAt(range, 7, sure: true);
    final marked = range[9] ?? range[10] ?? range[11] ?? range[12];
    var start = _clockAt(range, 1, sure: true);
    if (start != null && end != null) {
      // "de 7 a 8 pm": la primera es de la misma mitad del día.
      if (marked != null && range[3] == null && range[4] == null && end >= 12 * 60 && start + 12 * 60 < end) start += 12 * 60;
      if (end <= start) end += 24 * 60;
      if (end - start <= 5 * 60) return SessionTime(minutes: end - start, start: start, end: end);
    }
  }
  final ended = _ends.firstMatch(t);
  final end = ended == null ? null : _clockAt(ended, 1);
  final started = _starts.allMatches(t).where((m) => ended == null || m.start < ended.start || m.start >= ended.end).firstOrNull;
  return SessionTime(minutes: _duration(t), start: end != null || started == null ? null : _clockAt(started, 1), end: end);
}

int? _duration(String text) {
  int? best;
  // Comas y puntos separan ideas, salvo dentro de un número.
  for (final part in text.split(RegExp(r'[;\n()]|[,.:](?!\d)'))) {
    if (_partial.hasMatch(part)) continue;
    var rest = part;
    var minutes = 0.0;
    for (final (pattern, read) in _durations) {
      final m = pattern.firstMatch(rest);
      if (m == null) continue;
      minutes = read(m);
      rest = rest.replaceRange(m.start, m.end, ' ');
      break;
    }
    if (minutes < 10 || minutes > 300) continue;
    final whole = _whole.hasMatch(part);
    if (!whole && _sets.hasMatch(part)) continue;
    // Una de menos de 25 minutos puede ser de un ejercicio: tiene que venir sola.
    if (!whole && minutes < 25 && rest.replaceAll(_filler, ' ').trim().isNotEmpty) continue;
    if (whole) return minutes.round();
    if (best == null || minutes > best) best = minutes.round();
  }
  return best;
}
