# Músculos, recuperación, rangos y medallas

> Escrito el 30-12-2026 con la etapa 3 de la app. Los requerimientos (R18 a R21) están en el documento de especificación de mejoras. Este archivo dice qué reglas usa la app, de dónde salen y dónde está cada cosa.

Todo se calcula en el teléfono con el historial guardado. No hay datos nuevos que mantener: con las mismas sesiones y la misma fecha, el resultado es siempre el mismo (RNF-21).

## 1. Mapa de músculos

`core/strength/muscles.dart` suma y `ui/body_map.dart` dibuja. La pantalla está en Progreso › Músculos (`features/muscles/`).

- **Cuánto cuenta una serie:** 1 en el músculo principal y 0,5 en los que ayudan. No cuentan los calentamientos ni las descendentes.
- **Tramos por semana:** menos de 5, de 5 a 9, y 10 o más. Son una referencia, no una obligación.
- **Períodos:** 7 días, 30 días, 3 meses, un año y todo. El promedio usa solo las semanas con historial: quien partió hace dos semanas no reparte sus series entre tres meses.
- **Capas:** series, recuperación y rangos. La lista bajo el mapa trae los mismos datos, para VoiceOver.
- **Hombro:** se separa en anterior, lateral y posterior según el nombre del ejercicio (R23.8).
- **Mapas chicos** (`features/muscles/session_muscles.dart`): en el resumen de una sesión, el editor de rutinas y la ficha del ejercicio. Ahí el color es relativo a lo que más trabaja esa sesión, porque una sola casi nunca llega a diez series.
- **Portada de cada rutina:** la zona del cuerpo que más trabaja (`BodyThumb`).

Con 1.000 sesiones, sumar un año toma menos de 200 ms (RNF-19, con prueba).

## 2. Recuperación

`core/training/recovery.dart`. Es una estimación y la app lo dice.

| Qué | Regla |
|---|---|
| Fuerza | 10 series dejan al músculo sin margen; el esfuerzo de la sesión la sube o la baja |
| Cardio | La carga (esfuerzo × minutos) se reparte en las piernas: 50 puntos pesan como una serie |
| Bajadas | 200 m de desnivel de bajada a pie suman una serie de cuádriceps |
| Tiempo | De 24 a 96 horas según la fatiga |
| Estados | Listo desde 85 %, a media recuperación desde 50 %, con carga por debajo |

- El rango de horas se apoya en Morán-Navarro et al., 2017: llegar al fallo alarga la recuperación entre 24 y 48 horas ([PubMed 28965198](https://pubmed.ncbi.nlm.nih.gov/28965198/)). Los números exactos de la tabla son una decisión de la app.
- **La persona manda (R19.4):** «Lo siento cargado» deja 70 % de fatiga que se va en 48 horas; «Lo siento bien» borra lo anterior. Se guarda en `users/{uid}/settings/recovery`.
- **En lo que se sugiere (R19.3):** si la rutina que toca trabaja algo con carga y hay otra descansada, esa se ofrece primero con la razón a la vista. La del plan queda detrás, a un toque (`core/suggestions/today.dart`).
- **Parte sin entrenar (R19.6):** aparece una vez por semana si una parte lleva 10 días o más sin series y hubo al menos 3 sesiones en 14 días. Se cierra por la semana.

## 3. Rangos

`core/awards/ranks.dart`. Siete partes del cuerpo y uno general, que es el promedio.

| Rango | Desde | Nutria del rango general |
|---|---|---|
| Bronce | 1 | Cría |
| Plata | 15 | Nadadora |
| Oro | 30 | Buceadora |
| Platino | 50 | Exploradora |
| Diamante | 70 | Guardiana |
| Élite | 90 | Leyenda |

- **Constancia, hasta 50 puntos:** 1 por semana con 10 series o más y medio con 5 a 9. Hacer más de 10 no suma extra. El core no tiene ejercicio de referencia, así que su constancia vale el doble.
- **Fuerza, hasta 50 puntos:** el mejor 1RM estimado del último año en el ejercicio de referencia, dividido por el peso corporal de ese momento.
- **Topes de banca (1,95 y 1,35 veces el peso) y sentadilla (2,83 y 2,26):** percentil 90 de quienes compiten, hombres y mujeres de 18 a 35 años (van den Hoek et al., 2024, [PubMed 39060209](https://pubmed.ncbi.nlm.nih.gov/39060209/)). Los de remo, press militar, curl y empuje de cadera se estiman desde esos dos y la pantalla lo dice.
- **Sin entrenar:** cuatro semanas sin cambios; desde la quinta baja 1 punto por semana. Al volver se recuperan 2 por semana. Las medallas no se pierden y la baja se puede pausar.
- **Primera vez:** se calculan con el historial, se explica cómo y no se celebran como nuevos.

## 4. Medallas, marcas y desafío

- **Medallas** (`core/awards/medals.dart`): rangos por parte, semana completa, marcas, toneladas, distancias, kilómetros, subida, días registrados, semanas híbridas y semanas activas. Ninguna premia comer menos, bajar de peso ni entrenar con dolor. La sesión o la ruta que ganó una medalla la muestra en su página (`wonMedalsProvider`); los rangos van aparte, con los puntos.
- **Dibujos** (`ui/otter.dart`): doce poses de la nutria hechas en código, con un borde y un número de puntos por nivel, para quien no distingue los colores.
- **Marcas** (`core/strength/records.dart`): por ejercicio, el mejor peso por número de repeticiones, el 1RM estimado y el volumen; por disciplina, distancia, tiempo, subida y ritmo.
- **Desafío del mes** (`core/awards/monthly.dart`): un poco más que el promedio de los meses anteriores. Se acepta, se cambia o se rechaza.

## 5. Una sola racha

La única racha es la de uso ([actividad-y-perfil.md](actividad-y-perfil.md) §3). Las semanas seguidas de fuerza y los días seguidos de pasos ya no se muestran como rachas: ahora se ven «semanas activas, 10 de 12», que no se borra por faltar una.

## 6. Ocultar

Ajustes › Rangos y medallas permite ocultar los rangos y las medallas, ocultar la racha y pausar la baja de puntos. Con la racha oculta tampoco la nombran los avisos ni el widget. Se guarda en `users/{uid}/settings/awards`.

## 7. Al cambiar algo

- Los nombres de `SettingsDoc` son los documentos en Firestore: no se renombran.
- Una regla nueva de rangos cambia el pasado de todos: revisa la simulación de `test/core/awards_test.dart` (Plata cerca de la semana 5, Oro de la 17, Platino de la 33, Diamante después de un año).
- Pruebas: `test/core/muscle_map_test.dart`, `test/core/awards_test.dart`, `test/core/today_test.dart` y `test/app_awards_test.dart`.
