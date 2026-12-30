/// Estado del módulo de cardio: grabación en curso, actividades guardadas en el
/// teléfono y su respaldo en la nube.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/activity/models.dart';
import '../core/cardio/activity.dart';
import '../core/cardio/fueling.dart';
import '../core/cardio/track.dart';
import '../data/local/cardio_store.dart';
import '../platform/capability.dart';
import '../platform/platform_providers.dart';
import '../platform/route_activity/route_activity_service.dart';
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
    Future.microtask(sync);
    return list;
  }

  Future<void> _reload() async {
    // El respaldo puede terminar con la app ya cerrada.
    final store = ref.mounted ? _store : null;
    if (store == null) return;
    final list = await store.activities();
    if (ref.mounted) state = AsyncData(list);
  }

  Future<CardioTrack?> track(String id) async => _store?.track(id);

  Future<void> add(CardioActivity activity, CardioTrack track) async {
    await _store?.put(activity.copyWith(syncState: SyncState.pending), track);
    await _reload();
    unawaited(sync());
  }

  /// Cambia título, descripción o disciplina.
  Future<void> edit(CardioActivity activity) async {
    await _store?.put(activity.copyWith(updatedAt: DateTime.now().millisecondsSinceEpoch, syncState: SyncState.pending));
    await _reload();
    unawaited(sync());
  }

  Future<void> remove(String id) async {
    await _store?.remove(id);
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
  yield* ref.watch(locationServiceProvider).track(distanceFilterMeters: recordingDistanceFilter, background: true);
});

/// Metros entre puntos de la ruta (también en el calentamiento, ver [gpsWarmupProvider]).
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
  int _version = 0;
  GeoPoint? _fix;
  RouteActivityState? _lastLive;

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
    final tracking = !r.paused;
    // Lo recorrido mientras la app estaba cerrada no tiene puntos: tramo nuevo.
    if (tracking) r.breakSegment();
    _emit(r, tracking: tracking);
    if (tracking) _listen();
    await _drainActions();
    _syncOutside();
  }

  Recording? get _r => state?.recording;

  int get _now => DateTime.now().millisecondsSinceEpoch;

  void _emit(Recording r, {bool? tracking}) {
    state = RecordingSnapshot(recording: r, version: ++_version, fix: _fix, tracking: tracking ?? state?.tracking ?? true);
    _updateLive();
  }

  void _listen() {
    _gps?.cancel();
    _gps = ref.read(locationServiceProvider).track(distanceFilterMeters: recordingDistanceFilter, background: true).listen((g) {
      final r = _r;
      if (r == null) return;
      _fix = g;
      r.add(_toPoint(g));
      _emit(r);
    }, onError: (Object e) => debugPrint('GPS: $e'));
    _persist?.cancel();
    _persist = Timer.periodic(_persistEvery, (_) {
      unawaited(_save());
      unawaited(_drainActions());
    });
  }

  void _stopGps() {
    _gps?.cancel();
    _gps = null;
    _persist?.cancel();
    _persist = null;
  }

  Future<void> _save() async => ref.read(cardioStoreProvider)?.writeRecording(_r);

  /// Empieza a grabar de inmediato; si es la primera vez, pide el permiso de ubicación.
  Future<CapabilityStatus> start(Discipline discipline, {FuelPlan? fuel}) async {
    if (state != null) return CapabilityStatus.granted;
    var status = await ref.read(locationStatusProvider.future);
    if (status == CapabilityStatus.notDetermined) {
      status = await ref.read(locationServiceProvider).requestAccess(background: true);
      ref.invalidate(locationStatusProvider);
    }
    if (!status.usable) return status;
    final now = _now;
    final r = Recording(id: newActivityId(now), discipline: discipline, startedAt: now)..fuel = fuel == null ? null : FuelSession(plan: fuel);
    // Lo que quedó de una ruta anterior no corresponde a esta.
    await ref.read(notificationServiceProvider).drainFuelActions();
    await ref.read(routeActivityServiceProvider).drain();
    _emit(r, tracking: true);
    _listen();
    unawaited(_save());
    _syncOutside();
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
          FuelNotice(at: _wallAt(r, s)!, title: 'Hora de comer', body: '${capitalizeFirst(f.plan.doseText)}. Mantén presionado para marcarlo.'),
      ];
    } else if (activeS < fuelHintAtMin * 60) {
      // Sin alimentación activada: una sola sugerencia amable a la hora de ruta.
      notices = [
        FuelNotice(
          at: _wallAt(r, fuelHintAtMin * 60)!,
          title: 'Llevas una hora de ${r.discipline.label.toLowerCase()}',
          body: 'Si vas a seguir, come algo: 30 a 60 g de carbohidratos por hora te ayudan a mantener la energía.',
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
  Future<CardioActivity?> save({String? title, String description = '', int? rpe, FuelRecord? fueling, bool logFuel = false}) async {
    final r = _r;
    if (r == null) return null;
    final record = fueling?.copyWith(logged: logFuel && fueling.totalUnits > 0);
    final done = finishRecording(r, now: r.pausedAt ?? _now, title: title, description: description, rpe: rpe, fueling: record);
    await ref.read(cardioActivitiesProvider.notifier).add(done.activity, done.track);
    if (record != null && record.logged) {
      final entry = fuelDiaryEntry(record, activityId: done.activity.id, title: done.activity.title);
      if (entry != null) await ref.read(nutritionActionsProvider).addEntries(done.activity.date, [entry]);
    }
    await discard();
    return done.activity;
  }

  Future<void> discard() async {
    _stopGps();
    state = null;
    unawaited(ref.read(notificationServiceProvider).scheduleFuel(const []).catchError((Object _) {}));
    _endLive();
    await ref.read(cardioStoreProvider)?.writeRecording(null);
  }
}

String capitalizeFirst(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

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
