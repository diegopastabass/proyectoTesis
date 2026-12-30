/// Gimnasios de la persona (R22.13, R22.15, R22.16): la unidad de sus discos, las barras y
/// los discos que tiene, y en qué viene marcada cada máquina.
library;

import '../common/units.dart';
import 'weights.dart';

/// En qué viene marcada una máquina. `plates`: solo el número de la placa.
enum MachineUnit {
  kg,
  lb,
  plates;

  static MachineUnit? tryParse(Object? v) => values.where((m) => m.name == v).firstOrNull;

  static MachineUnit of(WeightUnit unit) => unit == WeightUnit.kg ? kg : lb;

  /// null en las que solo traen un número.
  WeightUnit? get unit => switch (this) { kg => WeightUnit.kg, lb => WeightUnit.lb, plates => null };
}

List<double> _numbers(Object? raw, List<double> fallback) {
  if (raw is! List) return fallback;
  final list = {for (final n in raw) if (n is num && n > 0) n.toDouble()}.toList()..sort((a, b) => b.compareTo(a));
  return list.isEmpty ? fallback : list;
}

class Gym {
  const Gym({required this.id, required this.name, this.unit = WeightUnit.kg, this.ownBars, this.ownPlates, this.machines = const {}});

  factory Gym.fromMap(Map<dynamic, dynamic> m) {
    final unit = WeightUnit.from(m['unit']);
    return Gym(
      id: m['id'] as String? ?? '',
      name: m['name'] as String? ?? '',
      unit: unit,
      ownBars: m['bars'] == null ? null : _numbers(m['bars'], standardBars[unit]!),
      ownPlates: m['plates'] == null ? null : _numbers(m['plates'], standardPlates[unit]!),
      machines: {
        if (m['machines'] case final Map<dynamic, dynamic> raw)
          for (final e in raw.entries) '${e.key}': ?MachineUnit.tryParse(e.value),
      },
    );
  }

  final String id;
  final String name;

  /// Unidad de los discos y las mancuernas.
  final WeightUnit unit;

  /// Las barras y los discos que tiene, en [unit]. null = los más comunes.
  final List<double>? ownBars;
  final List<double>? ownPlates;

  /// Unidad de cada máquina, por id de ejercicio.
  final Map<String, MachineUnit> machines;

  /// De mayor a menor.
  List<double> get bars => ownBars ?? standardBars[unit]!;

  List<double> get plates => ownPlates ?? standardPlates[unit]!;

  /// Al cambiar la unidad, las barras y los discos vuelven a los habituales de esa unidad.
  Gym copyWith({String? name, WeightUnit? unit, List<double>? bars, List<double>? plates, Map<String, MachineUnit>? machines}) {
    final changed = unit != null && unit != this.unit;
    return Gym(
      id: id,
      name: name ?? this.name,
      unit: unit ?? this.unit,
      ownBars: bars ?? (changed ? null : ownBars),
      ownPlates: plates ?? (changed ? null : ownPlates),
      machines: machines ?? this.machines,
    );
  }

  Gym withMachine(String exerciseId, MachineUnit? unit) => copyWith(machines: {...machines}..remove(exerciseId)..addAll({exerciseId: ?unit}));

  Map<String, dynamic> toMap() => {'id': id, 'name': name, 'unit': unit.name, 'bars': ?ownBars, 'plates': ?ownPlates, 'machines': {for (final e in machines.entries) e.key: e.value.name}};
}

/// Los gimnasios guardados y en cuál se entrena ahora (`settings/gyms`).
class Gyms {
  const Gyms({this.list = const [], this.activeId});

  factory Gyms.fromMap(Map<String, dynamic> data) => Gyms(
        list: [for (final g in data['list'] as List? ?? const []) if (g is Map) Gym.fromMap(g)],
        activeId: data['active'] as String?,
      );

  final List<Gym> list;
  final String? activeId;

  /// El elegido o, si hay uno solo, ese.
  Gym? get active => list.where((g) => g.id == activeId).firstOrNull ?? (list.length == 1 ? list.single : null);

  Gyms save(Gym gym) => Gyms(list: list.any((g) => g.id == gym.id) ? [for (final g in list) g.id == gym.id ? gym : g] : [...list, gym], activeId: activeId ?? gym.id);

  Gyms remove(String id) => Gyms(list: [for (final g in list) if (g.id != id) g], activeId: activeId == id ? null : activeId);

  Gyms select(String id) => Gyms(list: list, activeId: id);

  Map<String, dynamic> toMap() => {'list': [for (final g in list) g.toMap()], 'active': ?activeId};
}
