# Retos privados en grupo

Retos entre personas que se conocen (R36, CU-48): una meta común, un código para entrar y un avance
que se actualiza solo. No hay perfiles, seguidores, muro ni puestos.

Código: `lib/core/groups/group_challenge.dart` (metas, cifras y códigos), `lib/app/group_providers.dart`,
`lib/features/groups/` y `firestore.rules`. Pruebas: `test/core/groups_test.dart`,
`test/app_groups_test.dart` y `scripts/reglas.test.mjs`.

> **Las reglas nuevas no están publicadas en el proyecto de Firebase.** Hasta publicarlas, con Firebase
> real la app responde «El servidor todavía no acepta retos». En modo demostración funciona completo.

## Qué se comparte

| Sale del teléfono | No sale |
|---|---|
| El nombre o apodo que la persona escribe para ese grupo | Peso, medidas y objetivo |
| Una cifra: sesiones, kilómetros, días anotados o semanas completas | Qué comió, qué levantó y cuándo |
| | Rutas, correo y nombre de la cuenta |

El teléfono calcula la cifra con lo que ya tiene y envía solo ese número (R36.4). Las reglas de la base
rechazan cualquier otro dato, así que un error de la app tampoco puede filtrar el resto.

Los términos de uso lo dicen desde la versión 1.1 (`core/account/consent.dart`), así que la app los pide otra vez
una sola vez. Además, la pantalla de entrar lo repite antes de aceptar.

Quien está en el grupo ve además un identificador de cuenta sin significado (el que asigna Firebase),
porque es el nombre del documento.

## Metas

| Meta | Qué cuenta |
|---|---|
| Sesiones | Cada sesión de fuerza y cada actividad de cardio. |
| Kilómetros | Los de todo el cardio, con un decimal. |
| Días anotados | Días con alguna comida, sin decir cuál ni cuánta. |
| Semanas completas | Semanas en que la persona cumplió su propio plan. Sin plan, las de tres días entrenados. |

Ninguna depende del cuerpo ni premia comer menos (R36.2, RNF-24). «Semanas completas» es la más pareja
entre personas distintas: cada una se mide con su plan.

La meta puede ser de **todo el grupo** (se suma) o **de cada persona** (el grupo cumple cuando llegan todas).
Con la meta en común no se dibuja una barra por persona: se ve la cifra, no quién puso más. La lista
muestra primero a quien mira y después a las demás por nombre, nunca por cifra.

La app propone una cantidad según la duración: tres sesiones, 10 km, cinco días o una semana completa
por persona y semana, y supone tres personas si la meta es común. Son criterios propios y se cambian al
crear el reto. Después la meta no se puede cambiar: nadie acepta una y se encuentra con otra.

## El código

Ocho símbolos al azar de un alfabeto de 31, sin I, L, O, 0 ni 1, que se confunden al dictarlos. Son unos
853 mil millones de combinaciones, y la base solo responde a un código exacto: no se pueden listar ni
buscar retos. Se puede escribir con o sin guion, o pegar la invitación completa.

Con el código se ve la invitación (nombre, meta y fechas), pero no quiénes están: eso se ve recién al
entrar.

## Datos y permisos

```
challenges/{código}                name, metric, target, from, to, owner, together
challenges/{código}/members/{uid}  name, value
users/{uid}/settings/groups        en qué retos está, silenciados y celebrados (solo suyo)
```

| Acción | Quién puede |
|---|---|
| Ver la invitación | Cualquier persona con sesión y el código exacto |
| Listar o buscar retos | Nadie |
| Ver nombres y cifras | Solo quienes están en el reto |
| Escribir una cifra | Cada persona, solo la suya: un nombre y un número desde 0 |
| Cambiar la meta | Nadie |
| Pasar el reto a otra persona | Quien está a cargo, y solo a alguien del grupo |
| Quitar a alguien o terminarlo para todos | Quien está a cargo |
| Salir | Cada persona, cuando quiera |

`npm run test:rules` comprueba esta tabla contra el emulador de Firestore de este computador (63 casos).
No toca el proyecto real.

## Cómo se mantiene la cifra

- Se recalcula cada vez que cambian los registros, con la app en cualquier pantalla, y se envía solo si es
  distinta de la que ve el grupo. Borrar una sesión también la descuenta.
- Sin señal queda pendiente en el teléfono y sale al volver la conexión. Crear un reto o entrar a uno sí
  pide conexión, para no dejar a alguien esperando en un grupo que no existe.
- Después del último día se sigue corrigiendo dos días más, por lo que se anota tarde.
- Si la base rechaza una cifra, la app no insiste con la misma.

## Salir y borrar

- Al salir se borran el nombre y la cifra. Si la persona estaba a cargo, el reto pasa a otra del grupo; si
  era la última, se borra entero.
- Un mes después de terminar, la app de cada persona borra lo suyo la próxima vez que se abre.
- Quien fue quitado puede volver si guarda el código. Para impedirlo hay que terminar el reto y crear otro.

## Avisos

La tarde antes de que termine un reto sin cumplir (18:00) hay un aviso. «Silenciar avisos» lo apaga para
ese reto y lo saca de «Hoy»; el interruptor de Notificaciones los apaga todos. Silenciar no es salir: la
cifra se sigue compartiendo.

Al cumplir la meta, «Hoy» lo celebra hasta que la persona lo ve, o hasta una semana después del final.

## Límites que conviene conocer

- La cifra es de confianza: la calcula el teléfono de cada persona y la base no puede comprobarla. Es
  suficiente entre gente que se conoce y no serviría para un reto con premios.
- Hasta cinco retos a la vez por persona, porque cada uno mantiene dos consultas abiertas. No hay un tope
  de personas por reto en las reglas.
- Los avisos salen del propio teléfono. Que otra persona cumplió su parte se ve al abrir la app: avisarlo
  con la app cerrada necesita un servidor, que está fuera de este alcance.
- Falta conectar «Eliminar mi cuenta» con los retos cuando esa pantalla deje de ser de demostración.
