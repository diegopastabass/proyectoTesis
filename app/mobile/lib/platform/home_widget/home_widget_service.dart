/// Widgets de la pantalla de inicio de iOS: la app les entrega un resumen del día
/// (racha, calorías, proteína, agua y la rutina que toca) y el sistema los dibuja
/// aunque la app esté cerrada. Ver ios/RestTimerWidget/HomeSummaryWidget.swift.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Resumen que muestran los widgets.
class HomeWidgetData {
  static const hiddenStreak = -1;

  /// Calorías que la persona no quiere ver: el widget muestra la proteína en su lugar.
  static const hiddenKcal = -1.0;

  const HomeWidgetData({
    required this.date,
    required this.streak,
    required this.activeToday,
    required this.kcal,
    required this.kcalMin,
    required this.kcalMax,
    required this.protein,
    required this.proteinMin,
    required this.waterMl,
    required this.waterGoalMl,
    this.nextRoutine,
    this.carbs = 0,
    this.carbsMin = 0,
    this.fat = 0,
    this.fatMax = 0,
    this.fiber = 0,
    this.fiberMin = 0,
    this.steps,
    this.stepsGoal = 0,
    this.routeBonusKcal = 0,
    this.updatedAt = 0,
    this.language = 'es',
  });

  /// Día del resumen (YYYY-MM-DD): pasada la medianoche el widget deja de mostrar
  /// lo de ayer como si fuera de hoy.
  final String date;

  /// Días seguidos, o [hiddenStreak] si la persona ocultó la racha.
  final int streak;
  final bool activeToday;
  final double kcal;
  final double kcalMin;
  final double kcalMax;
  final double protein;
  final double proteinMin;
  final double waterMl;
  final int waterGoalMl;
  final String? nextRoutine;

  // Lo que el usuario puede elegir mostrar en el widget mediano (Editar widget).
  final double carbs;
  final double carbsMin;
  final double fat;

  /// Para la grasa se muestra el máximo del rango (la meta es no pasarse).
  final double fatMax;
  final double fiber;
  final double fiberMin;

  /// Pasos de hoy (null sin Apple Salud).
  final int? steps;
  final int stepsGoal;

  /// Lo que subió la meta de calorías por las rutas de hoy.
  final int routeBonusKcal;

  /// Cuándo se calculó (ms): el widget dice "hace 2 h" si los pasos quedaron viejos.
  /// No cuenta para comparar.
  final int updatedAt;

  /// Idioma de la app: el widget y la isla dinámica hablan el mismo.
  final String language;

  Map<String, Object?> toMap() => {
        'date': date,
        'streak': streak,
        'activeToday': activeToday,
        'kcal': kcal.round(),
        'kcalMin': kcalMin.round(),
        'kcalMax': kcalMax.round(),
        'protein': protein.round(),
        'proteinMin': proteinMin.round(),
        'waterMl': waterMl.round(),
        'waterGoalMl': waterGoalMl,
        'nextRoutine': nextRoutine,
        'carbs': carbs.round(),
        'carbsMin': carbsMin.round(),
        'fat': fat.round(),
        'fatMax': fatMax.round(),
        'fiber': fiber.round(),
        'fiberMin': fiberMin.round(),
        'steps': steps,
        'stepsGoal': stepsGoal,
        'routeBonusKcal': routeBonusKcal,
        'updatedAt': updatedAt,
        'language': language,
      };

  Map<String, Object?> get _compared => toMap()..remove('updatedAt');

  @override
  bool operator ==(Object other) => other is HomeWidgetData && mapEquals(other._compared, _compared);

  @override
  int get hashCode => Object.hashAll(_compared.values);
}

abstract interface class HomeWidgetService {
  Future<void> update(HomeWidgetData data);
}

/// iOS: lo guarda en el grupo de apps compartido con la extensión y pide redibujar.
class IosHomeWidgetService implements HomeWidgetService {
  static const _channel = MethodChannel('nutriapp/home_widget');

  @override
  Future<void> update(HomeWidgetData data) async {
    try {
      await _channel.invokeMethod<void>('update', data.toMap());
    } on Object catch (e) {
      // Sin widgets (simulador viejo, pruebas): no afecta al resto de la app.
      debugPrint('No se pudo actualizar el widget: $e');
    }
  }
}

/// Web y pruebas: no hay widgets.
class NoHomeWidgetService implements HomeWidgetService {
  const NoHomeWidgetService();

  @override
  Future<void> update(HomeWidgetData data) async {}
}
