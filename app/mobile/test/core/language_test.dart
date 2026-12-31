import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart' hide Matcher;
import 'package:asistente_deportivo/core/ai/prompts.dart';
import 'package:asistente_deportivo/core/ai/strength_import.dart';
import 'package:asistente_deportivo/core/common/normalize.dart';
import 'package:asistente_deportivo/core/nutrition/matcher.dart';
import 'package:asistente_deportivo/core/nutrition/models.dart';
import 'package:asistente_deportivo/core/nutrition/resolve.dart';
import 'package:asistente_deportivo/core/nutrition/rule_parser.dart';
import 'package:asistente_deportivo/core/nutrition/seed.dart';
import 'package:asistente_deportivo/core/nutrition/units.dart';
import 'package:asistente_deportivo/core/strength/catalog.dart';
import 'package:asistente_deportivo/core/strength/export_csv.dart';
import 'package:asistente_deportivo/core/strength/models.dart';
import 'package:asistente_deportivo/core/strength/programs.dart';
import 'package:asistente_deportivo/l10n/l10n.dart';
import 'package:asistente_deportivo/ui/format.dart' show setLabels;

final _seed = seedFoodsFromJson(jsonDecode(File('assets/data/foods.seed.json').readAsStringSync()) as Map<String, dynamic>, 'test');
final _byId = {for (final f in _seed) f.id: f};

List<Food> _catalog(AppLanguage language) {
  useLanguage(language);
  return withSeedNames(_seed, _byId);
}

List<ParsedItem> _parse(List<String> lines) => [for (final l in lines) parseLine(l)!];

void main() {
  tearDown(() => useLanguage(AppLanguage.es));

  group('catálogos de textos', () {
    // Una frase en español dentro de la clase inglesa es un texto sin traducir.
    test('el inglés no trae palabras en español', () {
      final spanish = RegExp('[áéíóúñ¿¡Ñ]| (de|la|el|los|las|para|con|tu|tus|una|que) ');
      // Nombres propios.
      const allowed = ['Español', 'Muñoz'];
      final found = <String>[];
      for (final f in Directory('lib/l10n').listSync().whereType<File>()) {
        var english = false;
        for (final (i, line) in f.readAsLinesSync().indexed) {
          if (line.startsWith('class ')) english = line.contains('En implements') || line.contains('En extends');
          if (line.startsWith('const _es')) english = false;
          if (line.startsWith('const _en')) english = true;
          final code = line.trimLeft();
          if (!english || code.startsWith('//')) continue;
          for (final m in RegExp("'(?:[^'\\\\]|\\\\.)*'|\"(?:[^\"\\\\]|\\\\.)*\"").allMatches(code)) {
            // Los nombres con que se guardan las porciones y los `case` no son textos.
            if (code.startsWith("'") && code.contains("' => ") && m.start == 0) continue;
            if (spanish.hasMatch(m[0]!) && !allowed.any(m[0]!.contains) && !RegExp(r"^\s*('[^']*' \|\| )*'[^']*' =>").hasMatch(code.substring(0, m.end + 3 > code.length ? code.length : m.end + 3))) {
              found.add('${f.uri.pathSegments.last}:${i + 1} ${m[0]}');
            }
          }
        }
      }
      expect(found, isEmpty);
    });

    // RNF-25: los textos viven en lib/l10n, no en las pantallas.
    test('las pantallas no traen frases escritas a mano', () {
      const skip = ['sim_data.dart', 'demo_history.dart', 'config.dart', 'prompts.dart', 'memory_backend.dart', 'gemini_ai_service.dart', 'demo_ai_service.dart', 'rule_parser.dart', 'units.dart', 'strength_import.dart', 'normalize.dart', 'reason.dart', 'fatigue_view.dart'];
      final accents = RegExp('[áéíóúñ¿¡]');
      final found = <String>[];
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
        final name = f.uri.pathSegments.last;
        if (!name.endsWith('.dart') || f.path.contains('/l10n/') || skip.contains(name)) continue;
        for (final (i, line) in f.readAsLinesSync().indexed) {
          final code = line.trimLeft().split(' // ').first;
          if (code.startsWith('//') || code.contains('debugPrint') || code.contains('Error(') || code.contains('AiException(')) continue;
          for (final m in RegExp("'(?:[^'\\\\]|\\\\.)*'").allMatches(code)) {
            if (accents.hasMatch(m[0]!) && m[0]!.contains(' ')) found.add('${f.path}:${i + 1} ${m[0]}');
          }
        }
      }
      expect(found, isEmpty);
    });

    test('los textos nativos de iOS están en los dos idiomas', () {
      Map<String, String> strings(String path) => {
            for (final m in RegExp(r'^"((?:[^"\\]|\\.)*)" = "((?:[^"\\]|\\.)*)";$', multiLine: true).allMatches(File(path).readAsStringSync())) m[1]!: m[2]!,
          };
      final es = strings('ios/Shared/es.lproj/Localizable.strings'), en = strings('ios/Shared/en.lproj/Localizable.strings');
      expect(en.keys, unorderedEquals(es.keys));
      // "%d día" lleva los mismos datos en los dos.
      List<String?> data(String s) => [for (final m in RegExp('%[d@]').allMatches(s)) m[0]];
      for (final MapEntry(:key, :value) in en.entries) {
        expect(data(value), data(key), reason: key);
      }
      final used = <String>{
        for (final dir in ['ios/Shared', 'ios/Runner', 'ios/RestTimerWidget'])
          for (final f in Directory(dir).listSync().whereType<File>().where((f) => f.path.endsWith('.swift')))
            for (final m in RegExp(r'app(?:Text|Resource)\([^"()]*"([^"]+)"(?: : "([^"]+)")?').allMatches(f.readAsStringSync())) ...[m[1]!, ?m[2]],
      };
      expect(used.difference(es.keys.toSet()), isEmpty);
      expect(used, hasLength(greaterThan(25)));

      for (final target in ['Runner', 'RestTimerWidget']) {
        expect(strings('ios/$target/en.lproj/InfoPlist.strings').keys, unorderedEquals(strings('ios/$target/es.lproj/InfoPlist.strings').keys));
      }
      final asked = {for (final m in RegExp('<key>(NS\\w+UsageDescription)</key>').allMatches(File('ios/Runner/Info.plist').readAsStringSync())) m[1]!};
      expect(strings('ios/Runner/en.lproj/InfoPlist.strings').keys, containsAll(asked));
    });

    test('cada programa y cada rutina tienen nombre en los dos idiomas', () {
      for (final language in AppLanguage.values) {
        useLanguage(language);
        for (final p in programs) {
          expect([p.name, p.summary, p.forWhom, p.rotation], everyElement(isNotEmpty), reason: '${p.id} en ${language.name}');
          expect(p.routines.map((r) => r.name), everyElement(isNotEmpty));
        }
      }
    });
  });

  group('listas de comida en inglés', () {
    test('cantidades, medidas y tamaños', () {
      final items = _parse(['2 cups of rice', 'Rice 100g', '1 medium tomato', 'Eggs x3', '8 oz chicken breast', 'a tablespoon of olive oil', 'half an avocado', 'one and a half cups of milk', 'a couple of eggs', 'a little butter', '1½ cups of oats', '2 slices of whole wheat bread']);
      expect(items.map((i) => (i.query, i.quantity, i.unit, i.size)), [
        ('rice', 2, Unit.taza, null),
        ('rice', 100, Unit.g, null),
        ('tomato', 1, null, PortionSize.mediano),
        ('eggs', 3, null, null),
        ('chicken breast', 226.796185, Unit.g, null),
        ('olive oil', 1, Unit.cda, null),
        ('avocado', 0.5, null, null),
        ('milk', 1.5, Unit.taza, null),
        ('eggs', 2, null, null),
        ('butter', null, null, null),
        ('oats', 1.5, Unit.taza, null),
        ('whole wheat bread', 2, Unit.rebanada, null),
      ]);
    });

    test('«taza y media» suma media', () {
      final item = parseLine('1 taza y media de arroz')!;
      expect((item.query, item.quantity, item.unit), ('arroz', 1.5, Unit.taza));
    });

    test('se encuentran en el catálogo base, con la app en cualquiera de los dos idiomas', () {
      const expected = {
        'rice': 'arroz-blanco-cocido',
        'grilled chicken breasts': 'pechuga-pollo-cocida',
        'eggs': 'huevo-entero',
        'strawberries': 'frutillas',
        'apples': 'manzana',
        'boiled potatoes': 'papa-cocida',
        'whole wheat bread': 'pan-molde-integral',
        'palta': 'palta-hass',
        'porotos': 'porotos-cocidos',
      };
      for (final language in AppLanguage.values) {
        final matcher = Matcher(buildCatalog(_catalog(language), const []));
        for (final MapEntry(:key, :value) in expected.entries) {
          final best = matcher.search(key).first;
          expect((best.id, best.confidence >= acceptConfidence), (value, true), reason: '$key en ${language.name}: ${best.name} ${best.confidence}');
        }
      }
    });

    test('una palabra que en español es otra comida no se toma por la inglesa', () {
      Candidate? tuna(AppLanguage l) => Matcher(buildCatalog(_catalog(l), const [])).search('tuna').firstOrNull;
      expect(tuna(AppLanguage.en)!.id, 'atun-lata-agua');
      expect(tuna(AppLanguage.en)!.confidence, 1);
      expect(tuna(AppLanguage.es)?.confidence ?? 0, lessThan(acceptConfidence));
    });

    test('plurales del inglés', () {
      expect(singularizeEn('berries tomatoes apples dishes glass eggs bus'), 'berry tomato apple dish glass egg bus');
    });
  });

  group('nombres del catálogo', () {
    test('los alimentos base se ven en el idioma de la app', () {
      expect(_catalog(AppLanguage.es).firstWhere((f) => f.id == 'platano').name, 'Plátano');
      expect(_catalog(AppLanguage.en).firstWhere((f) => f.id == 'platano').name, 'Banana');
    });

    test('un alimento propio o renombrado queda como lo escribió la persona', () {
      useLanguage(AppLanguage.en);
      final renamed = _byId['platano']!.copyWith(name: 'Plátano del patio');
      expect(withSeedNames([renamed], _byId).single.name, 'Plátano del patio');
      expect(seedName('propio-1', 'Pan de la abuela', _byId), 'Pan de la abuela');
      expect(seedName('platano', 'Plátano', _byId), 'Banana');
      useLanguage(AppLanguage.es);
      expect(seedName('platano', 'Banana', _byId), 'Plátano');
    });

    test('todos los alimentos base tienen nombre en inglés, sin repetirse', () {
      final names = [for (final f in _seed) f.english!.name];
      expect(names.toSet().length, names.length);
    });

    test('las sesiones guardadas muestran sus ejercicios en el idioma de la app', () {
      const raw = [
        {'id': 'Barbell_Squat', 'name': 'Barbell Squat'},
      ];
      const es = {
        'Barbell_Squat': {'name': 'Sentadilla con barra', 'aliases': ['sentadilla']},
      };
      const saved = Workout(
        id: 'w', routineId: null, name: 'Pierna', date: '2026-12-01', startedAt: 0, finishedAt: 1,
        exercises: [WorkoutExercise(exerciseId: 'Barbell_Squat', name: 'Sentadilla con barra', sets: []), WorkoutExercise(exerciseId: 'propio', name: 'Remo del gimnasio', sets: [])],
      );
      final shown = withCatalogNames([saved], buildExercises(raw, es, english: true)).single;
      expect(shown.exercises.map((e) => e.name), ['Barbell Squat', 'Remo del gimnasio']);
      expect(shown.name, 'Pierna');
      // En inglés también se encuentra por su nombre en español.
      expect(ExerciseIndex(buildExercises(raw, es, english: true)).search(query: 'sentadilla').single.id, 'Barbell_Squat');
    });
  });

  test('la serie de calentamiento lleva la letra de su idioma', () {
    const types = [SetType.warmup, SetType.normal, SetType.failure, SetType.drop, SetType.normal];
    expect(setLabels(types), ['C', '1', 'F', 'D', '3']);
    useLanguage(AppLanguage.en);
    expect(setLabels(types), ['W', '1', 'F', 'D', '3']);
  });

  group('sesiones contadas', () {
    // 2026-12-30 es miércoles.
    test('entiende el día en inglés', () {
      const today = '2026-12-30';
      expect(mentionedDay('Yesterday I did squats', today), '2026-12-29');
      expect(mentionedDay('last night: bench press 3x8', today), '2026-12-29');
      expect(mentionedDay('the day before yesterday I ran', today), '2026-12-28');
      expect(mentionedDay('three days ago, deadlifts', today), '2026-12-27');
      expect(mentionedDay('legs 5 days ago', today), '2026-12-25');
      expect(mentionedDay('on Monday I did legs', today), '2026-12-28');
      expect(mentionedDay('squats 4x8', today), isNull);
      expect(mentionedDay('hace dos días hice piernas', today), '2026-12-28');
    });
  });

  group('archivos y asistente', () {
    test('el CSV en inglés usa coma y punto decimal', () {
      const w = Workout(id: 'w', routineId: null, name: 'Legs, heavy', date: '2026-12-01', startedAt: 0, finishedAt: 3600000, exercises: [
        WorkoutExercise(exerciseId: 'x', name: 'Squat', sets: [StrengthSet(kg: 82.5, reps: 8)]),
      ]);
      useLanguage(AppLanguage.en);
      final lines = workoutsCsv([w]).split('\r\n');
      expect(lines.first, contains('Date,Time,Workout'));
      expect(lines[1], allOf(contains('"Legs, heavy"'), contains('82.5')));
      useLanguage(AppLanguage.es);
      expect(workoutsCsv([w]).split('\r\n')[1], allOf(contains('Legs, heavy;'), contains('82,5')));
    });

    test('la IA responde en el idioma de la app', () {
      expect(mealFromTextTask('arroz').system, contains('español de Chile'));
      expect(fatigueSummaryTask('{}').system, contains('español de Chile'));
      useLanguage(AppLanguage.en);
      expect(mealFromTextTask('rice').system, contains('inglés'));
      expect(jsonEncode(mealSchema), contains('cooked white rice'));
      expect(fatigueSummaryTask('{}').system, contains('Responde todo en inglés'));
    });
  });
}
