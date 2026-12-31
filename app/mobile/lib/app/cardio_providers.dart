/// Estado del módulo de cardio: grabación en curso, actividades guardadas en el
/// teléfono y su respaldo en la nube.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/activity/models.dart';
import '../core/cardio/activity.dart';
import '../core/cardio/coach.dart';
import '../core/cardio/efforts.dart';
import '../core/cardio/fueling.dart';
import '../core/cardio/geo.dart';
import '../core/cardio/motion.dart';
import '../core/cardio/route_plan.dart';
import '../core/cardio/track.dart';
import '../core/common/normalize.dart';
import '../data/local/cardio_store.dart';
import '../data/local/route_photos.dart';
import '../l10n/l10n.dart';
import '../platform/capability.dart';
import '../platform/platform_providers.dart';
import '../platform/route_activity/route_activity_service.dart';
import 'language.dart';
import 'providers.dart';

/// Crea el almacenamiento local de cada usuario. En main.dart se reemplaza por
/// archivos; por defecto (modo demostración y pruebas) vive en memoria.
final cardioStoreFactoryProvider = Provider<CardioLocalStore Function(String uid)>((ref) {
  final stores = <String, CardioLocalStore>{};
  return (uid) => stores.putIfAbsent(uid, MemoryCardioLocalStore.new);
});

final cardioStoreProvider = Provider<CardioLocalStore?>((ref) {
  final uid = ref.watch(sessionUserProvider)?.uid;
  return uid == null ? null : ref.watch(cardioStoreFactoryProvider)(uid);
});

/// Crea el almacén de fotos de las rutas de cada usuario (en main.dart, archivos).
final routePhotoStoreFactoryProvider = Provider<RoutePhotoStore Function(String uid)>((ref) {
  final stores = <String, RoutePhotoStore>{};
  return (uid) => stores.putIfAbsent(uid, MemoryRoutePhotoStore.new);
});

final routePhotoStoreProvider = Provider<RoutePhotoStore?>((ref) {
  final uid = ref.watch(sessionUserProvider)?.uid;
  return uid == null ? null : ref.watch(routePhotoStoreFactoryProvider)(uid);
});

/// Hora con que se graba (las pruebas la adelantan).
final recordingClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Muestra el mapa de fondo (teselas de OpenStreetMap). Las pruebas lo apagan para no usar red.
final mapTilesProvider = Provider<bool>((ref) => true);

/// Actividades guardadas en el teléfono, de la más reciente a la más antigua.
/// Cada cambio se guarda primero aquí y después se respalda en la nube.
class CardioActivitiesController extends AsyncNotifier<List<CardioActivity>> {
  bool _syncing = false;
  bool _again = false;

  CardioLocalStore? get _store => ref.read(cardioStoreProvider);

  @override
  Future<List<CardioActivity>> build() async {
    final store = ref.watch(cardioStoreProvider);
    if (store == null) return const [];
    final lifecycle = AppLifecycleListener(onResume: () => unawaited(sync()));
    ref.onDispose(lifecycle.dispose);
    final list = await store.activities();
    Future.microtask(() async {
      await sync();
      await _fillEfforts();
    });
    return list;
  }

  /// Mejores tiempos de las rutas que no los tienen: las guardadas antes de que la app los
  /// calculara y las que cambiaron de disciplina. Se sacan de la ruta, así que cada teléfono los
  /// calcula y no hay nada que respaldar.
  Future<void> _fillEfforts() async {
    try {
      final store = ref.mounted ? _store : null;
      if (store == null) return;
      final found = <String, ({Discipline discipline, Map<int, int> efforts})>{};
      for (final a in await store.activities()) {
        if (a.efforts != null || a.manual) continue;
        final track = await store.track(a.id);
        if (track != null) found[a.id] = (discipline: a.discipline, efforts: bestEfforts(a.discipline, track));
      }
      if (found.isEmpty) return;
      // Si cambió de disciplina mientras se calculaba, esos tiempos ya no le sirven.
      await store.update(found.keys, (a) => a.discipline == found[a.id]!.discipline ? a.copyWith(efforts: found[a.id]!.efforts) : a);
      await _reload();
    } on Object catch (e) {
      debugPrint('Mejores tiempos: $e');
    }
  }

  Future<void> _reload() async {
    // El respaldo puede terminar con la app ya cerrada.
    final store = ref.mounted ? _store : null;
    if (store == null) return;
    // Si la primera lectura aún no termina, su lista (anterior a este cambio) no debe quedar encima.
    if (state.isLoading) await future;
    final list = await store.activities();
    if (ref.mounted) state = AsyncData(list);
  }

  Future<CardioTrack?> track(String id) async => _store?.track(id);

  /// Sin ruta si se anotó a mano.
  Future<void> add(CardioActivity activity, [CardioTrack? track]) async {
    await _store?.put(activity.copyWith(syncState: SyncState.pending), track);
    await _reload();
    unawaited(sync());
  }

  /// Cambia título, descripción, disciplina, esfuerzo o equipo.
  Future<void> edit(CardioActivity activity) async {
    await _store?.put(activity.copyWith(updatedAt: DateTime.now().millisecondsSinceEpoch, syncState: SyncState.pending));
    if (activity.efforts == null) await _fillEfforts();
    await _reload();
    unawaited(sync());
  }

  /// Quita un equipo borrado de las actividades que lo usaban.
  Future<void> clearGear(String gearId) async {
    final ids = [for (final a in await _store?.activities() ?? const <CardioActivity>[]) if (a.gearId == gearId) a.id];
    if (ids.isEmpty) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    await _store?.update(ids, (a) => a.copyWith(clearGear: true, updatedAt: now, syncState: SyncState.pending));
    await _reload();
    unawaited(sync());
  }

  Future<void> remove(String id) async {
    await _store?.remove(id);
    await ref.read(routePhotoStoreProvider)?.clear(id);
    await _reload();
    unawaited(sync());
  }

  /// Sube lo pendiente, borra en la nube lo borrado aquí y baja lo que falta
  /// (por ejemplo, en un teléfono nuevo). Sin internet, Firestore guarda las
  /// escrituras y las envía al reconectarse; mientras, quedan como pendientes.
  Future<void> sync() async {
    if (_syncing) {
      _again = true;
      return;
    }
    _syncing = true;
    try {
      do {
        _again = false;
        await _syncOnce();
      } while (_again);
    } on Object catch (e) {
      debugPrint('Respaldo de cardio pendiente: $e');
    } finally {
      _syncing = false;
    }
  }

  Future<void> _syncOnce() async {
    // La app puede cerrarse justo antes de que toque respaldar.
    if (!ref.mounted) return;
    final store = _store;
    final uid = ref.read(sessionUserProvider)?.uid;
    if (store == null || uid == null) return;
    final remote = ref.read(backendProvider).cardio;

    for (final id in await store.deleted()) {
      await remote.deleteActivity(uid, id);
      await store.clearDeleted(id);
    }
    for (final a in await store.activities()) {
      if (a.syncState == SyncState.synced) continue;
      await remote.saveActivity(uid, a, await store.track(a.id));
      // Si se editó mientras subía, queda pendiente para la próxima vuelta.
      final current = (await store.activities()).where((x) => x.id == a.id).firstOrNull;
      if (current != null && current.updatedAt == a.updatedAt) await store.put(current.copyWith(syncState: SyncState.synced));
    }
    await _reload();

    final local = {for (final a in await store.activities()) a.id: a};
    final deleted = await store.deleted();
    for (final MapEntry(key: id, value: updatedAt) in (await remote.index(uid)).entries) {
      final mine = local[id];
      if (deleted.contains(id) || (mine != null && (mine.syncState == SyncState.pending || mine.updatedAt >= updatedAt))) continue;
      final loaded = await remote.loadActivity(uid, id);
      if (loaded != null) await store.put(loaded.activity.copyWith(syncState: SyncState.synced), mine == null ? loaded.track : null);
    }
    await _reload();
  }
}

final cardioActivitiesProvider = AsyncNotifierProvider<CardioActivitiesController, List<CardioActivity>>(CardioActivitiesController.new);

/// Si la app está en primer plano. `inactive` cuenta como visible (Centro de
/// control, una llamada entrante): dura poco y la pantalla sigue a la vista.
class AppForegroundController extends Notifier<bool> {
  @override
  bool build() {
    final listener = AppLifecycleListener(onStateChange: (s) => state = _visible(s));
    ref.onDispose(listener.dispose);
    return _visible(WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed);
  }

  static bool _visible(AppLifecycleState s) => s == AppLifecycleState.resumed || s == AppLifecycleState.inactive;
}

final appForegroundProvider = NotifierProvider<AppForegroundController, bool>(AppForegroundController.new);

/// Última posición del GPS mientras se mira la pantalla de inicio de cardio:
/// así el GPS ya tiene señal cuando se toca "Iniciar". Se apaga al salir de la
/// app aunque la pantalla siga abierta (solo la grabación usa el GPS de fondo).
///
/// Usa la misma configuración que la grabación: el GPS de iOS (geolocator) es un
/// único stream compartido y quien se suscribe después recibe el ya abierto, con
/// la configuración del primero. Si el calentamiento lo abriera sin permiso de
/// segundo plano, la grabación que empieza encima dejaría de recibir puntos con
/// la pantalla bloqueada. Al salir de la app el calentamiento se desuscribe, así
/// que el GPS de fondo solo sigue mientras se graba.
final gpsWarmupProvider = StreamProvider.autoDispose<GeoPoint>((ref) async* {
  if (!ref.watch(appForegroundProvider)) return;
  final status = await ref.watch(locationStatusProvider.future);
  if (!status.usable) return;
  yield* ref.watch(locationServiceProvider).track(distanceFilterMeters: 0, background: true);
});

/// Metros entre los puntos que se guardan. El GPS entrega uno por segundo: los demás solo
/// sirven para saber si la persona se detuvo (ver [MotionDetector]).
const recordingDistanceFilter = 3.0;

/// Grabación en curso y última posición recibida. `version` cambia con cada punto.
class RecordingSnapshot {
  const RecordingSnapshot({required this.recording, required this.version, this.fix, this.tracking = false});

  final Recording recording;
  final int version;
  final GeoPoint? fix;

  /// El GPS está activo (falso al terminar, mientras se decide si guardar).
  final bool tracking;
}

TrackPoint _toPoint(GeoPoint g) => TrackPoint(
      lat: g.latitude,
      lng: g.longitude,
      t: g.at.millisecondsSinceEpoch,
      alt: g.altitude,
      accuracy: g.accuracy,
      speed: g.speed,
    );

/// Graba la ruta. Escribe la grabación en el teléfono cada pocos segundos y en
/// cada pausa: si iOS cierra la app, al volver a abrirla la grabación sigue.
///
/// Con la alimentación en ruta, deja programados los avisos de comer (suenan
/// aunque iOS cierre la app) y los reprograma al pausar, al reanudar y con cada
/// respuesta. También mantiene la ruta en la pantalla bloqueada (Live Activity).
class RecordingController extends Notifier<RecordingSnapshot?> {
  StreamSubscription<GeoPoint>? _gps;
  StreamSubscription<FuelAction>? _liveActions;
  Timer? _persist;
  Timer? _second;
  int _version = 0;
  GeoPoint? _fix;
  RouteActivityState? _lastLive;
  final _motion = MotionDetector(Discipline.running);
  final _summaries = SummaryClock();

  /// Puntos que llegan durante una pausa automática: al volver a moverse, los del arranque
  /// entran a la ruta.
  final _held = <TrackPoint>[];

  static const _persistEvery = Duration(seconds: 10);

  /// La distancia en la pantalla bloqueada se actualiza de a 100 m.
  static const _liveDistanceStep = 100;

  @override
  RecordingSnapshot? build() {
    ref.onDispose(_stopGps);
    ref.onDispose(() => _liveActions?.cancel());
    final lifecycle = AppLifecycleListener(onResume: () => unawaited(_drainActions()));
    ref.onDispose(lifecycle.dispose);
    _liveActions = ref.read(routeActivityServiceProvider).actions.listen((a) => _applyFuel(a.kind, a.atMs));
    final store = ref.watch(cardioStoreProvider);
    if (store != null) unawaited(_restore(store));
    return null;
  }

  Future<void> _restore(CardioLocalStore store) async {
    final r = await store.readRecording();
    if (r == null || state != null) return;
    // Una pausa automática sigue atenta al GPS para reanudarse sola.
    final tracking = !r.paused || r.autoPaused;
    // Lo recorrido mientras la app estaba cerrada no tiene puntos: tramo nuevo.
    if (!r.paused) r.breakSegment();
    _emit(r, tracking: tracking);
    if (tracking) _listen();
    await _drainActions();
    _syncOutside();
  }

  Recording? get _r => state?.recording;

  int get _now => ref.read(recordingClockProvider)().millisecondsSinceEpoch;

  void _emit(Recording r, {bool? tracking}) {
    state = RecordingSnapshot(recording: r, version: ++_version, fix: _fix, tracking: tracking ?? state?.tracking ?? true);
    _updateLive();
  }

  void _listen() {
    _gps?.cancel();
    _motion.reset();
    _summaries.reset();
    _held.clear();
    _gps = ref.read(locationServiceProvider).track(distanceFilterMeters: 0, background: true).listen(_onPoint, onError: (Object e) => debugPrint('GPS: $e'));
    _second?.cancel();
    _second = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_step()) _emit(_r!);
    });
    _persist?.cancel();
    _persist = Timer.periodic(_persistEvery, (_) {
      unawaited(_save());
      unawaited(_drainActions());
    });
  }

  void _onPoint(GeoPoint g) {
    final r = _r;
    if (r == null) return;
    _fix = g;
    final p = _toPoint(g);
    _motion
      ..discipline = r.discipline
      ..add(p);
    if (r.autoPaused) {
      _held.add(p);
      if (_motion.movedAt case final at?) _autoResume(r, at);
    } else if (!r.paused) {
      _addPoint(r, p);
    }
    _step();
    _emit(r);
  }

  void _addPoint(Recording r, TrackPoint p) {
    final last = r.metrics.last;
    if (last != null && haversine(last.lat, last.lng, p.lat, p.lng) < recordingDistanceFilter) return;
    r.add(p);
  }

  /// Lo que cambia con el tiempo aunque no lleguen puntos: la pausa automática, los pasos de los
  /// intervalos, la meta y la voz. true si algo cambió.
  bool _step() {
    final r = _r;
    if (r == null || !(state?.tracking ?? false)) return false;
    final now = _now;
    if (!r.paused && ref.read(autoPauseProvider(r.discipline))) {
      if (_motion.stoppedAt(now) case final at?) {
        r.pause(at, auto: true);
        _held.clear();
        _say(l10n.route.sayPaused);
        unawaited(_save());
        _syncOutside();
        return true;
      }
    }
    final news = advancePlan(r, now);
    final prefs = ref.read(voicePrefsProvider);
    // Se consulta siempre, aunque la voz esté apagada, para llevar la cuenta.
    final summary = _summaries.due(prefs, r, now);
    if (news.isEmpty && !summary) return false;
    if (news.isNotEmpty) {
      HapticFeedback.heavyImpact();
      unawaited(_save());
    }
    // Si la app estuvo cerrada y pasaron varios pasos, solo importa el actual.
    _say([
      if (news.isNotEmpty) spokenNews(news.last, r, now),
      if (summary && prefs.enabled) spokenNews(const SummaryNews(), r, now),
    ].join(' '));
    return true;
  }

  void _autoResume(Recording r, int at) {
    r.resume(math.max(at, r.pausedAt ?? at));
    for (final p in _held) {
      if (p.t >= at) _addPoint(r, p);
    }
    _held.clear();
    _say(l10n.route.sayResumed);
    unawaited(_save());
    _syncOutside();
  }

  /// Lo dice en voz alta, si la voz está activada. La música baja mientras tanto y no se corta.
  void _say(String text) {
    if (text.isEmpty || !ref.read(voicePrefsProvider).enabled) return;
    unawaited(ref.read(deviceServiceProvider).speak(text, language: voiceLanguage(ref.read(languageProvider))).catchError((Object e) => debugPrint('Voz: $e')));
  }

  void _stopGps() {
    _gps?.cancel();
    _gps = null;
    _second?.cancel();
    _second = null;
    _persist?.cancel();
    _persist = null;
  }

  Future<void> _save() async => ref.read(cardioStoreProvider)?.writeRecording(_r);

  /// Empieza a grabar de inmediato; si es la primera vez, pide el permiso de ubicación.
  Future<CapabilityStatus> start(Discipline discipline, {FuelPlan? fuel, RoutePlan? plan}) async {
    if (state != null) return CapabilityStatus.granted;
    var status = await ref.read(locationStatusProvider.future);
    if (status == CapabilityStatus.notDetermined) {
      status = await ref.read(locationServiceProvider).requestAccess(background: true);
      ref.invalidate(locationStatusProvider);
    }
    if (!status.usable) return status;
    final now = _now;
    final r = Recording(id: newActivityId(now), discipline: discipline, startedAt: now)
      ..fuel = fuel == null ? null : FuelSession(plan: fuel)
      ..plan = plan;
    // Lo que quedó de una ruta anterior no corresponde a esta.
    await ref.read(notificationServiceProvider).drainFuelActions();
    await ref.read(routeActivityServiceProvider).drain();
    _emit(r, tracking: true);
    _listen();
    unawaited(_save());
    _syncOutside();
    if (r.step case final step?) _say(l10n.route.sayStep(step, plan!.reps));
    return status;
  }

  void pause() {
    final r = _r;
    if (r == null) return;
    r.pause(_now);
    _emit(r);
    unawaited(_save());
    _syncOutside();
  }

  void resume() {
    final r = _r;
    if (r == null) return;
    r.resume(_now);
    // Aún puede estar quieta: se vuelve a contar desde aquí antes de pausar sola.
    _motion.reset();
    if (_gps == null) _listen();
    _emit(r, tracking: true);
    unawaited(_save());
    _syncOutside();
  }

  void setDiscipline(Discipline d) {
    final r = _r;
    if (r == null) return;
    r.discipline = d;
    _emit(r);
    unawaited(_save());
  }

  // --- Vueltas, meta y fotos ---

  /// Marca una vuelta o, con intervalos, pasa al paso siguiente. null en pausa.
  Lap? markLap() {
    final r = _r;
    if (r == null || r.paused) return null;
    final inPlan = r.step != null;
    final lap = r.mark(_now);
    if (inPlan) {
      _say(r.step == null ? l10n.route.sayPlanDone : l10n.route.sayStep(r.step!, r.plan!.reps));
    } else {
      _say(l10n.route.sayLap(r.marks.length, lap));
    }
    _emit(r);
    unawaited(_save());
    return lap;
  }

  /// Pone, cambia o (con null) quita la meta con la salida empezada.
  void setPlan(RoutePlan? plan) {
    final r = _r;
    if (r == null) return;
    r.setPlan(plan, _now);
    if (r.step case final step?) _say(l10n.route.sayStep(step, plan!.reps));
    _emit(r);
    unawaited(_save());
  }

  /// Guarda una foto en el punto actual de la ruta.
  Future<void> addPhoto(Uint8List bytes) async {
    final r = _r;
    if (r == null) return;
    await ref.read(routePhotoStoreProvider)?.add(r.id, math.max(0, (_now - r.startedAt) ~/ 1000), bytes);
    ref.invalidate(routePhotosProvider(r.id));
  }

  // --- Alimentación en ruta ---

  /// Activa, cambia o (con null) quita la alimentación a mitad de ruta.
  void setFuelPlan(FuelPlan? plan) {
    final r = _r;
    if (r == null) return;
    final activeS = r.activeMs(_now) ~/ 1000;
    if (plan == null) {
      r.fuel = null;
    } else if (r.fuel == null) {
      r.fuel = FuelSession(plan: plan)..replan(plan, activeS);
    } else {
      r.fuel!.replan(plan, activeS);
    }
    _emit(r);
    unawaited(_save());
    _syncOutside();
  }

  void fuelEat({double? units}) => _applyFuel(FuelActionKind.eat, _now, units: units);

  void fuelSkip() => _applyFuel(FuelActionKind.skip, _now);

  void fuelSnooze() => _applyFuel(FuelActionKind.snooze, _now);

  void _applyFuel(FuelActionKind kind, int atMs, {double? units}) {
    final r = _r;
    final f = r?.fuel;
    if (r == null || f == null) return;
    final activeS = r.activeMs(atMs) ~/ 1000;
    // El mismo aviso respondido dos veces (en la notificación y en la app) cuenta una.
    final last = f.events.lastOrNull;
    if (kind != FuelActionKind.snooze && last != null && (activeS - last.atS).abs() < 120) return;
    switch (kind) {
      case FuelActionKind.eat:
        f.eat(activeS, units: units);
      case FuelActionKind.skip:
        f.skip(activeS);
      case FuelActionKind.snooze:
        f.snooze(activeS);
    }
    _emit(r);
    unawaited(_save());
    _syncOutside();
  }

  /// Botones tocados en las notificaciones o en la isla dinámica sin la app abierta.
  Future<void> _drainActions() async {
    if (_r?.fuel == null) return;
    final actions = [
      ...await ref.read(notificationServiceProvider).drainFuelActions(),
      ...await ref.read(routeActivityServiceProvider).drain(),
    ]..sort((a, b) => a.atMs.compareTo(b.atMs));
    for (final a in actions) {
      _applyFuel(a.kind, a.atMs);
    }
  }

  /// Hora del reloj en que se cumplen `activeS` segundos activos (null en pausa).
  DateTime? _wallAt(Recording r, int activeS) {
    if (r.paused) return null;
    final now = _now;
    return DateTime.fromMillisecondsSinceEpoch(now + activeS * 1000 - r.activeMs(now));
  }

  /// Avisos de comer y pantalla bloqueada según el estado actual.
  void _syncOutside() {
    final r = _r;
    final notifications = ref.read(notificationServiceProvider);
    if (r == null || r.paused || !(state?.tracking ?? false)) {
      unawaited(notifications.scheduleFuel(const []).catchError((Object e) => debugPrint('Avisos de comer: $e')));
      return;
    }
    final f = r.fuel;
    final activeS = r.activeMs(_now) ~/ 1000;
    final List<FuelNotice> notices;
    if (f != null) {
      notices = [
        for (final s in f.upcoming())
          FuelNotice(at: _wallAt(r, s)!, title: l10n.cardio.timeToEat, body: l10n.cardio.fuelAlertBody(capitalize(f.plan.doseText))),
      ];
    } else if (activeS < fuelHintAtMin * 60) {
      // Sin alimentación activada: una sola sugerencia amable a la hora de ruta.
      notices = [
        FuelNotice(
          at: _wallAt(r, fuelHintAtMin * 60)!,
          title: l10n.cardio.fuelHintTitle(r.discipline.label.toLowerCase()),
          body: l10n.cardio.fuelHintBody,
          actions: false,
        ),
      ];
    } else {
      notices = const [];
    }
    unawaited(notifications.scheduleFuel(notices).catchError((Object e) => debugPrint('Avisos de comer: $e')));
    _updateLive(force: true);
  }

  void _updateLive({bool force = false}) {
    final r = _r;
    if (r == null || !ref.read(routeLiveActivityEnabledProvider)) return;
    final now = _now;
    final activeMs = r.activeMs(now);
    final f = r.fuel;
    final live = RouteActivityState(
      discipline: r.discipline.name,
      title: defaultTitle(r.discipline, r.startedAt),
      elapsedFrom: DateTime.fromMillisecondsSinceEpoch(now - activeMs),
      elapsedS: activeMs ~/ 1000,
      paused: r.paused,
      distanceM: (r.metrics.distanceM / _liveDistanceStep).floor() * _liveDistanceStep.toDouble(),
      nextFuelAt: f == null ? null : _wallAt(r, math.max(f.nextDueS, activeMs ~/ 1000)),
      dose: f?.plan.doseText,
    );
    final last = _lastLive;
    // elapsedFrom se corre unos ms entre puntos: solo cuenta si cambió de verdad.
    final same = last != null &&
        !force &&
        last.paused == live.paused &&
        last.distanceM == live.distanceM &&
        last.discipline == live.discipline &&
        (live.paused ? last.elapsedS == live.elapsedS : (last.elapsedFrom.difference(live.elapsedFrom).inSeconds.abs() < 2)) &&
        _near(last.nextFuelAt, live.nextFuelAt);
    if (same) return;
    _lastLive = live;
    unawaited(ref.read(routeActivityServiceProvider).update(live));
  }

  /// Dos horas iguales salvo por unos ms de diferencia en el cálculo.
  static bool _near(DateTime? a, DateTime? b) => a == null || b == null ? a == b : a.difference(b).inSeconds.abs() < 2;

  void _endLive() {
    _lastLive = null;
    unawaited(ref.read(routeActivityServiceProvider).end());
  }

  /// Termina: congela el tiempo y apaga el GPS. Aún se puede guardar, descartar o seguir.
  Future<void> stop() async {
    final r = _r;
    if (r == null) return;
    await _drainActions();
    r.pause(_now);
    _stopGps();
    _emit(r, tracking: false);
    _syncOutside();
    await _save();
  }

  /// Guarda la actividad. Con `fueling`, se guarda lo comido y, si `logFuel`, se
  /// suma al registro de comidas del día de la ruta.
  Future<CardioActivity?> save({String? title, String description = '', int? rpe, FuelRecord? fueling, bool logFuel = false, String? gearId}) async {
    final r = _r;
    if (r == null) return null;
    final record = fueling?.copyWith(logged: logFuel && fueling.totalUnits > 0);
    final done = finishRecording(r, now: r.pausedAt ?? _now, title: title, description: description, rpe: rpe, fueling: record, gearId: gearId);
    await ref.read(cardioActivitiesProvider.notifier).add(done.activity, done.track);
    if (record != null && record.logged) {
      final entry = fuelDiaryEntry(record, activityId: done.activity.id, title: done.activity.title);
      if (entry != null) await ref.read(nutritionActionsProvider).addEntries(done.activity.date, [entry]);
    }
    await _clear();
    return done.activity;
  }

  /// Descarta la grabación con sus fotos.
  Future<void> discard() async {
    if (_r case final r?) await ref.read(routePhotoStoreProvider)?.clear(r.id);
    await _clear();
  }

  Future<void> _clear() async {
    _stopGps();
    state = null;
    unawaited(ref.read(notificationServiceProvider).scheduleFuel(const []).catchError((Object _) {}));
    _endLive();
    await ref.read(cardioStoreProvider)?.writeRecording(null);
  }
}

/// Idioma con que habla el iPhone.
String voiceLanguage(AppLanguage language) => language == AppLanguage.es ? 'es-CL' : 'en-US';

/// Avisos por voz durante la ruta (R26.3), en el teléfono.
class VoicePrefsController extends Notifier<VoicePrefs> {
  @override
  VoicePrefs build() => VoicePrefs.fromJson(ref.read(localStoreProvider).cardioVoice);

  void set(VoicePrefs prefs) {
    state = prefs;
    ref.read(localStoreProvider).setCardioVoice(prefs.toJson());
  }
}

final voicePrefsProvider = NotifierProvider<VoicePrefsController, VoicePrefs>(VoicePrefsController.new);

/// Pausar sola la grabación (R26.1). En el cerro viene apagada: detenerse es parte de la ruta.
class AutoPauseController extends Notifier<bool> {
  AutoPauseController(this.discipline);

  final Discipline discipline;

  @override
  bool build() => ref.read(localStoreProvider).autoPause(discipline.name) ?? discipline != Discipline.trekking;

  void set(bool on) {
    state = on;
    ref.read(localStoreProvider).setAutoPause(discipline.name, on);
  }
}

final autoPauseProvider = NotifierProvider.family<AutoPauseController, bool, Discipline>(AutoPauseController.new);

/// Deporte elegido para salir: el último que se usó o el que pide el plan.
class CardioDisciplineController extends Notifier<Discipline> {
  @override
  Discipline build() => Discipline.from(ref.read(localStoreProvider).cardioDiscipline);

  void set(Discipline d) {
    state = d;
    ref.read(localStoreProvider).setCardioDiscipline(d.name);
  }
}

final cardioDisciplineProvider = NotifierProvider<CardioDisciplineController, Discipline>(CardioDisciplineController.new);

/// Meta elegida para la próxima salida de cada disciplina. Vale una vez: al empezar se gasta, y
/// queda como «la última» para repetirla.
class NextPlanController extends Notifier<RoutePlan?> {
  NextPlanController(this.discipline);

  final Discipline discipline;

  @override
  RoutePlan? build() => null;

  void set(RoutePlan? plan) {
    state = plan;
    if (plan != null) ref.read(localStoreProvider).setLastRoutePlan(discipline.name, jsonEncode(plan.toMap()));
  }

  /// La última que se usó.
  RoutePlan? get last {
    final raw = ref.read(localStoreProvider).lastRoutePlan(discipline.name);
    if (raw == null) return null;
    try {
      return RoutePlan.tryParse(jsonDecode(raw));
    } on FormatException {
      return null;
    }
  }
}

final nextPlanProvider = NotifierProvider.family<NextPlanController, RoutePlan?, Discipline>(NextPlanController.new);

/// Fotos de una ruta.
final routePhotosProvider = FutureProvider.autoDispose.family<List<RoutePhoto>, String>((ref, id) async => await ref.watch(routePhotoStoreProvider)?.list(id) ?? const []);

/// Mostrar la ruta en curso en la pantalla bloqueada y la isla dinámica (activado por defecto).
class RouteLiveActivityController extends Notifier<bool> {
  @override
  bool build() => ref.read(localStoreProvider).routeLiveActivity ?? true;

  void set(bool on) {
    state = on;
    ref.read(localStoreProvider).setRouteLiveActivity(on);
    if (!on) unawaited(ref.read(routeActivityServiceProvider).end());
  }
}

final routeLiveActivityEnabledProvider = NotifierProvider<RouteLiveActivityController, bool>(RouteLiveActivityController.new);

/// Preferencias de alimentación en ruta de una disciplina (en el teléfono).
class FuelPrefs {
  const FuelPrefs({this.enabled = false, this.duration, this.custom, this.item = FuelItem.generic});

  factory FuelPrefs.fromJson(String? raw) {
    if (raw == null) return const FuelPrefs();
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      return FuelPrefs(
        enabled: m['enabled'] == true,
        duration: m['duration'] == null ? null : PlannedDuration.from(m['duration']),
        custom: m['custom'] == null ? null : FuelPlan.fromJson(m['custom']),
        item: FuelItem.fromJson(m['item']),
      );
    } on Object {
      return const FuelPrefs();
    }
  }

  final bool enabled;

  /// null = la típica de la disciplina.
  final PlannedDuration? duration;

  /// Plan elegido a mano (null = la sugerencia).
  final FuelPlan? custom;

  /// Lo que se suele llevar.
  final FuelItem item;

  FuelPrefs copyWith({bool? enabled, PlannedDuration? duration, FuelPlan? custom, bool clearCustom = false, FuelItem? item}) => FuelPrefs(
        enabled: enabled ?? this.enabled,
        duration: duration ?? this.duration,
        custom: clearCustom ? null : (custom ?? this.custom),
        item: item ?? this.item,
      );

  String toJson() => jsonEncode({'enabled': enabled, 'duration': duration?.name, 'custom': custom?.toJson(), 'item': item.toJson()});
}

class FuelPrefsController extends Notifier<FuelPrefs> {
  FuelPrefsController(this.discipline);

  final Discipline discipline;

  @override
  FuelPrefs build() => FuelPrefs.fromJson(ref.read(localStoreProvider).fuelPrefs(discipline.name));

  void set(FuelPrefs prefs) {
    state = prefs;
    ref.read(localStoreProvider).setFuelPrefs(discipline.name, prefs.toJson());
  }
}

final fuelPrefsProvider = NotifierProvider.family<FuelPrefsController, FuelPrefs, Discipline>(FuelPrefsController.new);

/// Rutas anteriores con alimentación de la disciplina, de la más reciente a la más antigua.
final fuelHistoryProvider = Provider.family<List<FuelHistory>, Discipline>((ref, d) => [
      for (final a in ref.watch(cardioActivitiesProvider).value ?? const <CardioActivity>[])
        if (a.discipline == d && a.fueling != null) FuelHistory(record: a.fueling!, durationS: a.stats.durationS),
    ]);

/// Sugerencia y plan con que empezaría la próxima ruta de la disciplina.
final fuelSuggestionProvider = Provider.family<({FuelSuggestion suggestion, FuelPlan plan, PlannedDuration duration}), Discipline>((ref, d) {
  ref.watch(languageProvider);
  final prefs = ref.watch(fuelPrefsProvider(d));
  final duration = prefs.duration ?? typicalDuration(ref.watch(cardioActivitiesProvider).value ?? const [], d);
  final suggestion = suggestFuelPlan(d, duration, history: ref.watch(fuelHistoryProvider(d)), item: prefs.item);
  return (suggestion: suggestion, plan: prefs.custom?.copyWith(item: prefs.item) ?? suggestion.plan, duration: duration);
});

final recordingProvider = NotifierProvider<RecordingController, RecordingSnapshot?>(RecordingController.new);

/// Ruta completa de una actividad (se lee del teléfono al abrir el detalle).
final cardioTrackProvider = FutureProvider.autoDispose.family<CardioTrack?, String>((ref, id) async {
  // Se vuelve a leer si la lista cambia (por ejemplo, al bajar la ruta desde la nube).
  ref.watch(cardioActivitiesProvider);
  return ref.watch(cardioStoreProvider)?.track(id);
});
