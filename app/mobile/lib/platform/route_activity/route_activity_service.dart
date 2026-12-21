/// Ruta en curso en la pantalla bloqueada y en la isla dinámica (Live Activity
/// de iOS): tiempo, distancia y cuándo toca comer, con un botón "Comí".
///
/// El tiempo y la cuenta regresiva avanzan solos en el sistema; la app solo
/// avisa los cambios (distancia cada ~100 m, pausa, comidas). Ver
/// ios/RestTimerWidget/RouteLiveActivity.swift.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../core/cardio/fueling.dart';

/// Lo que muestra la actividad en vivo.
class RouteActivityState {
  const RouteActivityState({
    required this.discipline,
    required this.title,
    required this.elapsedFrom,
    required this.elapsedS,
    required this.paused,
    required this.distanceM,
    this.nextFuelAt,
    this.dose,
  });

  /// Nombre de la disciplina (running, cycling, trekking): elige el ícono.
  final String discipline;
  final String title;

  /// Desde cuándo cuenta el tiempo (ahora menos el tiempo activo): así el
  /// sistema lo hace avanzar sin que la app lo actualice cada segundo.
  final DateTime elapsedFrom;

  /// Tiempo activo (se muestra fijo en pausa).
  final int elapsedS;
  final bool paused;
  final double distanceM;

  /// Próximo aviso de comer (null sin alimentación o en pausa).
  final DateTime? nextFuelAt;

  /// "20 g de carbohidratos".
  final String? dose;

  Map<String, Object?> toMap() => {
        'discipline': discipline,
        'title': title,
        'elapsedFrom': elapsedFrom.millisecondsSinceEpoch,
        'elapsedS': elapsedS,
        'paused': paused,
        'distanceM': distanceM.round(),
        'nextFuelAt': nextFuelAt?.millisecondsSinceEpoch,
        'dose': dose,
      };

  @override
  bool operator ==(Object other) => other is RouteActivityState && mapEquals(other.toMap(), toMap());

  @override
  int get hashCode => Object.hashAll(toMap().values);
}

abstract interface class RouteActivityService {
  /// Muestra o actualiza la actividad en vivo.
  Future<void> update(RouteActivityState state);

  /// La quita (al guardar o descartar la ruta).
  Future<void> end();

  /// "Comí" tocado en la isla dinámica o la pantalla bloqueada con la app abierta.
  Stream<FuelAction> get actions;

  /// Botones tocados mientras la app no escuchaba (se vacían al leerlos).
  Future<List<FuelAction>> drain();
}

class IosRouteActivityService implements RouteActivityService {
  IosRouteActivityService() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'action') _actions.add(FuelAction.fromJson(call.arguments));
    });
  }

  static const _channel = MethodChannel('nutriapp/route_activity');
  final _actions = StreamController<FuelAction>.broadcast();

  Future<T?> _call<T>(String method, [Object? args]) async {
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on Object catch (e) {
      // Sin Live Activities (desactivadas en Ajustes, simulador viejo): la grabación sigue igual.
      debugPrint('Actividad en vivo de la ruta: $e');
      return null;
    }
  }

  @override
  Future<void> update(RouteActivityState state) => _call<void>('update', state.toMap());

  @override
  Future<void> end() => _call<void>('end');

  @override
  Stream<FuelAction> get actions => _actions.stream;

  @override
  Future<List<FuelAction>> drain() async => [for (final a in await _call<List<Object?>>('drain') ?? const []) FuelAction.fromJson(a)];
}

/// Web y pruebas.
class NoRouteActivityService implements RouteActivityService {
  const NoRouteActivityService();

  @override
  Future<void> update(RouteActivityState state) async {}

  @override
  Future<void> end() async {}

  @override
  Stream<FuelAction> get actions => const Stream.empty();

  @override
  Future<List<FuelAction>> drain() async => const [];
}
