import '../../core/common/numbers.dart';
import '../../core/progress/summary.dart';
import '../../core/strength/log_mode.dart';
import '../../core/strength/models.dart';
import '../../core/strength/records.dart';
import '../../l10n/l10n.dart';
import '../../ui/format.dart';
import '../cardio/cardio_widgets.dart';

/// Una marca escrita como se anotó: "80 kg × 6", "25:10", "12,4 km".
String markText(PeriodRecord r, RecordMark m) => switch (r.kind) {
      RecordKind.weight => formatStrengthSet(StrengthSet(kg: m.kg, reps: m.reps), unit: r.unit),
      RecordKind.reps => l10n.awards.reps(m.value.round()),
      RecordKind.time => secondsText(m.value),
      RecordKind.distance => '${plainNumber(m.value)} m',
      RecordKind.plates => l10n.gym.plateN(plainNumber(m.value)),
      RecordKind.assist => formatStrengthSet(StrengthSet(assistKg: m.value, reps: m.reps), unit: r.unit),
      RecordKind.effort => formatClockDuration(m.value),
      RecordKind.outing => formatKm(m.value),
    };

/// De qué es la marca: el ejercicio, la distancia o la salida más larga.
String recordName(PeriodRecord r, String Function(String id, String name) nameOf) => switch (r.kind) {
      RecordKind.effort => '${l10n.route.effort(r.meters)} · ${r.discipline!.label}',
      RecordKind.outing => '${l10n.progress.longestOuting} · ${r.discipline!.label}',
      _ => nameOf(r.exerciseId!, r.name),
    };
