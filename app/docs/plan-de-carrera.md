# Plan hacia una carrera

Reglas del plan de carrera (R34, CU-46): 5, 10, 21 o 42 km, con la fuerza en la misma semana.
Se escribieron antes de programar. Cada número tiene su fuente o dice que es un criterio propio.

Código: `lib/core/suggestions/race.dart` (el plan), `race_day.dart` (tiempo de llegada, comida y
agua) y `lib/app/race_providers.dart`. Pruebas: `test/core/race_test.dart` y
`test/app_race_test.dart`.

## Qué se le pide a la persona

Distancia, fecha y días por semana. Lo que ya corre sale de sus salidas grabadas; si no tiene,
lo escribe. El nombre de la carrera y la hora de salida son opcionales.

## 1. Punto de partida

| Dato | Cómo se calcula |
|---|---|
| Kilómetros por semana | Promedio de los últimos 28 días. Con menos historial, desde la primera salida (mínimo dos semanas). Quien corre 4 km seguidos parte con al menos 8 km por semana. |
| Salida más larga | La mayor de los últimos 30 días. |
| Vuelta de una pausa | Si lo reciente es menos de la mitad de lo que corría en los tres meses anteriores, parte con la mitad de aquello, también en la salida larga, que no pasa de 5 km si en el último mes no corrió. Criterio propio, a propósito conservador. |
| Desde cero | Quien todavía no corre 4 km seguidos parte alternando trote y caminata, en la semana que le corresponde. |
| Lo que escribe la persona | Vale si es más que lo grabado. |

El plan parte el lunes siguiente (hoy, si es lunes o si la carrera ya está encima). Hasta entonces
el punto de partida se cuenta hasta hoy, porque la semana en curso está a medias.

## 2. Hasta dónde sube

| Distancia | Salida larga: mínimo y tope | Semana: mínimo y tope | De dónde sale |
|---|---|---|---|
| 5 km | 4 y 8 km | 10 y 25 km | Criterio propio: el mínimo es el 80 % de la distancia. |
| 10 km | 8 y 12 km | 15 y 35 km | Criterio propio, con la misma proporción. |
| 21 km | 15 y 21 km | 20 y 40 km | Fokkema 2020: sobre 32 km por semana o con salidas de más de 21 km se llega más rápido. El mínimo es el grupo medio del estudio. |
| 42 km | 25 y 30 km | 40 y 60 km | Fokkema 2020: con menos de 40 km por semana o sin pasar de 25 km se llega más lento. Knopp 2024: 92 planes coinciden en una salida de unos 30 km, y los de menor volumen llegan a 59 km por semana. |

Quien ya corre más que el tope no baja: mantiene lo suyo.

El plan avisa que **falta tiempo** si, subiendo lo permitido, no llega a los dos mínimos. Entonces
ofrece la primera fecha que alcanza y la mayor distancia que sí cabe. La persona puede seguir igual.

## 3. Cuánto sube cada semana

- **La semana, a lo más 10 %.** Es lo que suben los planes de menor volumen (9 ± 4 %, Knopp 2024).
  Subir más de 30 % en dos semanas se asoció con más lesiones por distancia (Nielsen 2014).
  El 10 % no es una garantía: en principiantes no redujo las lesiones (Buist 2008).
  Con pocos kilómetros, 10 % es menos de lo que se puede agendar (las salidas miden de a medio
  kilómetro y tres como mínimo): ahí sube a lo más 1,5 km.
- **La salida larga, a lo más 10 % sobre la más larga de los últimos 30 días**, o medio kilómetro si
  es más. Pasarse de ese 10 % en una sola salida se asoció con más lesiones (Frandsen 2025).
- **La salida larga no pasa de la mitad de la semana**, o del 55 % con tres días y del 60 % con dos.
  En los planes de menor volumen es cerca de la mitad (Knopp 2024). El límite es propio.
- **Una semana de respiro cada cuatro**, con 25 % menos y sin sesión exigente. Criterio propio, en
  línea con las descargas cada 4 a 6 semanas (Bell 2023). Se cuentan hacia atrás desde la semana más
  alta, para no toparse con ella. El primero llega después de tres semanas de subida, y no se pone
  justo después de una semana perdida o de descarga.
- Si sobra tiempo, sube más lento: reparte lo que falta entre las semanas que hay.

## 4. Desde cero

Nueve semanas con tres salidas, de 1 minuto de trote a 30 minutos seguidos. Es la estructura del plan
Couch to 5K del NHS; los bloques son propios para que la app los guíe como intervalos. Con dos días
por semana toma catorce. Quien ya corre un poco entra más adelante, y quien hace 6 km o más de una vez
deja las caminatas: el lunes siguiente pasa a la sección 3. Se avanza con dos de tres salidas hechas.

| Semana | Trote y caminata |
|---|---|
| 1 | 8 × 1 min, con 1:30 caminando |
| 2 | 6 × 2 min, con 1:30 |
| 3 | 5 × 3 min, con 1:30 |
| 4 | 4 × 5 min, con 2:00 |
| 5 | 3 × 8 min, con 2:00 |
| 6 | 2 × 12 min, con 2:00 |
| 7 | 20 min seguidos |
| 8 | 25 min seguidos |
| 9 | 30 min seguidos |

## 5. Qué lleva cada semana

- Una **salida larga**, a ritmo de conversación.
- A lo más una **sesión exigente**, desde 15 km por semana. En la primera mitad son bloques de 400
  u 800 m, una semana cada uno; después, de 1 km (5 y 10 km) o de 2 km a ritmo de carrera (21 y 42 km). Los planes revisados llevan
  una o dos por semana (Knopp 2024).
- El resto, **suave**. Correr casi todo suave rinde igual o mejor que acumular ritmo medio
  (Muñoz 2014; Kenneally 2018). Qué mezcla exacta es mejor sigue en discusión.
- Una suave mide a lo más el 80 % de la larga. Lo que no cabe en los días elegidos queda fuera.
- Una salida de menos de 3 km no se agenda: mientras los kilómetros no alcanzan, hay menos días.
- Con dos días por semana, la exigente va semana por medio, en el día de la suave.

## 6. Con la fuerza

- La fuerza sigue como estaba. Las salidas del plan reemplazan el cardio de la semana.
- Las salidas se ubican con las mismas penalizaciones del plan semanal: sin pierna pesada el día antes
  ni el mismo día de la larga o la exigente, y sin juntar esas dos. La larga prefiere el fin de semana.
- Si no se puede, la sesión de pierna cambia de día con otra de fuerza, cuidando los días entre una
  pierna y la otra. La app dice cuál. Con pierna tres veces por semana solo se separa la larga.
- La persona puede fijar el día de cada salida, y eso manda.
- En las semanas de respiro y antes de la carrera, la fuerza va con un tercio menos de series.
- **Sin pierna pesada en los cuatro días previos** y sin fuerza el día anterior. Criterio propio.

## 7. Antes de la carrera

Baja la cantidad y se mantiene la intensidad.

| Distancia | Qué parte del volumen queda, de la semana de la carrera hacia atrás |
|---|---|
| 5 km | 60 % |
| 10 km | 50 % |
| 21 km | 40 %, 70 % |
| 42 km | 35 %, 60 %, 80 % |

Fuentes: lo que más mejora el rendimiento es bajar 41–60 % el volumen por unas dos semanas, sin bajar
la intensidad (Bosquet 2007; Wang 2023, hasta 21 días). Los planes de maratón bajan cerca de 30 % por
semana y la mitad en la última (Knopp 2024). La carrera no cuenta en ese volumen.

Esa semana no hay salida larga: algo corto y rápido, algo suave (4, 5, 6 u 8 km como máximo, según la
distancia) y nada el día anterior. Si la carrera cae entre lunes y miércoles, la semana previa hace de
última.

## 8. Cómo se ajusta

El plan se recalcula cada lunes con lo que se corrió, y dice por qué cambió.

| La semana pasada | Esta semana |
|---|---|
| 80 % o más de los kilómetros | Sigue subiendo |
| Entre 50 y 80 % | Repite: pide lo mismo |
| Menos de la mitad | Baja 10 %; si van varias seguidas, 20 % por cada una |
| Aceptó una semana de descarga | Vuelve al nivel anterior |

- Correr de más no adelanta el plan.
- **Cambiar la meta** a medio camino sigue desde lo que ya se había alcanzado, y desde el lunes
  siguiente. El nombre y la hora se cambian sin rehacer nada.
- **La fatiga** se revisa en el ajuste semanal de siempre (esfuerzo alto, carga reciente, días
  sintiéndose mal). Propone una semana suave que baja la fuerza y las salidas, y la persona decide.
  Mientras hay un plan de carrera no propone subir: los kilómetros ya suben.
- **Pausa.** Se puede detener por una lesión u otra razón: deja de pedir salidas. Al volver se rehace
  desde lo que corre ahora, y avisa si la fecha ya no alcanza. Con dos semanas sin correr, la app lo
  ofrece.

Los cortes de 80 y 50 % son criterio propio.

## 9. Tiempo de llegada

Un rango, nunca una promesa. Sale de las mejores marcas de los últimos cuatro meses, de 5 km o más.
Después de la carrera se compara el tiempo con lo que se había estimado antes de correrla.

- Hasta 21 km: fórmula de Riegel, `t₂ = t₁ × (d₂ / d₁)^k`, con `k` entre 1,05 y 1,08. Está bien
  calibrada hasta la media maratón (Vickers y Vertosick 2016).
- 42 km: Riegel con `k` = 1,07, más 3 a 20 minutos. En ese estudio la fórmula se quedó corta: la mitad
  de las personas llegó entre 3 y 20 minutos después de lo calculado.
- Con varias marcas, el rango va de la mejor a la peor estimación. Nunca es más angosto que 3 %.

## 10. Comida y agua el día de la carrera

Todo sale de la posición conjunta de la Academia de Nutrición, Dietitians of Canada y el ACSM (2016).

| Momento | Qué se propone |
|---|---|
| Los dos días antes | Solo si durará más de 90 min: 10–12 g de carbohidratos por kilo al día. Si no, comer como siempre. |
| Desayuno | 1–4 g por kilo, entre 1 y 4 h antes. La app pide 1 g/kg dos horas antes en 5 km, y 2 g/kg tres horas antes en las demás. |
| Agua antes | 5–10 ml por kilo en las 2–4 h previas. |
| Durante, menos de 45 min | No hace falta comer. |
| Durante, 45–75 min | Basta con sorbos de bebida deportiva. |
| Durante, hasta 2,5 h | 30–60 g de carbohidratos por hora. |
| Durante, más de 2,5 h | Hasta 90 g por hora, si se practicó. |
| Agua durante | 0,4–0,8 litros por hora, según la sed. Beber de más es peligroso: no hay que terminar pesando más. |
| Al llegar | 0,25–0,3 g de proteína por kilo antes de dos horas, con carbohidratos y agua. |

La cantidad por hora parte de lo que a la persona le ha caído bien en sus salidas (ver
`modulo-cardio.md`). Nada se estrena ese día: el plan dice en qué salida larga probarlo.

Con el peso anotado se muestran los gramos, sin decir cuánto es por kilo: así no se puede deducir
el peso de quien lo oculta. Sin él, se muestra la cantidad por kilo.

## Lo que el plan no hace

- No reemplaza a un entrenador ni a un médico. Lo dice antes de empezar.
- No conoce el recorrido: con cerros o calor, el tiempo cambia.
- No hay un estudio que diga cuántas semanas necesita como mínimo una persona que empieza. La app lo
  calcula con sus límites de subida.

## Fuentes

- Bell 2023, consenso sobre semanas de descarga: <https://link.springer.com/article/10.1186/s40798-023-00633-0>
- Bosquet 2007, efecto de bajar la carga antes de competir: <https://pubmed.ncbi.nlm.nih.gov/17762369/>
- Buist 2008, el 10 % en principiantes: <https://research.rug.nl/en/publications/no-effect-of-a-graded-training-program-on-the-number-of-running-r/>
- Fokkema 2020, volumen y salida larga en 21 y 42 km: <https://repub.eur.nl/pub/127621>
- Frandsen 2025, aumentos en una sola salida: <https://pmc.ncbi.nlm.nih.gov/articles/PMC12421110>
- Kenneally 2018, revisión sobre distribución de la intensidad: <https://pubmed.ncbi.nlm.nih.gov/29182410/>
- Knopp 2024, análisis de 92 planes de maratón: <https://link.springer.com/article/10.1186/s40798-024-00717-5>
- Muñoz 2014, distribución de la intensidad: <https://pubmed.ncbi.nlm.nih.gov/23752040/>
- NHS, Couch to 5K: <https://www.nhs.uk/better-health/get-active/get-running-with-couch-to-5k/couch-to-5k-running-plan/>
- Nielsen 2014, subir más de 30 % en dos semanas: <https://vbn.aau.dk/da/publications/excessive-progression-in-weekly-running-distance-and-risk-of-runn>
- Posición conjunta de nutrición deportiva, 2016: <https://pubmed.ncbi.nlm.nih.gov/26891166/>
- Vickers y Vertosick 2016, predicción de tiempos: <https://link.springer.com/article/10.1186/s13102-016-0052-y>
- Wang 2023, bajar la carga antes de competir: <https://pubmed.ncbi.nlm.nih.gov/37163550/>
