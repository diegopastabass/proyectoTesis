import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/cardio_providers.dart';
import '../../app/theme.dart';
import '../../ui/format.dart';

/// Grabación de cardio en curso, visible desde cualquier módulo: si iOS cerró la
/// app a mitad de una carrera, al volver se ve que sigue grabando y se llega a
/// ella de un toque.
class ActiveRecordingPill extends ConsumerStatefulWidget {
  const ActiveRecordingPill({super.key});

  @override
  ConsumerState<ActiveRecordingPill> createState() => _ActiveRecordingPillState();
}

class _ActiveRecordingPillState extends ConsumerState<ActiveRecordingPill> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && ref.read(recordingProvider) != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snap = ref.watch(recordingProvider);
    if (snap == null) return const SizedBox.shrink();
    final c = context.colors;
    final r = snap.recording;
    final now = DateTime.now().millisecondsSinceEpoch;
    final km = r.metrics.distanceM / 1000;
    final style = TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.onPrimary, fontFeatures: const [FontFeature.tabularFigures()]);
    final status = !snap.tracking ? 'Sin guardar' : (r.paused ? 'En pausa' : formatElapsed(Duration(milliseconds: r.activeMs(now))));
    return Semantics(
      button: true,
      label: 'Grabación de ${r.discipline.label} en curso: $status, ${km.toStringAsFixed(2)} km. Abrir',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () => context.push(snap.tracking ? '/cardio/grabar' : '/cardio/guardar'),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              gradient: c.gradient,
              borderRadius: BorderRadius.circular(24),
              boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 14, offset: Offset(0, 4))],
            ),
            child: ExcludeSemantics(
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(r.paused || !snap.tracking ? Icons.pause_circle_outline : Icons.fiber_manual_record, size: 16, color: c.onPrimary),
                const SizedBox(width: 8),
                Text(r.discipline.label, style: style),
                const SizedBox(width: 8),
                Text(status, style: style),
                const SizedBox(width: 8),
                Text('${km.toStringAsFixed(2).replaceAll('.', ',')} km', style: style),
                Icon(Icons.chevron_right, size: 18, color: c.onPrimary),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
