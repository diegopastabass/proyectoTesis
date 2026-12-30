/// Pausa automática (R26.1): decide con los puntos del GPS si la persona se detuvo o volvió a
/// moverse.
///
/// Quedarse sin señal no es estar detenido: en un túnel, lo último que se supo es que se movía,
/// y la grabación sigue. Solo se pausa si lo último que se supo es que estaba quieta.
library;

import 'activity.dart';
import 'geo.dart';
import 'track.dart';

/// Bajo esta velocidad (m/s) se considera detenido. Caminar cansado va a 0,8 o más; subir un
/// cerro puede ir a 0,4.
const _stillSpeed = {Discipline.running: 0.6, Discipline.cycling: 1.0, Discipline.trekking: 0.3};

/// Segundos quieto para pausar. En trekking se espera más: detenerse a mirar es parte de la ruta.
const stopAfterS = {Discipline.running: 8, Discipline.cycling: 8, Discipline.trekking: 45};

/// Para reanudar por distancia aunque el GPS no entregue velocidad.
const _resumeMeters = 12.0;

class MotionDetector {
  MotionDetector(this.discipline);

  Discipline discipline;

  /// Primer punto quieto seguido; null si se está moviendo.
  TrackPoint? _stillFrom;
  TrackPoint? _last;

  /// Dónde empezó el movimiento actual.
  TrackPoint? _movingFrom;

  /// Desde cuándo está quieta (ms), si ya pasó el tiempo de [stopAfterS]; null si se mueve.
  int? stoppedAt(int now) {
    final from = _stillFrom;
    return from != null && now - from.t >= (stopAfterS[discipline] ?? 8) * 1000 ? from.t : null;
  }

  /// Cuándo volvió a moverse (ms). Hacen falta dos puntos seguidos en movimiento: uno solo puede
  /// ser un salto del GPS.
  int? get movedAt {
    final from = _movingFrom, last = _last;
    return from != null && last != null && last.t - from.t >= 2000 ? from.t : null;
  }

  void reset() {
    _stillFrom = null;
    _last = null;
    _movingFrom = null;
  }

  void add(TrackPoint p) {
    if (p.accuracy != null && p.accuracy! > maxAccuracyMeters) return;
    final last = _last;
    if (last != null && p.t <= last.t) return;
    _last = p;
    if (last == null) return;
    // La velocidad Doppler sigue siendo casi cero aunque el punto "baile" al estar detenido.
    final speed = p.speed != null && p.speed! >= 0 ? p.speed! : haversine(last.lat, last.lng, p.lat, p.lng) / ((p.t - last.t) / 1000);
    final anchor = _stillFrom;
    final away = anchor != null && haversine(anchor.lat, anchor.lng, p.lat, p.lng) >= _resumeMeters + (p.accuracy ?? 0) / 2;
    if (speed >= (_stillSpeed[discipline] ?? 0.6) || away) {
      _stillFrom = null;
      _movingFrom ??= last;
    } else {
      _stillFrom ??= last;
      _movingFrom = null;
    }
  }
}
