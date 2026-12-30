/// Programas de fuerza: nombres, rutinas y explicaciones.
library;

import '../core/strength/programs.dart';

/// Textos de un programa.
class ProgramText {
  const ProgramText({required this.name, required this.summary, required this.forWhom, required this.rotation});

  final String name;
  final String summary;

  /// Para quién sirve (se muestra en la sugerencia).
  final String forWhom;

  /// Cómo se rotan las rutinas en la semana.
  final String rotation;
}

class ProgramsTexts {
  const ProgramsTexts();

  /// Por `Program.id`: la prueba de textos revisa que estén todos en los dos idiomas.
  Map<String, ProgramText> get texts => _es;

  ProgramText program(String id) => texts[id]!;

  String routine(ProgramRoutine r) => switch (r) {
        ProgramRoutine.fullBodyA => 'Cuerpo completo A',
        ProgramRoutine.fullBodyB => 'Cuerpo completo B',
        ProgramRoutine.enduranceA => 'Fuerza resistencia A',
        ProgramRoutine.enduranceB => 'Fuerza resistencia B',
        ProgramRoutine.tiersA1 => 'Niveles A1',
        ProgramRoutine.tiersB1 => 'Niveles B1',
        ProgramRoutine.tiersA2 => 'Niveles A2',
        ProgramRoutine.tiersB2 => 'Niveles B2',
        ProgramRoutine.upperA => 'Torso A',
        ProgramRoutine.lowerA => 'Pierna A',
        ProgramRoutine.upperB => 'Torso B',
        ProgramRoutine.lowerB => 'Pierna B',
        ProgramRoutine.upperStrength => 'Torso fuerza',
        ProgramRoutine.lowerStrength => 'Pierna fuerza',
        ProgramRoutine.push => 'Empuje',
        ProgramRoutine.pull => 'Tirón',
        ProgramRoutine.lowerVolume => 'Pierna volumen',
        ProgramRoutine.legs => 'Pierna',
        ProgramRoutine.dumbbellsA => 'Mancuernas A',
        ProgramRoutine.dumbbellsB => 'Mancuernas B',
        ProgramRoutine.bodyweightA => 'Peso corporal A',
        ProgramRoutine.bodyweightB => 'Peso corporal B',
      };
}

class ProgramsTextsEn extends ProgramsTexts {
  const ProgramsTextsEn();

  @override
  Map<String, ProgramText> get texts => _en;

  @override
  String routine(ProgramRoutine r) => switch (r) {
        ProgramRoutine.fullBodyA => 'Full body A',
        ProgramRoutine.fullBodyB => 'Full body B',
        ProgramRoutine.enduranceA => 'Endurance strength A',
        ProgramRoutine.enduranceB => 'Endurance strength B',
        ProgramRoutine.tiersA1 => 'Tiers A1',
        ProgramRoutine.tiersB1 => 'Tiers B1',
        ProgramRoutine.tiersA2 => 'Tiers A2',
        ProgramRoutine.tiersB2 => 'Tiers B2',
        ProgramRoutine.upperA => 'Upper A',
        ProgramRoutine.lowerA => 'Lower A',
        ProgramRoutine.upperB => 'Upper B',
        ProgramRoutine.lowerB => 'Lower B',
        ProgramRoutine.upperStrength => 'Upper strength',
        ProgramRoutine.lowerStrength => 'Lower strength',
        ProgramRoutine.push => 'Push',
        ProgramRoutine.pull => 'Pull',
        ProgramRoutine.lowerVolume => 'Lower volume',
        ProgramRoutine.legs => 'Legs',
        ProgramRoutine.dumbbellsA => 'Dumbbells A',
        ProgramRoutine.dumbbellsB => 'Dumbbells B',
        ProgramRoutine.bodyweightA => 'Bodyweight A',
        ProgramRoutine.bodyweightB => 'Bodyweight B',
      };
}

const _es = {
    'cuerpo-completo-2': ProgramText(
      name: 'Cuerpo completo · 2 días',
      summary: 'Dos sesiones A y B con los básicos: el mínimo que sigue dando resultados.',
      forWhom: 'Quien tiene poco tiempo o mucho cardio y quiere mantener o ganar fuerza.',
      rotation: 'A y B, con 2 o 3 días entre sesiones.',
    ),
    'resistencia-2': ProgramText(
      name: 'Fuerza para resistencia · 2 días',
      summary: 'Cargas altas y pocas repeticiones, trabajo a una pierna y saltos: más economía de carrera o pedaleo con poca fatiga.',
      forWhom: 'Corredores, ciclistas y triatletas que quieren rendir más y lesionarse menos.',
      rotation: 'A y B. Lejos (mejor 48 h) de la sesión de cardio más exigente.',
    ),
    'cuerpo-completo-3': ProgramText(
      name: 'Cuerpo completo · 3 días',
      summary: 'Progresión lineal: los básicos con 5 repeticiones y un poco más de peso cada sesión.',
      forWhom: 'Principiantes: es la forma más rápida de ganar fuerza los primeros meses.',
      rotation: 'A, B, A una semana y B, A, B la siguiente (lunes, miércoles y viernes, por ejemplo).',
    ),
    'niveles-3': ProgramText(
      name: 'Fuerza por niveles · 3 días',
      summary: 'Al estilo GZCLP: un básico pesado (5×3), uno de volumen (3×10) y un accesorio liviano en cada sesión.',
      forWhom: 'Quien ya domina los básicos y quiere seguir progresando en fuerza.',
      rotation: 'Cuatro sesiones en orden (A1, B1, A2, B2), tres por semana.',
    ),
    'torso-pierna-4': ProgramText(
      name: 'Torso / Pierna · 4 días',
      summary: 'Cada músculo dos veces por semana: un día más pesado y otro de más repeticiones.',
      forWhom: 'La opción más equilibrada entre fuerza y músculo para quien puede entrenar 4 días.',
      rotation: 'Torso A, Pierna A, descanso, Torso B, Pierna B.',
    ),
    'torso-pierna-epp-5': ProgramText(
      name: 'Torso / Pierna + Empuje / Tirón / Pierna · 5 días',
      summary: 'Dos días de fuerza (torso y pierna) y tres de volumen por patrón de movimiento.',
      forWhom: 'Intermedios que se recuperan bien y quieren más volumen sin llegar a 6 días.',
      rotation: 'Torso, Pierna, descanso, Empuje, Tirón, Pierna.',
    ),
    'empuje-tiron-pierna-6': ProgramText(
      name: 'Empuje / Tirón / Pierna × 2 · 6 días',
      summary: 'Tres rutinas que se repiten dos veces por semana: mucho volumen por músculo.',
      forWhom: 'Intermedios o avanzados que priorizan ganar músculo y hacen poco cardio.',
      rotation: 'Empuje, Tirón, Pierna, Empuje, Tirón, Pierna y un día de descanso.',
    ),
    'mancuernas-3': ProgramText(
      name: 'Mancuernas en casa · 3 días',
      summary: 'Cuerpo completo A/B solo con mancuernas y un banco.',
      forWhom: 'Quien entrena en casa: suficiente para ganar músculo los primeros años.',
      rotation: 'A, B, A una semana y B, A, B la siguiente.',
    ),
    'peso-corporal-3': ProgramText(
      name: 'Peso corporal · 3 días',
      summary: 'Cuerpo completo sin pesas. Necesitas una barra de dominadas (o una mesa firme para el remo invertido).',
      forWhom: 'Quien entrena en casa o viajando, o complementa mucho cardio.',
      rotation: 'A, B, A una semana y B, A, B la siguiente.',
    ),
};

const _en = {
    'cuerpo-completo-2': ProgramText(
      name: 'Full body · 2 days',
      summary: 'Two sessions, A and B, built on the basic lifts: the minimum that still gets results.',
      forWhom: 'People with little time or a lot of cardio who want to keep or build strength.',
      rotation: 'A and B, with 2 or 3 days between sessions.',
    ),
    'resistencia-2': ProgramText(
      name: 'Strength for endurance · 2 days',
      summary: 'Heavy loads and low reps, single-leg work and jumps: better running or cycling economy with little fatigue.',
      forWhom: 'Runners, cyclists and triathletes who want to perform better and get hurt less.',
      rotation: 'A and B. Keep them away (48 h if possible) from your hardest cardio session.',
    ),
    'cuerpo-completo-3': ProgramText(
      name: 'Full body · 3 days',
      summary: 'Linear progression: the basic lifts for 5 reps, with a little more weight every session.',
      forWhom: 'Beginners: this is the fastest way to get stronger in the first months.',
      rotation: 'A, B, A one week and B, A, B the next (Monday, Wednesday and Friday, for example).',
    ),
    'niveles-3': ProgramText(
      name: 'Tiered strength · 3 days',
      summary: 'GZCLP style: one heavy lift (5×3), one for volume (3×10) and a light accessory in every session.',
      forWhom: 'People who already know the basic lifts and want to keep getting stronger.',
      rotation: 'Four sessions in order (A1, B1, A2, B2), three per week.',
    ),
    'torso-pierna-4': ProgramText(
      name: 'Upper / Lower · 4 days',
      summary: 'Every muscle twice a week: one heavier day and one with more reps.',
      forWhom: 'The best balance between strength and muscle for people who can train 4 days.',
      rotation: 'Upper A, Lower A, rest, Upper B, Lower B.',
    ),
    'torso-pierna-epp-5': ProgramText(
      name: 'Upper / Lower + Push / Pull / Legs · 5 days',
      summary: 'Two strength days (upper and lower) and three volume days by movement pattern.',
      forWhom: 'Intermediate lifters who recover well and want more volume without going up to 6 days.',
      rotation: 'Upper, Lower, rest, Push, Pull, Legs.',
    ),
    'empuje-tiron-pierna-6': ProgramText(
      name: 'Push / Pull / Legs × 2 · 6 days',
      summary: 'Three routines done twice a week: a lot of volume per muscle.',
      forWhom: 'Intermediate or advanced lifters who put muscle first and do little cardio.',
      rotation: 'Push, Pull, Legs, Push, Pull, Legs and one rest day.',
    ),
    'mancuernas-3': ProgramText(
      name: 'Dumbbells at home · 3 days',
      summary: 'Full body A/B with just dumbbells and a bench.',
      forWhom: 'People who train at home: enough to build muscle for the first few years.',
      rotation: 'A, B, A one week and B, A, B the next.',
    ),
    'peso-corporal-3': ProgramText(
      name: 'Bodyweight · 3 days',
      summary: 'Full body without weights. You need a pull-up bar (or a sturdy table for the inverted row).',
      forWhom: 'People who train at home or while traveling, or who add it to a lot of cardio.',
      rotation: 'A, B, A one week and B, A, B the next.',
    ),
};
