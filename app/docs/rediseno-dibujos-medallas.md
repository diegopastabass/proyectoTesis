# Especificación: rediseño de los dibujos de las medallas

Para el agente que rehará los dibujos de la nutria. Escrita el 01-01-2027 a partir de las correcciones de Diego a la primera medalla 3D (Oro de pecho).

## 1. Objetivo

Rehacer las 12 poses de `app/mobile/lib/ui/otter.dart` para que:

1. Cada una muestre **la ejecución real del ejercicio**, reconocible por alguien que entrena.
2. Aproveche **conductas reales de las nutrias** cuando calcen con el ejercicio.
3. Sirva **tal cual** como plano de la medalla 3D. El modelado toma el dibujo y no vuelve a corregir brazos, barras ni perspectiva.

El punto 3 manda: si un dibujo necesita arreglos al pasarlo a 3D, no está terminado.

**Referencias visuales**

| Archivo | Qué muestra |
|---|---|
| [bocetos/poses-nutria-antes.png](bocetos/poses-nutria-antes.png) | Los 12 dibujos actuales, en el orden de `OtterPose`: banca, dominada, press militar, curl / sentadilla, empuje de cadera, core, peso muerto / correr, celebrar, comer, dormir |
| [bocetos/medalla-oro-pecho-v4.png](bocetos/medalla-oro-pecho-v4.png) | La medalla de pecho ya corregida: el nivel de realismo que se espera |

## 2. Qué corrigió Diego y qué regla deja

| En el dibujo de pecho | Regla para todas las poses |
|---|---|
| Los dos brazos salían del mismo hombro | Cada extremidad nace de su propia articulación. En vistas de lado o en diagonal, la lejana nace **detrás** del cuerpo o de la cabeza y solo asoma lo que se vería |
| Se veía un solo disco y las manos se apoyaban en él | El implemento se ve **completo**: barra, un disco por delante y otro por detrás |
| Las manos no agarraban nada | Las manos **se cierran sobre la barra**, entre los discos, y ningún disco las tapa |
| La nutria se veía chica y el fondo, vacío | La nutria manda: entre ella y el implemento ocupan la mayor parte del disco, sin zonas grandes vacías |

Además, Diego aprobó el **fondo de rayos en dos tonos** de la v4 y pidió usarlo en todas las medallas (§7).

## 3. Alcance

**Se modifica**

- `app/mobile/lib/ui/otter.dart`: las poses y, si hace falta, piezas nuevas del lápiz `_Pen`.
- `app/mobile/tool/medals/otter_shapes.py`: las mismas piezas, para que el generador 3D las entienda (§7).
- El fondo de `_MedalPainter`, también en `otter.dart`: se agregan los rayos (§7). El resto de esa clase queda igual.
- `RAY_ORIGIN` en `app/mobile/tool/medals/medal_mesh.py`: solo ese diccionario.
- `app/docs/poses-nutria.md` (nuevo): una ficha por pose (§4).

**No se modifica**

- El personaje: gorro con pompón y banda, cara, colores y trazo de tinta. Es la nutria del logo.
- Los nombres y el orden de `OtterPose`, ni qué medalla usa cada pose (`poseOfPart`, `medalPose`).
- El borde de las medallas, los colores de los rangos, los puntos y la placa de texto.
- El resto de `tool/medals`, las pantallas de la app y los archivos de la tesis.

**Estado del repositorio:** hay muchos cambios sin commit en la rama actual y `tool/medals` todavía no está en git. Trabaja en esta misma carpeta, no en otro worktree, porque ahí faltarían esos archivos. No hagas commit, no descartes cambios ajenos y no cambies de rama.

## 4. Investigar antes de dibujar

Es obligatorio y va **antes** de trazar cada pose.

1. Busca en la web imágenes de la ejecución correcta: al menos **tres por ejercicio**, de fuentes confiables (bibliotecas de ejercicios, organizaciones de entrenamiento, federaciones). Incluye una de lado y una en diagonal o de frente.
2. **Mira las imágenes**, no solo el texto que las acompaña. Si no puedes abrir una, busca otra; no describas una imagen que no viste.
3. Para las poses con conducta de nutria, busca además al menos dos fotos reales de esa conducta.
4. Anota en `poses-nutria.md`, por pose:
   - enlaces de las referencias y qué se tomó de cada una;
   - fase del movimiento elegida y por qué es la más reconocible;
   - ángulo de la cámara;
   - posición de hombros, codos, muñecas, cadera, rodillas y pies;
   - cómo se agarra el implemento y qué tapa a qué, de atrás hacia adelante;
   - conducta de nutria usada, con su fuente, o «ninguna».

Las imágenes son **referencia de postura**. No se calcan, no se copian al repositorio y no se usan personajes ajenos.

Si una fuente contradice lo que pide el §6, gana la técnica correcta: cámbialo y déjalo escrito en la ficha.

## 5. Conductas de nutrias

Diego las valora mucho. Regla: **primero la técnica, después la nutria**. La conducta reemplaza un objeto o el ambiente (una piedra por un disco, el agua por el piso), nunca la mecánica del ejercicio.

| Conducta | Sirve para | Fuente |
|---|---|---|
| Flota de espaldas con una piedra en el pecho o abdomen y golpea ahí los mariscos | Core, empuje de cadera, comer | [Uso de herramientas](https://en.wikipedia.org/wiki/Tool_use_by_sea_otters) |
| Guarda piedras y comida en un pliegue de piel bajo el brazo | Detalle para comer | [Uso de herramientas](https://en.wikipedia.org/wiki/Tool_use_by_sea_otters), [IFAW](https://www.ifaw.org/international/animals/sea-otters) |
| Se envuelve en algas para no irse a la deriva al dormir | Dormir | [Uso de herramientas](https://en.wikipedia.org/wiki/Tool_use_by_sea_otters), [IFAW](https://www.ifaw.org/international/animals/sea-otters) |
| Flota en grupo y se toma de las patas al dormir | Dormir | [IFAW](https://www.ifaw.org/international/animals/sea-otters) |
| Lleva a la cría sobre el abdomen | Solo como idea | [IFAW](https://www.ifaw.org/international/animals/sea-otters) |
| La de río avanza en tierra a trote ondulado y se desliza de panza en barro o nieve | Ambiente de correr | [Conservación de Misuri](https://mdc.mo.gov/discover-nature/field-guide/north-american-river-otter) |
| Patas traseras largas, planas y palmeadas; cola corta, gruesa y algo aplanada | Pies y cola de todas | [Nutria marina](https://en.wikipedia.org/wiki/Sea_otter) |

Sin confirmar: que hagan malabares con piedras entre las patas, y que mantengan las patas fuera del agua por frío. No las uses sin encontrar antes una fuente.

## 6. Las 12 poses

La columna «Debe mostrar» es el punto de partida; se confirma con la investigación del §4.

### Fuerza

| Pose y uso | Problema actual | Debe mostrar | Nutria |
|---|---|---|---|
| `bench`: pecho, peso corporal en banca | Los cuatro problemas del §2 | La composición de la v4, ya resuelta en `FRAMING["bench"]` de `otter_shapes.py`: pásala a `otter.dart` y borra `FRAMING` | Ninguna; es el patrón de estilo |
| `pullUp`: espalda | La cabeza tapa la barra, que cruza de lado a lado sin sostén; el pompón se sale del disco | Parte alta: mentón sobre la barra, barra delante del cuello, manos cerradas por encima y algo más abiertas que los hombros, codos hacia abajo, cuerpo colgando | La barra puede ser una rama firme |
| `press`: hombros | La barra pasa por detrás de la cabeza, parece un press tras nuca, y los discos salen cortados | Barra sobre la cabeza con brazos extendidos, muñecas sobre los codos, pies al ancho de la cadera, discos enteros | Ninguna necesaria |
| `curl`: brazos, sesiones de fuerza | Codos muy separados del cuerpo; las patas quedan debajo del mango, no lo rodean | Codos pegados al torso, mano cerrada en el centro del mango y palma hacia el hombro. Un brazo arriba y otro a medio camino muestra el movimiento | Ninguna necesaria |
| `squat`: piernas, peso corporal en sentadilla | Las manos tapan los discos internos y no se nota la profundidad | Barra sobre los trapecios, cadera a la altura de las rodillas o más abajo, rodillas en línea con los pies, plantas completas en el piso, manos junto a los hombros | La cola como contrapeso visual |
| `hipThrust`: glúteos | Un solo disco, un solo brazo y la misma perspectiva errada de la banca | Omóplatos apoyados, cadera arriba, tronco y muslos en línea, rodillas cerca de 90°, pies planos, peso **sobre la cadera** sujeto con las dos manos | **Idea de Diego:** una piedra grande sobre la cadera y la espalda apoyada en una roca de la orilla |
| `float`: core | Flota con la piedra, pero el cuerpo está relajado: no hay trabajo de core | Cuerpo en tensión: hombros y piernas elevados, abdomen como punto de apoyo, piedra sostenida con las dos patas sobre el abdomen | **Idea de Diego:** la nutria de espaldas con su piedra |
| `deadlift`: espalda en peso corporal, toneladas, marcas | Brazos doblados y abiertos, discos cortados por el disco de la medalla | Brazos **rectos**, barra pegada al cuerpo, espalda neutra y cadera hacia atrás, discos grandes. La salida del piso o la mitad del recorrido, en diagonal, suele leerse mejor que el final | Ninguna necesaria |

### Cardio y otras

| Pose y uso | Problema actual | Debe mostrar | Nutria |
|---|---|---|---|
| `run`: distancias, kilómetros, subida, carrera | Se ve un solo brazo y el pie de atrás es una mano | Zancada con los dos brazos, brazo y pierna **opuestos** adelante, codos cerca de 90°, tronco apenas inclinado | Orilla, barro o nieve como piso. Corre en dos patas: es la medalla de una carrera |
| `cheer`: rango general, semanas, grupos | Líneas de alegría cortadas por el borde | Victoria clara, con los brazos en alto naciendo cada uno de su hombro | Libre |
| `eat`: días registrados, estados vacíos | De pie con una almeja: correcto, pero poco propio de una nutria | Abre o come un marisco y se entiende como comida | De espaldas, con la piedra en el pecho como yunque y la almeja en las patas |
| `sleep`: sin rango, descanso | Casi igual a `float` | Descanso evidente: cuerpo suelto, ojos cerrados | Envuelta en algas |

`float`, `eat` y `sleep` pueden ocurrir en el agua, pero **sus siluetas deben ser distintas**. Si dos se confunden a 46 px, cambia el ángulo o el encuadre de una. En `hipThrust` el apoyo en la roca y los pies en el suelo lo separan de `float`.

## 7. Reglas del dibujo

Las medidas van en el cuadro de 200 × 200 que ya usa `otter.dart`, con centro en (100, 100).

### Perspectiva

- Elige el ángulo que mejor explique el ejercicio. De frente, si es simétrico; en diagonal, si el implemento va hacia quien mira.
- En diagonal, todo usa **la misma dirección**: lo lejano arriba a la izquierda y lo cercano abajo a la derecha. En la banca son unos 22°.
- Lo cercano es más grande. En la banca, el disco lejano tiene radio 16 y el cercano, 23.
- Un disco visto en diagonal es una elipse con grosor; visto de frente a la nutria, es un rectángulo de canto.
- La extremidad lejana es más delgada y usa `_C.water`; la cercana, `_C.body`. Así se distinguen también en gris, cuando la medalla está bloqueada.
- Hombro, codo y muñeca siguen una línea posible. Los largos de los dos brazos coinciden, salvo por la perspectiva.

### Composición

- Cabeza, cuerpo e implemento quedan **dentro de un radio de 77**, con pompón y discos incluidos. Nada importante se corta con el borde. El piso y el agua sí llegan hasta el borde.
- Entre y = 160 e y = 194, al centro, algunas medallas llevan una placa de texto («10K»). Ahí solo va piso o agua.

### Fondo de rayos, igual en todas las medallas

- Son **26 rayos** parejos que alternan `_C.night` con un tono más claro, `4A6355`, que se agrega a `_C`. Es lo que ya usa la medalla 3D de pecho.
- Nacen de un punto **oculto detrás de la nutria**, para que no se vea dónde se juntan. En la banca es (100, 106).
- Cada pose define su punto una sola vez, en un mapa de `otter.dart`. El mismo valor va en `RAY_ORIGIN`, que usa el generador 3D.
- **No son parte de la pose.** En la app los pinta `_MedalPainter` antes de la escena; en 3D los agrega el generador. Si los dibujas dentro de `scene`, salen duplicados.
- En la medalla plana van sin línea entre rayos. Los filetes de oro que los separan son solo de la 3D.
- `Otter`, la nutria sin medalla, mantiene el fondo liso.
- En las poses con agua o piso, los rayos ocupan solo lo que queda por encima.
- Compón pensando en ellos: un hueco angosto entre los brazos o bajo un banco los corta en trozos y se ve desordenado. Tapa ese hueco con un trazo de `_C.night`, como bajo el banco de la v4.

### Detalle mínimo

- Contorno principal de 3; líneas internas de 1,8 o más.
- Ninguna zona de color de menos de 3 de ancho, ni huecos de menos de 4 entre dos contornos: en metal se vuelven manchas.
- Prefiere pocas piezas grandes a muchas chicas.

## 8. Contrato con el generador 3D

El generador **lee el código** de `otter.dart`: cada color pasa a ser esmalte, cada línea de tinta un filete de oro, y el orden de pintado es el orden de profundidad. Hoy solo logra leer `bench` e `hipThrust`; las otras diez fallan por lo que se corrige aquí.

1. Una rama propia por pose, `OtterPose.nombre => (`. Sin `||` entre poses.
2. Dentro de `scene`, solo llamadas en cascada `..pieza(…)`, **una por línea**. Sin `if`, variables, cálculos ni textos interpolados.
3. Argumentos literales: números, textos de trazos, listas de puntos, colores `_C.x`, `true`, `false` o `null`. Sin funciones anidadas: `run` usa `at(… draw:)` y hay que reemplazarlo, por ejemplo con un giro en `torso`.
4. Sin transparencias (`withValues`) ni degradados, tampoco dentro de las piezas: hoy `floor` es translúcido en Dart y sólido en Python. Si falta un tono, agrégalo a `_C` con el formato `static const nombre = Color(0xFFRRGGBB);`.
5. De atrás hacia adelante. Lo que va detrás se dibuja antes.
6. `head: () => p.head(…)` en una sola línea. La cabeza se pinta al final y no se recorta.
7. Las zonas de color son trazos cerrados con `Z`, sin cruzarse a sí mismos.
8. `_C.steel` y `_C.steelDark` se convierten en acero; úsalos solo para metal. La piedra lleva colores propios. La tinta como relleno (ojos, nariz) queda en esmalte negro; como línea, en oro.
9. Toda pieza de `_Pen` que use una pose existe con **el mismo nombre, argumentos y resultado** en la clase `Pen` de `otter_shapes.py`. Faltan al menos `bar`, `dumbbell`, `standing` y `waves`. Ya existen allá y faltan en Dart `disc` y el argumento `color` de `limb` y `paw`.
10. Al terminar, `FRAMING` no existe: el dibujo de la app es la única fuente.

## 9. Cómo trabajar

1. Investiga las 12 poses y escribe sus fichas.
2. Pasa la banca corregida a `otter.dart` y comprueba que se vea como la v4. Es tu patrón.
3. Dibuja el resto. Después de cada una, genera su imagen, **mírala** junto a las referencias y corrígela hasta cumplir el §10.
4. Haz una revisión final de las 12 juntas.
5. Entrega una sola vez, con la lámina completa. No pidas aprobación pose por pose ni presentes una que sepas que no cumple.

Para generar las láminas puedes usar una prueba temporal de Flutter que monte `MedalView` y guarde la imagen; bórrala al final.

Si dos soluciones cumplen, elige tú y explica por qué en la ficha. Pregunta a Diego solo si tendrías que salir del alcance.

## 10. Criterios de aceptación

**Por cada pose**

- [ ] Alguien que entrena nombra el ejercicio sin leer el título.
- [ ] Coincide con sus referencias en la posición de las articulaciones, el agarre y el apoyo.
- [ ] Cada brazo y cada pierna nacen de su articulación; lo lejano queda detrás.
- [ ] El implemento está completo y las manos lo rodean.
- [ ] Nada importante se sale del radio de 77 ni queda bajo la placa de texto.
- [ ] Se reconoce a 46 px, a 400 px y en gris (`locked: true`).
- [ ] Su ficha tiene los enlaces y las decisiones.

**Del conjunto**

- [ ] Las 12 medallas llevan el fondo de rayos, con el mismo origen en `otter.dart` y en `RAY_ORIGIN`, y nunca se ve el punto donde se juntan.
- [ ] Las 12 siluetas se distinguen entre sí y parecen del mismo personaje.
- [ ] `float` y `hipThrust` usan la piedra sin perder la técnica.
- [ ] `load_pose(nombre)` de `otter_shapes.py` lee las 12 sin errores y sin `FRAMING`, y el resultado coincide a simple vista con el dibujo de la app.
- [ ] `flutter analyze` y `flutter test` terminan sin errores nuevos.
- [ ] No quedan archivos temporales ni cambios fuera del §3.

**Entregables:** `otter.dart` (poses, piezas y fondo), `otter_shapes.py`, `RAY_ORIGIN`, `poses-nutria.md` y dos láminas en `app/docs/bocetos/`: `poses-nutria-despues.png` (a 400 px) y `poses-nutria-chicas.png` (a 46 px, en color y en gris).

Para ejecutar los scripts de Python, crea un entorno fuera del repositorio con `shapely numpy pillow fonttools brotli`.
