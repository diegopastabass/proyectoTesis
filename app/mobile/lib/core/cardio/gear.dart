/// Zapatillas y bicicletas con los kilómetros que llevan (R26.12).
library;

import '../common/numbers.dart';
import 'activity.dart';

class Gear {
  const Gear({required this.id, required this.name, required this.discipline, this.startKm = 0, this.limitKm, this.retired = false});

  static Gear? tryParse(Object? m) => m is Map && m['id'] is String
      ? Gear(
          id: m['id'] as String,
          name: m['name'] as String? ?? '',
          discipline: Discipline.from(m['discipline']),
          startKm: (m['startKm'] as num?)?.toDouble() ?? 0,
          limitKm: (m['limitKm'] as num?)?.toDouble(),
          retired: m['retired'] == true,
        )
      : null;

  final String id;
  final String name;
  final Discipline discipline;

  /// Kilómetros que ya tenía al agregarla.
  final double startKm;

  /// Desde cuántos kilómetros avisar (null = no avisar).
  final double? limitKm;

  /// Ya no se usa: conserva su historia y no se ofrece más.
  final bool retired;

  Gear copyWith({String? name, double? startKm, double? limitKm, bool clearLimit = false, bool? retired}) => Gear(
        id: id,
        name: name ?? this.name,
        discipline: discipline,
        startKm: startKm ?? this.startKm,
        limitKm: clearLimit ? null : (limitKm ?? this.limitKm),
        retired: retired ?? this.retired,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'discipline': discipline.name,
        if (startKm > 0) 'startKm': round1(startKm),
        'limitKm': ?limitKm,
        if (retired) 'retired': true,
      };
}

/// El equipo de la persona y el que usa por defecto en cada disciplina.
class GearList {
  const GearList({this.items = const [], this.usual = const {}});

  factory GearList.fromMap(Map<String, dynamic> m) {
    final usual = m['usual'];
    return GearList(
      items: [for (final g in m['items'] is List ? m['items'] as List : const []) ?Gear.tryParse(g)],
      usual: {
        for (final MapEntry(:key, :value) in (usual is Map ? usual : const {}).entries)
          if (value is String) Discipline.from(key): value,
      },
    );
  }

  final List<Gear> items;
  final Map<Discipline, String> usual;

  Gear? byId(String? id) => items.where((g) => g.id == id).firstOrNull;

  /// En uso para una disciplina.
  List<Gear> of(Discipline d) => [for (final g in items) if (g.discipline == d && !g.retired) g];

  /// La que se propone al guardar: la de siempre o, si hay una sola, esa.
  Gear? suggested(Discipline d) {
    final options = of(d);
    return options.where((g) => g.id == usual[d]).firstOrNull ?? (options.length == 1 ? options.single : null);
  }

  /// Agrega o reemplaza.
  GearList put(Gear g) => GearList(items: items.any((x) => x.id == g.id) ? [for (final x in items) x.id == g.id ? g : x] : [...items, g], usual: usual);

  GearList remove(String id) => GearList(items: [for (final g in items) if (g.id != id) g], usual: {for (final e in usual.entries) if (e.value != id) e.key: e.value});

  GearList setUsual(Discipline d, String id) => GearList(items: items, usual: {...usual, d: id});

  Map<String, dynamic> toMap() => {
        'items': [for (final g in items) g.toMap()],
        'usual': {for (final e in usual.entries) e.key.name: e.value},
      };
}

/// Kilómetros que lleva: los que tenía más los de cada salida. Si una salida cambió de
/// disciplina, sus kilómetros en bici no gastan las zapatillas.
double gearKm(Gear g, Iterable<CardioActivity> activities) =>
    g.startKm + activities.where((a) => a.gearId == g.id && a.discipline == g.discipline).fold(0.0, (s, a) => s + a.stats.distanceM / 1000);

/// Ya pasó el límite que la persona puso.
bool gearWorn(Gear g, double km) => !g.retired && g.limitKm != null && km >= g.limitKm!;
