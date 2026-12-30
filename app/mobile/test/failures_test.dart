// RNF-26: toda falla se explica en español y ofrece reintentar, sin perder lo escrito.
import 'package:asistente_deportivo/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_harness.dart';

void main() {
  test('los errores se explican en español', () {
    expect(errorMessage(Exception('[cloud_firestore/unavailable] The service is currently unavailable.')), startsWith('No hay conexión'));
    expect(errorMessage(Exception('[cloud_firestore/permission-denied] Missing or insufficient permissions.')), contains('Cierra sesión'));
    expect(errorMessage(Exception('SocketException: Failed host lookup')), startsWith('No hay conexión'));
    expect(errorMessage(Exception('[firebase_auth/rare-code] Whatever.')), 'Algo falló (rare-code). Prueba otra vez.');
    expect(errorMessage(Exception('No se pudo abrir el permiso de Apple Salud.')), 'No se pudo abrir el permiso de Apple Salud.');
    expect(errorMessage(StateError('Inicia sesión para continuar.')), 'Inicia sesión para continuar.');
  });

  testWidgets('tras unos reintentos muestra la falla, y "Reintentar" vuelve a cargar', (tester) async {
    var calls = 0;
    var online = false;
    final data = FutureProvider<String>((ref) async {
      calls++;
      return online ? 'Listo' : throw Exception('[cloud_firestore/unavailable] x');
    });
    await tester.pumpWidget(ProviderScope(
      observers: [failedProviders],
      retry: retryQuickly,
      child: MaterialApp(
        theme: buildTheme(Brightness.light),
        home: Scaffold(
          body: Column(children: [
            const TextField(),
            Consumer(builder: (_, ref, _) => AsyncView(ref.watch(data), builder: (s) => Text(s))),
          ]),
        ),
      ),
    ));
    await tester.enterText(find.byType(TextField), 'lo escrito');
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Cargando…'), findsOneWidget);
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(calls, 5, reason: 'el primero y cuatro reintentos');
    expect(find.textContaining('No hay conexión'), findsOneWidget);
    online = true;
    await tester.tap(find.text('Reintentar'));
    await settle(tester);
    expect(find.text('Listo'), findsOneWidget);
    expect(find.text('lo escrito'), findsOneWidget);
  });
}
