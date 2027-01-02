/// Barra flotante de la app: los módulos en una cápsula de cristal y, aparte, el botón
/// «+». Al bajar por una pantalla se recoge en un botón redondo con el ícono de la
/// sección, y vuelve completa al subir o al tocarlo.
library;

import 'dart:math' as math;
import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../ui/widgets.dart';
import 'modules.dart';
import 'theme.dart';

/// Alto de la barra completa y diámetro de los botones redondos cuando está recogida.
const dockHeight = 60.0;
const dockCollapsed = 50.0;

/// Alto de la sesión en curso, que va sobre la barra.
const _accessoryHeight = 46.0;
const _gap = 8.0;
const _side = 16.0;
const _maxWidth = 520.0;

/// Distancia al borde inferior: sobre la línea de inicio del iPhone, sin alejarse de más.
double _dockBottom(BuildContext context) => math.max(12, MediaQuery.viewPaddingOf(context).bottom - 12);

class FloatingDock extends StatelessWidget {
  const FloatingDock({
    super.key,
    required this.current,
    required this.collapse,
    required this.onModule,
    required this.onExpand,
    required this.onAdd,
    required this.addKey,
    this.alerts = const {},
    this.accessory,
  });

  final AppModule current;

  /// 0 = completa, 1 = recogida.
  final Animation<double> collapse;
  final ValueChanged<AppModule> onModule;
  final VoidCallback onExpand;
  final VoidCallback onAdd;

  /// Ubica el botón «+»: de ahí crece su menú.
  final GlobalKey addKey;

  /// Módulos con un aviso por ver: llevan un punto.
  final Set<ModuleId> alerts;

  /// Sesión o actividad en curso. Con la barra recogida baja a la misma línea, entre
  /// los dos botones.
  final Widget? accessory;

  @override
  Widget build(BuildContext context) {
    final bottom = _dockBottom(context);
    final extra = accessory == null ? 0.0 : _accessoryHeight + _gap;
    // El alto no cambia al recogerse: el contenido no salta y los avisos quedan en su sitio.
    return SizedBox(
      height: _gap + extra + dockHeight + bottom,
      child: Padding(
        padding: EdgeInsets.fromLTRB(_side, _gap, _side, bottom),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxWidth),
            child: MediaQuery.withClampedTextScaling(
              // Como la barra de pestañas de iOS: los nombres casi no crecen, para que quepan los cinco.
              maxScaleFactor: 1.15,
              child: LayoutBuilder(
                builder: (context, box) => AnimatedBuilder(
                  animation: collapse,
                  builder: (context, _) => _layout(context, box.maxWidth, collapse.value),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _layout(BuildContext context, double width, double t) {
    final size = lerpDouble(dockHeight, dockCollapsed, t)!;
    final rise = (dockHeight - size) / 2;
    final pill = lerpDouble(width - dockHeight - _gap, dockCollapsed, t)!;
    // La sesión baja cuando la barra ya se achicó, para no cruzarse con ella.
    final down = const Interval(0.35, 1).transform(t);
    final inset = lerpDouble(0, dockCollapsed + _gap, down)!;
    return Stack(clipBehavior: Clip.none, children: [
      if (accessory != null)
        Positioned(
          left: inset,
          right: inset,
          bottom: lerpDouble(dockHeight + _gap, (dockHeight - dockCollapsed) / 2, down),
          height: lerpDouble(_accessoryHeight, dockCollapsed, down),
          child: accessory!,
        ),
      Positioned(
        left: 0,
        bottom: rise,
        width: pill,
        height: size,
        child: _Pill(
          current: current,
          full: width - dockHeight - _gap,
          t: t,
          alerts: alerts,
          onModule: onModule,
          onExpand: onExpand,
        ),
      ),
      Positioned(right: 0, bottom: rise, width: size, height: size, child: AddButton(key: addKey, onPressed: onAdd)),
    ]);
  }
}

/// Cápsula con los módulos. Al recogerse se achica hacia la izquierda y el ícono del
/// módulo abierto se desliza hasta quedar solo, al centro del círculo.
class _Pill extends StatelessWidget {
  const _Pill({required this.current, required this.full, required this.t, required this.alerts, required this.onModule, required this.onExpand});

  final AppModule current;

  /// Ancho con la barra completa.
  final double full;
  final double t;
  final Set<ModuleId> alerts;
  final ValueChanged<AppModule> onModule;
  final VoidCallback onExpand;

  static const _pad = 5.0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final items = dockModules;
    final selected = items.indexWhere((m) => m.id == current.id);
    final itemWidth = (full - 2 * _pad) / items.length;
    final collapsedLeft = (dockCollapsed - itemWidth) / 2;
    final others = (1 - t * 2.2).clamp(0.0, 1.0);
    final open = t < 0.5;

    Widget item(AppModule m, int i) {
      final isSelected = i == selected;
      final expandedLeft = _pad + i * itemWidth;
      final alert = alerts.contains(m.id);
      return Positioned(
        left: isSelected ? lerpDouble(expandedLeft, collapsedLeft, t) : expandedLeft,
        top: 0,
        bottom: 0,
        width: itemWidth,
        child: Opacity(
          opacity: isSelected ? 1 : others,
          child: Semantics(
            container: true,
            button: true,
            selected: isSelected,
            label: alert ? '${m.label}, ${l10n.nav.pendingAlert}' : m.label,
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onModule(m),
              child: Pressable(
                scale: 0.9,
                child: _Item(module: m, selected: isSelected, alert: alert, t: t),
              ),
            ),
          ),
        ),
      );
    }

    return Glass(
      child: Stack(children: [
        // La cápsula de fondo se desliza hasta el módulo elegido.
        if (selected >= 0)
          TweenAnimationBuilder<double>(
            tween: Tween(end: selected.toDouble()),
            duration: Motion.reduced(context) ? Duration.zero : Motion.standardDuration,
            curve: Motion.standard,
            builder: (_, at, child) => Positioned(left: _pad + at * itemWidth, top: _pad, bottom: _pad, width: itemWidth, child: child!),
            child: Opacity(
              opacity: (1 - t * 1.6).clamp(0.0, 1.0),
              child: DecoratedBox(decoration: ShapeDecoration(color: c.fg.withValues(alpha: 0.1), shape: const StadiumBorder())),
            ),
          ),
        Positioned.fill(
          child: ExcludeSemantics(
            excluding: !open,
            child: IgnorePointer(ignoring: !open, child: Stack(children: [for (final (i, m) in items.indexed) item(m, i)])),
          ),
        ),
        // Comunidad no está en la barra: recogida, muestra igual en qué módulo se está.
        if (selected < 0)
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: dockCollapsed,
            child: IgnorePointer(child: Opacity(opacity: ((t - 0.5) * 2).clamp(0.0, 1.0), child: Icon(current.icon, size: 24, color: c.primary))),
          ),
        if (!open)
          Positioned.fill(
            child: Semantics(
              container: true,
              button: true,
              label: [l10n.nav.showBar(current.label), if (alerts.isNotEmpty) l10n.nav.pendingAlert].join(', '),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onExpand,
                child: alerts.isEmpty || alerts.contains(current.id) ? null : const Align(alignment: Alignment(0.55, -0.55), child: _AlertDot()),
              ),
            ),
          ),
      ]),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({required this.module, required this.selected, required this.alert, required this.t});

  final AppModule module;
  final bool selected;
  final bool alert;
  final double t;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = selected ? c.primary : c.muted;
    return Stack(alignment: Alignment.center, children: [
      Align(
        // Sin el nombre, el ícono baja hasta el centro del círculo.
        alignment: Alignment(0, lerpDouble(-0.42, 0, t)!),
        child: Stack(clipBehavior: Clip.none, children: [
          Icon(module.icon, size: 24, color: color),
          if (alert) const Positioned(right: -3, top: -2, child: _AlertDot()),
        ]),
      ),
      Align(
        alignment: const Alignment(0, 0.68),
        child: Opacity(
          opacity: (1 - t * 2.5).clamp(0.0, 1.0),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(module.label, maxLines: 1, style: TextStyle(fontSize: 10.5, fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: color)),
            ),
          ),
        ),
      ),
    ]);
  }
}

class _AlertDot extends StatelessWidget {
  const _AlertDot();

  @override
  Widget build(BuildContext context) =>
      Container(width: 9, height: 9, decoration: BoxDecoration(color: context.colors.warning, shape: BoxShape.circle, border: Border.all(color: context.colors.card, width: 1.5)));
}

/// Botón «+»: registrar algo desde cualquier pantalla. `turned` lo gira hasta una ×.
class AddButton extends StatelessWidget {
  const AddButton({super.key, required this.onPressed, this.turned = 0});

  final VoidCallback onPressed;
  final double turned;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      button: true,
      label: turned > 0.5 ? l10n.nav.close : l10n.nav.add,
      excludeSemantics: true,
      child: Pressable(
        scale: 0.9,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onPressed,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: c.gradient,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.28), blurRadius: 18, offset: const Offset(0, 6))],
            ),
            child: Center(child: Transform.rotate(angle: turned * math.pi / 4, child: Icon(Icons.add_rounded, size: 30, color: c.onPrimary))),
          ),
        ),
      ),
    );
  }
}

/// Superficie de cristal: desenfoca lo que pasa por debajo, con un borde fino y sombra
/// solo por fuera (por dentro oscurecería el cristal).
class Glass extends StatelessWidget {
  const Glass({super.key, required this.child, this.radius = 32, this.solid = false});

  final Widget child;
  final double radius;

  /// Casi opaca: para un menú, que se lee sobre cualquier fondo.
  final bool solid;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final corners = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: corners,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.24), blurRadius: 22, blurStyle: BlurStyle.outer)],
      ),
      child: ClipRRect(
        borderRadius: corners,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: c.card.withValues(alpha: solid ? 0.96 : 0.72),
              borderRadius: corners,
              border: Border.all(color: c.borderStrong.withValues(alpha: 0.35), width: 0.7),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
