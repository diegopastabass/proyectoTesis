import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/suggestions/alerts.dart';
import '../features/quick/quick_add.dart';
import 'dock.dart';
import 'live_pill.dart';
import 'milestone.dart';
import 'modules.dart';
import 'navigation.dart';
import 'providers.dart';
import 'shell_header.dart';
import 'theme.dart';

export 'shell_header.dart' show AppLogo;

/// Marco de la app: encabezado con las secciones del módulo arriba y barra flotante
/// abajo. El contenido pasa por debajo de los dos, y al bajar por él se recogen para
/// dejarle la pantalla.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.location, required this.shell});

  final String location;

  /// Las secciones, cada una con su propia pila de pantallas.
  final StatefulNavigationShell shell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> with TickerProviderStateMixin, WidgetsBindingObserver {
  /// Última sección vista de cada módulo: al volver al módulo se retoma ahí.
  final _last = <ModuleId, int>{};

  /// Desplazamiento de la pantalla abierta en cada sección, para volver al inicio.
  final _positions = <int, ScrollPosition>{};

  late final _dock = AnimationController(vsync: this);
  late final _header = AnimationController(vsync: this);
  final _addKey = GlobalKey();

  bool _collapsed = false;

  /// Cuánto se avanzó sin cambiar de sentido: un temblor del dedo no mueve la barra.
  double _travel = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _header.value = _nested ? 1 : 0;
  }

  @override
  void didUpdateWidget(AppShell old) {
    super.didUpdateWidget(old);
    if (old.location == widget.location && old.shell.currentIndex == widget.shell.currentIndex) return;
    // Pantalla nueva: se parte con la barra completa.
    _collapse(false);
    _settleHeader();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _dock.dispose();
    _header.dispose();
    super.dispose();
  }

  Section get _section => allSections[widget.shell.currentIndex];

  /// Hay una pantalla abierta sobre la sección (una sesión, una receta…): trae su propio
  /// título y su botón de volver.
  bool get _nested => widget.location != _section.path;

  // -------------------------------------------------------------------------
  // Recoger y mostrar las barras
  // -------------------------------------------------------------------------

  void _to(AnimationController controller, double target) {
    if (controller.value == target && !controller.isAnimating) return;
    if (Motion.reduced(context)) {
      controller.value = target;
    } else {
      controller.animateWith(SpringSimulation(Motion.spring(response: 0.38), controller.value, target, 0, snapToEnd: true));
    }
  }

  void _settleHeader() => _to(_header, _nested || _collapsed ? 1 : 0);

  void _collapse(bool value) {
    _travel = 0;
    if (_collapsed == value) return;
    _collapsed = value;
    _to(_dock, value ? 1 : 0);
    _settleHeader();
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical || n is! ScrollUpdateNotification) return false;
    final from = n.context;
    if (from != null && from.mounted) {
      if (Scrollable.maybeOf(from)?.position case final position?) _positions[widget.shell.currentIndex] = position;
    }
    final m = n.metrics;
    if (m.pixels <= 0) {
      _collapse(false);
      return false;
    }
    // Ni en el rebote del final ni en pantallas donde casi no hay nada que ganar. Con
    // VoiceOver la barra no se mueve: quien no la ve no sabría que cambió.
    if (m.outOfRange || m.maxScrollExtent < 140 || MediaQuery.accessibleNavigationOf(context)) return false;
    final delta = n.scrollDelta ?? 0;
    _travel = _travel.sign == delta.sign ? _travel + delta : delta;
    if (_travel > 16 && m.pixels > 40) _collapse(true);
    if (_travel < -12) _collapse(false);
    return false;
  }

  void _scrollToTop() {
    final position = _positions[widget.shell.currentIndex];
    if (position == null || !position.context.storageContext.mounted || position.pixels <= 0) return;
    position.animateTo(0, duration: Motion.standardDuration, curve: Curves.easeOutCubic);
  }

  /// Tocar la hora vuelve al inicio, como en las demás apps del iPhone.
  @override
  void handleStatusBarTap() {
    if (ModalRoute.of(context)?.isCurrent ?? true) _scrollToTop();
  }

  // -------------------------------------------------------------------------
  // Cambiar de sección
  // -------------------------------------------------------------------------

  /// Abre una sección como quedó. La que ya está abierta vuelve a su inicio, y si eso
  /// cierra un editor con cambios, pregunta antes.
  Future<void> _open(int index) async {
    final again = index == widget.shell.currentIndex;
    if (again && !_nested) return _scrollToTop();
    if (again && ref.read(openEditorsProvider).dirtyIn(allSections[index].path) && !await confirmLeave(context)) return;
    if (mounted) widget.shell.goBranch(index, initialLocation: again);
  }

  /// Un módulo se retoma en la sección donde se dejó. Al tocar el que ya está abierto se
  /// vuelve paso a paso a su inicio: primero cierra lo abierto encima, después va a su
  /// primera sección y, si ya está en ella, sube hasta arriba.
  void _openModule(AppModule m) {
    final first = allSections.indexOf(m.sections.first);
    if (m.id != moduleOf(_section).id) {
      HapticFeedback.selectionClick();
      _open(_last[m.id] ?? first);
    } else {
      _open(_nested ? widget.shell.currentIndex : first);
    }
  }

  @override
  Widget build(BuildContext context) {
    final section = _section;
    final module = moduleOf(section);
    _last[module.id] = widget.shell.currentIndex;
    ref.listen(pendingMilestoneProvider, (_, milestone) {
      if (milestone != null) celebrateMilestone(context, ref, milestone);
    });
    final alert = ref.watch(fatigueAlertsProvider).value?.any((a) => a.severity != Severity.info) ?? false;

    return Scaffold(
      extendBody: true,
      body: Stack(children: [
        Positioned.fill(child: NotificationListener<ScrollNotification>(onNotification: _onScroll, child: widget.shell)),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: ShellHeader(
            module: module,
            section: section,
            hidden: _header,
            onSection: (s) => _open(allSections.indexOf(s)),
            onModule: _openModule,
          ),
        ),
      ]),
      bottomNavigationBar: FloatingDock(
        current: module,
        collapse: _dock,
        onModule: _openModule,
        onExpand: () => _collapse(false),
        addKey: _addKey,
        onAdd: () => showQuickAdd(context, ref, from: _addKey, location: GoRouterState.of(context).uri.toString()),
        alerts: {if (alert && module.id != ModuleId.progreso) ModuleId.progreso},
        accessory: ref.watch(liveSessionProvider) ? const LivePill() : null,
      ),
    );
  }
}
