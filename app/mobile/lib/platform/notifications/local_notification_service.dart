import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_10y.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../core/activity/reminders.dart';
import '../../core/cardio/fueling.dart';
import '../../l10n/l10n.dart';
import '../capability.dart';
import 'notification_service.dart';

/// Categoría de los avisos de comer en ruta (con botones).
const _fuelCategory = 'fuel';

/// Archivo donde quedan los botones tocados en los avisos de comer. Los botones
/// que no abren la app se atienden en un isolate aparte (ver
/// [fuelActionInBackground]), que no comparte memoria ni complementos con la app:
/// escribe aquí y la grabación lo lee cada pocos segundos.
File? _fuelQueue() {
  final home = Platform.environment['HOME'];
  return home == null ? null : File('$home/Library/Caches/fuel-actions.jsonl');
}

/// Botón de un aviso de comer tocado sin abrir la app (corre en otro isolate).
@pragma('vm:entry-point')
void fuelActionInBackground(NotificationResponse r) {
  final kind = FuelActionKind.from(r.actionId);
  if (kind == null) return;
  try {
    _fuelQueue()?.writeAsStringSync('${jsonEncode(FuelAction(kind, DateTime.now().millisecondsSinceEpoch).toJson())}\n', mode: FileMode.append, flush: true);
  } on Object catch (e) {
    debugPrint('No se pudo anotar el aviso de comer: $e');
  }
}

/// Notificaciones locales de iOS (paquete flutter_local_notifications).
///
/// iOS no dice si el permiso aún no se pidió o si se negó: se recuerda si ya se
/// mostró el diálogo, igual que con Apple Salud.
class LocalNotificationService implements NotificationService {
  LocalNotificationService({required this.wasRequested, required this.markRequested});

  final bool Function() wasRequested;
  final Future<void> Function() markRequested;

  final _plugin = FlutterLocalNotificationsPlugin();
  final _taps = StreamController<String>.broadcast();
  Future<void>? _ready;

  /// Idioma con que quedaron escritos los botones de los avisos.
  AppLanguage? _language;

  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();

  Future<void> _init() {
    // iOS guarda esos botones al iniciar: si cambió el idioma, se registran de nuevo.
    if (_language != l10n.language) _ready = null;
    _language = l10n.language;
    return _ready ??= () async {
      tzdata.initializeTimeZones();
      try {
        tz.setLocalLocation(tz.getLocation((await FlutterTimezone.getLocalTimezone()).identifier));
      } on Object catch (e) {
        // Sin zona horaria se usa UTC: los avisos saldrían a otra hora, pero salen.
        debugPrint('Zona horaria no disponible: $e');
      }
      // El permiso se pide aparte, cuando el usuario activa un recordatorio.
      final darwin = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
        notificationCategories: [
          DarwinNotificationCategory(_fuelCategory, actions: [
            DarwinNotificationAction.plain(FuelActionKind.eat.name, l10n.notices.ate),
            DarwinNotificationAction.plain(FuelActionKind.snooze.name, l10n.notices.snooze(fuelSnoozeMin)),
            DarwinNotificationAction.plain(FuelActionKind.skip.name, l10n.notices.skip, options: {DarwinNotificationActionOption.destructive}),
          ]),
        ],
      );
      await _plugin.initialize(
        settings: InitializationSettings(iOS: darwin, macOS: darwin),
        onDidReceiveNotificationResponse: (r) {
          if (FuelActionKind.from(r.actionId) != null) return fuelActionInBackground(r);
          if (r.payload case final route? when route.isNotEmpty) _taps.add(route);
        },
        onDidReceiveBackgroundNotificationResponse: fuelActionInBackground,
      );
    }();
  }

  @override
  Future<CapabilityStatus> status() async {
    await _init();
    if ((await _ios?.checkPermissions())?.isEnabled ?? false) return CapabilityStatus.granted;
    return wasRequested() ? CapabilityStatus.denied : CapabilityStatus.notDetermined;
  }

  @override
  Future<CapabilityStatus> requestPermission() async {
    await _init();
    final ok = await _ios?.requestPermissions(alert: true, sound: true);
    await markRequested();
    return ok ?? false ? CapabilityStatus.granted : CapabilityStatus.denied;
  }

  /// Fuera del rango de los recordatorios (0, 1, 2…).
  static const _restId = 900000;

  /// Avisos de comer en ruta: 910000 en adelante.
  static const _fuelBase = 910000;
  static const _fuelMax = 32;

  static bool _isFuel(int id) => id >= _fuelBase && id < _fuelBase + _fuelMax;

  /// Programaciones en fila: si una empieza mientras la anterior aún programa,
  /// la anterior podía dejar avisos viejos con ids que la nueva ya no cancela.
  Future<void> _replacing = Future.value();

  @override
  Future<void> replaceAll(List<PlannedReminder> reminders) {
    final run = _replacing.then((_) => _replaceAll(reminders));
    _replacing = run.catchError((Object _) {});
    return run;
  }

  Future<void> _replaceAll(List<PlannedReminder> reminders) async {
    await _init();
    // Todos menos el del descanso y los de la ruta en curso.
    for (final p in await _plugin.pendingNotificationRequests()) {
      if (p.id != _restId && !_isFuel(p.id)) await _plugin.cancel(id: p.id);
    }
    Object? firstError;
    for (var i = 0; i < reminders.length; i++) {
      final r = reminders[i];
      final at = tz.TZDateTime(tz.local, r.at.year, r.at.month, r.at.day, r.at.hour, r.at.minute);
      // El plan se calculó un momento antes: un aviso de "ahora" ya puede haber
      // pasado, y zonedSchedule lanza con fechas pasadas (cortaba el resto).
      if (!at.isAfter(tz.TZDateTime.now(tz.local))) continue;
      try {
        await _plugin.zonedSchedule(
          id: i,
          scheduledDate: at,
          notificationDetails: NotificationDetails(iOS: DarwinNotificationDetails(threadIdentifier: r.kind.name)),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: r.title,
          body: r.body,
          payload: r.route,
        );
      } on Object catch (e) {
        // Uno que falla no deja sin programar los demás.
        firstError ??= e;
      }
    }
    if (firstError != null) throw firstError;
  }

  @override
  Future<void> scheduleRestEnd(DateTime? at) async {
    await _init();
    await _plugin.cancel(id: _restId);
    if (at == null || !at.isAfter(DateTime.now())) return;
    // Sin permiso no hay aviso: el descanso se ve igual en la pantalla del entrenamiento.
    if (!((await _ios?.checkPermissions())?.isEnabled ?? false)) return;
    await _plugin.zonedSchedule(
      id: _restId,
      scheduledDate: tz.TZDateTime.from(at, tz.local),
      // Con la app abierta suena y se muestra arriba (puede estar en otra pantalla).
      notificationDetails: const NotificationDetails(
        iOS: DarwinNotificationDetails(threadIdentifier: 'rest', presentBanner: true, presentSound: true, presentList: false),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      title: l10n.notices.restDone,
      body: l10n.notices.restDoneBody,
      payload: '/fuerza/entrenar',
    );
  }

  Future<void> _fueling = Future.value();

  @override
  Future<void> scheduleFuel(List<FuelNotice> notices) {
    final run = _fueling.then((_) => _scheduleFuel(notices));
    _fueling = run.catchError((Object _) {});
    return run;
  }

  Future<void> _scheduleFuel(List<FuelNotice> notices) async {
    await _init();
    for (var i = 0; i < _fuelMax; i++) {
      await _plugin.cancel(id: _fuelBase + i);
    }
    if (notices.isEmpty || !((await _ios?.checkPermissions())?.isEnabled ?? false)) return;
    final now = DateTime.now();
    for (var i = 0; i < notices.length && i < _fuelMax; i++) {
      final n = notices[i];
      if (!n.at.isAfter(now)) continue;
      await _plugin.zonedSchedule(
        id: _fuelBase + i,
        scheduledDate: tz.TZDateTime.from(n.at, tz.local),
        notificationDetails: NotificationDetails(
          iOS: DarwinNotificationDetails(
            threadIdentifier: _fuelCategory,
            categoryIdentifier: n.actions ? _fuelCategory : null,
            // Con el permiso de avisos urgentes de la app, atraviesa el modo Concentración.
            interruptionLevel: InterruptionLevel.timeSensitive,
            presentBanner: true,
            presentSound: true,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        title: n.title,
        body: n.body,
        payload: '/cardio/grabar',
      );
    }
  }

  @override
  Future<List<FuelAction>> drainFuelActions() async {
    final file = _fuelQueue();
    if (file == null || !file.existsSync()) return const [];
    try {
      // Se renombra antes de leer: lo que llegue mientras tanto queda para la próxima.
      final taken = file.renameSync('${file.path}.${DateTime.now().microsecondsSinceEpoch}');
      final lines = taken.readAsLinesSync();
      taken.deleteSync();
      return [
        for (final l in lines)
          if (l.trim().isNotEmpty) FuelAction.fromJson(jsonDecode(l)),
      ];
    } on Object catch (e) {
      debugPrint('No se pudieron leer los avisos de comer: $e');
      return const [];
    }
  }

  @override
  Future<String?> launchRoute() async {
    await _init();
    final details = await _plugin.getNotificationAppLaunchDetails();
    return details?.didNotificationLaunchApp ?? false ? details!.notificationResponse?.payload : null;
  }

  @override
  Stream<String> get taps => _taps.stream;
}
