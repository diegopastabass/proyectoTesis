/// Asistente de ejemplo: el modo demostración sin clave, las pruebas automáticas
/// y las capturas del documento. Responde siempre lo mismo, tras una pausa breve,
/// con el mismo formato que Gemini.
library;

import 'dart:typed_data';

import '../../core/ai/ai_models.dart';
import '../../core/common/numbers.dart';
import '../../l10n/l10n.dart';
import 'ai_service.dart';

class DemoAiService implements AiService {
  const DemoAiService({this.delay = const Duration(milliseconds: 900)});

  final Duration delay;

  @override
  AiMode get mode => AiMode.demo;

  @override
  String get model => 'ejemplo';

  static Map<String, dynamic> _food(String name, double grams, double confidence, double kcal, double p, double c, double f) => {
    'nombre': name,
    'gramos': grams,
    'confianza': confidence,
    'kcal': kcal,
    'proteina': p,
    'carbohidratos': c,
    'grasa': f,
  };

  @override
  Future<AiMeal> mealFromPhoto(Uint8List jpeg) async {
    await Future<void>.delayed(delay);
    return AiMeal.fromJson({
      'alimentos': [
        _food(l10n.ai.demoRice, 180, 90, 234, 4.3, 51, 0.5),
        _food(l10n.ai.demoChicken, 130, 85, 215, 40, 0, 4.7),
        _food(l10n.ai.demoTomato, 90, 88, 18, 0.8, 3.5, 0.2),
        _food(l10n.ai.demoOil, 10, 45, 88, 0, 0, 10),
      ],
    });
  }

  @override
  Future<AiMeal> mealFromText(String text) async {
    await Future<void>.delayed(delay);
    return AiMeal.fromJson({
      'alimentos': [_food(l10n.ai.demoBeans, 300, 72, 390, 20, 60, 6), _food(l10n.ai.demoSalad, 120, 55, 30, 1.5, 6, 0.3)],
    });
  }

  @override
  Future<NutritionLabel> labelFromPhoto(Uint8List jpeg) async {
    await Future<void>.delayed(delay);
    return NutritionLabel.fromJson({
      'nombre': l10n.ai.demoYogurt,
      'marca': l10n.ai.demoBrand,
      'gramosPorcion': 150,
      'por100g': {'kcal': 62, 'proteina': 10, 'carbohidratos': 4.2, 'grasa': 0.4, 'fibra': 0},
    });
  }

  @override
  Future<List<AiExercise>> strengthFromText(String text) async {
    await Future<void>.delayed(delay);
    return parseStrength({
      'ejercicios': [
        {
          'escrito': l10n.ai.demoSquatWritten,
          'nombre': 'Sentadilla con barra',
          'nombreIngles': 'Barbell Squat',
          'unidad': 'kg',
          'series': [
            for (var i = 0; i < 4; i++) {'repeticiones': 8, 'peso': 80},
          ],
        },
        {
          'escrito': l10n.ai.demoDeadliftWritten,
          'nombre': 'Peso muerto rumano',
          'nombreIngles': 'Romanian Deadlift',
          'unidad': 'kg',
          'series': [
            for (var i = 0; i < 3; i++) {'repeticiones': 10, 'peso': 60},
          ],
        },
        {
          'escrito': 'wall balls',
          'nombre': 'Lanzamiento de balón al muro',
          'nombreIngles': 'Wall Ball Shot',
          'unidad': 'kg',
          'series': [
            for (var i = 0; i < 3; i++) {'repeticiones': 20, 'peso': 6},
          ],
        },
      ],
    });
  }

  /// Un ejemplo que usa las cifras reales del resumen, para que se vea creíble.
  @override
  Future<FatigueSummary> fatigueSummary(Map<String, dynamic> brief) async {
    await Future<void>.delayed(delay);
    final reliable = brief['historialSuficiente'] == true;
    final ratio = brief['razonAgudaCronica'];
    final cardioShare = ((brief['cardio'] as Map?)?['parteDeLaSemana'] as num? ?? 0) * 100;
    return FatigueSummary(
      headline: reliable ? l10n.ai.demoLoadTitle(rising: ratio is num && ratio > 1.3) : l10n.ai.demoLearning,
      summary: reliable
          ? l10n.ai.demoLoadText(ratio is num ? formatFixed(ratio, 2) : '—', cardioShare.round())
          : l10n.ai.demoFewDays(brief['diasDeHistorial']),
      points: [l10n.ai.demoNote],
      suggestion: l10n.ai.demoAdvice,
    );
  }

  @override
  Future<List<String>> translateSteps(String exercise, List<String> steps) async {
    await Future<void>.delayed(delay);
    return [for (var i = 0; i < steps.length; i++) l10n.ai.demoStep(i + 1, steps[i])];
  }
}
