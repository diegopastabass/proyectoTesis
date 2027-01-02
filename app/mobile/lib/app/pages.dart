/// Cómo llega cada pantalla: con la transición del iPhone, que se puede devolver deslizando desde el
/// borde.
library;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:go_router/go_router.dart';

import '../ui/widgets.dart' show Arrival;

/// Página de una ruta.
///
/// Todas son de esta clase, por dos motivos:
/// - Con `builder`, go_router 18 elige la animación buscando la `MaterialApp` del paquete
///   `material_ui`. No reconoce la de Flutter y abriría cada pantalla de golpe y sin el gesto.
/// - Entre clases distintas, Flutter envuelve la pantalla de abajo mientras se tapa: la cambia de
///   lugar y la dibuja entera otra vez, al abrir y al volver.
class AppPage extends Page<void> {
  const AppPage({super.key, required this.child, this.from, this.fullScreen = false});

  /// Página de una ruta que solo depende de su dirección.
  AppPage.of(GoRouterState s, this.child, {this.fullScreen = false})
      : from = (s.matchedLocation, s.uri.query, s.extra),
        super(key: s.pageKey);

  final Widget child;

  /// De dónde salió `child`. go_router arma todas las páginas de nuevo en cada salto: mientras esto
  /// no cambie, la que queda abajo conserva lo que ya tenía dibujado.
  final Object? from;

  /// Sube desde abajo y no se cierra deslizando desde el borde.
  final bool fullScreen;

  @override
  Route<void> createRoute(BuildContext context) => _AppPageRoute(this);
}

class _AppPageRoute extends PageRoute<void> with MaterialRouteTransitionMixin<void> {
  _AppPageRoute(AppPage page) : super(settings: page);

  AppPage get _page => settings as AppPage;
  late AppPage _drawn = _page;

  @override
  Widget buildContent(BuildContext context) {
    if (_page.from == null || _page.from != _drawn.from) _drawn = _page;
    return Arrival(animation: controller!, child: _drawn.child);
  }

  @override
  void didChangeNext(Route<dynamic>? nextRoute) {
    super.didChangeNext(nextRoute);
    if (nextRoute != null) refreshSemantics(subtreeContext);
  }

  /// La de más abajo (el ingreso, el marco con las secciones) reemplaza a la que había sin moverse:
  /// no hay a qué volver. `isFirst` no sirve, porque la que se va todavía cuenta.
  @override
  Duration get transitionDuration => navigator!.widget.pages.firstOrNull?.key == _page.key ? Duration.zero : super.transitionDuration;

  @override
  bool get fullscreenDialog => _page.fullScreen;

  @override
  bool get maintainState => true;
}

/// Las secciones, cada una viva como quedó. Solo se ve y se mueve la abierta.
class SectionStack extends StatelessWidget {
  const SectionStack({super.key, required this.open, required this.children});

  final int open;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => IndexedStack(index: open, children: [
        for (final (i, child) in children.indexed) _SectionSlot(open: i == open, child: child),
      ]);
}

class _SectionSlot extends StatefulWidget {
  const _SectionSlot({required this.open, required this.child});

  final bool open;
  final Widget child;

  @override
  State<_SectionSlot> createState() => _SectionSlotState();
}

class _SectionSlotState extends State<_SectionSlot> {
  @override
  void didUpdateWidget(_SectionSlot old) {
    super.didUpdateWidget(old);
    if (old.open && !widget.open) refreshSemantics(context);
  }

  @override
  Widget build(BuildContext context) => Offstage(offstage: !widget.open, child: TickerMode(enabled: widget.open, child: widget.child));
}

/// Vuelve a calcular todo lo que VoiceOver lee de una pantalla que se tapa o de una sección que se
/// esconde.
///
/// Si además estaba cambiando, Flutter 3.47 busca a quién actualizar con datos de un cuadro
/// anterior, falla (`PipelineOwner.flushSemantics`) y se sigue leyendo lo de abajo.
void refreshSemantics(BuildContext? context) {
  if (context == null || !SemanticsBinding.instance.semanticsEnabled) return;
  void mark(RenderObject o) {
    o.markNeedsSemanticsUpdate();
    o.visitChildren(mark);
  }

  if (context.findRenderObject() case final root?) mark(root);
}

/// Pantalla que devuelve algo o que no tiene ruta propia: una foto, un formulario, el lector de códigos.
class AppPageRoute<T> extends MaterialPageRoute<T> {
  AppPageRoute(Widget page, {bool fullScreen = false}) : super(fullscreenDialog: fullScreen, builder: (_) => page);

  @override
  Widget buildContent(BuildContext context) => Arrival(animation: controller!, child: super.buildContent(context));
}

/// Fondo de lo que se abre dentro del marco: sin él, al deslizarse se vería a través lo que tapa.
class Backdrop extends StatelessWidget {
  const Backdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Material(color: Theme.of(context).scaffoldBackgroundColor, child: child);
}
