import 'package:asistente_deportivo/core/nutrition/goals.dart';
import 'package:asistente_deportivo/core/nutrition/models.dart';
import 'package:asistente_deportivo/core/nutrition/pace.dart';
import 'package:flutter_test/flutter_test.dart';

// Rango de calorías de `defaultGoals`: 2200 a 2600. Proteína desde 120 g.
const _h = 60;

DayPace _pace(Macros eaten, {int? at, int entries = 3, List<UsualFood> foods = const [], UsualSplit split = UsualSplit.common}) =>
    dayPace(totals: eaten, goals: defaultGoals, entries: entries, minuteOfDay: at, foods: foods, split: split);

DiaryEntry _entry(MealSlot meal, double kcal, {bool route = false}) => DiaryEntry(
      id: '$meal$kcal',
      createdAt: 0,
      kind: EntryKind.food,
      refId: 'x',
      name: 'x',
      grams: 100,
      macros: Macros(kcal: kcal),
      meal: meal,
      source: route ? EntrySource.route : null,
    );

const _tuna = UsualFood(kind: EntryKind.food, refId: 'atun', name: 'Atún en agua', grams: 120, macros: Macros(kcal: 139, protein: 31));
const _shake = UsualFood(kind: EntryKind.food, refId: 'batido', name: 'Batido', grams: 400, macros: Macros(kcal: 1900, protein: 60));
const _apple = UsualFood(kind: EntryKind.food, refId: 'manzana', name: 'Manzana', grams: 150, macros: Macros(kcal: 78, protein: 0.4, fiber: 3.6));

void main() {
  group('durante el día', () {
    test('sin registros no opina', () {
      final p = _pace(Macros.zero, at: 9 * _h, entries: 0);
      expect(p.status, PaceStatus.empty);
      expect(p.gap, isNull);
    });

    test('a la misma cantidad, la hora decide si va al ritmo o atrás', () {
      const eaten = Macros(kcal: 500, protein: 30, carbs: 60, fat: 15, fiber: 6);
      expect(_pace(eaten, at: 11 * _h).status, PaceStatus.onPace);
      expect(_pace(eaten, at: 18 * _h).status, PaceStatus.behind);
    });

    test('dentro del horario de una comida da lo mismo haberla hecho o no', () {
      // 13:00: con el desayuno solo y con el almuerzo ya comido, los dos van al ritmo.
      expect(_pace(const Macros(kcal: 500, protein: 40, carbs: 50, fat: 14, fiber: 8), at: 13 * _h).status, PaceStatus.onPace);
      expect(_pace(const Macros(kcal: 1400, protein: 80, carbs: 150, fat: 40, fiber: 16), at: 13 * _h).status, PaceStatus.onPace);
    });

    test('mucho más que lo habitual a esa hora va por delante, sin pasarse', () {
      expect(_pace(const Macros(kcal: 1500), at: 8 * _h).status, PaceStatus.ahead);
    });

    test('al entrar en el rango se avisa y ya no sugiere comer', () {
      final p = _pace(const Macros(kcal: 2300, protein: 60), at: 21 * _h, foods: [_tuna]);
      expect(p.status, PaceStatus.inRange);
      expect(p.gap, isNull);
      expect(p.leftMax, 300);
    });

    test('sobre el rango dice cuánto', () {
      final p = _pace(const Macros(kcal: 2800), at: 21 * _h);
      expect((p.status, p.excess), (PaceStatus.over, 200));
    });

    test('lo que queda va del mínimo al máximo del rango', () {
      final p = _pace(const Macros(kcal: 1400), at: 17 * _h);
      expect((p.leftMin, p.leftMax), (800, 1200));
    });
  });

  group('el nutriente que falta', () {
    const lowProtein = Macros(kcal: 1500, protein: 45, carbs: 200, fat: 50, fiber: 18);

    test('nombra el más atrasado y un alimento habitual que lo cubre', () {
      final gap = _pace(lowProtein, at: 18 * _h, foods: [_apple, _tuna]).gap!;
      expect((gap.key, gap.missing, gap.food?.name), (MacroKey.protein, 75, 'Atún en agua'));
    });

    test('no propone un alimento que se pasa de las calorías que quedan', () {
      expect(_pace(lowProtein, at: 18 * _h, foods: [_shake]).gap!.food, isNull);
    });

    test('a media mañana no reclama la proteína del día completo', () {
      expect(_pace(const Macros(kcal: 480, protein: 26, carbs: 48, fat: 13, fiber: 6), at: 10 * _h).gap, isNull);
    });
  });

  group('día terminado', () {
    test('en rango, corto o pasado', () {
      expect(_pace(const Macros(kcal: 2400)).status, PaceStatus.inRange);
      expect(_pace(const Macros(kcal: 1800)).status, PaceStatus.under);
      expect(_pace(const Macros(kcal: 2700)).status, PaceStatus.over);
    });

    test('a medio anotar no se evalúa', () {
      final p = _pace(const Macros(kcal: 600), entries: 1);
      expect(p.status, PaceStatus.incomplete);
      expect(p.gap, isNull);
    });

    test('sin hora ni reparto: no compara con lo habitual', () => expect(_pace(const Macros(kcal: 2400)).usual, isNull));
  });

  group('reparto habitual', () {
    final day = [_entry(MealSlot.desayuno, 200), _entry(MealSlot.almuerzo, 1000), _entry(MealSlot.cena, 800)];

    test('promedia los días bien anotados', () {
      final split = usualSplit([day, day, day, day])!;
      expect((split.days, split.personal), (4, true));
      expect(split.share[MealSlot.desayuno], closeTo(0.1, 1e-9));
      expect(split.share[MealSlot.almuerzo], closeTo(0.5, 1e-9));
      expect(split.share.values.reduce((a, b) => a + b), closeTo(1, 1e-9));
    });

    test('con pocos días, o con días de una sola comida, usa el de partida', () {
      expect(usualSplit([day, day, day]), isNull);
      expect(usualSplit(List.filled(6, [_entry(MealSlot.almuerzo, 900)])), isNull);
    });

    test('lo comido en una ruta no cuenta', () {
      final split = usualSplit(List.filled(4, [...day, _entry(MealSlot.snack, 2000, route: true)]))!;
      expect(split.share[MealSlot.snack], 0);
    });

    test('se guarda y se lee igual', () {
      final split = usualSplit([day, day, day, day])!;
      final read = UsualSplit.fromJson(split.toJson());
      expect(read.days, split.days);
      expect(read.share, split.share);
    });

    test('quien casi no desayuna no va atrás a mediodía', () {
      final split = usualSplit(List.filled(5, [_entry(MealSlot.desayuno, 100), _entry(MealSlot.almuerzo, 1200), _entry(MealSlot.cena, 1000)]))!;
      const coffee = Macros(kcal: 90);
      expect(_pace(coffee, at: 12 * _h).status, PaceStatus.behind);
      expect(_pace(coffee, at: 12 * _h, split: split).status, PaceStatus.onPace);
    });
  });
}
