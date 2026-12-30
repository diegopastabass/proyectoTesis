# Licencias de lo que usa NutriApp

Registro de los datos, dibujos y código de otras personas que trae la app, con su versión, su licencia y lo que pide a cambio (RNF-28). Quien usa la app ve un resumen en **Ajustes › Créditos y licencias** (`mobile/lib/features/settings/credits_page.dart`).

Antes de agregar algo de otra persona: anotarlo aquí, revisar que su licencia permita usarlo en una app publicada y, si pide dar crédito, sumarlo a esa página en los dos idiomas.

## Datos e imágenes

| Qué es | Dónde está | Autor y versión | Licencia | Qué pide | Cómo se cumple |
|---|---|---|---|---|---|
| Figuras del cuerpo (mapa de músculos) | `mobile/assets/data/body.json` | Dibujos de [Ryan Graves](https://www.figma.com/community/file/1320468164820924031), simplificados en [muscle_mapper](https://pub.dev/packages/muscle_mapper) 2.0.0 y convertidos por `mobile/tool/body_map.py` | CC BY 4.0 | Nombrar al autor, enlazar la licencia y decir que se modificaron | Créditos: nombre, enlaces y «modificadas» |
| Catálogo de ejercicios (739) y sus fotos | `mobile/assets/data/exercises.json`; las fotos se descargan al verlas | [free-exercise-db](https://github.com/yuhonas/free-exercise-db), versión `f00c92c` | Dominio público (Unlicense) | Nada | Se nombra igual en Créditos |
| Nombres de ejercicios en español | `mobile/assets/data/exercises_es.json` | Propio | — | — | — |
| Alimentos base (76) | `mobile/assets/data/foods.seed.json` | Valores aproximados de [FoodData Central](https://fdc.nal.usda.gov) (USDA) y de etiquetas; nombres en español e inglés propios | Dominio público (CC0) | Citar la fuente, sin obligación | Se nombra en Créditos |
| Productos por código de barras | Se consultan en línea y se guardan con `source.type = "OFF"` | [Open Food Facts](https://world.openfoodfacts.org) | ODbL 1.0 | Nombrar la fuente y compartir igual la base de datos que derive de ella | Créditos, y el origen queda guardado en cada alimento |
| Mapa de las rutas | Se descarga al mostrar un mapa | [OpenStreetMap](https://www.openstreetmap.org/copyright) y sus colaboradores | ODbL 1.0 | Mostrar «© OpenStreetMap» en el mapa | En la esquina de cada mapa y en Créditos |
| Logo de la nutria | `mobile/assets/branding/logo.png` | Propio | — | — | — |

**Por hacer antes de publicar la app:** las teselas de OpenStreetMap no admiten el uso intensivo desde una app distribuida. En la etapa 4 se cambian por Stadia Maps, con OpenFreeMap de respaldo, y hay que sumar sus créditos aquí y en la app.

## Código

La lista completa, con el texto de cada licencia, la arma Flutter y se abre desde **Créditos y licencias › Programas › Ver sus licencias**. Aquí va lo que la app pide directamente; las versiones exactas están en `mobile/pubspec.lock`.

| Paquete | Versión | Licencia | Para qué se usa |
|---|---|---|---|
| Flutter y Dart | 3.47.8 y 3.13.7 | BSD de 3 cláusulas | Base de la app |
| `flutter_riverpod` | 3.4.3 | MIT | Estado |
| `go_router` | 18.1.1 | BSD de 3 cláusulas | Navegación |
| `firebase_core` | 5.1.0 | BSD de 3 cláusulas | Conexión con Firebase |
| `firebase_auth` | 7.0.1 | BSD de 3 cláusulas | Cuentas |
| `cloud_firestore` | 7.1.0 | BSD de 3 cláusulas | Datos en la nube |
| `shared_preferences` | 2.5.6 | BSD de 3 cláusulas | Preferencias en el teléfono |
| `path_provider` | 2.1.6 | BSD de 3 cláusulas | Carpetas de la app |
| `http` | 1.6.0 | BSD de 3 cláusulas | Gemini y Open Food Facts |
| `url_launcher` | 6.3.3 | BSD de 3 cláusulas | Abrir enlaces |
| `mobile_scanner` | 7.4.2 | BSD de 3 cláusulas | Códigos de barras |
| `image_picker` | 1.2.4 | Apache 2.0 | Fotos |
| `share_plus` | 13.3.1 | BSD de 3 cláusulas | Compartir |
| `health` | 13.3.2 | MIT | Pasos de Apple Salud |
| `geolocator` | 14.0.1 | MIT | GPS |
| `flutter_map` | 8.3.2 | BSD de 3 cláusulas | Mapas |
| `latlong2` | 0.10.1 | Apache 2.0 | Coordenadas |
| `flutter_local_notifications` | 22.3.3 | BSD de 3 cláusulas | Avisos |
| `timezone` | 0.11.2 | BSD de 2 cláusulas | Hora de los avisos |
| `flutter_timezone` | 5.1.1 | Apache 2.0 | Zona horaria del iPhone |
| `cupertino_icons` | 1.0.9 | MIT | Íconos de iOS |

Los paquetes que estos traen consigo son MIT, BSD o Apache 2.0, salvo `dbus` 0.8.0 (MPL 2.0), que solo se usa en Linux y no va en la app para iPhone. Ninguno obliga a publicar el código de la app.

*Revisado el 30 de diciembre de 2026.*
