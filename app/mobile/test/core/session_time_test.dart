// Duración y hora escritas en el texto de una sesión (R32.3).

import 'package:asistente_deportivo/core/ai/session_time.dart';
import 'package:flutter_test/flutter_test.dart';

(int?, int?, int?) read(String text) {
  final t = mentionedTime(text);
  return (t.minutes, t.start, t.end);
}

void main() {
  test('cuánto duró, como lo escribiría cualquiera', () {
    const cases = {
      'Ayer, 50 minutos: press banca 4x8 con 60, remo 3x10': 50,
      'ayer 50 min. Sentadilla 4x8 80 kg': 50,
      'Entrené pecho 1 hora': 60,
      'hice pierna, 1h20': 80,
      'hice pierna 1 h 20 min, sentadilla 5x5': 80,
      'una hora y media de pesas': 90,
      'hora y media de fuerza': 90,
      'Hora y cuarto. Banca 3x8 60': 75,
      'sesión de 1:15 h con banca 4x8': 75,
      'media hora de gym': 30,
      'tres cuartos de hora': 45,
      'duró 1,5 horas': 90,
      'press militar 3x10 30 kg, en total 40 minutos': 40,
      "45' de fuerza, dominadas 3x8": 45,
      'dos horas': 120,
      'Yesterday, 50 minutes: bench 4x8 60kg': 50,
      'squats 5x5, took an hour and a half': 90,
      'half an hour of weights': 30,
      'trained for 1 hour and 10 minutes': 70,
    };
    for (final e in cases.entries) {
      expect(mentionedTime(e.key).minutes, e.value, reason: e.key);
    }
  });

  test('lo que dura un ejercicio o un descanso no es la sesión', () {
    for (final text in [
      'plancha 3x1 min',
      'plancha 1 minuto x3',
      'banca 4x8, 2 min de descanso',
      'descansos de 90 segundos y 3 minutos entre series',
      'press banca 4x8 60 kg',
      'bici 20 min y sentadilla 4x8',
      '30 minutos de trote, después banca 3x10',
      'curl 12 min',
      '10 min warm up, squats 5x5',
      'remo 60 kg 3x8',
    ]) {
      expect(mentionedTime(text).minutes, isNull, reason: text);
    }
  });

  test('a qué hora fue', () {
    expect(read('de 18:00 a 19:10 hice pecho'), (70, 18 * 60, 19 * 60 + 10));
    expect(read('de 18 a 19:10 pierna'), (70, 18 * 60, 19 * 60 + 10));
    expect(read('de 7 a 8 pm, espalda'), (60, 19 * 60, 20 * 60));
    expect(read('from 6:30 to 7:45 am'), (75, 6 * 60 + 30, 7 * 60 + 45));
    expect(read('de 23:30 a 0:20'), (50, 23 * 60 + 30, 24 * 60 + 20), reason: 'pasó la medianoche');
    expect(read('ayer a las 19:30, 50 minutos'), (50, 19 * 60 + 30, null));
    expect(read('ayer a las 7 de la tarde'), (null, 19 * 60, null));
    expect(read('terminé a las 8 de la noche, 1 hora'), (60, null, 20 * 60));
    expect(read('finished at 8:15 pm'), (null, null, 20 * 60 + 15));
    expect(read('yesterday at 7am'), (null, 7 * 60, null));
  });

  test('lo que no queda claro no se supone', () {
    expect(read('ayer a las 7 hice pecho'), (null, null, null), reason: '¿de la mañana o de la tarde?');
    expect(read('subí de 60 a 70 kg'), (null, null, null));
    expect(read('de 8 a 12 reps'), (null, null, null));
    expect(read('sentadilla 4x8 a 80 kg'), (null, null, null));
  });

  test('la hora de término sale del inicio y la duración, o de la estimada', () {
    expect(mentionedTime('ayer a las 19:30, 50 minutos').endWith(40), 20 * 60 + 20);
    expect(mentionedTime('ayer a las 19:30').endWith(40), 20 * 60 + 10);
    expect(mentionedTime('ayer, 50 minutos').endWith(40), isNull);
    expect(mentionedTime('de 18:00 a 19:10').endWith(40), 19 * 60 + 10);
    expect(mentionedTime('press banca 4x8').isEmpty, isTrue);
  });
}
