/// Ajuste semanal del plan (R29.3, RNF-14): cada semana propone subir, mantener o bajar el
/// volumen, y dice por qué. Nunca cambia nada solo.
///
/// Se revisa en este orden, y manda la primera regla que se cumple:
///
/// 1. **Descarga** si hay señales de fatiga: esfuerzo medio de 8,5 o más, carga reciente sobre
///    el límite de aviso, o tres días o más sintiéndose mal en la semana.
/// 2. **Bajar** un escalón si se hizo menos del 60 % de lo planificado: un plan más corto que se
///    cumple rinde más que uno largo que no.
/// 3. **Descarga** si van seis semanas seguidas cumpliendo sin una más suave. Lo habitual es
///    cada 4 a 6 semanas, por unos 7 días (Bell et al., 2023).
/// 4. **Subir** un escalón con dos semanas seguidas al 90 % o más, esfuerzo medio de 7 o menos
///    y la carga en su zona habitual.
/// 5. Si no, **mantener**.
///
/// Con una carrera en preparación no propone subir: sus kilómetros ya suben cada semana.
library;

import '../../l10n/l10n.dart';
import '../common/numbers.dart';
import '../training/load.dart';
import 'reason.dart';

enum VolumeAdvice { raise, keep, lower, deload }

/// Hasta dónde llega el volumen, en escalones sobre el plan original.
const minVolume = -1;
const maxVolume = 2;

/// Semanas seguidas de trabajo desde las que conviene una más suave.
const weeksBeforeDeload = 6;

/// Lo que se sabe de una semana ya terminada.
class WeekSummary {
  const WeekSummary({required this.done, required this.expected, this.averageRpe, this.badDays = 0, this.deload = false});

  final int done;
  final int expected;

  /// Esfuerzo medio de las sesiones que lo tienen anotado; null si ninguna.
  final double? averageRpe;

  /// Días en que se sintió mal.
  final int badDays;
  final bool deload;

  double? get adherence => expected == 0 ? null : done / expected;
}

class VolumeProposal {
  const VolumeProposal(this.advice, this.why);

  final VolumeAdvice advice;
  final List<Reason> why;

  /// Cambia algo del plan.
  bool get changes => advice != VolumeAdvice.keep;
}

/// Lo que se hizo con la propuesta de una semana, guardado con ella (ver `saveWeek`).
class VolumeAnswer {
  const VolumeAnswer(this.advice, this.why);

  static VolumeAnswer? fromMap(Object? week) {
    if (week is! Map) return null;
    final advice = VolumeAdvice.values.where((a) => a.name == week['answer']).firstOrNull;
    return advice == null ? null : VolumeAnswer(advice, [for (final w in week['why'] as List? ?? const []) if (w is String) w]);
  }

  /// Borra la respuesta guardada.
  static const none = <String, dynamic>{'answer': null, 'why': null};

  /// [VolumeAdvice.keep] si dejó el plan igual.
  final VolumeAdvice advice;
  final List<String> why;

  Map<String, dynamic> toMap() => {'answer': advice.name, 'why': why};
}

/// `weeks`: las semanas terminadas desde que empezó el plan, de la más reciente a la más
/// antigua. `ratio`: carga reciente sobre la habitual, si ya es confiable. null si todavía no
/// hay una semana completa que revisar. `racing`: hay una carrera en preparación.
VolumeProposal? volumeProposal(List<WeekSummary> weeks, {double? ratio, double ratioLimit = defaultRatioThreshold, int volume = 0, bool racing = false}) {
  final last = weeks.firstOrNull;
  final adherence = last?.adherence;
  if (last == null || adherence == null) return null;
  final t = l10n.adapt;
  final done = Reason(t.whyDone(last.done, last.expected));
  final rpe = last.averageRpe;

  // 1. Fatiga. Después de una semana suave no se encadena otra.
  final tired = [
    if (rpe != null && rpe >= 8.5) Reason(t.whyHardEffort(formatNumber(rpe, maxFractionDigits: 1)), source: Sources.design),
    if (ratio != null && ratio > ratioLimit) Reason(t.whyRatio(formatFixed(ratio, 2), formatFixed(ratioLimit, 2)), source: Sources.workloadRatio),
    if (last.badDays >= 3) Reason(t.whyBadDays(last.badDays), source: Sources.selfReport),
  ];
  if (tired.isNotEmpty && !last.deload) return VolumeProposal(VolumeAdvice.deload, [...tired, Reason(t.whyDeload, source: Sources.deload)]);

  // 2. Se quedó grande.
  if (adherence < 0.6) {
    return volume > minVolume ? VolumeProposal(VolumeAdvice.lower, [done, Reason(t.whyLower, source: Sources.adherence)]) : VolumeProposal(VolumeAdvice.keep, [done, Reason(t.whyLowest)]);
  }

  // 3. Mucho tiempo sin aflojar.
  final streak = weeks.takeWhile((w) => !w.deload && (w.adherence ?? 0) >= 0.6).length;
  if (streak >= weeksBeforeDeload) return VolumeProposal(VolumeAdvice.deload, [Reason(t.whyLongStreak(streak), source: Sources.deload), Reason(t.whyDeload, source: Sources.deload)]);

  // 4. Va sobrada.
  final before = weeks.length > 1 ? weeks[1].adherence ?? 0 : 0.0;
  final easy = rpe == null || rpe <= 7;
  final usual = ratio == null || (ratio >= 0.8 && ratio <= 1.3);
  if (adherence >= 0.9 && before >= 0.9 && easy && usual && !last.deload && !weeks[1].deload && volume < maxVolume && !racing) {
    return VolumeProposal(VolumeAdvice.raise, [
      done,
      Reason(rpe == null ? t.whyTwoWeeks : t.whyEasyEffort(formatNumber(rpe, maxFractionDigits: 1))),
      Reason(t.whyRaise, source: Sources.design),
    ]);
  }

  // 5. Todo en orden.
  return VolumeProposal(VolumeAdvice.keep, [done, Reason(last.deload ? t.whyAfterDeload : (racing ? l10n.race.whyNoRaise : t.whyKeep))]);
}
