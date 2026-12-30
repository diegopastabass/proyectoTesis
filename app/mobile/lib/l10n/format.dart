/// Números, fechas y duraciones en cada idioma (R33.2). Sin paquetes de locale: las
/// fechas de la app son pocas y así `core/` también las usa.
library;

/// El iPhone usa el reloj de 24 horas. En español las horas se escriben siempre así; en
/// inglés depende de esto. La deja puesta `useLanguage`.
bool use24Hours = false;

class FormatTexts {
  const FormatTexts();

  String get decimal => ',';
  String get thousands => '.';

  /// Dígitos desde los que se separan los miles: en español, 1200 y 12.500.
  int get groupFrom => 5;

  /// 1 = lunes, en la posición 0.
  List<String> get weekdays => const ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];
  List<String> get weekdaysShort => const ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];
  List<String> get weekdayInitials => const ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
  List<String> get monthsShort => const ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sept', 'oct', 'nov', 'dic'];
  List<String> get months =>
      const ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];

  /// "27 oct".
  String shortDate(DateTime d) => '${d.day} ${monthsShort[d.month - 1]}';

  /// "lun, 27 oct".
  String weekdayDate(DateTime d) => '${weekdaysShort[d.weekday - 1]}, ${shortDate(d)}';

  /// "lun, 27 oct 2026".
  String weekdayDateYear(DateTime d) => '${weekdayDate(d)} ${d.year}';

  /// "lunes, 27 de octubre".
  String longDate(DateTime d) => '${weekdays[d.weekday - 1]}, ${d.day} de ${months[d.month - 1]}';

  /// "27 de octubre de 2026".
  String fullDate(DateTime d) => '${d.day} de ${months[d.month - 1]} de ${d.year}';

  /// Dentro de una frase: "el 5 de junio".
  String onDate(DateTime d, {bool withYear = false}) => 'el ${d.day} de ${months[d.month - 1]}${withYear ? ' de ${d.year}' : ''}';

  /// "octubre de 2026".
  String monthYear(DateTime d) => '${months[d.month - 1]} de ${d.year}';

  /// "lun 27".
  String weekdayDay(DateTime d) => '${weekdaysShort[d.weekday - 1]} ${d.day}';

  /// "el lunes", dentro de una frase.
  String onWeekday(int weekday) => 'el ${weekdays[weekday - 1]}';


  /// Fecha del selector de días: "Hoy · lun, 27 oct".
  String todayDate(DateTime d) => 'Hoy · ${weekdayDate(d)}';

  /// Hora del día, en minutos desde medianoche: "18:05".
  String clock(int minutes) => '${minutes ~/ 60}:${(minutes % 60).toString().padLeft(2, '0')}';

  String get today => 'hoy';
  String get yesterday => 'ayer';
  String get tomorrow => 'mañana';
  String daysAgo(int n) => 'hace $n días';
  String weeksAgo(int n) => n == 1 ? 'hace 1 semana' : 'hace $n semanas';
  String monthsAgo(int n) => n == 1 ? 'hace 1 mes' : 'hace $n meses';

  /// Miles en los ejes: "12,5 mil".
  String thousandsShort(String n) => '$n mil';
  String millionsShort(String n) => '$n M';

  /// Une una lista: "hombros, core y glúteos".
  String list(List<String> items) => _join(items, 'y');
}

class FormatTextsEn implements FormatTexts {
  const FormatTextsEn();

  @override
  String get decimal => '.';
  @override
  String get thousands => ',';
  @override
  int get groupFrom => 4;

  @override
  List<String> get weekdays => const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  @override
  List<String> get weekdaysShort => const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  @override
  List<String> get weekdayInitials => const ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  @override
  List<String> get monthsShort => const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  @override
  List<String> get months =>
      const ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

  @override
  String shortDate(DateTime d) => '${monthsShort[d.month - 1]} ${d.day}';
  @override
  String weekdayDate(DateTime d) => '${weekdaysShort[d.weekday - 1]}, ${shortDate(d)}';
  @override
  String weekdayDateYear(DateTime d) => '${weekdayDate(d)}, ${d.year}';
  @override
  String longDate(DateTime d) => '${weekdays[d.weekday - 1]}, ${months[d.month - 1]} ${d.day}';
  @override
  String fullDate(DateTime d) => '${months[d.month - 1]} ${d.day}, ${d.year}';
  @override
  String onDate(DateTime d, {bool withYear = false}) => 'on ${months[d.month - 1]} ${d.day}${withYear ? ', ${d.year}' : ''}';
  @override
  String monthYear(DateTime d) => '${months[d.month - 1]} ${d.year}';
  @override
  String weekdayDay(DateTime d) => '${weekdaysShort[d.weekday - 1]} ${d.day}';
  @override
  String onWeekday(int weekday) => 'on ${weekdays[weekday - 1]}';
  @override
  String todayDate(DateTime d) => 'Today · ${weekdayDate(d)}';

  /// "6:05 PM", o "18:05" si el iPhone usa 24 horas.
  @override
  String clock(int minutes) {
    final h = minutes ~/ 60 % 24;
    final m = (minutes % 60).toString().padLeft(2, '0');
    return use24Hours ? '$h:$m' : '${h % 12 == 0 ? 12 : h % 12}:$m ${h < 12 ? 'AM' : 'PM'}';
  }

  @override
  String get today => 'today';
  @override
  String get yesterday => 'yesterday';
  @override
  String get tomorrow => 'tomorrow';
  @override
  String daysAgo(int n) => '$n days ago';
  @override
  String weeksAgo(int n) => n == 1 ? '1 week ago' : '$n weeks ago';
  @override
  String monthsAgo(int n) => n == 1 ? '1 month ago' : '$n months ago';

  @override
  String thousandsShort(String n) => '${n}k';
  @override
  String millionsShort(String n) => '${n}M';

  @override
  String list(List<String> items) => _join(items, 'and');
}

String _join(List<String> items, String and) => switch (items.length) {
      0 => '',
      1 => items.first,
      _ => '${items.sublist(0, items.length - 1).join(', ')} $and ${items.last}',
    };
