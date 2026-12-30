import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/common/date.dart';
import '../../core/strength/session.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';

/// Cronómetro que se actualiza cada segundo desde `startedAt` (ms).
class ElapsedText extends StatefulWidget {
  const ElapsedText(this.startedAt, {super.key, this.style});

  final int startedAt;
  final TextStyle? style;

  @override
  State<ElapsedText> createState() => _ElapsedTextState();
}

class _ElapsedTextState extends State<ElapsedText> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    // `late` con inicializador sería perezoso: el reloj no arrancaría hasta el dispose.
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final elapsed = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(widget.startedAt));
    return Text(formatElapsed(elapsed), style: (widget.style ?? const TextStyle()).copyWith(fontFeatures: const [FontFeature.tabularFigures()]));
  }
}

/// Cuánto lleva la sesión en curso. Si es una que se está contando después de hacerla,
/// de cuándo es ("Ayer, 19:30"), y si quedó olvidada, desde cuándo ("Abierta desde
/// ayer"): en esos casos el cronómetro no significa nada.
class SessionClock extends StatelessWidget {
  const SessionClock(this.workout, {super.key, this.style});

  final ActiveWorkout workout;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    String day(int at) => relativeDay(toDateKey(DateTime.fromMillisecondsSinceEpoch(at)));
    final label = switch (workout.endsAt) {
      final end? => '${capitalize(day(end))}, ${clockAt(end)}',
      null when isForgotten(workout, DateTime.now().millisecondsSinceEpoch) => openSince(workout.startedAt),
      null => null,
    };
    return label == null ? ElapsedText(workout.startedAt, style: style) : Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: style);
  }
}

/// "Abierta desde las 09:30", "Abierta desde ayer", "Abierta hace 3 días".
String openSince(int startedAt) {
  final date = toDateKey(DateTime.fromMillisecondsSinceEpoch(startedAt));
  return switch (daysBetween(date, todayKey())) {
    <= 0 => l10n.nav.openSinceTime(clockAt(startedAt)),
    1 => l10n.nav.openSinceYesterday,
    _ => l10n.nav.openDaysAgo(relativeDay(date)),
  };
}

/// Cuenta regresiva del descanso; "Listo" al terminar.
class _RestLeft extends StatefulWidget {
  const _RestLeft(this.rest, {required this.style});

  final RestTimer rest;
  final TextStyle style;

  @override
  State<_RestLeft> createState() => _RestLeftState();
}

class _RestLeftState extends State<_RestLeft> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    // `late` con inicializador sería perezoso: el reloj no arrancaría hasta el dispose.
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = widget.rest.remaining(DateTime.now().millisecondsSinceEpoch);
    return Text(
      left == 0 ? l10n.strength.restReady : l10n.strength.restPill(formatElapsed(Duration(seconds: left)), paused: widget.rest.paused),
      style: widget.style.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
    );
  }
}

/// La sesión de fuerza en curso, sobre la barra flotante: cuánto lleva o cuánto queda
/// de descanso. Un toque vuelve a ella.
class ActiveWorkoutPill extends ConsumerWidget {
  const ActiveWorkoutPill({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activeWorkoutProvider);
    if (active == null) return const SizedBox.shrink();
    return LiveCapsule(
      icon: Icons.timer_outlined,
      title: active.name,
      semanticLabel: l10n.nav.workoutInProgress(active.name),
      // "Abierta hace 3 días" o "Ayer, 19:30" en vez del cronómetro.
      longTrailing: active.rest == null && (active.endsAt != null || isForgotten(active, DateTime.now().millisecondsSinceEpoch)),
      trailing: (style) => active.rest == null ? SessionClock(active, style: style) : _RestLeft(active.rest!, style: style),
      onTap: () => context.push('/fuerza/entrenar'),
    );
  }
}

/// Cápsula de algo en curso. Se adapta al ancho: si hay dos con la barra recogida, queda el
/// ícono y el tiempo.
class LiveCapsule extends StatelessWidget {
  const LiveCapsule({super.key, required this.icon, required this.title, required this.trailing, required this.onTap, this.semanticLabel, this.longTrailing = false});

  final IconData icon;
  final String title;
  final Widget Function(TextStyle style) trailing;
  final VoidCallback onTap;
  final String? semanticLabel;

  /// Lo de la derecha es una frase, no un reloj: con la barra recogida cede su lugar al
  /// nombre, que si no quedaría en «Ruti…».
  final bool longTrailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = TextStyle(fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.onPrimary, fontFeatures: const [FontFeature.tabularFigures()]);
    return Semantics(
      container: true,
      button: true,
      label: semanticLabel,
      child: Pressable(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: c.gradient,
              borderRadius: BorderRadius.circular(32),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.24), blurRadius: 16, offset: const Offset(0, 4))],
            ),
            child: ExcludeSemantics(
              excluding: semanticLabel != null,
              child: LayoutBuilder(builder: (context, box) {
                final showTrailing = !longTrailing || box.maxWidth > 290;
                final narrow = box.maxWidth < 170 && showTrailing;
                return Padding(
                  padding: EdgeInsets.symmetric(horizontal: narrow ? 10 : 16),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(icon, size: 18, color: c.onPrimary),
                    const SizedBox(width: 8),
                    if (!narrow) ...[
                      Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: style)),
                      const SizedBox(width: 8),
                    ],
                    if (showTrailing) Flexible(flex: narrow ? 1 : 0, child: trailing(style)),
                    if (box.maxWidth > 270) Icon(Icons.chevron_right, size: 18, color: c.onPrimary),
                  ]),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}
