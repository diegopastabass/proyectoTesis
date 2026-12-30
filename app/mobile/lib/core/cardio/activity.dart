/// Actividades de cardio: running, ciclismo y trekking grabadas con el GPS, y cualquier
/// deporte anotado a mano (R26.6).
library;

import 'dart:math' as math;

import '../../l10n/l10n.dart';
import '../common/date.dart';
import '../common/numbers.dart';
import 'efforts.dart';
import 'fueling.dart';
import 'geo.dart';
import 'route_plan.dart';
import 'track.dart';

enum Discipline {
  running,
  cycling,
  trekking,

  /// Un deporte sin ruta, anotado a mano (ver [OtherSport]).
  other;

  /// Las que se graban con el GPS.
  static const routes = [running, cycling, trekking];

  String get label => l10n.terms.discipline(this);

  static Discipline from(Object? name) => Discipline.values.where((d) => d.name == name).firstOrNull ?? Discipline.running;
}

/// Deportes que se anotan a mano, con su gasto (MET) en un esfuerzo moderado y en uno alto
/// según el compendio de actividades físicas de adultos de 2024 (Herrmann et al.). Padel no
/// aparece ahí: usa el de paddleball y racquetball, los más parecidos.
enum OtherSport {
  elliptical(5.0, 9.0),
  rowing(5.0, 7.5),
  stairs(6.8, 9.3),
  swimming(5.8, 9.8),
  football(7.0, 9.5),
  basketball(6.0, 8.0),
  volleyball(3.0, 6.0),
  tennis(6.0, 8.0),
  padel(6.0, 10.0),
  dance(4.8, 8.0),
  martialArts(5.3, 10.3),
  jumpRope(8.3, 12.3),
  walking(3.8, 5.5),
  another(5.0, 8.0);

  const OtherSport(this.moderate, this.vigorous);

  final double moderate;
  final double vigorous;

  String get label => l10n.terms.sport(this);

  static OtherSport? tryParse(Object? name) => OtherSport.values.where((s) => s.name == name).firstOrNull;
}

/// Tipo de vuelta: marcada a mano, por distancia, o un paso de los intervalos.
enum LapKind { manual, distance, warmup, work, rest, cooldown }

/// Una vuelta o un paso de los intervalos (R26.2): lo recorrido y el tiempo activo.
class Lap {
  const Lap({required this.kind, required this.distanceM, required this.seconds, this.gainM = 0});

  factory Lap.fromMap(Map<dynamic, dynamic> m) => Lap(
        kind: LapKind.values.where((k) => k.name == m['k']).firstOrNull ?? LapKind.manual,
        distanceM: (m['m'] as num?)?.toDouble() ?? 0,
        seconds: (m['s'] as num?)?.toInt() ?? 0,
        gainM: (m['g'] as num?)?.toDouble() ?? 0,
      );

  final LapKind kind;
  final double distanceM;
  final int seconds;
  final double gainM;

  double get paceSPerKm => distanceM > 0 ? seconds / distanceM * 1000 : 0;

  Map<String, dynamic> toMap() => {'k': kind.name, 'm': round1(distanceM), 's': seconds, if (gainM >= 0.5) 'g': round1(gainM)};
}

class CardioStats {
  const CardioStats({
    this.distanceM = 0,
    this.durationS = 0,
    this.movingS = 0,
    this.gainM = 0,
    this.lossM = 0,
    this.maxAltM,
    this.minAltM,
    this.maxSpeedMs = 0,
  });

  factory CardioStats.fromMap(Object? data) {
    final m = data is Map ? data : const {};
    double v(String k) => (m[k] as num?)?.toDouble() ?? 0;
    return CardioStats(
      distanceM: v('distanceM'),
      durationS: v('durationS'),
      movingS: v('movingS'),
      gainM: v('gainM'),
      lossM: v('lossM'),
      maxAltM: (m['maxAltM'] as num?)?.toDouble(),
      minAltM: (m['minAltM'] as num?)?.toDouble(),
      maxSpeedMs: v('maxSpeedMs'),
    );
  }

  factory CardioStats.from(TrackAccumulator a, {required double durationS}) => CardioStats(
        distanceM: a.distanceM,
        durationS: durationS,
        movingS: math.min(a.movingS, durationS),
        gainM: a.gainM,
        lossM: a.lossM,
        maxAltM: a.maxAltM,
        minAltM: a.minAltM,
        maxSpeedMs: a.maxSpeedMs,
      );

  final double distanceM;

  /// Tiempo total sin las pausas manuales.
  final double durationS;

  /// Tiempo en movimiento (sin las detenciones).
  final double movingS;
  final double gainM;
  final double lossM;
  final double? maxAltM;
  final double? minAltM;
  final double maxSpeedMs;

  /// Velocidad media en movimiento (m/s).
  double get avgSpeedMs => movingS > 0 ? distanceM / movingS : 0;

  /// Ritmo medio en movimiento (segundos por kilómetro).
  double get paceSPerKm => distanceM > 0 ? movingS / distanceM * 1000 : 0;

  /// Velocidad de ascenso (metros por hora en movimiento).
  double get ascentRateMh => movingS > 0 ? gainM / movingS * 3600 : 0;

  Map<String, dynamic> toMap() => {
        'distanceM': round1(distanceM),
        'durationS': durationS.round(),
        'movingS': movingS.round(),
        'gainM': round1(gainM),
        'lossM': round1(lossM),
        'maxAltM': maxAltM == null ? null : round1(maxAltM!),
        'minAltM': minAltM == null ? null : round1(minAltM!),
        'maxSpeedMs': round2(maxSpeedMs),
      };
}

/// Estado del respaldo en la nube (solo existe en el teléfono).
enum SyncState { pending, synced }

/// Resumen de una actividad: lo que se ve en el historial. La ruta completa va aparte ([CardioTrack]).
class CardioActivity {
  const CardioActivity({
    required this.id,
    required this.discipline,
    required this.title,
    this.description = '',
    required this.startedAt,
    required this.finishedAt,
    required this.stats,
    this.preview = '',
    required this.updatedAt,
    this.syncState = SyncState.pending,
    this.rpe,
    this.fueling,
    this.manual = false,
    this.sport,
    this.efforts,
    this.laps = const [],
    this.gearId,
  });

  factory CardioActivity.fromMap(String id, Map<String, dynamic> m) => CardioActivity(
        id: id,
        discipline: Discipline.from(m['discipline']),
        title: m['title'] as String? ?? '',
        description: m['description'] as String? ?? '',
        startedAt: (m['startedAt'] as num?)?.toInt() ?? 0,
        finishedAt: (m['finishedAt'] as num?)?.toInt() ?? 0,
        stats: CardioStats.fromMap(m['stats']),
        preview: m['preview'] as String? ?? '',
        updatedAt: (m['updatedAt'] as num?)?.toInt() ?? 0,
        syncState: m['syncState'] == SyncState.synced.name ? SyncState.synced : SyncState.pending,
        rpe: (m['rpe'] as num?)?.toInt(),
        fueling: m['fueling'] is Map ? FuelRecord.fromMap(m['fueling']) : null,
        manual: m['manual'] == true,
        sport: OtherSport.tryParse(m['sport']),
        efforts: m['efforts'] is Map ? {for (final MapEntry(:key, :value) in (m['efforts'] as Map).entries) ?int.tryParse('$key'): (value as num).toInt()} : null,
        laps: [for (final l in m['laps'] is List ? m['laps'] as List : const []) if (l is Map) Lap.fromMap(l)],
        gearId: m['gear'] as String?,
      );

  final String id;
  final Discipline discipline;
  final String title;
  final String description;

  /// Milisegundos desde epoch.
  final int startedAt;
  final int finishedAt;
  final CardioStats stats;

  /// Polilínea simplificada (codificada) para miniaturas.
  final String preview;

  /// Última modificación (ms): gana la más reciente entre el teléfono y la nube.
  final int updatedAt;
  final SyncState syncState;

  /// Esfuerzo percibido de la sesión (escala CR-10 de Foster, 1–10). null = no se indicó.
  final int? rpe;

  /// Alimentación en ruta (null si no se activó).
  final FuelRecord? fueling;

  /// Anotada a mano, sin ruta.
  final bool manual;

  /// Cuál, si la disciplina es [Discipline.other].
  final OtherSport? sport;

  /// Mejor tiempo (s) en cada distancia (m), ver `efforts.dart`. null = aún no se calcula.
  final Map<int, int>? efforts;
  final List<Lap> laps;

  /// Zapatillas o bicicleta usada (ver `gear.dart`).
  final String? gearId;

  /// "Running" o el deporte que se anotó.
  String get sportLabel => discipline == Discipline.other ? (sport ?? OtherSport.another).label : discipline.label;

  /// Día local en que empezó (YYYY-MM-DD).
  String get date => toDateKey(DateTime.fromMillisecondsSinceEpoch(startedAt));

  CardioActivity copyWith({
    Discipline? discipline,
    String? title,
    String? description,
    int? updatedAt,
    SyncState? syncState,
    int? rpe,
    FuelRecord? fueling,
    Map<int, int>? efforts,
    String? gearId,
    bool clearGear = false,
  }) =>
      CardioActivity(
        id: id,
        discipline: discipline ?? this.discipline,
        title: title ?? this.title,
        description: description ?? this.description,
        startedAt: startedAt,
        finishedAt: finishedAt,
        stats: stats,
        preview: preview,
        updatedAt: updatedAt ?? this.updatedAt,
        syncState: syncState ?? this.syncState,
        rpe: rpe ?? this.rpe,
        fueling: fueling ?? this.fueling,
        manual: manual,
        sport: sport,
        // Otra disciplina busca otras distancias.
        efforts: discipline != null && discipline != this.discipline ? efforts : (efforts ?? this.efforts),
        laps: laps,
        gearId: clearGear ? null : (gearId ?? this.gearId),
      );

  /// Campos guardados. `local` agrega el estado del respaldo (no se sube a la nube).
  Map<String, dynamic> toMap({bool local = false}) => {
        'discipline': discipline.name,
        'title': title,
        'description': description,
        'startedAt': startedAt,
        'finishedAt': finishedAt,
        'date': date,
        'stats': stats.toMap(),
        'preview': preview,
        'updatedAt': updatedAt,
        'rpe': ?rpe,
        'fueling': ?fueling?.toMap(),
        if (manual) 'manual': true,
        'sport': ?sport?.name,
        if (efforts != null) 'efforts': {for (final MapEntry(:key, :value) in efforts!.entries) '$key': value},
        if (laps.isNotEmpty) 'laps': [for (final l in laps) l.toMap()],
        'gear': ?gearId,
        if (local) 'syncState': syncState.name,
      };
}

/// Ruta completa: tramos separados por las pausas.
class CardioTrack {
  const CardioTrack(this.segments);

  factory CardioTrack.fromJson(Object? data) => CardioTrack([
        for (final seg in data is List ? data : const [])
          [for (final p in seg as List) TrackPoint.fromJson(p as List)],
      ]);

  final List<List<TrackPoint>> segments;

  Iterable<TrackPoint> get points => segments.expand((s) => s);

  List<List<dynamic>> toJson() => [for (final s in segments) [for (final p in s) p.toJson()]];
}

/// Puntos por documento de la nube (cada documento queda muy por debajo de 1 MB).
const trackChunkSize = 2000;

/// Ruta en documentos para Firestore: polilínea codificada, alturas (0,1 m) y
/// segundos desde el inicio. Un tramo largo se reparte en varios documentos.
List<Map<String, dynamic>> trackToChunks(CardioTrack track, int startedAt) {
  final chunks = <Map<String, dynamic>>[];
  for (var s = 0; s < track.segments.length; s++) {
    final seg = track.segments[s];
    for (var i = 0; i < seg.length; i += trackChunkSize) {
      final part = seg.sublist(i, math.min(seg.length, i + trackChunkSize));
      chunks.add({
        'segment': s,
        'polyline': encodePolyline([for (final p in part) p.latLng]),
        'alts': [for (final p in part) p.alt == null ? null : round1(p.alt!)],
        'times': [for (final p in part) ((p.t - startedAt) / 1000).round()],
      });
    }
  }
  return chunks;
}

CardioTrack trackFromChunks(List<Map<String, dynamic>> chunks, int startedAt) {
  final segments = <int, List<TrackPoint>>{};
  for (final c in chunks) {
    final coords = decodePolyline(c['polyline'] as String? ?? '');
    final alts = c['alts'] as List? ?? const [];
    final times = c['times'] as List? ?? const [];
    final seg = segments.putIfAbsent((c['segment'] as num?)?.toInt() ?? 0, () => []);
    for (var i = 0; i < coords.length; i++) {
      seg.add(TrackPoint(
        lat: coords[i].lat,
        lng: coords[i].lng,
        t: startedAt + ((i < times.length ? times[i] as num? : null) ?? 0).toInt() * 1000,
        alt: i < alts.length ? (alts[i] as num?)?.toDouble() : null,
      ));
    }
  }
  final keys = segments.keys.toList()..sort();
  return CardioTrack([for (final k in keys) segments[k]!]);
}

/// Final de una vuelta o de un paso dentro de la grabación: lo acumulado hasta ahí.
class LapMark {
  const LapMark({required this.kind, this.distanceM = 0, this.activeS = 0, this.gainM = 0});

  factory LapMark.fromMap(Map<dynamic, dynamic> m) {
    final l = Lap.fromMap(m);
    return LapMark(kind: l.kind, distanceM: l.distanceM, activeS: l.seconds, gainM: l.gainM);
  }

  final LapKind kind;
  final double distanceM;
  final int activeS;
  final double gainM;

  /// La vuelta que termina aquí y empezó en `from`.
  Lap since(LapMark? from) => Lap(
        kind: kind,
        distanceM: distanceM - (from?.distanceM ?? 0),
        seconds: activeS - (from?.activeS ?? 0),
        gainM: gainM - (from?.gainM ?? 0),
      );

  Map<String, dynamic> toMap() => Lap(kind: kind, distanceM: distanceM, seconds: activeS, gainM: gainM).toMap();
}

/// Grabación en curso. Es mutable: recibe un punto por segundo y no conviene
/// copiar la ruta completa cada vez.
class Recording {
  Recording({required this.id, required this.discipline, required this.startedAt});

  factory Recording.fromJson(Map<String, dynamic> j) {
    final r = Recording(id: j['id'] as String, discipline: Discipline.from(j['discipline']), startedAt: (j['startedAt'] as num).toInt())
      ..pausedMs = (j['pausedMs'] as num?)?.toInt() ?? 0
      ..pausedAt = (j['pausedAt'] as num?)?.toInt()
      ..autoPaused = j['autoPaused'] == true
      ..plan = RoutePlan.tryParse(j['plan'])
      ..planFrom = (j['planFrom'] as num?)?.toInt() ?? 0
      ..goalDone = j['goalDone'] == true
      ..fuel = j['fuel'] is Map ? FuelSession.fromJson(j['fuel']) : null;
    r.marks.addAll([for (final m in j['marks'] is List ? j['marks'] as List : const []) if (m is Map) LapMark.fromMap(m)]);
    r.segments
      ..clear()
      ..addAll(CardioTrack.fromJson(j['segments']).segments);
    if (r.segments.isEmpty) r.segments.add([]);
    final replayed = TrackAccumulator.replay(r.segments);
    r._acc = replayed;
    return r;
  }

  final String id;
  Discipline discipline;
  final int startedAt;
  final segments = <List<TrackPoint>>[[]];
  int pausedMs = 0;
  int? pausedAt;

  /// La pausa la puso la app al ver que la persona se detuvo: se reanuda sola.
  bool autoPaused = false;

  /// Meta o intervalos (null = grabar sin más).
  RoutePlan? plan;

  /// Marcas que había al partir los intervalos: se pueden activar con la salida empezada.
  int planFrom = 0;

  /// La meta de distancia o de tiempo ya se cumplió (y se avisó).
  bool goalDone = false;

  /// Vueltas y pasos ya cerrados.
  final marks = <LapMark>[];

  /// Alimentación en ruta (null si no se activó).
  FuelSession? fuel;
  TrackAccumulator _acc = TrackAccumulator();

  TrackAccumulator get metrics => _acc;
  bool get paused => pausedAt != null;
  TrackPoint? get lastPoint => _acc.last ?? segments.expand((s) => s).lastOrNull;

  /// Agrega un punto del GPS; false si se descartó (pausa o punto malo).
  bool add(TrackPoint p) {
    if (paused || !acceptPoint(_acc.last, p)) return false;
    segments.last.add(p);
    _acc.add(p);
    return true;
  }

  /// Pausa desde `at`. La automática se pone hacia atrás, en el momento en que se detuvo.
  void pause(int at, {bool auto = false}) {
    if (pausedAt != null) {
      // Pausar a mano una pausa automática: ya no se reanuda sola.
      if (!auto) autoPaused = false;
      return;
    }
    pausedAt = math.max(at, startedAt + pausedMs);
    autoPaused = auto;
  }

  void resume(int now) {
    final at = pausedAt;
    if (at == null) return;
    pausedMs += math.max(0, now - at);
    pausedAt = null;
    autoPaused = false;
    breakSegment();
  }

  // --- Vueltas e intervalos ---

  /// Paso de los intervalos en curso; null si no hay o ya terminaron.
  PlanStep? get step => plan?.kind == GoalKind.intervals ? plan!.steps.elementAtOrNull(marks.length - planFrom) : null;

  /// El paso que sigue; null si este es el último.
  PlanStep? get nextStep => plan?.kind == GoalKind.intervals ? plan!.steps.elementAtOrNull(marks.length - planFrom + 1) : null;

  /// Pone, cambia o quita la meta. Los intervalos parten desde aquí: lo anterior queda como una vuelta.
  void setPlan(RoutePlan? p, int now) {
    final open = sinceMark(now);
    if (p?.kind == GoalKind.intervals && (open.meters >= 20 || open.seconds >= 10)) mark(now);
    plan = p;
    planFrom = marks.length;
    goalDone = false;
  }

  /// Metros y segundos desde que empezó la vuelta o el paso en curso.
  ({double meters, int seconds}) sinceMark(int now) =>
      (meters: math.max(0, _acc.distanceM - (marks.lastOrNull?.distanceM ?? 0)), seconds: math.max(0, activeMs(now) ~/ 1000 - (marks.lastOrNull?.activeS ?? 0)));

  /// Lo que falta del paso en curso, en metros o en segundos.
  double stepLeft(int now) {
    final s = step;
    if (s == null) return 0;
    final done = sinceMark(now);
    return math.max(0, s.target.meters != null ? s.target.meters! - done.meters : (s.target.seconds! - done.seconds).toDouble());
  }

  /// Cierra la vuelta o el paso en curso. `meters` y `seconds` fijan el final exacto de un paso.
  Lap mark(int now, {double? meters, int? seconds}) {
    final from = marks.lastOrNull;
    final m = LapMark(
      kind: step?.kind ?? LapKind.manual,
      distanceM: meters == null ? _acc.distanceM : (from?.distanceM ?? 0) + meters,
      activeS: seconds == null ? activeMs(now) ~/ 1000 : (from?.activeS ?? 0) + seconds,
      gainM: _acc.gainM,
    );
    marks.add(m);
    return m.since(from);
  }

  /// Vueltas cerradas y, si hay alguna, la que quedó abierta al terminar.
  List<Lap> laps(int now) {
    if (marks.isEmpty) return const [];
    final open = sinceMark(now);
    return [
      for (final (i, m) in marks.indexed) m.since(i == 0 ? null : marks[i - 1]),
      if (open.meters >= 20 || open.seconds >= 10)
        LapMark(kind: step?.kind ?? LapKind.manual, distanceM: _acc.distanceM, activeS: activeMs(now) ~/ 1000, gainM: _acc.gainM).since(marks.last),
    ];
  }

  /// Empieza un tramo nuevo: lo recorrido sin GPS (pausa o app cerrada) no suma distancia.
  void breakSegment() {
    if (segments.last.isNotEmpty) segments.add([]);
    _acc.startSegment();
  }

  /// Milisegundos de grabación sin contar las pausas.
  int activeMs(int now) => math.max(0, (pausedAt ?? now) - startedAt - pausedMs);

  CardioStats stats(int now) => CardioStats.from(_acc, durationS: activeMs(now) / 1000);

  Map<String, dynamic> toJson() => {
        'id': id,
        'discipline': discipline.name,
        'startedAt': startedAt,
        'pausedMs': pausedMs,
        'pausedAt': pausedAt,
        'segments': CardioTrack(segments).toJson(),
        if (autoPaused) 'autoPaused': true,
        'plan': ?plan?.toMap(),
        if (planFrom > 0) 'planFrom': planFrom,
        if (goalDone) 'goalDone': true,
        if (marks.isNotEmpty) 'marks': [for (final m in marks) m.toMap()],
        'fuel': ?fuel?.toJson(),
      };
}

final _random = math.Random();

/// Id único y ordenable por fecha.
String newActivityId(int now) => '${now.toRadixString(36)}${_random.nextInt(1 << 30).toRadixString(36)}';

/// Parte del día en que empezó algo.
enum DayPart {
  morning,
  afternoon,
  night;

  static DayPart at(int hour) => hour < 5 || hour >= 20 ? night : (hour < 12 ? morning : afternoon);
}

/// "Carrera de la mañana", "Ruta en bici de la tarde"…
String defaultTitle(Discipline d, int startedAt) => l10n.terms.activityTitle(d, DayPart.at(DateTime.fromMillisecondsSinceEpoch(startedAt).hour));

/// Actividad lista para guardar a partir de la grabación terminada.
({CardioActivity activity, CardioTrack track}) finishRecording(Recording r,
    {required int now, String? title, String description = '', int? rpe, FuelRecord? fueling, String? gearId}) {
  final end = r.pausedAt ?? now;
  final segments = [for (final s in r.segments) if (s.isNotEmpty) s];
  final acc = TrackAccumulator.replay(segments);
  final all = [for (final s in segments) for (final p in s) p.latLng];
  final track = CardioTrack(segments);
  return (
    activity: CardioActivity(
      id: r.id,
      discipline: r.discipline,
      title: (title ?? '').trim().isEmpty ? defaultTitle(r.discipline, r.startedAt) : title!.trim(),
      description: description.trim(),
      startedAt: r.startedAt,
      finishedAt: end,
      stats: CardioStats.from(acc, durationS: r.activeMs(now) / 1000),
      preview: encodePolyline(simplifyTo(all, 200)),
      updatedAt: now,
      rpe: rpe,
      fueling: fueling,
      efforts: bestEfforts(r.discipline, track),
      laps: r.laps(now),
      gearId: gearId,
    ),
    track: track,
  );
}

/// Parciales de una ruta guardada: por kilómetro o cada `every` metros.
List<Split> splitsOf(CardioTrack track, {double every = 1000}) => TrackAccumulator.replay(track.segments, splitM: every).splitsWithRemainder();

/// Perfil de altura: (distancia en km, altura en m), muestreado a ~`samples` puntos.
List<(double km, double alt)> elevationProfile(CardioTrack track, {int samples = 120}) {
  final out = <(double, double)>[];
  var dist = 0.0;
  TrackPoint? last;
  final total = track.points.length;
  final every = math.max(1, total ~/ samples);
  var i = 0;
  for (final seg in track.segments) {
    last = null;
    for (final p in seg) {
      if (last != null) dist += haversine(last.lat, last.lng, p.lat, p.lng);
      if (p.alt != null && (i % every == 0 || i == total - 1)) out.add((dist / 1000, p.alt!));
      last = p;
      i++;
    }
  }
  return out;
}

/// MET (Compendium of Physical Activities) según la velocidad media en km/h.
double metFor(Discipline d, double kmh) {
  List<(double, double)> table;
  switch (d) {
    case Discipline.running:
      // Trote lento a carrera rápida (2011 y 2024 Adult Compendium).
      table = const [(6.4, 6.0), (8.0, 8.3), (9.7, 9.8), (10.8, 10.5), (11.3, 11.0), (12.1, 11.5), (12.9, 11.8), (14.5, 12.8), (16.1, 14.5), (17.7, 16.0), (19.3, 19.0)];
    case Discipline.cycling:
      table = const [(14.0, 4.0), (17.5, 6.8), (20.5, 8.0), (24.0, 10.0), (28.0, 12.0), (32.0, 15.8)];
    case Discipline.trekking:
      // Excursión normal por cerros a campo traviesa.
      table = const [(3.0, 5.3), (5.0, 6.0), (6.5, 7.8)];
    case Discipline.other:
      return OtherSport.another.moderate;
  }
  if (kmh <= table.first.$1) return table.first.$2;
  for (var i = 1; i < table.length; i++) {
    final (x0, y0) = table[i - 1];
    final (x1, y1) = table[i];
    if (kmh <= x1) return y0 + (y1 - y0) * (kmh - x0) / (x1 - x0);
  }
  return table.last.$2;
}

/// MET de una sesión sin distancia, por el esfuerzo que se indicó: 4 o menos es moderado y 8 o
/// más, alto. Running a 8 y 12 km/h; bicicleta fija a 90–100 y 151–199 watts; cerro (2024).
double metByEffort(Discipline d, OtherSport? sport, int? rpe) {
  final (low, high) = switch (d) {
    Discipline.running => (8.3, 11.5),
    Discipline.cycling => (6.0, 10.3),
    Discipline.trekking => (5.3, 7.8),
    Discipline.other => ((sport ?? OtherSport.another).moderate, (sport ?? OtherSport.another).vigorous),
  };
  return low + (high - low) * (((rpe ?? 5) - 4) / 4).clamp(0.0, 1.0);
}

/// MET de una actividad guardada: por su velocidad o, sin distancia, por el esfuerzo.
double activityMet(CardioActivity a) =>
    a.discipline == Discipline.other || a.stats.distanceM <= 0 ? metByEffort(a.discipline, a.sport, a.rpe) : metFor(a.discipline, a.stats.avgSpeedMs * 3.6);

/// Calorías de una actividad guardada; null sin peso.
int? activityKcal(CardioActivity a, double? kg) =>
    kg == null || kg <= 0 || a.stats.movingS <= 0 ? null : jsRound(activityMet(a) * kg * a.stats.movingS / 3600);

/// Lo que sube la meta del día: el gasto sobre el reposo, que ya está contado.
int? activityNetKcal(CardioActivity a, double? kg) =>
    kg == null || kg <= 0 || a.stats.movingS <= 0 ? null : jsRound((activityMet(a) - 1) * kg * a.stats.movingS / 3600);

/// Una sesión anotada a mano. Si la distancia es una de las conocidas (una carrera de 10 km sin
/// el teléfono), su tiempo también vale como marca.
CardioActivity manualActivity({
  String? id,
  required Discipline discipline,
  OtherSport? sport,
  required int startedAt,
  required int seconds,
  double km = 0,
  double gainM = 0,
  required int rpe,
  String title = '',
  String description = '',
  String? gearId,
  required int now,
}) {
  return CardioActivity(
    id: id ?? newActivityId(now),
    discipline: discipline,
    sport: discipline == Discipline.other ? (sport ?? OtherSport.another) : null,
    title: title.trim().isEmpty ? (discipline == Discipline.other ? (sport ?? OtherSport.another).label : defaultTitle(discipline, startedAt)) : title.trim(),
    description: description.trim(),
    startedAt: startedAt,
    finishedAt: startedAt + seconds * 1000,
    stats: CardioStats(distanceM: km * 1000, durationS: seconds.toDouble(), movingS: seconds.toDouble(), gainM: gainM),
    updatedAt: now,
    rpe: rpe,
    manual: true,
    efforts: {
      for (final m in effortDistances[discipline] ?? const <int>[])
        if ((km * 1000 - m).abs() <= m * 0.01) m: (seconds * m / (km * 1000)).round(),
    },
    gearId: gearId,
  );
}

/// Calorías estimadas: MET × peso × horas en movimiento. null sin peso.
int? estimateKcal(Discipline d, CardioStats s, double? kg) {
  if (kg == null || kg <= 0 || s.movingS <= 0) return null;
  return jsRound(metFor(d, s.avgSpeedMs * 3.6) * kg * s.movingS / 3600);
}

/// Gasto neto de la actividad: (MET − 1) × peso × horas. Se resta el reposo, que
/// ya está contado en el gasto diario. Es lo que se suma a la meta del día.
int? estimateNetKcal(Discipline d, CardioStats s, double? kg) {
  if (kg == null || kg <= 0 || s.movingS <= 0) return null;
  return jsRound((metFor(d, s.avgSpeedMs * 3.6) - 1) * kg * s.movingS / 3600);
}
