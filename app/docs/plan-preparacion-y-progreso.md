# Plan que se adapta, preparación del día, progreso y resúmenes

> Estado al 31-12-2026. Etapa 5 de la especificación (R27, R28, R29, R32 y R35). Reúne las reglas nuevas y de dónde salen los números. Todo se calcula en el teléfono, sin internet ni IA. Ninguna regla cambia algo sola: propone, dice por qué y la persona decide.

## 1. Tu semana (`core/suggestions/week_plan.dart`, ruta `/semana`)

- Cada sesión del plan tiene un estado: hecha, por hacer, atrasada, saltada o anterior al plan. Lo registrado cumple su sesión aunque se haga otro día de la misma semana.
- Una sesión se puede mover, saltar, quitar o agregar, solo por esta semana o para todas. Si el cambio junta dos cargas exigentes, lo avisa y propone un día mejor.
- Los cambios se guardan por semana en `settings/weeks`; el plan base sigue en `users/{uid}.weeklyPlan`.
- La rutina de cada día de fuerza sigue la rotación del programa: si una sesión se atrasa, la siguiente toma su lugar.
- Con una carrera en preparación, sus salidas reemplazan al cardio de siempre y se ordenan alrededor de la fuerza: ver [plan-de-carrera.md](plan-de-carrera.md).

## 2. Ajuste semanal (`core/suggestions/volume.dart`, RNF-14)

De lunes a miércoles se revisan las semanas terminadas. Manda la primera regla que se cumple:

| Condición | Propuesta |
|---|---|
| Esfuerzo medio de 8,5 o más, carga reciente sobre el límite de aviso, o tres días o más sintiéndose mal | Semana más suave |
| Se hizo menos del 60 % de lo planificado | Bajar un escalón de volumen |
| Seis semanas seguidas cumplidas sin una suave | Semana más suave ([Bell et al., 2023](https://link.springer.com/article/10.1186/s40798-023-00633-0): cada 4 a 6 semanas, unos 7 días, con menos volumen) |
| Dos semanas seguidas al 90 % o más, esfuerzo medio de 7 o menos y carga habitual | Subir un escalón |
| Lo demás | Mantener |

Los umbrales de 60 %, 90 % y de esfuerzo son reglas propias: no hay un valor publicado que las respalde.

## 3. Preparación del día (`core/suggestions/readiness.dart`)

Junta tres datos y suma puntos: cómo se siente (−3 a +1), su carga reciente (hasta −2) y cómo durmió según Apple Salud (hasta −2). Con 0 o más la preparación es alta; con −1 o −2, media; desde −3, baja.

- Lo que la persona dice pesa más que lo medido, porque las respuestas propias siguen mejor la carga ([Saw et al., 2016](https://pmc.ncbi.nlm.nih.gov/articles/PMC4789708)), aunque [no predicen lesiones](https://pmc.ncbi.nlm.nih.gov/articles/PMC7534939).
- Dormir poco baja el rendimiento del día siguiente cerca de 7 % en promedio ([Craven et al., 2022](https://link.springer.com/article/10.1007/s40279-022-01706-y)).
- Con preparación baja propone hacer la sesión más suave (menos series) o descansar y moverla. El sueño se lee solo después de permitirlo y no sale del teléfono.

## 4. Metas de comida según el entrenamiento (`core/nutrition/training_goals.dart`, ruta `/metas`)

- La meta elegida es el **promedio de la semana** y no cambia. Los días de entrenamiento suben calorías y carbohidratos, y los de descanso bajan lo mismo en total. Proteína, grasa y fibra quedan igual.
- **Gasto de una sesión:** (MET − 1) × kg × horas. Para la fuerza se usa 3,5 a 5 MET según el esfuerzo ([Compendio de actividades físicas, 2024](https://pacompendium.com/conditioning-exercise/), códigos 02054 y 02052).
- **Pisos:** ningún día baja del gasto en reposo ni del 60 % de los carbohidratos de la meta.
- **Guía de carbohidratos** ([Thomas, Erdman y Burke, 2016](https://pubmed.ncbi.nlm.nih.gov/26891166/)), en gramos por kilo: 3 a 5 con poca intensidad, 5 a 7 cerca de una hora al día, 6 a 10 de una a tres horas, 8 a 12 sobre cuatro horas.
- **Antes, durante y después** (misma fuente): 1 a 4 g/kg entre 1 y 4 horas antes si la sesión pasa de una hora; 30 a 60 g por hora desde una hora y cuarto, hasta 90 g sobre dos horas y media; 0,25 a 0,3 g/kg de proteína en las dos horas siguientes.
- Se activa con un interruptor y vale desde ese día: los días anteriores conservan su meta.

## 5. Progreso (`core/progress/`, ruta `/progreso`)

- **Resumen:** las últimas cuatro semanas de cuerpo, fuerza, cardio, comida y carga, con el cambio contra las cuatro anteriores y ocho semanas de barras. El cuerpo pasó a `/progreso/cuerpo`.
- **Relaciones (`relations.dart`):** muestra carga, calorías y peso una bajo la otra. Solo dice que dos se mueven juntas con seis semanas o más y si la correlación de Spearman pasa el valor crítico para p < 0,05. Siempre aclara que es una coincidencia, no una causa.
- **Resúmenes (`/progreso/resumenes`):** de cada semana, mes y año. Son tarjetas: portada, tiempo, músculos, marcas, cardio, comida, peso, medallas, constancia, comparación y qué sigue. Solo aparecen las que tienen datos.
  - La comparación de un período sin terminar usa los mismos días del anterior.
  - «Lo que sigue» propone un paso alcanzable: una sesión más, la parte menos trabajada o más días anotados. Nunca habla de comer menos ni de pesar menos (RNF-24).
  - Al cerrar un período se avisa una vez en «Hoy». Si cierran varios juntos, avisa el más largo.
- **Comparar (`/progreso/comparar`):** dos semanas, meses, años, entrenamientos o rutas. Muestra ambos valores y el cambio, sin decir cuál es mejor.
- **Línea de tiempo:** cada día del calendario abre lo que pasó en orden, con la hora si se conoce. Bajo el calendario está el mes, día por día.

## 6. Compartir (`features/share/`, ruta `/compartir/{tipo}/{id}`)

- Se comparte una sesión, una ruta, una marca, una medalla, el mapa de músculos o una tarjeta de un resumen.
- Dos formatos, historia (1080 × 1920) y cuadrado (1080 × 1080), y cuatro fondos: oscuro, claro, transparente o una foto propia.
- La persona elige qué datos se ven. **Las calorías, el peso corporal y el inicio y el final de la ruta parten ocultos.** El dibujo de la ruta va sin mapa y sin sus primeros y últimos 200 m.
- Sin publicidad: solo el logo y el nombre, chicos, al pie.

## 7. Recordatorios y sesiones escritas

- Avisos nuevos: cardio, agua, pesaje y resumen listo. Los de fuerza y cardio siguen el plan de la semana: si una sesión se mueve, su aviso se mueve con ella. El detalle está en [recordatorios-y-programas.md](recordatorios-y-programas.md).
- Una sesión escrita ahora entiende cuánto duró y a qué hora fue (`core/ai/session_time.dart`): «ayer, 50 minutos», «de 18:00 a 19:10», «terminé a las 8 de la noche». Lo que no queda claro no se supone, y todo se puede corregir antes de guardar.

## 8. Pruebas

`adapt_test`, `training_goals_test`, `progress_test`, `session_time_test` y `reminders_test` en `test/core/`; `app_plan_test` y `app_progress_test` para las pantallas. Las pruebas se corrieron además con la fecha adelantada al 1 y al 4 de enero, por el cambio de mes y de año.

## 9. Falta

- Probar en un iPhone real la lectura del sueño, el menú de compartir y los avisos.
- Los entrenamientos y la frecuencia cardiaca del reloj (R35.5) quedaron fuera: no hay un reloj para probar.
