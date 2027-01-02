/// Encabezado del marco: título del módulo, racha, cuenta y, debajo, la fila de textos
/// con sus secciones. Se esconde al bajar, junto con la barra flotante, y vuelve al subir.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/repositories.dart';
import '../l10n/l10n.dart';
import '../ui/widgets.dart';
import 'modules.dart';
import 'providers.dart';
import 'theme.dart';

const _titleHeight = 50.0;

/// Con letra grande los nombres crecen hasta aquí; más arriba no cabrían.
const _maxScale = 1.35;

double _tabsHeight(BuildContext context) => 26 + 16 * MediaQuery.textScalerOf(context).clamp(maxScaleFactor: _maxScale).scale(1);

/// Alto del encabezado bajo la barra de estado.
double shellHeaderHeight(BuildContext context, {required bool tabs}) => _titleHeight + (tabs ? _tabsHeight(context) : 0);

Section _sectionAt(String path) => allSections.firstWhere((s) => s.path == path);

/// Pantalla inicial de una sección: deja libre el espacio del encabezado. Las que se abren
/// sobre ella no lo llevan (traen su propio título), así que no se reserva para todas.
class SectionRoot extends StatelessWidget {
  const SectionRoot({super.key, required this.path, required this.child});

  final String path;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final tabs = moduleOf(_sectionAt(path)).sections.length > 1;
    return MediaQuery(
      data: media.copyWith(padding: media.padding + EdgeInsets.only(top: shellHeaderHeight(context, tabs: tabs))),
      child: child,
    );
  }
}

/// La misma pantalla abierta encima de otra: como el encabezado del marco no es el suyo, trae su
/// título y cómo volver.
class StackedSection extends StatelessWidget {
  const StackedSection({super.key, required this.path, required this.child});

  final String path;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: BarTitle(_sectionAt(path).label)), body: child);
}

class ShellHeader extends ConsumerWidget {
  const ShellHeader({super.key, required this.module, required this.section, required this.hidden, required this.onSection, required this.onModule});

  final AppModule module;
  final Section section;

  /// 0 = a la vista, 1 = escondido (queda solo el fondo de la barra de estado).
  final Animation<double> hidden;
  final ValueChanged<Section> onSection;
  final ValueChanged<AppModule> onModule;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final status = MediaQuery.viewPaddingOf(context).top;
    final tabs = module.sections.length > 1;
    final height = shellHeaderHeight(context, tabs: tabs);
    final content = MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxScale,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(height: _titleHeight, child: _TitleRow(module: module, onModule: onModule)),
        if (tabs) Expanded(child: SectionTabs(sections: module.sections, selected: section, onSelect: onSection)),
      ]),
    );
    return AnimatedBuilder(
      animation: hidden,
      child: SizedBox(height: height, child: content),
      builder: (context, child) {
        final t = hidden.value;
        return DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.border.withValues(alpha: 0.5 * (1 - t)), width: 0.5))),
          child: GlassBar(
            top: true,
            edge: false,
            child: SizedBox(
              height: status + height * (1 - t),
              // El contenido sube con el borde y se desvanece antes de pasar bajo la hora.
              child: t == 1
                  ? null
                  : ClipRect(
                      child: OverflowBox(
                        alignment: Alignment.bottomCenter,
                        minHeight: 0,
                        maxHeight: double.infinity,
                        child: IgnorePointer(ignoring: t > 0.3, child: Opacity(opacity: (1 - t * 1.8).clamp(0.0, 1.0), child: child)),
                      ),
                    ),
            ),
          ),
        );
      },
    );
  }
}

class _TitleRow extends ConsumerWidget {
  const _TitleRow({required this.module, required this.onModule});

  final AppModule module;
  final ValueChanged<AppModule> onModule;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final user = ref.watch(sessionUserProvider);
    final backend = ref.watch(backendProvider).kind;
    final community = moduleById(ModuleId.comunidad);
    return Padding(
      padding: const EdgeInsets.only(left: 16, right: 8),
      child: Row(children: [
        // Sin Firebase real, un punto sobre el logo avisa que los datos son de prueba.
        Stack(clipBehavior: Clip.none, children: [
          const AppLogo(size: 30),
          if (backend != BackendKind.firebase) Positioned(right: -3, top: -3, child: _BackendBadge(backend)),
        ]),
        const SizedBox(width: 10),
        Expanded(
          child: AnimatedSwitcher(
            duration: Motion.medium,
            layoutBuilder: (current, previous) => Stack(alignment: Alignment.centerLeft, children: [...previous, ?current]),
            child: Semantics(
              key: ValueKey(module.id),
              header: true,
              child: Text(
                module.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 23, fontWeight: FontWeight.w700, letterSpacing: -0.6, color: c.fgStrong),
              ),
            ),
          ),
        ),
        const StreakChip(),
        if (backend == BackendKind.memory)
          IconButton(
            tooltip: community.label,
            isSelected: module.id == community.id,
            onPressed: () => onModule(community),
            icon: Icon(community.icon, size: 22, color: module.id == community.id ? c.primary : c.muted),
          )
        else
          const SizedBox(width: 4),
        Pressable(
          scale: 0.9,
          child: IconButton(
            tooltip: l10n.nav.settings,
            onPressed: () => context.push('/ajustes'),
            icon: CircleAvatar(
              radius: 15,
              backgroundColor: c.primarySoft,
              foregroundImage: user?.photoUrl != null ? NetworkImage(user!.photoUrl!) : null,
              child: Text(user?.initial ?? '?', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.primary)),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Secciones de un módulo como textos, con una línea que se desliza bajo la elegida.
class SectionTabs extends StatefulWidget {
  const SectionTabs({super.key, required this.sections, required this.selected, required this.onSelect});

  /// La línea bajo la sección elegida.
  static const lineKey = ValueKey('linea-seccion');

  final List<Section> sections;
  final Section selected;
  final ValueChanged<Section> onSelect;

  @override
  State<SectionTabs> createState() => _SectionTabsState();
}

class _SectionTabsState extends State<SectionTabs> {
  final _row = GlobalKey();
  late List<GlobalKey> _keys = [for (final _ in widget.sections) GlobalKey()];

  /// Posición y ancho de la línea, medidos después de dibujar los textos.
  (double, double)? _line;

  @override
  void initState() {
    super.initState();
    _measure();
  }

  @override
  void didUpdateWidget(SectionTabs old) {
    super.didUpdateWidget(old);
    if (!identical(old.sections, widget.sections)) {
      _keys = [for (final _ in widget.sections) GlobalKey()];
      // Otro módulo: la línea aparece en su sitio, no viene desde el anterior.
      _line = null;
    }
    _measure();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Tamaño de letra o ancho distintos.
    MediaQuery.textScalerOf(context);
    MediaQuery.sizeOf(context);
    _measure();
  }

  void _measure() => WidgetsBinding.instance.addPostFrameCallback((_) {
        final at = widget.sections.indexOf(widget.selected);
        if (!mounted || at < 0) return;
        final tab = _keys[at].currentContext;
        final row = _row.currentContext?.findRenderObject();
        final box = tab?.findRenderObject();
        if (tab == null || row is! RenderBox || box is! RenderBox) return;
        final line = (box.localToGlobal(Offset.zero, ancestor: row).dx, box.size.width);
        if (line != _line) setState(() => _line = line);
        // La elegida queda a la vista aunque la fila sea más ancha que la pantalla.
        Scrollable.ensureVisible(tab, alignment: 0.5, duration: Motion.reduced(context) ? Duration.zero : Motion.medium, curve: Curves.easeOutCubic);
      });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final line = _line;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 7),
      child: Stack(children: [
        Row(key: _row, mainAxisSize: MainAxisSize.min, children: [
          for (final (i, s) in widget.sections.indexed)
            Semantics(
              container: true,
              button: true,
              selected: s == widget.selected,
              label: s.label,
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (s != widget.selected) HapticFeedback.selectionClick();
                  widget.onSelect(s);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  child: Center(
                    key: _keys[i],
                    widthFactor: 1,
                    child: AnimatedDefaultTextStyle(
                      duration: Motion.fast,
                      style: TextStyle(
                        fontSize: 15,
                        letterSpacing: -0.3,
                        fontWeight: s == widget.selected ? FontWeight.w700 : FontWeight.w500,
                        color: s == widget.selected ? c.fgStrong : c.muted,
                      ),
                      child: Text(s.label, maxLines: 1),
                    ),
                  ),
                ),
              ),
            ),
        ]),
        if (line != null)
          AnimatedPositioned(
            key: SectionTabs.lineKey,
            duration: Motion.reduced(context) ? Duration.zero : Motion.standardDuration,
            curve: Motion.standard,
            left: line.$1,
            width: line.$2,
            bottom: 0,
            height: 3,
            child: DecoratedBox(
              decoration: BoxDecoration(color: c.primary, borderRadius: const BorderRadius.vertical(top: Radius.circular(3))),
            ),
          ),
      ]),
    );
  }
}

/// Racha de uso; abre el calendario.
class StreakChip extends ConsumerWidget {
  const StreakChip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(streakVisibleProvider)) return const SizedBox.shrink();
    final c = context.colors;
    final streak = ref.watch(streakProvider).value;
    final days = streak?.current ?? 0;
    final active = streak?.activeToday ?? false;
    final color = days == 0 ? c.faint : (active ? c.warning : c.muted);
    return Semantics(
      container: true,
      button: true,
      label: l10n.nav.streak(days, active: active),
      excludeSemantics: true,
      child: Pressable(
        scale: 0.9,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => context.go('/progreso/calendario'),
          child: SizedBox(
            height: 44,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: ShapeDecoration(color: active ? c.warning.withValues(alpha: 0.16) : c.surface2.withValues(alpha: 0.7), shape: const StadiumBorder()),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  AnimatedScale(
                    scale: active ? 1.0 : 0.88,
                    duration: Motion.bouncyDuration,
                    curve: Motion.bouncy,
                    child: Icon(active ? Icons.local_fire_department : Icons.local_fire_department_outlined, size: 18, color: color),
                  ),
                  const SizedBox(width: 2),
                  AnimatedSwitcher(
                    duration: Motion.medium,
                    transitionBuilder: (child, a) => FadeTransition(
                      opacity: a,
                      child: SlideTransition(position: Tween(begin: const Offset(0, 0.6), end: Offset.zero).animate(a), child: child),
                    ),
                    child: Text('$days',
                        key: ValueKey(days), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: color, fontFeatures: tabular)),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Logo de NutriApp (la nutria). Mismo dibujo que el ícono de la pantalla de inicio.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 32});

  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/branding/logo.png',
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
        semanticLabel: 'NutriApp',
      );
}

class _BackendBadge extends StatelessWidget {
  const _BackendBadge(this.kind);

  final BackendKind kind;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Tooltip(
      message: kind == BackendKind.memory ? l10n.nav.demoBadge : l10n.nav.emulatorBadge,
      child: Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(color: c.warning, shape: BoxShape.circle, border: Border.all(color: c.canvas, width: 2)),
      ),
    );
  }
}
