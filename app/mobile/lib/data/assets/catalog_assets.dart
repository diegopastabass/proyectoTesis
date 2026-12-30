import 'dart:convert';

import 'package:flutter/services.dart';

import '../../core/nutrition/models.dart';
import '../../core/nutrition/seed.dart';
import '../../core/strength/catalog.dart';
import '../../core/strength/models.dart';

/// Datos que vienen dentro de la app (assets/data), compartidos con la versión web.
class CatalogAssets {
  CatalogAssets([AssetBundle? bundle]) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;

  Future<Map<String, dynamic>> _json(String path) async => jsonDecode(await _bundle.loadString(path)) as Map<String, dynamic>;

  /// Semilla de alimentos (valores aproximados, marcados como no verificados).
  Future<List<Food>> seedFoods(String createdBy) async => seedFoodsFromJson(await _json('assets/data/foods.seed.json'), createdBy);

  /// Catálogo de free-exercise-db (739 ejercicios), con nombres en español o en inglés.
  Future<List<Exercise>> exercises({bool english = false}) async {
    final [raw, es, rest] = await Future.wait([
      _json('assets/data/exercises.json'),
      _json('assets/data/exercises_es.json'),
      _json('assets/data/exercises_es_rest.json'),
    ]);
    return buildExercises((raw['exercises'] as List).cast<Map<String, dynamic>>(), es, english: english, restEs: rest);
  }
}
