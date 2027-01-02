# Registro experto: fuerza, comida, cuerpo y cardio

> Estado al 30-12-2026. Etapa 4 de la especificación (R22 a R26). Reúne las reglas nuevas del registro: cómo se anota, qué se calcula y de dónde salen los números. Todo es Dart puro en `lib/core/`, sin internet ni IA.

## 1. Fuerza

### 1.1 Cómo se anota cada ejercicio (`core/strength/log_mode.dart`)

| Modo | Se escribe | Cuenta para el volumen |
|---|---|---|
| Peso | kg o lb y repeticiones | kg × repeticiones; con dos mancuernas, las dos |
| Placas | número de placa y repeticiones | No: el número de la placa no es un peso |
| Peso corporal | repeticiones (y lastre) | La parte del cuerpo que se mueve, más el lastre |
| Asistido | kg de ayuda y repeticiones | La parte del cuerpo menos la ayuda |
| Tiempo y distancia | segundos o metros (y peso, si lleva) | No |

- **Modo de partida:** sale del catálogo (la plancha se anota en segundos, el paseo del granjero en metros). Cambiarlo queda guardado para ese ejercicio (`settings/exercises`).
- **Mancuernas:** se escribe el peso de una y el volumen cuenta las dos. Quien prefiere escribir la suma lo cambia en Ajustes. Los ejercicios a una mano no se duplican.
- **Parte del cuerpo:** dominadas y fondos mueven todo el cuerpo. En las flexiones, 64 % en la normal, 70 % con los pies en alto y 55 % con las manos en alto ([Wurm et al.](https://ojs.ub.uni-konstanz.de/cpa/article/view/4457)). Se guarda con el peso de ese día, así una sesión antigua no cambia al subir o bajar de peso. El resto de los ejercicios sin peso cuenta series, pero no kilos.
- **Repeticiones en reserva:** «¿Cuántas más podías hacer?» (0, 1, 2, 3 o «4 o más»). Equivale a la escala de esfuerzo: 2 en reserva es un 8. La gente las estima con cerca de una repetición de error, mejor cerca del fallo ([Halperin et al., 2022](https://pubmed.ncbi.nlm.nih.gov/34542869/)); por eso es opcional.

### 1.2 Gimnasios (`core/strength/gyms.dart`)

Cada gimnasio guarda la unidad de sus discos, sus barras, los discos que tiene y en qué viene marcada cada máquina (kg, lb o solo placas). La unidad de un ejercicio se decide así: lo que dice la máquina → la del gimnasio, si es peso libre → la de la rutina → la de la última vez → la del gimnasio → la preferida. La calculadora de discos usa los discos del gimnasio elegido.

### 1.3 Antes, durante y después

- **Vista previa:** muestra la última vez y cuánto dura. Cuenta series de trabajo, como el resto de la app: el calentamiento se nombra aparte, y al sumar o quitar series no se toca. Con dos o más sesiones de esa rutina usa la mediana de las últimas cinco; si no, suma 40 s por serie, los descansos y 90 s por cambio de ejercicio. Siempre redondea a 5 minutos.
- **Alternativas:** ejercicios con el mismo músculo principal, ordenados por músculos secundarios, equipo y si ya se hicieron. Se puede pedir solo los que permite el equipo disponible.
- **Superseries, notas, deshacer:** las superseries se marcan entre ejercicios seguidos y el descanso corre al terminar la vuelta. Quitar una serie o un ejercicio se puede deshacer.
- **Al terminar:** una hoja junta duración, esfuerzo y nota, y dice qué cambió respecto de la rutina (ejercicios, series, orden) para decidir si se actualiza.
- **Corregir:** cualquier sesión guardada se edita con la misma tabla. Antes de guardar o borrar se avisa qué marcas o rangos se perderían (`lostMarks`).
- **Buscar en el historial:** por nombre, ejercicio, nota, parte del cuerpo y fechas.

### 1.4 Importar (`core/strength/import_csv.dart`)

Lee archivos CSV de Hevy, de Strong y de NutriApp. Las columnas se reconocen por varios nombres y el separador se deduce del encabezado. Antes de guardar se revisa qué ejercicio del catálogo corresponde a cada nombre; una sesión con la misma hora de inicio (±2 min) no se repite.

> Los formatos se tomaron de ejemplos y documentos publicados ([Hevy](https://help.hevyapp.com/hc/en-us/articles/38001424401943), [Strong](https://repstack.pages.dev/tools/strong-csv-template/)). **Falta probarlo con un archivo real** exportado de esas apps.

## 2. Comida

- **Buscar (`core/nutrition/food_search.dart`):** una sola lista con recientes, favoritos, comidas guardadas, recetas, alimentos propios y productos. Entiende cantidades («arroz 150g», «huevos x3»), la última palabra puede ir a medias y perdona un error de tipeo en palabras largas. Con dos o más alimentos ofrece leerlo como lista.
- **Cantidades (`amounts.dart`):** en gramos, mililitros, porciones del alimento o porciones de la receta. Parte con la última cantidad usada.
- **Corregir:** cada registro cambia de cantidad, comida, hora o día sin volver a buscarlo. Lo que ya no está en el catálogo se ajusta en proporción a sus gramos.
- **Comidas guardadas y repetidas (`meals.dart`):** una comida se guarda con nombre y se anota con un toque. Dos comidas se consideran la misma si comparten al menos 75 % de sus alimentos.
- **Ideas para lo que falta:** propone hasta tres comidas (guardadas, repetidas o recetas) que caben en lo que queda del día. La mitad del puntaje es acercarse a las calorías que tocan en esa comida y la otra mitad, cubrir el nutriente más atrasado. Nunca pide más de 40 % de las calorías del día en una sola comida, y con menos de 150 kcal por comer no propone nada.
- **Solo calorías:** para anotar algo rápido cuando no se conoce el alimento.
- **Agua:** hasta cuatro botones propios (parte con 250 y 500 ml).
- **Productos:** la búsqueda por nombre consulta Open Food Facts solo cuando la persona la pide, por sus [límites de uso](https://openfoodfacts.github.io/openfoodfacts-server/api/).

## 3. Cuerpo

- **Tendencia del peso (`core/body/trend.dart`):** promedio móvil exponencial con 10 % por día, el de [The Hacker's Diet](https://fourmilab.ch/hackdiet/www/subsection1_4_1_0_8.html). Los primeros siete días se promedian para que un primer peso raro no tuerza la línea.
- **Revisión semanal (`weekly_review.dart`):** resume la semana anterior y propone cambiar las metas solo si el gasto se midió con los registros propios.
  - Hacen falta 14 días de comida y 3 pesos separados por 14 días, dentro de las últimas 4 semanas. Si falta algo, lo dice.
  - Cambia como mucho 150 kcal por semana; con menos de 50 kcal de diferencia, no toca nada.
  - Avisa si se baja más de 1 % del peso por semana ([Helms et al., 2014](https://pmc.ncbi.nlm.nih.gov/articles/PMC4033492)).
- **Piso seguro:** ninguna meta sugerida baja del gasto en reposo ni, si no se conoce, de 1.200 kcal. Un gasto medido por debajo del reposo se descarta, porque indica días a medio registrar.
- **Medidas:** siete perímetros; brazos, muslos y pantorrillas, por lado.
- **Fotos:** frente, lado y espalda. La cámara muestra una silueta y la foto anterior encima, y se compara siempre la misma pose. Quedan solo en el teléfono.
- **Privacidad:** se pueden ocultar las calorías, el peso o los dos, en toda la app y en el widget. Fotos y medidas se pueden proteger con Face ID.

## 4. Cardio

- **Pausa automática (`core/cardio/motion.dart`):** se detiene tras 8 s quieto en running y ciclismo y 45 s en trekking, donde viene apagada. El tiempo quieto se descuenta desde que empezó. Quedarse sin señal no es estar detenido: en un túnel la grabación sigue. Una pausa puesta a mano no se quita sola.
- **Vueltas:** a mano o por distancia; en los intervalos, una por paso.
- **Metas (`route_plan.dart`):** distancia, tiempo, ritmo (velocidad en bici) o intervalos con calentamiento, esfuerzo, descanso y vuelta a la calma.
- **Voz (`coach.dart`):** dice cómo va cada cierta distancia o tiempo, el cambio de paso y la meta cumplida. Baja la música mientras habla. Viene apagada.
- **Bloqueo:** se desbloquea manteniendo apretado 1,2 s, para que la lluvia o el bolsillo no pausen la ruta.
- **Mejores marcas (`efforts.dart`):** el tramo más rápido de 1, 5, 10, 21 y 42 km dentro de cualquier ruta. Es tiempo de reloj, con pausas incluidas, y se descartan velocidades imposibles.
- **Sin GPS (`manualActivity`):** trotadora, elíptica, natación, fútbol y otros. Cuenta para la carga, la racha y la meta del día. Los gastos (MET) son del [compendio de 2024](https://pubmed.ncbi.nlm.nih.gov/38242596/), moderado o vigoroso según el esfuerzo que se indique. El pádel no figura ahí: usa el de paleta y ráquetbol.
- **Tendencias (`trends.dart`):** distancia, tiempo o desnivel por semana o mes, con filtro por disciplina. La frase compara las últimas cuatro semanas completas con las cuatro anteriores.
- **Ruta en color:** cinco tonos de un mismo azul según ritmo o altura, comprobados contra el fondo del mapa.
- **Fotos de la ruta:** se guardan en el teléfono, en su punto del recorrido, y se borran con la ruta.
- **Zapatillas y bicis:** suman kilómetros y avisan al pasar el límite que ponga la persona. La app no propone un límite: no encontré uno con respaldo suficiente.

**Quedó fuera:** Apple Salud y archivos `.fit` (R26.7), hasta tener un reloj con qué probarlos.

## 5. Código nativo

| Archivo | Qué hace |
|---|---|
| `ios/Runner/DevicePlugin.swift` | Elegir un archivo, Face ID o código, voz y cámara (`nutriapp/device`) |
| `ios/Runner/PoseCamera.swift` | Cámara con silueta y foto anterior |

`Info.plist` suma `NSFaceIDUsageDescription` y el modo de fondo `audio`, que deja hablar con la pantalla apagada.

## 6. Datos

Todo en `users/{uid}/settings/`: `exercises` (modos y mancuernas), `gyms`, `meals` (comidas guardadas y aguas), `review` (respuesta a la revisión) y `gear` (zapatillas y bicis). Las reglas de Firestore no cambian. En el teléfono quedan las fotos, la voz, la pausa automática y la última meta.

## 7. Pruebas

| Área | Lógica | App completa |
|---|---|---|
| Fuerza | `strength_log_test.dart` (45) | `app_log_test.dart` (14) |
| Comida | `meals_test.dart` (21) | `app_food_test.dart` (15) |
| Cuerpo | `body_tracking_test.dart` (18) | `app_body_test.dart` (6) |
| Cardio | `cardio_plus_test.dart` (48) | `app_route_test.dart` (17) |

**Falta comprobar en un iPhone real:** la pausa automática con el GPS de la calle, la voz sobre la música y con la pantalla apagada, Face ID, la cámara y la batería de una hora de grabación (meta: menos de 10 %).
