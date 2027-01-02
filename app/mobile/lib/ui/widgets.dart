/// Piezas de interfaz reutilizables, con patrones de iOS: tarjetas agrupadas,
/// respuesta inmediata al tocar y movimiento con resortes (ver `Motion`).
library;

import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/failures.dart';
import '../app/theme.dart';
import '../l10n/format.dart';
import '../l10n/l10n.dart';

export '../app/failures.dart' show errorMessage;

/// Se achica al presionar (en el mismo instante del toque, no al soltar) y vuelve
/// con un resorte. La animación parte siempre del valor actual: se puede volver a
/// presionar a mitad de camino sin saltos. No maneja el toque; solo lo acompaña.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.scale = 0.97, this.enabled = true});

  final Widget child;
  final double scale;
  final bool enabled;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> with SingleTickerProviderStateMixin {
  late final _c = AnimationController.unbounded(vsync: this, value: 1);

  void _to(double target, SpringDescription spring) => _c.animateWith(SpringSimulation(spring, _c.value, target, _c.velocity));

  void _down(PointerDownEvent _) {
    if (!widget.enabled || Motion.reduced(context)) return;
    _to(widget.scale, Motion.spring(response: 0.15));
  }

  // Al soltar, un leve rebote: el dedo le dio impulso.
  void _up(PointerEvent _) => _to(1, Motion.spring(damping: 0.7, response: 0.3));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: _down,
        onPointerUp: _up,
        onPointerCancel: _up,
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, child) => Transform.scale(scale: _c.value, child: child),
          child: widget.child,
        ),
      );
}

/// La animación con que llega una pantalla. Mientras se desliza, sus bloques ya vienen puestos:
/// dos movimientos a la vez se estorban (ver [Entrance]).
class Arrival extends InheritedWidget {
  const Arrival({super.key, required this.animation, required super.child});

  /// La que mueve la pantalla (`ModalRoute.controller`). `ModalRoute.animation` no sirve: en el
  /// primer cuadro figura como terminada, mientras se miden los elementos que vuelan.
  final Animation<double> animation;

  /// Se consulta sin quedar atento a ella: no hay que dibujar de nuevo cuando termina.
  static bool isMoving(BuildContext context) => context.getInheritedWidgetOfExactType<Arrival>()?.animation.status == AnimationStatus.forward;

  @override
  bool updateShouldNotify(Arrival old) => false;
}

/// Aparece subiendo y aclarándose la primera vez que se muestra, si la pantalla no viene ya
/// deslizándose. `index` escalona la entrada; con "Reducir movimiento" solo se funde.
class Entrance extends StatefulWidget {
  const Entrance({super.key, required this.child, this.index = 0, this.offset = 14});

  final Widget child;
  final int index;
  final double offset;

  @override
  State<Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<Entrance> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: Motion.standardDuration);
  late final _t = CurvedAnimation(parent: _c, curve: Motion.standard);

  @override
  void initState() {
    super.initState();
    if (Arrival.isMoving(context)) {
      _c.value = 1;
      return;
    }
    // Escalón corto y con tope: la pantalla completa aparece en menos de medio segundo.
    final delay = Duration(milliseconds: 35 * widget.index.clamp(0, 8));
    if (delay == Duration.zero) {
      _c.forward();
    } else {
      Future.delayed(delay, () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _t.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = Motion.reduced(context);
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) => Opacity(
        opacity: Curves.easeOut.transform(_c.value),
        child: reduced ? child : Transform.translate(offset: Offset(0, widget.offset * (1 - _t.value)), child: child),
      ),
      child: widget.child,
    );
  }
}

/// Tarjeta sobre el fondo agrupado: esquinas continuas y, si se puede tocar, se
/// achica al presionar.
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.padding = EdgeInsets.zero, this.onTap, this.borderColor, this.label, this.selected});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  /// Ver [TapArea].
  final String? label;
  final bool? selected;

  /// Borde de color para destacar (por ejemplo, la sesión en curso).
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(20),
      side: borderColor == null ? BorderSide.none : BorderSide(color: borderColor!, width: 1.5),
    );
    final card = Material(
      color: c.card,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? Padding(padding: padding, child: child) : TapArea(onTap: onTap, label: label, selected: selected, child: Padding(padding: padding, child: child)),
    );
    // Cada tarjeta se lee por su cuenta: sin esto, VoiceOver junta los textos de toda la pantalla.
    return onTap == null ? Semantics(container: true, child: card) : Pressable(child: card);
  }
}

/// Un título: VoiceOver lo anuncia como encabezado y permite saltar de uno a otro.
class Heading extends StatelessWidget {
  const Heading(this.child, {super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(container: true, header: true, child: child);
}

/// Zona que se toca: como [InkWell], y además VoiceOver la anuncia como botón.
class TapArea extends StatelessWidget {
  const TapArea({super.key, required this.onTap, this.onLongPress, this.borderRadius, this.label, this.selected, required this.child});

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final BorderRadius? borderRadius;

  /// Lo que se lee antes del contenido, si hace falta decir qué hace.
  final String? label;

  /// Para opciones: si es la elegida.
  final bool? selected;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        button: onTap != null,
        label: label,
        selected: selected,
        child: InkWell(onTap: onTap, onLongPress: onLongPress, borderRadius: borderRadius, child: child),
      );
}

/// El texto del iPhone está bastante más grande que lo normal (Ajustes › Accesibilidad):
/// lo que va lado a lado se apila para que no se corte.
bool largeText(BuildContext context, {double from = 1.5}) => MediaQuery.textScalerOf(context).scale(10) >= from * 10;

/// Un nombre: casi siempre cabe en una línea y, si no, usa dos. Con letra grande ocupa las que
/// necesite: cortarlo dejaría fuera justo lo que lo distingue de otro.
class ShortText extends StatelessWidget {
  const ShortText(this.text, {super.key, this.lines = 2, this.largeLines, this.style, this.textAlign});

  final String text;
  final int lines;

  /// Tope con letra grande, para resúmenes que se pueden abreviar.
  final int? largeLines;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final max = largeText(context) ? largeLines : lines;
    return Text(text, maxLines: max, overflow: max == null ? null : TextOverflow.ellipsis, textAlign: textAlign, style: style);
  }
}

/// Un rótulo o una cifra en una línea, que se achica lo justo si no cabe. Con letra grande
/// ocupa las líneas que necesite.
class FitText extends StatelessWidget {
  const FitText(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => largeText(context)
      ? Text(text, style: style)
      : FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Text(text, maxLines: 1, softWrap: false, style: style));
}

/// Un texto con un botón o un dato al lado. Con letra grande, lo que no cabe baja a la línea
/// siguiente: apretado en una fila, el texto se partiría a mitad de palabra.
class SideBySide extends StatelessWidget {
  const SideBySide(this.text, this.trailing, {super.key, this.gap = 0});

  final Widget text;
  final Widget? trailing;
  final double gap;

  @override
  Widget build(BuildContext context) => largeText(context)
      ? Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 4, children: [text, ?trailing])
      : Row(children: [Expanded(child: text), if (trailing != null) SizedBox(width: gap), ?trailing]);
}

/// Botones del mismo ancho, uno al lado del otro; con letra grande, uno por línea.
class ButtonRow extends StatelessWidget {
  const ButtonRow({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => largeText(context)
      ? Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, child) in children.indexed) ...[if (i > 0) const SizedBox(height: 8), child],
        ])
      : Row(children: [
          for (final (i, child) in children.indexed) ...[if (i > 0) const SizedBox(width: 8), Expanded(child: child)],
        ]);
}

/// Título de la barra de una pantalla: con letra grande se ajusta al ancho en vez de cortarse.
class BarTitle extends StatelessWidget {
  const BarTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => FittedBox(fit: BoxFit.scaleDown, child: Text(text));
}

/// Encabezado dentro de una tarjeta ("Historial", "Tus avances"…).
class CardHeader extends StatelessWidget {
  const CardHeader(this.text, {super.key, this.trailing, this.icon});

  final String text;
  final Widget? trailing;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final title = Row(children: [
      if (icon != null) ...[Icon(icon, size: 17, color: c.primary), const SizedBox(width: 8)],
      Expanded(child: Heading(Text(text, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong)))),
      if (!largeText(context)) ?trailing,
    ]);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 8),
      child: trailing == null || !largeText(context) ? title : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [title, const SizedBox(height: 4), trailing!]),
    );
  }
}

/// Lista agrupada de iOS: filas en una tarjeta con separadores finos con sangría.
class CardList extends StatelessWidget {
  const CardList({super.key, required this.children, this.header});

  final List<Widget> children;
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ?header,
        for (var i = 0; i < children.length; i++) ...[if (i > 0 || header != null) const Divider(indent: 14), Semantics(container: true, child: children[i])],
      ]),
    );
  }
}

/// Título de sección (como "Destacados" en la app Salud).
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, left: 2),
      child: SideBySide(Heading(Text(text, style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, letterSpacing: -0.5, color: context.colors.fgStrong))), trailing),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.message});

  final IconData icon;
  final String title;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
      child: Column(children: [
        Container(
          width: 56,
          height: 56,
          decoration: ShapeDecoration(color: c.primarySoft, shape: smoothShape(16)),
          child: Icon(icon, color: c.primary, size: 28),
        ),
        const SizedBox(height: 14),
        Text(title, textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: -0.3, color: c.fgStrong)),
        if (message != null) ...[
          const SizedBox(height: 6),
          Text(message!, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: c.muted, height: 1.4)),
        ],
      ]),
    );
  }
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.text});

  /// null: «Cargando…».
  final String? text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(children: [
          const CupertinoActivityIndicator(radius: 11),
          const SizedBox(height: 10),
          Text(text ?? l10n.common.loading, style: TextStyle(fontSize: 13, color: context.colors.muted)),
        ]),
      );
}

/// Datos que no se pudieron cargar, con un botón para pedirlos de nuevo. Lo escrito en
/// la pantalla no se toca.
class ErrorView extends ConsumerWidget {
  const ErrorView(this.error, {super.key});

  final Object error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      decoration: ShapeDecoration(color: c.danger.withValues(alpha: 0.12), shape: smoothShape(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.error_outline, size: 18, color: c.danger),
          const SizedBox(width: 10),
          Expanded(child: Text(errorMessage(error), style: TextStyle(fontSize: 13, height: 1.35, color: c.danger))),
        ]),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(onPressed: () => failedProviders.retry(ref), icon: const Icon(Icons.refresh, size: 18), label: Text(l10n.common.retry)),
        ),
      ]),
    );
  }
}

/// Muestra datos asíncronos con estados de carga y error uniformes, con fundido entre ellos.
class AsyncView<T> extends StatelessWidget {
  const AsyncView(this.value, {super.key, required this.builder, this.loadingText});

  final AsyncValue<T> value;
  final Widget Function(T data) builder;
  final String? loadingText;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: Motion.medium,
        child: switch (value) {
          AsyncData(:final value) => KeyedSubtree(key: const ValueKey('data'), child: builder(value)),
          AsyncError(:final error) => KeyedSubtree(key: const ValueKey('error'), child: ErrorView(error)),
          _ => KeyedSubtree(key: const ValueKey('loading'), child: LoadingView(text: loadingText)),
        },
      );
}

/// Desplazamiento inicial de [PageBody], solo para el modo de capturas (ver main.dart).
double? captureScrollOffset;

/// Contenido desplazable de una sección, con márgenes, ancho máximo y rebote de iOS.
/// Deja espacio para las barras translúcidas (el contenido pasa por debajo) y los
/// bloques aparecen escalonados la primera vez.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children, this.gap = 16, this.bottomPadding = 24, this.rowCount = 0, this.rowBuilder});

  final List<Widget> children;
  final double gap;
  final double bottomPadding;

  /// Filas que siguen a `children` y se arman solo al acercarse a ellas: para historiales
  /// y catálogos, que pueden tener cientos. Cada una trae su propia separación.
  final int rowCount;
  final IndexedWidgetBuilder? rowBuilder;

  @override
  Widget build(BuildContext context) {
    // Bordes seguros y barras flotantes (Scaffold los entrega como padding).
    final inset = MediaQuery.paddingOf(context);
    final top = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) SizedBox(height: gap),
          // Por fuera de la animación: así el bloque que lee VoiceOver no cambia en cada cuadro.
          Semantics(container: true, child: Entrance(index: i, child: children[i])),
        ],
      ],
    );
    return ListView.builder(
      controller: captureScrollOffset == null ? null : ScrollController(initialScrollOffset: captureScrollOffset!),
      padding: EdgeInsets.fromLTRB(16 + inset.left, 12 + inset.top, 16 + inset.right, bottomPadding + inset.bottom),
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: 1 + rowCount,
      itemBuilder: (context, i) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          // El inicio se conserva al alejarse: puede tener un buscador en uso.
          child: i > 0 ? Semantics(container: true, child: rowBuilder!(context, i - 1)) : (rowCount == 0 ? top : _KeepAlive(child: top)),
        ),
      ),
    );
  }
}

class _KeepAlive extends StatefulWidget {
  const _KeepAlive({required this.child});

  final Widget child;

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

/// Fila de una tarjeta larga que se arma por partes (ver [PageBody.rowBuilder]): se ve
/// como [CardList], con las esquinas redondeadas en la primera y en la última.
class CardRow extends StatelessWidget {
  const CardRow({super.key, required this.child, required this.first, required this.last, this.onTap});

  final Widget child;
  final bool first;
  final bool last;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    Radius corner(bool round) => round ? const Radius.circular(20) : Radius.zero;
    return Material(
      color: context.colors.card,
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.vertical(top: corner(first), bottom: corner(last))),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (!first) const Divider(indent: 14),
        onTap == null ? child : TapArea(onTap: onTap, child: child),
      ]),
    );
  }
}

/// Fila superior de una pantalla de detalle: volver (chevrón de iOS), título y acciones.
class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.title, this.subtitle, this.onBack, this.actions = const []});

  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final stacked = actions.isNotEmpty && largeText(context);
    final row = Row(children: [
      if (onBack != null)
        IconButton(
          onPressed: onBack,
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          tooltip: l10n.common.back,
          style: IconButton.styleFrom(foregroundColor: c.primary),
        ),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Con botones al lado queda menos ancho: un nombre largo ocupa una línea más.
          Heading(ShortText(title, lines: actions.isEmpty ? 2 : 3, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.5, color: c.fgStrong))),
          if (subtitle != null) Text(subtitle!, style: TextStyle(fontSize: 13, color: c.muted)),
        ]),
      ),
      if (!stacked) ...actions,
    ]);
    if (!stacked) return row;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      row,
      Wrap(alignment: WrapAlignment.end, crossAxisAlignment: WrapCrossAlignment.center, spacing: 4, runSpacing: 4, children: actions),
    ]);
  }
}

/// Indicador pequeño: ícono, etiqueta y valor destacado. Si el valor cambia, se
/// reemplaza deslizándose.
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.icon, required this.label, required this.value, this.caption, this.trailing, this.tooltip, this.onTap});

  final IconData icon;
  final String label;
  final String value;
  final String? caption;
  final Widget? trailing;
  final String? tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tile = AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, size: 15, color: c.primary),
          const SizedBox(width: 6),
          Expanded(child: FitText(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.muted))),
        ]),
        const SizedBox(height: 4),
        Row(children: [
          Flexible(
            child: AnimatedSwitcher(
              duration: Motion.medium,
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(position: Tween(begin: const Offset(0, 0.35), end: Offset.zero).animate(a), child: child),
              ),
              child: FitText(
                value,
                key: ValueKey(value),
                style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, letterSpacing: -0.5, color: c.fgStrong, fontFeatures: tabular),
              ),
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 6), trailing!],
        ]),
        if (caption != null) ShortText(caption!, style: TextStyle(fontSize: 12, color: c.faint)),
      ]),
    );
    return tooltip == null ? tile : Tooltip(message: tooltip!, child: tile);
  }
}

/// Grilla de indicadores de 2 o 3 columnas (una sola con letra grande); las tarjetas de una
/// fila miden lo mismo.
class TileGrid extends StatelessWidget {
  const TileGrid({super.key, required this.children, this.columns = 2});

  final List<Widget> children;
  final int columns;

  @override
  Widget build(BuildContext context) {
    final columns = largeText(context) ? 1 : this.columns;
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += columns) {
      rows.add(IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var j = 0; j < columns; j++) ...[
            if (j > 0) const SizedBox(width: 10),
            Expanded(child: i + j < children.length ? children[i + j] : const SizedBox()),
          ],
        ]),
      ));
    }
    return Column(children: [for (var i = 0; i < rows.length; i++) ...[if (i > 0) const SizedBox(height: 10), rows[i]]]);
  }
}

/// Fila de opciones exclusivas (filtros, períodos, métricas) en cápsulas; la
/// elegida se rellena con un resorte.
class ChoicePills<T> extends StatelessWidget {
  const ChoicePills({super.key, required this.options, required this.selected, required this.onSelected, required this.label, this.scrollable = false});

  final List<T> options;
  final T selected;
  final ValueChanged<T> onSelected;
  final String Function(T) label;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final chips = [
      for (final o in options)
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Semantics(
            container: true,
            button: true,
            selected: o == selected,
            child: Pressable(
              scale: 0.94,
              child: GestureDetector(
                onTap: () {
                  if (o != selected) HapticFeedback.selectionClick();
                  onSelected(o);
                },
                child: AnimatedContainer(
                  duration: Motion.standardDuration,
                  curve: Motion.standard,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: ShapeDecoration(color: o == selected ? c.primary : c.surface2.withValues(alpha: 0.7), shape: const StadiumBorder()),
                  child: AnimatedDefaultTextStyle(
                    duration: Motion.fast,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, letterSpacing: -0.1, color: o == selected ? c.onPrimary : c.fg),
                    child: Text(label(o)),
                  ),
                ),
              ),
            ),
          ),
        ),
    ];
    return scrollable
        ? SingleChildScrollView(scrollDirection: Axis.horizontal, physics: const BouncingScrollPhysics(), child: Row(children: chips))
        : Wrap(runSpacing: 8, children: chips);
  }
}

/// Control segmentado de iOS: el indicador se desliza a la opción elegida.
class AppSegmented<T extends Object> extends StatelessWidget {
  const AppSegmented({super.key, required this.value, required this.segments, required this.onChanged});

  /// null = ninguna elegida.
  final T? value;

  /// Opción → contenido (texto, ícono o ambos).
  final Map<T, Widget> segments;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return CupertinoSlidingSegmentedControl<T>(
      groupValue: value,
      backgroundColor: c.surface2.withValues(alpha: 0.8),
      // Como en iOS, lo elegido queda más claro que la pista también con el tema oscuro.
      thumbColor: Theme.of(context).brightness == Brightness.dark ? c.borderStrong : c.card,
      padding: const EdgeInsets.all(3),
      onValueChanged: (v) {
        if (v != null && onChanged != null) onChanged!(v);
      },
      children: {
        for (final e in segments.entries)
          e.key: DefaultTextStyle.merge(
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: e.key == value ? c.fgStrong : c.muted),
            child: IconTheme.merge(
              data: IconThemeData(size: 18, color: e.key == value ? c.primary : c.muted),
              // Con el texto grande, cada opción se achica hasta caber en su parte.
              child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6), child: FittedBox(fit: BoxFit.scaleDown, child: e.value)),
            ),
          ),
      },
    );
  }
}

/// Ícono sobre un cuadrado de esquinas continuas con el degradado de la app.
class GradientIcon extends StatelessWidget {
  const GradientIcon(this.icon, {super.key, this.size = 40});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: size,
      height: size,
      decoration: ShapeDecoration(gradient: c.gradient, shape: smoothShape(size * 0.28)),
      child: Icon(icon, color: c.onPrimary, size: size * 0.5),
    );
  }
}

/// Campo numérico que acepta coma decimal.
///
/// Al tocarlo queda seleccionado lo que trae, así se escribe encima sin borrar antes. Otro toque
/// pone el cursor donde se quiera.
class NumberField extends StatefulWidget {
  const NumberField({
    super.key,
    this.controller,
    this.initialValue,
    this.onChanged,
    this.onSubmitted,
    this.hint,
    this.label,
    this.spoken,
    this.decimal = true,
    this.allowRange = false,
    this.textAlign = TextAlign.start,
    this.width,
    this.error = false,
    this.dense = false,
    this.focusNode,
    this.formatters,
  });

  /// Reemplaza el filtro de números (por ejemplo, para escribir un tiempo).
  final List<TextInputFormatter>? formatters;

  final TextEditingController? controller;
  final String? initialValue;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final String? hint;
  final String? label;

  /// Cómo se llama para VoiceOver cuando no lleva rótulo: el número solo no dice qué es.
  final String? spoken;
  final bool decimal;

  /// Acepta un rango de enteros ("8-12").
  final bool allowRange;
  final TextAlign textAlign;
  final double? width;
  final bool error;
  final bool dense;
  final FocusNode? focusNode;

  @override
  State<NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<NumberField> {
  late final _ownText = TextEditingController(text: widget.initialValue);
  late final _ownFocus = FocusNode();
  FocusNode? _listened;

  TextEditingController get _text => widget.controller ?? _ownText;
  FocusNode get _focus => widget.focusNode ?? _ownFocus;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  @override
  void didUpdateWidget(NumberField old) {
    super.didUpdateWidget(old);
    _listen();
  }

  @override
  void dispose() {
    _listened?.removeListener(_focused);
    if (widget.controller == null) _ownText.dispose();
    if (widget.focusNode == null) _ownFocus.dispose();
    super.dispose();
  }

  void _listen() {
    if (_listened == _focus) return;
    _listened?.removeListener(_focused);
    _listened = _focus..addListener(_focused);
  }

  void _focused() {
    if (!_focus.hasFocus) return;
    // El toque pone el cursor después de tomar el foco: se selecciona al terminar.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _focus.hasFocus) _text.selection = TextSelection(baseOffset: 0, extentOffset: _text.text.length);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final w = widget;
    final field = TextFormField(
      controller: _text,
      focusNode: _focus,
      onChanged: w.onChanged,
      onFieldSubmitted: w.onSubmitted,
      textAlign: w.textAlign,
      // `signed` muestra la tecla "-" en el teclado numérico de iOS.
      keyboardType: TextInputType.numberWithOptions(decimal: w.decimal, signed: w.allowRange),
      inputFormatters: w.formatters ?? [FilteringTextInputFormatter.allow(RegExp(w.allowRange ? r'[0-9-]' : w.decimal ? r'[0-9.,]' : r'[0-9]'))],
      style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()]),
      decoration: InputDecoration(
        hintText: w.hint,
        // Van varios lado a lado: un nombre que no cabe por poco se achica en vez de cortarse.
        label: w.label == null ? null : FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Text(w.label!)),
        contentPadding: w.dense ? const EdgeInsets.symmetric(horizontal: 6, vertical: 12) : null,
        enabledBorder: w.error ? FieldBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.danger, width: 1.5)) : null,
      ),
    );
    final named = w.spoken == null ? field : Semantics(container: true, label: w.spoken, child: field);
    return w.width == null ? named : SizedBox(width: w.width, child: named);
  }
}

/// Aviso breve flotante, como cápsula sobre la barra inferior.
void showToast(BuildContext context, String message, {bool error = false, IconData? icon}) {
  final c = context.colors;
  if (error) HapticFeedback.heavyImpact();
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Row(children: [
        Icon(icon ?? (error ? Icons.error_outline : Icons.check_circle), size: 20, color: error ? c.onPrimary : (icon != null ? c.warning : c.primary)),
        const SizedBox(width: 10),
        Expanded(child: Text(message, style: TextStyle(color: error ? c.onPrimary : c.fgStrong))),
      ]),
      backgroundColor: error ? c.danger : c.surface2,
      duration: const Duration(seconds: 3),
    ));
}

/// Aviso con "Deshacer": la acción ya se hizo y se puede revertir durante unos
/// segundos. Más rápido que preguntar antes (sobre todo con una mano en el
/// gimnasio) y protege igual de un toque accidental.
void showUndo(BuildContext context, String message, VoidCallback onUndo, {IconData icon = Icons.delete_outline}) =>
    showUndoOn(ScaffoldMessenger.of(context), context.colors, message, onUndo, icon: icon);

/// Como [showUndo], con el aviso y los colores tomados antes: sirve cuando la
/// pantalla que hizo la acción ya se cerró (por ejemplo, al borrar desde un editor).
void showUndoOn(ScaffoldMessengerState messenger, AppColors c, String message, VoidCallback onUndo, {IconData icon = Icons.delete_outline}) {
  HapticFeedback.lightImpact();
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Row(children: [
        Icon(icon, size: 20, color: c.muted),
        const SizedBox(width: 10),
        Expanded(child: Text(message, style: TextStyle(color: c.fgStrong))),
      ]),
      backgroundColor: c.surface2,
      duration: const Duration(seconds: 5),
      // Sin esto, el aviso con acción no se cierra solo cuando VoiceOver está activo.
      persist: false,
      action: SnackBarAction(label: l10n.common.undo, textColor: c.primary, onPressed: onUndo),
    ));
}

/// Botón de un diálogo adaptable (acción nativa en iOS).
Widget adaptiveDialogAction(BuildContext context, String text, VoidCallback onPressed, {bool primary = false}) {
  final c = context.colors;
  return Theme.of(context).platform == TargetPlatform.iOS
      ? CupertinoDialogAction(isDefaultAction: primary, onPressed: onPressed, child: Text(text))
      : TextButton(
          onPressed: onPressed,
          child: Text(text, style: TextStyle(color: primary ? c.primary : c.muted, fontWeight: FontWeight.w600)),
        );
}

/// Diálogo de confirmación (alerta nativa en iOS); devuelve true si el usuario acepta.
Future<bool> confirm(BuildContext context, String message, {String? accept, bool destructive = false}) async {
  final c = context.colors;
  final ok = await showAdaptiveDialog<bool>(
    context: context,
    builder: (context) {
      final cupertino = Theme.of(context).platform == TargetPlatform.iOS;
      Widget action(String text, bool value, {bool primary = false}) => cupertino
          ? CupertinoDialogAction(
              isDefaultAction: primary && !destructive,
              isDestructiveAction: primary && destructive,
              onPressed: () => Navigator.pop(context, value),
              child: Text(text),
            )
          : TextButton(
              onPressed: () => Navigator.pop(context, value),
              child: Text(text, style: TextStyle(color: !primary ? c.muted : (destructive ? c.danger : c.primary), fontWeight: FontWeight.w600)),
            );
      return AlertDialog.adaptive(content: Text(message), actions: [action(l10n.common.cancel, false), action(accept ?? l10n.common.accept, true, primary: true)]);
    },
  );
  return ok ?? false;
}

/// Ejecuta una acción mostrando su error como aviso. Devuelve true si terminó bien.
Future<bool> runGuarded(BuildContext context, Future<void> Function() action, {String? success}) async {
  try {
    await action();
    if (success != null && context.mounted) {
      HapticFeedback.lightImpact();
      showToast(context, success);
    }
    return true;
  } on Object catch (e) {
    if (context.mounted) showToast(context, errorMessage(e), error: true);
    return false;
  }
}

/// Hoja inferior a pantalla casi completa con título (como las hojas de iOS).
Future<T?> showSheet<T>(BuildContext context, {required String title, required Widget Function(BuildContext) builder}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    // Encima de la barra de secciones del shell.
    useRootNavigator: true,
    builder: (context) => FractionallySizedBox(
      heightFactor: 0.92,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 8, 4),
          child: Row(children: [
            Expanded(child: Heading(Text(title, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: context.colors.fgStrong)))),
            IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close_rounded),
              tooltip: l10n.nav.close,
              style: IconButton.styleFrom(backgroundColor: context.colors.surface2, foregroundColor: context.colors.muted),
            ),
          ]),
        ),
        Expanded(child: builder(context)),
      ]),
    ),
  );
}

/// Rueda de iOS en una hoja inferior, con "Listo". Devuelve null si se cierra sin elegir.
Future<T?> _wheelSheet<T>(BuildContext context, {required String title, required Widget Function(ValueChanged<T>) picker, required T initial}) {
  var value = initial;
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    builder: (sheet) {
      final c = sheet.colors;
      return SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 12, 0),
            child: Row(children: [
              Expanded(child: Heading(Text(title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: c.fgStrong)))),
              TextButton(onPressed: () => Navigator.pop(sheet, value), child: Text(l10n.common.done)),
            ]),
          ),
          SizedBox(
            height: 216,
            child: CupertinoTheme(
              data: CupertinoThemeData(
                brightness: Theme.of(sheet).brightness,
                textTheme: CupertinoTextThemeData(dateTimePickerTextStyle: TextStyle(fontSize: 21, color: c.fgStrong), pickerTextStyle: TextStyle(fontSize: 21, color: c.fgStrong)),
              ),
              child: picker((v) => value = v),
            ),
          ),
        ]),
      );
    },
  );
}

/// Elegir una fecha con la rueda de iOS.
Future<DateTime?> pickDate(BuildContext context, {required DateTime initial, required DateTime first, required DateTime last, String? title}) {
  final start = initial.isBefore(first) ? first : (initial.isAfter(last) ? last : initial);
  return _wheelSheet(
    context,
    title: title ?? l10n.common.date,
    initial: start,
    picker: (onChanged) => CupertinoDatePicker(
      mode: CupertinoDatePickerMode.date,
      dateOrder: l10n.language == AppLanguage.es ? DatePickerDateOrder.dmy : DatePickerDateOrder.mdy,
      initialDateTime: start,
      minimumDate: first,
      maximumDate: last,
      onDateTimeChanged: onChanged,
    ),
  );
}

/// Elegir una hora (minutos desde medianoche) con la rueda de iOS.
Future<int?> pickTime(BuildContext context, {required int minutes, String? title}) async {
  final now = DateTime.now();
  final initial = DateTime(now.year, now.month, now.day, minutes ~/ 60, (minutes % 60) ~/ 5 * 5);
  final picked = await _wheelSheet(
    context,
    title: title ?? l10n.common.time,
    initial: initial,
    picker: (onChanged) => CupertinoDatePicker(
      mode: CupertinoDatePickerMode.time,
      use24hFormat: use24Hours || l10n.language == AppLanguage.es,
      minuteInterval: 5,
      initialDateTime: initial,
      onDateTimeChanged: onChanged,
    ),
  );
  return picked == null ? null : picked.hour * 60 + picked.minute;
}

/// Elegir cuánto duró algo (minutos) con la rueda de iOS.
Future<int?> pickDuration(BuildContext context, {required int minutes, String? title}) async {
  final initial = Duration(minutes: minutes < 5 ? 5 : minutes ~/ 5 * 5);
  final picked = await _wheelSheet<Duration>(
    context,
    title: title ?? l10n.common.duration,
    initial: initial,
    picker: (onChanged) => CupertinoTimerPicker(mode: CupertinoTimerPickerMode.hm, minuteInterval: 5, initialTimerDuration: initial, onTimerDurationChanged: onChanged),
  );
  return picked == null || picked.inMinutes == 0 ? null : picked.inMinutes;
}

/// Barra flotante translúcida (material de iOS): desenfoca lo que pasa por debajo.
class GlassBar extends StatelessWidget {
  const GlassBar({super.key, required this.child, this.top = false, this.edge = true});

  final Widget child;

  /// Barra superior (la línea fina va abajo) o inferior (va arriba).
  final bool top;

  /// Con la línea fina que la separa del contenido.
  final bool edge;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final line = edge ? BorderSide(color: c.border.withValues(alpha: 0.5), width: 0.5) : BorderSide.none;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: DecoratedBox(
          decoration: BoxDecoration(color: c.canvas.withValues(alpha: 0.78), border: top ? Border(bottom: line) : Border(top: line)),
          child: child,
        ),
      ),
    );
  }
}

const tabular = [FontFeature.tabularFigures()];
