/// Lo que la persona no quiere ver, o no quiere que otros vean (R25.6, R25.7).
///
/// - [shown]: si se muestran las calorías y el peso. Se puede seguir anotando sin verlos.
/// - [bodyLockProvider]: fotos y medidas detrás de Face ID.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../platform/platform_providers.dart';
import 'providers.dart';

/// Los números que la persona quiere ver.
class Shown {
  const Shown({this.kcal = true, this.weight = true});

  final bool kcal;
  final bool weight;

  @override
  bool operator ==(Object other) => other is Shown && other.kcal == kcal && other.weight == weight;

  @override
  int get hashCode => Object.hash(kcal, weight);
}

/// Lo vigente, a mano para cualquier fila que muestre un número, como `l10n` con los textos.
/// Lo deja puesto [shownProvider], y al cambiar se vuelve a dibujar la app.
Shown shown = const Shown();

final shownProvider = Provider<Shown>((ref) =>
    shown = Shown(kcal: !ref.watch(localFlagProvider(UiFlag.kcalHidden)), weight: !ref.watch(localFlagProvider(UiFlag.weightHidden))));

/// Cuánto se puede dejar la app sin volver a pedir Face ID.
const bodyLockGrace = Duration(minutes: 1);

/// true si las fotos y medidas están bloqueadas ahora.
class BodyLockController extends Notifier<bool> with WidgetsBindingObserver {
  DateTime? _left;

  @override
  bool build() {
    WidgetsBinding.instance.addObserver(this);
    ref.onDispose(() => WidgetsBinding.instance.removeObserver(this));
    // Al abrir la app parte bloqueado; después cambia solo por [unlock], [setEnabled] o al
    // volver a ella.
    return _enabled;
  }

  bool get _enabled => ref.read(localFlagProvider(UiFlag.bodyLocked));

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_enabled) return;
    switch (state) {
      case AppLifecycleState.paused || AppLifecycleState.hidden:
        _left ??= DateTime.now();
      case AppLifecycleState.resumed:
        final left = _left;
        _left = null;
        if (left != null && DateTime.now().difference(left) > bodyLockGrace) this.state = true;
      case AppLifecycleState.inactive || AppLifecycleState.detached:
        break;
    }
  }

  /// Pide Face ID (o el código) y abre. Devuelve si quedó abierto.
  Future<bool> unlock() async {
    if (!state) return true;
    if (!await ref.read(deviceServiceProvider).authenticate(l10n.tracking.unlockReason)) return false;
    state = false;
    return true;
  }

  /// Activa o apaga el bloqueo. Las dos cosas piden Face ID: apagarlo sin él lo volvería
  /// inútil, y activarlo sin poder abrirlo dejaría las fotos fuera de alcance.
  Future<bool> setEnabled(bool on) async {
    final device = ref.read(deviceServiceProvider);
    if (on && !await device.canAuthenticate()) return false;
    if (!await device.authenticate(l10n.tracking.unlockReason)) return false;
    ref.read(localFlagProvider(UiFlag.bodyLocked).notifier).set(on);
    state = false;
    return true;
  }
}

final bodyLockProvider = NotifierProvider<BodyLockController, bool>(BodyLockController.new);
