// El gráfico de tendencia con el dedo: al tocar un punto muestra su valor, y tocarlo otra vez abre
// el registro.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:asistente_deportivo/app/theme.dart';
import 'package:asistente_deportivo/ui/trend_chart.dart';

void main() {
  testWidgets('tocar o arrastrar muestra el valor del punto', (tester) async {
    String? opened;
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Scaffold(
        body: TrendChart<String>(
          points: [for (var i = 1; i <= 5; i++) TrendPoint(date: '2026-03-0$i', value: 70.0 + i, data: 'dia$i')],
          unit: 'kg',
          label: 'peso',
          format: (v) => '$v',
          onSelect: (d) => opened = d,
        ),
      ),
    ));
    await tester.pump(const Duration(seconds: 2));
    final chart = tester.getRect(find.byType(TrendChart<String>));
    expect(find.text('75.0 kg'), findsNothing);
    await tester.tapAt(Offset(chart.right - 20, chart.center.dy));
    await tester.pump();
    expect(find.text('75.0 kg'), findsOneWidget);
    await tester.dragFrom(Offset(chart.right - 20, chart.center.dy), Offset(-chart.width, 0));
    await tester.pump();
    expect(find.text('71.0 kg'), findsOneWidget);
    expect(opened, isNull);
    await tester.tapAt(Offset(chart.left + 45, chart.center.dy));
    expect(opened, 'dia1');
  });
}
