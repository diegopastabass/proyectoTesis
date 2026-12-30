import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/cardio_providers.dart';
import '../../core/common/numbers.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../strength/active_workout_pill.dart' show LiveCapsule;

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
    final r = snap.recording;
    final now = DateTime.now().millisecondsSinceEpoch;
    final km = '${formatFixed(r.metrics.distanceM / 1000, 2)} km';
    final status = !snap.tracking ? l10n.nav.unsaved : (r.paused ? l10n.nav.paused : formatElapsed(Duration(milliseconds: r.activeMs(now))));
    return LiveCapsule(
      semanticLabel: l10n.nav.recordingInProgress(r.discipline.label, status, km),
      icon: r.paused || !snap.tracking ? Icons.pause_circle_outline : Icons.fiber_manual_record,
      title: '${r.discipline.label} · $km',
      trailing: (style) => Text(status, maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
      onTap: () => context.push(snap.tracking ? '/cardio/grabar' : '/cardio/guardar'),
    );
  }
}
