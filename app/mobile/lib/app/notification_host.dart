import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/activity/reminders.dart';
import '../platform/home_widget/home_widget_service.dart';
import '../platform/platform_providers.dart';
import 'cardio_providers.dart';
import 'group_providers.dart';
import 'navigation.dart';
import 'providers.dart';
import 'router.dart';

/// Mantiene programados los recordatorios y abre la pantalla de cada aviso tocado.
///
/// También actualiza lo que se ve o se comparte fuera de la app: los widgets de la pantalla de
/// inicio y la cifra de los retos en grupo.
///
/// Los avisos se recalculan cuando cambian los datos (registrar una comida quita
/// el aviso de esa comida de hoy) y cada vez que la app vuelve a primer plano.
class NotificationHost extends ConsumerStatefulWidget {
  const NotificationHost({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<NotificationHost> createState() => _NotificationHostState();
}

class _NotificationHostState extends ConsumerState<NotificationHost> {
  StreamSubscription<String>? _taps;
  ProviderSubscription<List<PlannedReminder>?>? _plan;
  ProviderSubscription<HomeWidgetData?>? _widget;
  ProviderSubscription<GroupPending>? _groups;
  Timer? _widgetDebounce;
  late final AppLifecycleListener _lifecycle;
  Timer? _debounce;
  Timer? _midnight;

  @override
  void initState() {
    super.initState();
    final service = ref.read(notificationServiceProvider);
    _taps = service.taps.listen(_open);
    service.launchRoute().then((route) {
      if (route != null) _open(route);
    }).ignore();
    _waitMidnight();
    _lifecycle = AppLifecycleListener(onResume: () {
      ref.read(reminderClockProvider.notifier).tick();
      _waitMidnight();
      // Los permisos pudieron cambiar en Ajustes mientras la app no estaba a la vista.
      ref.invalidate(notificationStatusProvider);
      ref.invalidate(locationStatusProvider);
      ref.invalidate(healthStatusProvider);
    });
    // Si iOS cerró la app a mitad de una grabación de cardio, el GPS se retoma al
    // abrirla, aunque no se entre a Cardio.
    ref.read(recordingProvider);
    _plan = ref.listenManual(reminderPlanProvider, (_, plan) => _schedule(plan), fireImmediately: true);
    // Widgets de la pantalla de inicio: se actualizan cuando cambia el resumen del día.
    _widget = ref.listenManual(homeWidgetDataProvider, (before, data) {
      if (data == null || data == before) return;
      _widgetDebounce?.cancel();
      _widgetDebounce = Timer(const Duration(seconds: 1), () => ref.read(homeWidgetServiceProvider).update(data));
    }, fireImmediately: true);
    // La cifra de los retos en grupo se envía desde cualquier pantalla, sin tener que entrar a ellos.
    _groups = ref.listenManual(groupPendingProvider, (_, pending) => ref.read(groupActionsProvider).send(pending).ignore(), fireImmediately: true);
  }

  void _open(String route) {
    if (mounted) ref.read(routerProvider).go(route, extra: newRequest());
  }

  /// Con la app abierta a la medianoche, "hoy" pasa a ser el día nuevo.
  void _waitMidnight() {
    _midnight?.cancel();
    final now = DateTime.now();
    // Un segundo después: un temporizador que se adelanta vería todavía el día anterior.
    _midnight = Timer(DateTime(now.year, now.month, now.day + 1, 0, 0, 1).difference(now), () {
      if (!mounted) return;
      ref.read(reminderClockProvider.notifier).tick();
      _waitMidnight();
    });
  }

  /// Agrupa cambios seguidos (por ejemplo, al cargar los datos) en una sola programación.
  void _schedule(List<PlannedReminder>? plan) {
    if (plan == null) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), () {
      ref.read(notificationServiceProvider).replaceAll(plan).catchError((Object e) => debugPrint('No se pudieron programar los avisos: $e'));
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _midnight?.cancel();
    _widgetDebounce?.cancel();
    _taps?.cancel();
    _plan?.close();
    _widget?.close();
    _groups?.close();
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
