# Hoy, navegación, bienvenida e idiomas

> Escrito el 30-12-2026 con la etapa 2 de la app. Los requerimientos (R17, R24.7, R30.5, R32.2, R33 y RNF-25) están en el documento de especificación de mejoras. Este archivo dice dónde está cada cosa y qué reglas seguir al cambiarla.

## 1. Navegación

La app abre en **Hoy**. Abajo flota una barra con cinco módulos y, a su derecha, el botón **+**.

| Módulo | Secciones (arriba) |
|---|---|
| Hoy `/` | — |
| Nutrición `/diario` | Diario, Registrar `/registrar`, Alimentos `/alimentos`, Recetas `/recetas`, Objetivos `/objetivos` |
| Fuerza `/fuerza` | Entrenar, Historial, Ejercicios |
| Cardio `/cardio` | Grabar, Historial |
| Progreso `/progreso` | Cuerpo, Músculos, Logros, Fuerza, Carga, Calendario |

- **La barra** (`app/dock.dart`): al bajar por la pantalla se recoge en un botón con el ícono del módulo; al subir, al tocarlo o al llegar arriba, vuelve completa. Con «Reducir movimiento» cambia sin animación.
- **Lo que está en curso** (`app/live_pill.dart`): una sesión de fuerza o una ruta se ve sobre la barra en todos los módulos. Con la barra recogida queda en la misma fila.
- **El +** (`features/quick/quick_add.dart`): comida, agua (+250 y +500 ml), sesión de fuerza, cardio y peso. Registrar agua o abrir cualquier formulario toma dos toques desde cualquier pantalla.
- **Rutas:** la lista de módulos y secciones está en `app/modules.dart`. Las direcciones antiguas (`/carga`, `/actividad`, `/fuerza/progreso`) siguen funcionando: están en `movedRoutes`.
- La sesión de fuerza y la grabación de una ruta se abren a pantalla completa, sin barra.

## 2. Hoy

`features/today/` arma las tarjetas y `core/suggestions/today.dart` decide qué sugerir.

- **Tarjetas:** comida, cómo amaneciste, entrenamiento, músculos, retos en grupo (solo si hay uno en marcha), pasos, agua, racha y peso. Se eligen y se ordenan con el botón de ajustes de arriba (`customize_sheet.dart`); se guarda en el teléfono.
- **Entrenamiento:** una sola sugerencia con su razón; las demás quedan plegadas («Otras 2 opciones»).
- **Ritmo de la comida** (`core/nutrition/pace.dart`): reemplaza al puntaje de 0 a 100. Compara lo comido con lo que se suele llevar a esta hora y lo dice en palabras: «Vas al ritmo», «Vas un poco atrás», «Pasaste tu rango». El reparto del día sale de los últimos días de la persona y, si no hay, de uno habitual.
- **Mapa de músculos** (`ui/body_map.dart`, `core/strength/muscles.dart`): tres figuras a elección. Los dibujos están en `assets/data/body.json`, que se genera con `tool/body_map.py`; su crédito es obligatorio ([licencias.md](licencias.md)).

## 3. Bienvenida

Una cuenta nueva pasa por términos → cuestionario → figura → plan → primer registro. El cuestionario se puede dejar para después.

- **Términos** (`core/account/consent.dart`): se guarda en `users/{uid}.consent` la versión aceptada y la fecha. Si cambia `termsVersion`, se piden otra vez. Sin aceptarlos no se entra a la app.
- **Recordatorios:** los de comida y entrenamiento se ofrecen una vez, en una tarjeta de Hoy. Los horarios parten de lo que ya se registró.

## 4. Idiomas

La app está en español e inglés. Sigue el idioma del iPhone y se puede cambiar en **Ajustes › Idioma** sin reiniciarla.

| Qué | Dónde |
|---|---|
| Textos | `lib/l10n/<área>.dart`: una clase en español y otra en inglés con los mismos nombres |
| Uso en una pantalla | `l10n.strength.setCount(3)` |
| Idioma elegido | `app/language.dart` (`languageProvider`) |
| Números, fechas y separadores | `lib/l10n/format.dart` |
| Alimentos base en inglés | Campo `en` de cada alimento en `assets/data/foods.seed.json` |
| Ejercicios | En inglés se usa el nombre del catálogo; en español, `exercises_es.json` |
| Widgets, isla dinámica y pantalla bloqueada | `ios/Shared/es.lproj` y `en.lproj` (`Localizable.strings`), con `appText()` |
| Por qué se pide cada permiso | `ios/Runner/es.lproj` y `en.lproj` (`InfoPlist.strings`) |

**Para agregar un texto:** escribirlo en las dos clases del área y usarlo con `l10n`. Si falta en una, no compila. Las reglas:

1. Nada de frases en las pantallas: una prueba (`test/core/language_test.dart`) falla si encuentra una.
2. Un proveedor que arma frases (sugerencias, avisos, planes) debe observar `languageProvider`, para rehacerlas al cambiar de idioma.
3. Lo que escribió la persona no se traduce: rutinas, notas, alimentos propios y nombres de rutas quedan como están.
4. Los datos se guardan siempre igual. Los nombres de alimentos y ejercicios del catálogo se traducen al mostrarlos (`withSeedNames`, `withCatalogNames`), no al guardarlos.

**Entender los dos idiomas a la vez:** la lista de comida acepta «1 taza de arroz» y «2 cups of rice» sin importar el idioma de la app (`core/nutrition/rule_parser.dart`, `units.dart`). Lo mismo con el día de una sesión contada: «ayer», «last night», «3 days ago» (`core/ai/strength_import.dart`). El asistente responde en el idioma de la app (`core/ai/prompts.dart`).

## 5. Pruebas

| Archivo | Qué prueba |
|---|---|
| `test/app_today_test.dart` | Hoy, la barra, el +, la bienvenida y los recordatorios |
| `test/app_language_test.dart` | Recorre las pantallas completas en los dos idiomas: falla si en inglés queda algo en español o si un texto no cambia; cambia el idioma sin reiniciar |
| `test/text_scale_test.dart` | Con la letra normal, al 135 % y al 200 %, ninguna pantalla se desborda, corta un nombre o una cifra, ni parte una palabra, en los dos idiomas |
| `test/core/language_test.dart` | Catálogos completos, listas y días en los dos idiomas, nombres del catálogo |
| `test/core/pace_test.dart`, `test/core/today_test.dart` | El ritmo del día y la sugerencia de entrenamiento |
