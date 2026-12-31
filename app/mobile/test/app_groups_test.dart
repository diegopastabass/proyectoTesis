// Retos entre personas, por pantallas (R36, CU-48).

import 'package:asistente_deportivo/app/group_providers.dart';
import 'package:asistente_deportivo/core/groups/group_challenge.dart';
import 'package:asistente_deportivo/data/repositories.dart' show SettingsDoc;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

/// Miércoles.
const today = '2027-01-06';
const code = 'ABCD2345';

Future<ProviderContainer> _boot(WidgetTester tester, {FakeNotifications? notifications, List<Locale> locales = const [Locale('es', 'CL')], String day = today}) => bootApp(
      tester,
      withSampleData: false,
      locales: locales,
      notifications: notifications,
      overrides: [todayProvider.overrideWithValue(day), clockProvider.overrideWithValue(() => fromDateKey(day).add(const Duration(hours: 12)))],
    );

MemoryGroupRepository _repo(ProviderContainer c) => c.read(backendProvider).groups as MemoryGroupRepository;

const _ana = GroupMember(id: 'ana', name: 'Ana', value: 6), _beto = GroupMember(id: 'beto', name: 'Beto', value: 4);

/// Un reto de Ana y Beto, del lunes 4 al domingo 31.
GroupChallenge _challenge({GroupMetric metric = GroupMetric.sessions, int target = 40, String from = '2027-01-04', String to = '2027-01-31', bool together = true, String owner = 'ana'}) =>
    GroupChallenge(code: code, name: 'Enero en movimiento', metric: metric, target: target, from: from, to: to, owner: owner, together: together);

Future<void> _seed(WidgetTester tester, ProviderContainer c, GroupChallenge g) async {
  await _repo(c).create(g, _ana);
  _repo(c).save(code, const [_ana, _beto]);
  await settle(tester);
}

/// Toca y espera también lo que se guarda.
Future<void> _press(WidgetTester tester, Finder finder, {bool scroll = true}) async {
  scroll ? await tap(tester, finder) : await tester.tap(finder);
  await _wait(tester);
}

Future<void> _wait(WidgetTester tester) async {
  await settle(tester);
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
  await settle(tester);
}

/// Que se vaya el aviso, que tapa lo de abajo.
Future<void> _clear(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await settle(tester);
}

Future<void> _menu(WidgetTester tester, String option) async {
  await tester.tap(find.byTooltip('Opciones del reto'));
  await settle(tester);
  await tester.tap(find.text(option).last);
  await _wait(tester);
}

Finder _field(String label) => find.widgetWithText(TextField, label);

/// Entra al reto de Ana y Beto desde la pantalla de entrar.
Future<void> _join(WidgetTester tester, ProviderContainer c, {String name = 'Dani'}) async {
  await go(tester, c, '/retos/entrar');
  await tester.enterText(_field('Código'), 'abcd 2345');
  await _press(tester, find.text('Buscar'), scroll: false);
  await tester.enterText(_field('Tu nombre en el grupo'), name);
  await _press(tester, find.text('Aceptar y entrar'), scroll: false);
  await _clear(tester);
}

CardioActivity _ride(String id, double km, {String date = today}) {
  final at = fromDateKey(date).add(const Duration(hours: 8)).millisecondsSinceEpoch;
  return CardioActivity(id: id, discipline: Discipline.cycling, title: 'Salida', startedAt: at, finishedAt: at + 3600000, updatedAt: at, stats: CardioStats(distanceM: km * 1000, durationS: 3600, movingS: 3600));
}

Future<void> _ridden(WidgetTester tester, ProviderContainer c, CardioActivity a) async {
  await tester.runAsync(() => c.read(cardioActivitiesProvider.notifier).add(a));
  await _wait(tester);
}

GroupMember? _me(ProviderContainer c, [String of = code]) => _repo(c).peek(of)?.members.where((m) => m.id == demoUser.uid).firstOrNull;

void main() {
  group('crear', () {
    testWidgets('desde Logros: nombre, meta y duración; después se comparte el código', (tester) async {
      final container = await _boot(tester);
      await go(tester, container, '/progreso/logros');
      await tap(tester, find.text('Retos en grupo'));
      expect(find.text('Una meta compartida'), findsOneWidget);
      await tap(tester, find.text('Crear un reto'));
      // Sin nombre no se crea, y dice qué falta.
      await _press(tester, find.text('Crear el reto'), scroll: false);
      expect(find.text('Ponle un nombre al reto.'), findsOneWidget);
      await tester.enterText(_field('Nombre del reto'), '  Enero   en movimiento ');
      await settle(tester);
      expect(find.text('Ponle un nombre al reto.'), findsNothing);
      await tap(tester, find.text('Kilómetros'));
      // La propuesta cambia con la meta y la duración, hasta que se escribe otra.
      expect(find.widgetWithText(TextField, '120'), findsOneWidget);
      await tap(tester, find.text('2 semanas'));
      expect(find.widgetWithText(TextField, '60'), findsOneWidget);
      await tap(tester, find.text('Cada persona'));
      expect(find.widgetWithText(TextField, '20'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, '20'), '25');
      await tap(tester, find.text('1 semana'));
      expect(find.widgetWithText(TextField, '25'), findsOneWidget);
      expect(find.text('Del miércoles, 6 de enero al martes, 12 de enero'), findsOneWidget);
      await _press(tester, find.text('Crear el reto'), scroll: false);
      expect(find.text('Elige el nombre con que te verá el grupo.'), findsOneWidget);
      await tester.enterText(_field('Tu nombre en el grupo'), 'Dani');
      await tester.enterText(find.widgetWithText(TextField, '25'), '0');
      await _press(tester, find.text('Crear el reto'), scroll: false);
      expect(find.text('Escribe un número entre 1 y 10.000.'), findsOneWidget);
      expect(container.read(joinedGroupsProvider), isEmpty);
      await tester.enterText(find.widgetWithText(TextField, '0'), '25');
      await _press(tester, find.text('Crear el reto'), scroll: false);

      final joined = container.read(joinedGroupsProvider).single;
      final saved = _repo(container).peek(joined.code)!;
      expect(saved.challenge.toMap(), {'name': 'Enero en movimiento', 'metric': 'km', 'target': 25, 'from': today, 'to': '2027-01-12', 'owner': demoUser.uid, 'together': false});
      expect(saved.members.single.toMap(), {'name': 'Dani', 'value': 0});
      expect(find.text('Enero en movimiento'), findsOneWidget);
      expect(find.text('25 km por persona'), findsOneWidget);
      expect(find.text('1 persona'), findsOneWidget);
      expect(find.text(formatCode(joined.code)), findsOneWidget);
      // Copiar el código.
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await _clear(tester);
      await tap(tester, find.text('Copiar'));
      expect(copied, formatCode(joined.code));
      // La próxima vez el nombre ya está escrito.
      await go(tester, container, '/retos/nuevo');
      expect(find.widgetWithText(TextField, 'Dani'), findsOneWidget);
    });

    testWidgets('las semanas completas parten un lunes', (tester) async {
      final container = await _boot(tester);
      await go(tester, container, '/retos/nuevo');
      expect(find.text('El lunes'), findsOneWidget);
      await tap(tester, find.text('Semanas completas'));
      expect(find.text('El lunes'), findsNothing, reason: 'no hay nada que elegir');
      expect(find.text('Del lunes, 11 de enero al domingo, 7 de febrero'), findsOneWidget);
      expect(find.widgetWithText(TextField, '12'), findsOneWidget);
    });

    testWidgets('sin conexión no se crea nada, y lo escrito sigue ahí', (tester) async {
      final container = await _boot(tester);
      _repo(container).offline = true;
      await go(tester, container, '/retos/nuevo');
      await tester.enterText(_field('Nombre del reto'), 'Enero');
      await tester.enterText(_field('Tu nombre en el grupo'), 'Dani');
      await tester.tap(find.text('Crear el reto'));
      await settle(tester);
      expect(find.text('No hay conexión. Revísala e inténtalo de nuevo.'), findsOneWidget);
      expect(container.read(joinedGroupsProvider), isEmpty);
      expect(find.widgetWithText(TextField, 'Enero'), findsOneWidget);
      _repo(container).offline = false;
      await _clear(tester);
      await _press(tester, find.text('Crear el reto'), scroll: false);
      expect(container.read(joinedGroupsProvider), hasLength(1));
    });
  });

  group('entrar', () {
    testWidgets('los códigos que no sirven dicen por qué', (tester) async {
      final container = await _boot(tester);
      await _seed(tester, container, _challenge(from: '2026-12-01', to: '2026-12-31'));
      await go(tester, container, '/retos/entrar');
      Future<void> attempt(String text, String says) async {
        await tester.enterText(_field('Código'), text);
        await _press(tester, find.text('Buscar'), scroll: false);
        expect(find.text(says), findsOneWidget, reason: text);
      }

      await attempt('ABCD', 'Ese código no está completo. Revísalo con quien te invitó.');
      await attempt('ZZZZ-9999', 'No hay un reto con ese código. Puede que ya lo hayan terminado.');
      await attempt('ABCD-2345', 'Ese reto ya terminó.');
      _repo(container).offline = true;
      await attempt('ZZZZ-9998', 'No hay conexión. Revísala e inténtalo de nuevo.');
      expect(container.read(joinedGroupsProvider), isEmpty);
    });

    testWidgets('pega la invitación, ve qué se comparte, elige su nombre y entra', (tester) async {
      final container = await _boot(tester);
      await _seed(tester, container, _challenge());
      await _ridden(tester, container, _ride('a', 12));
      await go(tester, container, '/retos');
      await tap(tester, find.text('Entrar con un código'));
      await tester.enterText(_field('Código'), 'Te invito a «Enero en movimiento», un reto en NutriApp: escribe el código ABCD-2345.');
      await _press(tester, find.text('Buscar'), scroll: false);
      expect(find.text('Enero en movimiento'), findsOneWidget);
      expect(find.text('40 sesiones entre todo el grupo'), findsOneWidget);
      expect(find.textContaining('No ve tu peso, tus comidas, tus rutas ni tu correo'), findsOneWidget);
      // Antes de entrar no se ve a nadie del grupo.
      expect(find.text('Ana'), findsNothing);
      await _press(tester, find.text('Aceptar y entrar'), scroll: false);
      expect(find.text('Elige el nombre con que te verá el grupo.'), findsOneWidget);
      expect(_me(container), isNull);
      await tester.enterText(_field('Tu nombre en el grupo'), 'Dani');
      await _press(tester, find.text('Aceptar y entrar'), scroll: false);
      expect(_me(container)!.toMap(), {'name': 'Dani', 'value': 1}, reason: 'cuenta lo que ya hizo dentro de las fechas');
      expect(find.text('11 de 40 sesiones'), findsOneWidget);
      expect(find.text('3 personas'), findsOneWidget);
      expect(find.text('Ana'), findsOneWidget);
      // Volver a entrar con el mismo código.
      await go(tester, container, '/retos/entrar');
      await tester.enterText(_field('Código'), code);
      await _press(tester, find.text('Buscar'), scroll: false);
      expect(find.text('Ya estás en ese reto.'), findsOneWidget);
    });

    testWidgets('desde el aviso se abre el reto, y se puede volver', (tester) async {
      final notifications = FakeNotifications();
      final container = await _boot(tester, notifications: notifications);
      await _seed(tester, container, _challenge());
      await _join(tester, container);
      await go(tester, container, '/');
      notifications.tap('/retos/$code');
      await settle(tester);
      expect(find.text('Código para entrar'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await settle(tester);
      expect(container.read(routerProvider).state.uri.path, '/progreso/logros');
    });

    testWidgets('en cinco retos ya no se entra a otro', (tester) async {
      final container = await _boot(tester);
      for (var i = 0; i < maxGroups; i++) {
        await container.read(groupActionsProvider).create(name: 'Reto $i', metric: GroupMetric.sessions, target: 10, from: today, to: '2027-01-31', together: true, myName: 'Dani');
      }
      await _wait(tester);
      await go(tester, container, '/retos');
      await tap(tester, find.text('Entrar con un código'));
      expect(find.text('Puedes estar en 5 retos a la vez. Sal de uno para entrar a otro.'), findsOneWidget);
    });
  });

  group('en marcha', () {
    testWidgets('lo que se registra actualiza la cifra sola, sin abrir el reto', (tester) async {
      final container = await _boot(tester);
      await _seed(tester, container, _challenge(metric: GroupMetric.km, target: 100));
      await _join(tester, container);
      await go(tester, container, '/');
      expect(find.text('10 de 100 km · Quedan 26 días'), findsOneWidget);
      await _ridden(tester, container, _ride('a', 12.34));
      expect(_me(container)!.value, 12.3);
      // Lo de antes de empezar no cuenta, y lo borrado se descuenta.
      await _ridden(tester, container, _ride('b', 50, date: '2027-01-02'));
      expect(_me(container)!.value, 12.3);
      expect(find.text('22,3 de 100 km · Quedan 26 días'), findsOneWidget);
      await tester.runAsync(() => container.read(cardioActivitiesProvider.notifier).remove('a'));
      await _wait(tester);
      expect(_me(container)!.value, 0);
      // El grupo también se mueve solo.
      _repo(container).save(code, [const GroupMember(id: 'ana', name: 'Ana', value: 30), _beto, _me(container)!]);
      await settle(tester);
      expect(find.text('34 de 100 km · Quedan 26 días'), findsOneWidget);
    });

    testWidgets('también con otra pantalla encima, y si el servidor lo rechaza no insiste', (tester) async {
      final container = await _boot(tester);
      await _seed(tester, container, _challenge());
      await _join(tester, container);
      expect(find.text('10 de 40 sesiones'), findsOneWidget);
      await _ridden(tester, container, _ride('a', 5));
      expect(find.text('11 de 40 sesiones'), findsOneWidget);
      // Alguien más deja otra cifra: no se entra en un ida y vuelta.
      _repo(container).save(code, [_ana, _beto, GroupMember(id: demoUser.uid, name: 'Dani', value: 9)]);
      await _wait(tester);
      expect(_me(container)!.value, 9);
      await _ridden(tester, container, _ride('b', 5));
      expect(_me(container)!.value, 2);
    });

    testWidgets('con meta por persona se ve quién ya cumplió, sin orden de puestos', (tester) async {
      final container = await _boot(tester);
      await _seed(tester, container, _challenge(target: 5, together: false));
      await _join(tester, container, name: 'Zoe');
      expect(find.text('1 de 3 ya cumplió su parte'), findsOneWidget);
      expect(find.text('0 de 5 sesiones'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      expect(tester.widgetList<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).skip(1).map((w) => w.value), [0, 1, 0.8]);
      expect({for (final e in find.byType(LinearProgressIndicator).evaluate().skip(1)) e.size!.width}, hasLength(1), reason: 'barras del mismo largo, para que se puedan comparar');
      double y(String name) => tester.getTopLeft(find.textContaining(name).first).dy;
      expect(y('Zoe') < y('Ana') && y('Ana') < y('Beto'), isTrue, reason: 'primero yo, después por nombre');
    });

    testWidgets('silenciarlo saca la tarjeta de «Hoy» y el aviso de la víspera', (tester) async {
      final notifications = FakeNotifications();
      final container = await _boot(tester, notifications: notifications);
      await _seed(tester, container, _challenge(to: '2027-01-10'));
      await _join(tester, container);
      await tester.pump(const Duration(seconds: 1));
      Iterable<PlannedReminder> notices() => notifications.scheduled.where((r) => r.kind == ReminderKind.group);
      expect(notices().single.title, 'Mañana termina «Enero en movimiento»');
      expect((toDateKey(notices().single.at), notices().single.route), ('2027-01-09', '/retos/$code'));
      await go(tester, container, '/');
      expect(find.text('Enero en movimiento'), findsOneWidget);

      await go(tester, container, '/retos/$code');
      await _menu(tester, 'Silenciar avisos');
      await tester.pump(const Duration(seconds: 1));
      expect(notices(), isEmpty);
      await go(tester, container, '/');
      expect(find.text('Enero en movimiento'), findsNothing);
      // La cifra se sigue compartiendo: silenciar no es salir.
      await _ridden(tester, container, _ride('a', 5));
      expect(_me(container)!.value, 1);
      await go(tester, container, '/retos/$code');
      await _clear(tester);
      await _menu(tester, 'Volver a avisar');
      await tester.pump(const Duration(seconds: 1));
      expect(notices(), hasLength(1));
      // El interruptor de Notificaciones los apaga todos.
      await go(tester, container, '/notificaciones');
      await tap(tester, _switchOf('Retos en grupo'));
      await tester.pump(const Duration(seconds: 1));
      expect(notices(), isEmpty);
    });

    testWidgets('al cumplir la meta se celebra una vez, en «Hoy» y en el reto', (tester) async {
      final container = await _boot(tester);
      await _seed(tester, container, _challenge(target: 12));
      await _join(tester, container);
      await go(tester, container, '/');
      expect(find.text('¡Lo lograron!'), findsNothing);
      await _ridden(tester, container, _ride('a', 5));
      await _ridden(tester, container, _ride('b', 5));
      expect(find.text('¡Lo lograron!'), findsOneWidget);
      await tap(tester, find.text('¡Lo lograron!'));
      await _wait(tester);
      expect(find.text('Meta cumplida: 12 sesiones entre todo el grupo.'), findsOneWidget);
      await go(tester, container, '/');
      expect(find.text('¡Lo lograron!'), findsNothing);
      expect(find.textContaining('12 de 12 sesiones'), findsOneWidget);
    });

    testWidgets('cambia el nombre con que lo ven', (tester) async {
      final container = await _boot(tester);
      await _seed(tester, container, _challenge());
      await _join(tester, container);
      await _menu(tester, 'Cambiar mi nombre');
      await tester.enterText(_field('Tu nombre en el grupo'), 'Daniela');
      await _press(tester, find.text('Guardar'), scroll: false);
      expect(_me(container)!.toMap(), {'name': 'Daniela', 'value': 0});
      expect(find.textContaining('Daniela'), findsOneWidget);
      expect(container.read(groupNameProvider), 'Daniela');
    });
  });

  group('salir', () {
    testWidgets('borra su nombre y su cifra; se puede volver a entrar', (tester) async {
      final container = await _boot(tester);
      await _seed(tester, container, _challenge());
      await _join(tester, container);
      await _menu(tester, 'Salir del reto');
      expect(find.text('Tu nombre y tu cifra se borran del grupo.'), findsOneWidget);
      await _press(tester, find.text('Salir del reto').last, scroll: false);
      expect(_repo(container).peek(code)!.members.map((m) => m.id), ['ana', 'beto']);
      expect(container.read(joinedGroupsProvider), isEmpty);
      expect(find.text('Un grupo privado, con un código para entrar'), findsOneWidget, reason: 'vuelve a Logros, donde la entrada invita de nuevo');
      await _clear(tester);
      await _join(tester, container);
      expect(find.text('3 personas'), findsOneWidget);
    });

    testWidgets('si estaba a cargo, otra persona sigue; si era la última, el reto se borra', (tester) async {
      final container = await _boot(tester);
      await _seed(tester, container, _challenge(owner: demoUser.uid));
      await _join(tester, container);
      await _menu(tester, 'Salir del reto');
      expect(find.text('Tu nombre y tu cifra se borran del grupo. Ana queda a cargo del reto.'), findsOneWidget);
      await _press(tester, find.text('Salir del reto').last, scroll: false);
      expect(_repo(container).peek(code)!.challenge.owner, 'ana');
      await _clear(tester);

      final alone = await tester.runAsync(() => container.read(groupActionsProvider).create(name: 'Solo', metric: GroupMetric.sessions, target: 10, from: today, to: '2027-01-31', together: true, myName: 'Dani'));
      await go(tester, container, '/retos/$alone');
      await _menu(tester, 'Salir del reto');
      expect(find.text('Eres la última persona: al salir, el reto se borra.'), findsOneWidget);
      await _press(tester, find.text('Salir del reto').last, scroll: false);
      expect(_repo(container).peek(alone!), isNull);
    });

    testWidgets('quien está a cargo quita a alguien o lo termina para todos', (tester) async {
      final container = await _boot(tester);
      await _seed(tester, container, _challenge(owner: demoUser.uid));
      await _join(tester, container);
      await _menu(tester, 'Quitar a alguien');
      expect(find.widgetWithText(ListTile, 'Dani'), findsNothing);
      await _press(tester, find.widgetWithText(ListTile, 'Beto'), scroll: false);
      expect(find.text('¿Quitar a Beto? Su cifra se borra del grupo. Si guarda el código, puede volver a entrar.'), findsOneWidget);
      await _press(tester, find.text('Quitar a Beto').last, scroll: false);
      expect(_repo(container).peek(code)!.members.map((m) => m.id), ['ana', demoUser.uid]);
      await _menu(tester, 'Terminarlo para todos');
      await _press(tester, find.text('Terminarlo para todos').last, scroll: false);
      expect(_repo(container).peek(code), isNull);
      expect(container.read(joinedGroupsProvider), isEmpty);
    });

    testWidgets('si otra persona lo terminó o la sacó, lo dice y se quita de la lista', (tester) async {
      final container = await _boot(tester);
      await _seed(tester, container, _challenge());
      await _join(tester, container);
      // Quien no está a cargo no ve esas opciones.
      await tester.tap(find.byTooltip('Opciones del reto'));
      await settle(tester);
      expect(find.text('Silenciar avisos'), findsOneWidget);
      expect(find.text('Quitar a alguien'), findsNothing);
      expect(find.text('Terminarlo para todos'), findsNothing);
      await tester.tapAt(const Offset(20, 700));
      await settle(tester);
      _repo(container).save(code, const [_ana, _beto]);
      await settle(tester);
      expect(find.text('Este reto ya no está'), findsOneWidget);
      expect(find.text('Ana'), findsNothing);
      await go(tester, container, '/');
      expect(find.text('Enero en movimiento'), findsNothing);
      await go(tester, container, '/retos');
      await _press(tester, find.text('Quitar de mi lista'));
      expect(find.text('Una meta compartida'), findsOneWidget);
    });

    testWidgets('un mes después de terminar, lo compartido se borra solo', (tester) async {
      for (final (day, kept) in const [('2027-03-02', true), ('2027-03-03', false)]) {
        final container = await _boot(tester, day: day);
        await _repo(container).create(_challenge(), _ana);
        _repo(container).save(code, [_ana, GroupMember(id: demoUser.uid, name: 'Dani', value: 3)]);
        await container.read(backendProvider).settings.save(demoUser.uid, SettingsDoc.groups, {
          'groups': [const JoinedGroup(code: code, joinedAt: '2027-01-04').toMap()],
        });
        await _wait(tester);
        expect(_me(container)?.value, kept ? 3 : null, reason: '$day: después del final la cifra no cambia');
        expect(container.read(joinedGroupsProvider), hasLength(kept ? 1 : 0));
        if (kept) {
          await go(tester, container, '/retos/$code');
          expect(find.text('Terminó el 31 ene'), findsOneWidget);
          expect(find.text('Tu cifra se borra sola del grupo después del martes, 2 de marzo.'), findsOneWidget);
          expect(find.text('Invitar'), findsNothing);
          await tester.pumpWidget(const SizedBox());
        }
      }
    });
  });

  testWidgets('en inglés, y con el reto de la demostración', (tester) async {
    final container = await bootApp(tester, locales: const [Locale('en', 'US')]);
    await go(tester, container, '/');
    expect(find.text('Group challenges'), findsNothing, reason: 'sin participar no ocupa lugar');
    await go(tester, container, '/retos/entrar');
    expect(find.text('In the demo you can try PRUE-BA22.'), findsOneWidget);
    await tester.enterText(_field('Code'), demoGroupCode);
    await _press(tester, find.text('Find it'), scroll: false);
    expect(find.text('40 workouts as a group'), findsOneWidget);
    await tester.enterText(_field('Your name in the group'), 'Sam');
    await _press(tester, find.text('Accept and join'), scroll: false);
    expect(find.text('4 people'), findsOneWidget);
    expect(find.textContaining('Cami'), findsOneWidget);
    await go(tester, container, '/progreso/logros');
    expect(find.text('1 challenge going on'), findsOneWidget);
  });
}

Finder _switchOf(String title) => find.descendant(of: find.ancestor(of: find.text(title), matching: find.byType(Row)).first, matching: find.byType(Switch));
