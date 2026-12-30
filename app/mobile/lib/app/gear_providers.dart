/// Zapatillas y bicicletas de la persona (R26.12).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/cardio/activity.dart';
import '../core/cardio/gear.dart';
import '../data/repositories.dart';
import 'cardio_providers.dart';
import 'providers.dart';

final gearProvider = Provider<GearList>((ref) => GearList.fromMap(ref.watch(settingsDocProvider(SettingsDoc.gear)).value ?? const {}));

/// Kilómetros que lleva cada una.
final gearKmProvider = Provider<Map<String, double>>((ref) {
  final activities = ref.watch(cardioActivitiesProvider).value ?? const <CardioActivity>[];
  return {for (final g in ref.watch(gearProvider).items) g.id: gearKm(g, activities)};
});

class GearActions {
  GearActions(this._ref);

  final Ref _ref;

  Future<void> _change(GearList Function(GearList g) change) async {
    final current = await readSettingsDoc(_ref, SettingsDoc.gear);
    await saveSettingsDoc(_ref, SettingsDoc.gear, change(GearList.fromMap(current)).toMap());
  }

  Future<void> save(Gear gear) => _change((g) => g.put(gear));

  Future<void> setUsual(Discipline d, String id) => _change((g) => g.setUsual(d, id));

  /// La borra también de las salidas en que se usó.
  Future<void> remove(String id) async {
    await _change((g) => g.remove(id));
    await _ref.read(cardioActivitiesProvider.notifier).clearGear(id);
  }
}

final gearActionsProvider = Provider<GearActions>(GearActions.new);
