import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/activity/reminders.dart';
import '../../core/nutrition/quick_foods.dart';
import '../../core/strength/session.dart';

/// Datos que viven solo en el dispositivo: la sesión de fuerza en curso, los
/// recordatorios y las preferencias de la interfaz.
class LocalStore {
  LocalStore(this._prefs);

  final SharedPreferences _prefs;

  static String _activeKey(String uid) => 'fuerza-activa:$uid';

  /// La sesión en curso sobrevive a cerrar la app (como en la web con localStorage).
  ActiveWorkout? readActiveWorkout(String uid) {
    final raw = _prefs.getString(_activeKey(uid));
    if (raw == null) return null;
    try {
      return ActiveWorkout.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on Object {
      return null;
    }
  }

  Future<void> writeActiveWorkout(String uid, ActiveWorkout? w) async {
    if (w == null) {
      await _prefs.remove(_activeKey(uid));
    } else {
      await _prefs.setString(_activeKey(uid), jsonEncode(w.toJson()));
    }
  }

  List<QuickFood> _quickFoods(String key) {
    final raw = _prefs.getString(key);
    if (raw == null) return const [];
    try {
      return [for (final e in jsonDecode(raw) as List) QuickFood.fromJson((e as Map).cast<String, dynamic>())];
    } on Object {
      return const [];
    }
  }

  /// Alimentos registrados hace poco (para agregarlos de un toque).
  List<QuickFood> recentFoods(String uid) => _quickFoods('comidas-recientes:$uid');

  Future<void> setRecentFoods(String uid, List<QuickFood> list) => _prefs.setString('comidas-recientes:$uid', jsonEncode([for (final q in list) q.toJson()]));

  /// Alimentos marcados como favoritos.
  List<QuickFood> favoriteFoods(String uid) => _quickFoods('comidas-favoritas:$uid');

  Future<void> setFavoriteFoods(String uid, List<QuickFood> list) => _prefs.setString('comidas-favoritas:$uid', jsonEncode([for (final q in list) q.toJson()]));

  /// Ejercicios de sesiones guardadas que el usuario revisó y dio por bien
  /// anotados (ver `findHistoricUnitIssues`): no se vuelven a sugerir.
  Set<String> reviewedUnitIssues(String uid) => {...?_prefs.getStringList('unidades-revisadas:$uid')};

  Future<void> addReviewedUnitIssues(String uid, Iterable<String> ids) =>
      _prefs.setStringList('unidades-revisadas:$uid', {...reviewedUnitIssues(uid), ...ids}.toList());

  /// Si ya se mostró la hoja de permisos de Apple Salud (iOS no dice si se aceptó).
  bool get healthRequested => _prefs.getBool('health-requested') ?? false;

  Future<void> markHealthRequested() => _prefs.setBool('health-requested', true);

  /// Si ya se mostró el diálogo de permiso de notificaciones.
  bool get notificationsRequested => _prefs.getBool('notifications-requested') ?? false;

  Future<void> markNotificationsRequested() => _prefs.setBool('notifications-requested', true);

  /// Recordatorios elegidos en este dispositivo.
  ReminderSettings get reminders {
    final raw = _prefs.getString('reminders');
    if (raw == null) return const ReminderSettings();
    try {
      return ReminderSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on Object {
      return const ReminderSettings();
    }
  }

  Future<void> setReminders(ReminderSettings r) => _prefs.setString('reminders', jsonEncode(r.toJson()));

  /// Marcas simples del teléfono (avisos vistos, tarjetas ocultas…).
  bool flag(String key) => _prefs.getBool('flag:$key') ?? false;

  Future<void> setFlag(String key, bool value) => _prefs.setBool('flag:$key', value);

  bool? get routeLiveActivity => _prefs.getBool('route-live-activity');

  Future<void> setRouteLiveActivity(bool on) => _prefs.setBool('route-live-activity', on);

  /// Día desde el que las metas de comida siguen al entrenamiento (null = no lo siguen).
  String? get trainingGoalsSince => _prefs.getString('training-goals-since');

  Future<void> setTrainingGoalsSince(String? date) => date == null ? _prefs.remove('training-goals-since') : _prefs.setString('training-goals-since', date);

  bool? get routeBonus => _prefs.getBool('route-bonus');

  Future<void> setRouteBonus(bool on) => _prefs.setBool('route-bonus', on);

  /// Alimentación en ruta por disciplina: activada y último plan elegido (JSON).
  String? fuelPrefs(String discipline) => _prefs.getString('fuel:$discipline');

  Future<void> setFuelPrefs(String discipline, String json) => _prefs.setString('fuel:$discipline', json);

  /// Última disciplina de cardio usada (se propone al abrir el módulo).
  String? get cardioDiscipline => _prefs.getString('cardio-discipline');

  Future<void> setCardioDiscipline(String name) => _prefs.setString('cardio-discipline', name);

  /// Avisos por voz durante la ruta (JSON).
  String? get cardioVoice => _prefs.getString('cardio-voice');

  Future<void> setCardioVoice(String json) => _prefs.setString('cardio-voice', json);

  /// Pausar sola la grabación de una disciplina al detenerse.
  bool? autoPause(String discipline) => _prefs.getBool('auto-pause:$discipline');

  Future<void> setAutoPause(String discipline, bool on) => _prefs.setBool('auto-pause:$discipline', on);

  /// Última meta usada en una disciplina (JSON), para repetirla de un toque.
  String? lastRoutePlan(String discipline) => _prefs.getString('meta-ruta:$discipline');

  Future<void> setLastRoutePlan(String discipline, String json) => _prefs.setString('meta-ruta:$discipline', json);

  /// Unidad de peso preferida para los ejercicios nuevos y los totales ('kg' o 'lb').
  String? get weightUnit => _prefs.getString('weight-unit');

  Future<void> setWeightUnit(String unit) => _prefs.setString('weight-unit', unit);

  /// Razón ATL/CTL desde la que se avisa la fatiga (1,3 por defecto).
  double? get fatigueThreshold => _prefs.getDouble('fatigue-threshold');

  Future<void> setFatigueThreshold(double value) => _prefs.setDouble('fatigue-threshold', value);

  /// Instrucciones de un ejercicio ya traducidas al español por el asistente
  /// (se traducen una sola vez por ejercicio).
  List<String>? translatedSteps(String exerciseId) {
    final raw = _prefs.getStringList('instrucciones-es:$exerciseId');
    return raw == null || raw.isEmpty ? null : raw;
  }

  Future<void> setTranslatedSteps(String exerciseId, List<String> steps) => _prefs.setStringList('instrucciones-es:$exerciseId', steps);

  /// Meta diaria de agua (ml).
  int? get waterGoal => _prefs.getInt('water-goal');

  Future<void> setWaterGoal(int ml) => _prefs.setInt('water-goal', ml);

  /// Meta diaria de pasos.
  int? get stepsGoal => _prefs.getInt('steps-goal');

  Future<void> setStepsGoal(int goal) => _prefs.setInt('steps-goal', goal);

  /// Último resumen de la fatiga escrito por el asistente, con la firma de los
  /// datos que lo generaron (se reutiliza mientras los datos no cambien).
  String? get fatigueSummary => _prefs.getString('fatiga-resumen');

  Future<void> setFatigueSummary(String json) => _prefs.setString('fatiga-resumen', json);

  /// Reparto habitual de las comidas y el día en que se calculó (JSON).
  String? usualSplit(String uid) => _prefs.getString('reparto-comidas:$uid');

  Future<void> setUsualSplit(String uid, String json) => _prefs.setString('reparto-comidas:$uid', json);

  /// Resúmenes ya vistos ("month-2026-11-01"), para no volver a avisar de ellos.
  Set<String> get seenRecaps => {...?_prefs.getStringList('resumenes-vistos')};

  Future<void> setSeenRecaps(Set<String> ids) => _prefs.setStringList('resumenes-vistos', [...ids]);

  /// Lunes de la semana en que se cerró el aviso de la parte del cuerpo sin entrenar.
  String? get gapDismissedWeek => _prefs.getString('parte-sin-entrenar');

  Future<void> setGapDismissedWeek(String week) => _prefs.setString('parte-sin-entrenar', week);

  /// Tarjetas de «Hoy»: su orden y las que se ocultaron.
  List<String>? get todayOrder => _prefs.getStringList('hoy-orden');

  List<String> get todayHidden => _prefs.getStringList('hoy-ocultas') ?? const [];

  Future<void> setTodayCards({required List<String> order, required List<String> hidden}) async {
    await _prefs.setStringList('hoy-orden', order);
    await _prefs.setStringList('hoy-ocultas', hidden);
  }

  /// Idioma elegido ('es' o 'en'); null = el del iPhone.
  String? get language => _prefs.getString('language');

  Future<void> setLanguage(String? code) => code == null ? _prefs.remove('language') : _prefs.setString('language', code);

  /// 'system', 'light' o 'dark'.
  String get themeMode => _prefs.getString('theme') ?? 'system';

  Future<void> setThemeMode(String mode) => _prefs.setString('theme', mode);
}
