# Las 12 poses de la nutria

Fichas de los dibujos de `OtterPose` en [otter.dart](../mobile/lib/ui/otter.dart). Cumplen lo pedido en [rediseno-dibujos-medallas.md](rediseno-dibujos-medallas.md). Las imágenes enlazadas se miraron una por una el 01-01-2027 y solo sirvieron como referencia de postura: no se calcaron ni se copiaron al repositorio.

Láminas: [antes](bocetos/poses-nutria-antes.png), [después](bocetos/poses-nutria-despues.png) y [a 46 px, en color y en gris](bocetos/poses-nutria-chicas.png).

## Proporciones del cuerpo

Al ver la primera versión, Diego notó que los brazos largos hacían que la nutria pareciera un mono. El cuerpo se rehízo mirando nutrias erguidas: [Lutra lutra de pie](https://commons.wikimedia.org/wiki/File:Lutra.lutra.standing.1.jpg), [nutria en Francia](https://commons.wikimedia.org/wiki/File:Otter-in-France.jpg), [Terra Natura, Murcia](https://commons.wikimedia.org/wiki/File:Nutria_Terra_Natura_Murcia.jpg) y [Bolder Otter](https://commons.wikimedia.org/wiki/File:Bolder_Otter_-_geograph.org.uk_-_3107151.jpg).

| Parte | Cómo es en las fotos | Cómo se dibuja |
|---|---|---|
| Cuello | Casi tan ancho como la cabeza | El tronco entra detrás de la cabeza, sin hombros marcados |
| Tronco | Columna larga que se ensancha hacia la cadera | `torso`, con forma de pera alargada |
| Brazos | Cerca de un tercio del tronco; nacen del pecho | Cortos y gruesos. Si se puede, se pintan detrás del tronco |
| Patas traseras | Casi no se ven; pies anchos y palmeados | Muslo corto, `foot` en el piso y `flipper` en el agua |
| Cola | Gruesa en la base, se afina | `tail`, una sola pieza |

La cara, el gorro, los colores y el trazo no cambiaron. Dos ejercicios obligan a estirar el brazo más que en una nutria real: el press y el peso muerto. Ahí se dejó el largo mínimo que respeta la técnica.

## Reglas comunes

- Diagonal: lo lejano arriba a la izquierda y lo cercano abajo a la derecha, a unos 22°. La usan la banca y el peso muerto.
- Lo lejano va más delgado y en `_C.water`.
- Los rayos nacen de `_rayOrigin`, igual que `RAY_ORIGIN` en el generador 3D.
- Cabeza, cuerpo e implemento quedan dentro del radio de 77. Solo llegan al borde el piso, el agua, la nieve, el tronco del árbol y la roca de la orilla.

## Fuerza

### `bench` · press de banca

- **Referencias:** [Liftosaur](https://www.liftosaur.com/exercises/barbell-bench-press) (diagonal, abajo y arriba), [Larkov 15](https://commons.wikimedia.org/wiki/File:Bench_press_-_panoramio_-_Stanislav_Larkov_(15).jpg) (de lado: antebrazo vertical y mano cerrada) y [Bagram 375](https://commons.wikimedia.org/wiki/File:Bagram_sweats_to_celebrate_National_Guard_birthday_121213-A-GH622-375.jpg) (diagonal, brazos extendidos).
- **Fase y cámara:** arriba, con los brazos extendidos; diagonal de 22°. Es la composición de la v4.
- **Articulaciones:** hombros sobre el banco, codos casi extendidos, muñecas bajo la barra, rodilla doblada y pie plano.
- **Agarre y orden:** disco lejano, barra, brazo lejano, cuerpo, brazo cercano y disco cercano. Las dos manos rodean la barra entre los discos.
- **Cambios frente a la v4:** brazos más cortos, y por eso la barra baja unos 14 puntos. Además, el disco lejano se cortaba con el borde y ahora cabe entero. Los discos conservan sus radios de 16 y 23.
- **Nutria:** ninguna.

### `pullUp` · dominada

- **Referencias:** [posición alta, de frente](https://commons.wikimedia.org/wiki/File:Girl_doing_pull_up_top_position.jpg), [Horní pozice shybu](https://commons.wikimedia.org/wiki/File:Horn%C3%AD_pozice_shybu.jpg) (casi de lado, cuerpo colgando), [desde atrás](https://commons.wikimedia.org/wiki/File:Pull-ups_exercise_from_back.jpg) y [Liftosaur](https://www.liftosaur.com/exercises/bodyweight-pull-up).
- **Fase y cámara:** arriba, de frente. El mentón sobre la barra es lo que distingue la dominada.
- **Articulaciones:** codos abajo y junto al cuerpo, antebrazos verticales, cadera extendida y pies en el aire.
- **Agarre y orden:** brazos, tronco, rama y manos. La rama pasa delante del cuello y las manos se cierran por encima, más abiertas que los hombros.
- **Decisión:** la barra es una rama firme que nace de un árbol, así queda claro de dónde cuelga.
- **Nutria:** ninguna; es ambiente.

### `press` · press militar

- **Referencias:** [Stronglifts](https://stronglifts.com/overhead-press/) (de lado, tres fases), [Watch me lift](https://commons.wikimedia.org/wiki/File:Watch_me_lift_(5048014).jpg) (de frente), [Battle of the Rail](https://commons.wikimedia.org/wiki/File:Battle_of_the_Rail-_41st_Field_Artillery_Brigade_(8301035).jpg) (diagonal) y [Liftosaur](https://www.liftosaur.com/exercises/barbell-overhead-press).
- **Fase y cámara:** bloqueo arriba, de frente.
- **Articulaciones:** muñecas sobre los codos, hombros encogidos junto a las orejas y pies al ancho de la cadera.
- **Agarre y orden:** barra, brazos, tronco y manos. La barra pasa completa por encima del gorro; ya no parece un press tras nuca.
- **Decisión:** la cabeza va a escala 0,74, la menor de todas, para que quepan la barra y los discos. Lleva un disco por lado: con dos, las manos los tapaban.
- **Nutria:** ninguna.

### `curl` · curl de bíceps

- **Referencias:** [Everkinetic, abajo](https://commons.wikimedia.org/wiki/File:Biceps_curl_with_dumbbell_1.svg) y [arriba](https://commons.wikimedia.org/wiki/File:Biceps_curl_with_dumbbell_2.svg), [junto al mancuernero](https://commons.wikimedia.org/wiki/File:Woman_standing_in_front_of_a_dumbbell_rack_doing_bicep_curls.jpg) (casi de lado, codo a 90°) y [Liftosaur](https://www.liftosaur.com/exercises/dumbbell-bicep-curl).
- **Fase y cámara:** curl alternado, de frente: un brazo arriba y el otro a medio camino.
- **Articulaciones:** los dos codos salen pegados al tronco y solo se mueven los antebrazos.
- **Agarre y orden:** brazos, tronco, mancuernas y manos. Cada mano va en el centro del mango, que asoma a ambos lados.
- **Nutria:** ninguna.

### `squat` · sentadilla

- **Referencias:** [Stronglifts](https://stronglifts.com/squat/) (de lado, cadera bajo la rodilla), [Ndem](https://commons.wikimedia.org/wiki/File:1st_Lt._Nsikakabasi_Ndem_barbell_squats.jpg) (de frente, manos junto a los hombros), [Squats.svg](https://commons.wikimedia.org/wiki/File:Squats.svg) (diagonal) y [Liftosaur](https://www.liftosaur.com/exercises/barbell-squat).
- **Fase y cámara:** abajo, de frente.
- **Articulaciones:** cadera un poco más baja que las rodillas, rodillas sobre los pies, plantas completas y antebrazos verticales.
- **Agarre y orden:** barra, brazos, tronco, piernas y manos. La barra pasa por detrás del cuello y los discos quedan libres.
- **Nutria:** la cola asoma a un lado como contrapeso visual.

### `hipThrust` · empuje de cadera

- **Referencias:** [PureGym](https://www.puregym.com/exercises/glutes/hip-thrusts/barbell-hip-thrust/) (de lado, con barra y las dos manos sujetándola), [Bret Contreras](https://bretcontreras.com/10-steps-to-the-perfect-hip-thrust/) (diagonal, arriba) y [Liftosaur](https://www.liftosaur.com/exercises/barbell-hip-thrust).
- **Fase y cámara:** arriba, de lado, con la pierna y el brazo lejanos asomando.
- **Articulaciones:** espalda alta en la roca, tronco y muslos en línea, rodillas cerca de 90° y pies planos.
- **Agarre y orden:** pierna lejana, roca, brazo lejano, piedra, mano lejana, cuerpo, pierna y brazo cercanos. La piedra va sobre la cadera, con una mano arriba y otra al frente.
- **Decisión:** el hueco bajo el cuerpo va en `_C.night` para que los rayos no queden cortados.
- **Nutria:** idea de Diego. Apoya la piedra en el cuerpo, como al [abrir mariscos](https://en.wikipedia.org/wiki/Tool_use_by_sea_otters). Fotos: [golpeando una concha](https://commons.wikimedia.org/wiki/File:Sea_Otteruses_a_rock_to_brake_a_shell_open.jpg) y [con la piedra encima](https://commons.wikimedia.org/wiki/File:Sea_Otteruses_a_rock_to_break_a_shell_open_2.jpg).

### `float` · core

- **Referencias:** [Liftosaur](https://www.liftosaur.com/exercises/bodyweight-hollow-body-hold) (de lado), [Coach](https://www.coachweb.com/core-exercises/8345/hollow-body-hold) (diagonal) y [Peloton](https://www.onepeloton.com/blog/hollow-hold) (diagonal).
- **Fase y cámara:** *hollow hold* sostenido, de lado: hombros y piernas arriba, con apoyo en la zona lumbar.
- **Articulaciones:** cadera flexionada, rodillas extendidas y pies más altos que el abdomen. El cuerpo forma una V abierta.
- **Agarre y orden:** pierna y brazo lejanos, cuerpo, pierna cercana, piedra, manos y agua.
- **Decisión:** en el ejercicio los brazos suelen ir sobre la cabeza; aquí sostienen la piedra en el abdomen. La tensión se mantiene, porque hombros y piernas siguen en el aire.
- **Nutria:** idea de Diego. Flota de espaldas con su piedra; mismas fotos que `hipThrust`. Las patas siguen a [esta nutria en Piedras Blancas](https://commons.wikimedia.org/wiki/File:Sea_Otter_at_Piedras_Blancas.jpeg).

### `deadlift` · peso muerto

- **Referencias:** [Deadlift Barbell](https://commons.wikimedia.org/wiki/File:Deadlift_Barbell.JPG) (diagonal), [fase 2](https://commons.wikimedia.org/wiki/File:Deadlift-phase_2.JPG) (casi de frente), [desde atrás y de lado](https://commons.wikimedia.org/wiki/File:Fit_young_man_doing_deadlift_exercise_in_gym.jpg) y [Liftosaur](https://www.liftosaur.com/exercises/barbell-deadlift).
- **Fase y cámara:** mitad del recorrido, en diagonal. El final se confunde con estar de pie con una barra.
- **Articulaciones:** brazos rectos desde los hombros, espalda neutra, cadera atrás y rodillas algo dobladas.
- **Agarre y orden:** disco lejano, piernas, cuerpo, barra, brazos, manos y disco cercano. La barra va pegada a las piernas.
- **Nutria:** ninguna; la cola sale hacia atrás y refuerza la bisagra de cadera.

## Cardio y otras

### `run` · correr

- **Referencias:** [Sports2](https://commons.wikimedia.org/wiki/File:Sports2.jpg) (de lado), [East River Park](https://commons.wikimedia.org/wiki/File:Man_runs_at_East_River_Park,_December_2021.jpg) (de lado) y [maratón de Oklahoma City](https://commons.wikimedia.org/wiki/File:Oklahoma_City_Memorial_Marathon_DVIDS273135.jpg) (de frente). Los codos a 90° y la leve inclinación coinciden en los [resultados sobre técnica](https://www.hss.edu/health-library/move-better/proper-running-form) consultados.
- **Fase y cámara:** zancada, de lado, hacia la derecha.
- **Articulaciones:** brazo lejano y pierna cercana adelante; brazo cercano y pierna lejana atrás. Codos cerca de 90° y tronco inclinado 15°.
- **Orden:** nieve, cola, pierna y brazo lejanos, tronco, pierna y brazo cercanos.
- **Decisión:** se quitaron las líneas de velocidad: los rayos ya dan movimiento.
- **Nutria:** la de río alterna [trote y deslizamientos en la nieve](https://mdc.mo.gov/discover-nature/field-guide/north-american-river-otter). Fotos: [corriendo en la nieve](https://commons.wikimedia.org/wiki/File:Otter-running-snow-playing_-_West_Virginia_-_ForestWander.jpg) y [de pie en la nieve](https://commons.wikimedia.org/wiki/File:North_American_river_otter_standing_in_snow_-_DPLA_-_279e9391ac12362ebfd5991dc0d98838.jpg). Corre en dos patas porque la medalla es de una carrera.

### `cheer` · celebrar

- **Referencias:** [Neil Fuller](https://commons.wikimedia.org/wiki/File:261000_-_Athletics_track_4x100m_T46_Neil_Fuller_celebrates_gold_-_3b_-_2000_Sydney_race_photo.jpg) (puños arriba), [Mike Perham](https://commons.wikimedia.org/wiki/File:Mike_Perham_victory.jpg) (brazos en V) y [John Nunn](https://commons.wikimedia.org/wiki/File:John_Nunn_wins_50K.jpg) (llegada a la meta).
- **Fase y cámara:** brazos en V, de frente.
- **Articulaciones:** cada brazo sale de su lado del tronco; pies juntos en el piso.
- **Decisión:** lleva una medalla al cuello. Dice «victoria» sin líneas sueltas, que antes se cortaban con el borde.
- **Nutria:** ninguna; se para erguida, como en las fotos de proporciones.

### `eat` · comer

- **Referencias y nutria:** [golpea una concha](https://commons.wikimedia.org/wiki/File:Sea_Otteruses_a_rock_to_brake_a_shell_open.jpg) (de frente, piedra en el pecho), [con un erizo](https://commons.wikimedia.org/wiki/File:Sea_otter_with_sea_urchin.jpg) y [comiendo almejas](https://commons.wikimedia.org/wiki/File:Pea_crab_is_riding_on_female_sea_otter.JPG). La conducta está en [Tool use by sea otters](https://en.wikipedia.org/wiki/Tool_use_by_sea_otters).
- **Fase y cámara:** antes de golpear. Está de espaldas en el agua y se mira desde los pies.
- **Articulaciones:** codos doblados a los lados, una mano en cada borde de la almeja y patas traseras hacia quien mira.
- **Orden:** brazos, tronco, piedra, almeja, manos, agua y patas.
- **Decisión:** se eligió esta vista para que no se confunda con `float` ni `sleep`.

### `sleep` · dormir

- **Referencias y nutria:** [envuelta en algas](https://commons.wikimedia.org/wiki/File:497501486_dc0ca684d8_o.jpg), [durmiendo entre algas](https://commons.wikimedia.org/wiki/File:Sea_Otter_Sleeping_-_Flickr_-_GregTheBusker.jpg) y [dormida, manos en la cara](https://commons.wikimedia.org/wiki/File:Enhydra_lutris_asleep_2.jpg). La conducta la describe [IFAW](https://www.ifaw.org/international/animals/sea-otters): se envuelven en algas para no irse a la deriva.
- **Fase y cámara:** descanso, de lado, con la cabeza a la derecha.
- **Articulaciones:** cuerpo bajo y suelto, patas apenas fuera del agua y una mano bajo la cara.
- **Orden:** patas, cuerpo, algas, brazo, agua, algas flotando y las zetas.
- **Decisión:** va al revés que `float` y casi plana. Con las algas y las zetas, no se confunden a 46 px.

## Lo que usa el generador 3D

`load_pose` lee las 12 poses y `FRAMING` ya no existe.

- **Piezas nuevas o cambiadas,** iguales en `_Pen` y `Pen`: `limb`, `paw`, `foot`, `flipper`, `tail`, `torso`, `disc`, `bar`, `dumbbell`, `platform` y `waves`.
- **Piezas que se fueron:** `plate`, `floor` y `standing`.
- **Colores nuevos:** `ray`, `stone`, `stoneDark`, `kelp`, `snow` y `gold`. Van como esmalte; el acero sigue siendo solo `steel` y `steelDark`.
