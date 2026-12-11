# Prompt: presentación definitiva de la tesis

> Completa los campos entre [corchetes] antes de usarlo.

---

## 1. Rol y objetivo

Actúa como diseñador de presentaciones y como asesor de defensa de tesis. Vamos a construir la **presentación definitiva** del proyecto de título *"Solución tecnológica para el registro, cruce de datos y análisis del entrenamiento concurrente y la nutrición en deportistas aficionados"* (Ingeniería Civil en Computación e Informática, Universidad Mayor).

- **Audiencia:** [comisión evaluadora / profesor guía / jurado mixto técnico y de negocio].
- **Duración:** [N] minutos de exposición + [N] minutos de preguntas.
- **Idea que el jurado debe llevarse:** el deportista aficionado que mezcla pesas, cardio y comida no falla por falta de ganas. Falla porque nadie cruza sus datos. Esta app registra, cruza y sugiere, y la decisión final siempre es del usuario.

## 2. Fuentes de verdad (léelas antes de escribir)

No inventes cifras. Todo dato debe salir de estos archivos o de una fuente citada:

| Qué | Dónde |
|---|---|
| Problema, dolores, perfiles, objetivos, alcance y exclusiones | `capitulos/01_introduccion.tex`, `capitulos/02_planteamiento.tex` |
| Evidencia (interferencia, 6 a 8 h entre sesiones, carga = RPE × minutos, umbral 1,3) | `capitulos/03_marco_teorico.tex` |
| Metodología (prototipo evolutivo, 5 versiones) y validación (SUS ≥ 68, 5 usuarios) | `capitulos/04_marco_metodologico.tex` |
| 3 alternativas, factibilidad técnica, económica y normativa, TAM/SAM/SOM | `capitulos/05_alternativas_solucion.tex`, `anexos/costos/` |
| 5 procesos, 15 RF, 17 RNF, 27 casos de uso y actores | `capitulos/06_ingenieria_requerimientos.tex` |
| Arquitectura, modelo de datos, integraciones, dimensionamiento (USD 188/mes) y despliegue | `capitulos/07_ingenieria_diseno.tex`, `figuras/arquitectura/` |
| Capturas de la app y diagramas | `figuras/interfaces/`, `figuras/procesos/`, `figuras/casos_de_uso/` |
| Presentación y guion actuales (punto de partida) | `recursos/presentacion/presentacion_solucion.html`, `guion_presentacion_solucion.md`, `demos/LEEME.md` |
| Identidad institucional | `recursos/logos/logo umayor.png`, `recursos/plantillas/Plantilla Proyecto de Ingeniería II.pptx` |

Cifras clave que deben coincidir con la tesis: inversión de $16.230.402, OPEX de $4.543.368 al año, precio premium de $7.990 al mes (ingreso neto de $5.707 al mes, $68.486 al año), punto de equilibrio en 159 suscriptores (10,6 % de 1.500), TIR del 15 %, payback de 2,85 años, TAM de 4,5 a 5 millones, SAM de 180 a 250 mil y SOM de 1.500 a 5.000.

## 3. Estructura y narrativa

Antes de escribir código, entrégame un **storyboard** con una tabla: lámina, título-afirmación, mensaje, visual y tiempo. Espera mi aprobación. Cada título debe ser una afirmación ("Ninguna app cruza fuerza, cardio y comida") y no un rótulo ("Competencia").

### Bloque 1: Problemática y contexto (~30 %, debe generar empatía)
1. **Apertura con una persona concreta.** Usa uno de los tres perfiles de la tesis (novato híbrido, deportista de resistencia que entra al gimnasio o deportista de fuerza que suma cardio) y muestra *una semana en su vida*: tres apps, cálculos a mano, una semana de pierna pesada seguida de una salida larga y el resultado (fatiga, dolor, abandono).
2. **El dolor en cifras.** Solo 1 de cada 3 adultos en Chile entrena de forma regular. Solo 1 de 9 blogs de influencers alcanzó el puntaje mínimo de credibilidad. Se recomiendan de 6 a 8 h entre sesiones de distinto tipo. Cita cada cifra en la lámina.
3. **Causas → efectos.** Usa el árbol del problema del capítulo 2: apps de nicho, fatiga cruzada difícil de medir, planes de comida fijos, información dispersa y cálculo manual.
4. **Lo que existe hoy y la brecha.** Matriz Fitia / Threshold-Edge / Kenso / Hybrid / Strava / Hevy frente a la propuesta. Termina en la celda vacía que nadie cubre.
5. **Transparencia.** Los dolores vienen de la literatura y del análisis de apps, no de una encuesta propia. Dilo en una línea, porque el jurado lo va a preguntar.

### Bloque 2: Solución adoptada (~45 %)
6. **Objetivo general y 5 objetivos específicos**, cada uno con su estado (cumplido, en curso o pendiente) según la tabla de validación del capítulo 4.
7. **Alcance:** qué incluye el MVP, qué queda para después (récords de tramo, retos, videos) y qué queda fuera (diagnóstico médico, dietas prescritas, hardware propio, natación y remo).
8. **Por qué esta solución:** las 3 alternativas evaluadas (Minimalista, Brokers del SO y Por capas) y por qué gana la Alternativa 3. Muestra el trade-off entre costo y cobertura en un gráfico, no en una tabla densa.
9. **Metodología:** prototipo evolutivo con 5 versiones hasta el MVP, en una línea de tiempo.
10. **Procesos de negocio (5) → requerimientos (15 RF y 17 RNF) → casos de uso (27).** Muestra la trazabilidad como un embudo. Destaca los RNF de seguridad y privacidad.
11. **Demos** de los casos de uso clave: CU-12 plan semanal, CU-01 fuerza, CU-17 cardio, CU-05 fatiga cruzada, CU-15/18 nutrición y CU-23/13 comunidad. Usa los videos de `demos/` si existen. Si no, la captura con el aviso de grabación pendiente.
12. **Arquitectura en 3 capas y por qué cada pieza.** Diagrama propio y simplificado, no la captura de PlantUML.
13. **Arquitectura objetivo frente al prototipo actual.** El prototipo Flutter usa Firebase y backends locales o simulados (`app/mobile/lib/data/`), mientras que la arquitectura diseñada es NestJS + MongoDB en AWS São Paulo. Explica esta diferencia de forma explícita y honesta, con qué funciona hoy con lógica real y qué está simulado.
14. **Cumplimiento normativo:** Ley 19.628 (datos sensibles), 21.459 y 21.663 (ciberseguridad), DFL 725 y Ley 20.584 (no prescribe), Ley 19.496 (suscripción) y Ley 17.336 (contenido de usuarios). Una lámina con una fila por norma.
15. **Validación:** cómo se comprueba cada objetivo (casos de valor conocido como 60 min × RPE 7 = 420 UA, alerta con datos simulados y SUS ≥ 68 con al menos 5 deportistas). Si ya hay resultados, muéstralos. Si no, preséntalos como plan.

### Bloque 3: Mercado y sostenibilidad económica (~20 %)
16. **Mercado:** TAM, SAM y SOM como círculos concéntricos, más la tendencia Hyrox (de 650 a 650 mil competidores entre 2017 y 2024).
17. **Posicionamiento y precio frente a la competencia:** dónde se ubica $7.990 frente a los precios de Fitia, Hybrid, Strava y Hevy. *Estos precios no están en la tesis: investígalos, cítalos con fecha o márcalos como pendientes.*
18. **Modelo freemium:** qué es gratis (para el novato) y qué es premium (para el híbrido avanzado), y de $7.990 a $5.707 netos (IVA y comisión de la tienda).
19. **Estructura de costos:** inversión y OPEX, con la infraestructura dimensionada para 1.500 usuarios a USD 188/mes.
20. **Factibilidad:** 159 suscriptores, TIR del 15 % y payback de 2,85 años, con una **sensibilidad** de la conversión necesaria según la base de usuarios (10,6 % con 1.500, 8,8 % con 1.800 y 3,2 % con 5.000).
21. **Go-to-market y CAC.** La tesis reconoce que no incluye marketing ni CAC. Propón una estrategia de adquisición de bajo costo coherente con el producto (comunidad, gimnasios y boxes, clubes de running y ciclismo, eventos Hyrox, creadores que publican rutinas reutilizables) y deja visible que es un supuesto por validar.
22. **Riesgos y mitigaciones:** conversión baja, dependencia de APIs de terceros (Gemini, Health Connect, Open Food Facts), críticas al ratio agudo:crónico, datos de salud sensibles y un proyecto de una sola persona.

### Cierre (~5 %)
23. **Conclusiones vinculadas a cada objetivo específico**, limitaciones y trabajo futuro.
24. **Cierre emocional:** volver a la persona de la apertura, ahora con la app. Cierra el arco narrativo.
25. **Láminas de respaldo (después del cierre)** para preguntas: flujo de caja completo, detalle de RNF, diagrama de despliegue, fórmula de la fatiga, modelo de datos y las preguntas probables del guion actual.

## 4. Diseño: cómo usar cada skill

- **frontend-slides** (skill principal, *modo C: mejorar un deck existente*). Parte de `presentacion_solucion.html` y no rehagas desde cero lo que funciona (índice navegable, lightbox de diagramas, carga de demos). Sigue sus reglas: escenario fijo de 1920×1080 escalado, nada de scroll dentro de una lámina, dividir antes que desbordar, `prefers-reduced-motion` y un solo archivo HTML sin dependencias. Genera **3 previews de estilo** antes del deck completo. Verifica con capturas a 1280×720.
- **brand-guidelines**: ojo, esta skill trae la identidad de **Anthropic** (Poppins/Lora, naranja #d97757). **No apliques su paleta.** Usa solo su *método* (roles de color fijos, tipografía de títulos frente a cuerpo, colores de acento para formas que no son texto) aplicado a la identidad de la **Universidad Mayor**: logo de `recursos/logos/`, dorado #FFC20E y gris #3D3D3B del deck actual, y la plantilla .pptx institucional.
- **canvas-design**: úsala solo para **piezas visuales sueltas** (PNG o PDF), no para el deck. Sirve para la portada, la ilustración de la "semana de la persona" en la apertura, el visual de cierre y quizás un fondo de sección. Primero redacta la filosofía visual y luego la pieza.
- Reemplaza Inter (frontend-slides la marca como tipografía genérica) por una pareja tipográfica con carácter que se vea bien proyectada.
- Máximo una idea por lámina, ~30 palabras de texto visible y números grandes cuando la lámina trata de un número. Los gráficos se construyen en HTML/SVG, no como capturas.

## 5. Entregables

1. `presentacion_definitiva.html` (con animaciones) y `presentacion_definitiva_sin_animaciones.html`.
2. `guion_presentacion_definitiva.md` con el mismo formato del guion actual (tiempo, qué decir e idea clave por lámina), ajustado a [N] minutos, con una versión corta si el tiempo se reduce.
3. Exportación PDF (para imprimir o entregar), agrupando varias láminas por página si es para imprimir.
4. Lista de **preguntas probables del jurado** con su respuesta, actualizada con los temas nuevos (Firebase frente a AWS, CAC, competencia y validación con usuarios).
5. Al final, una lista de **cifras citadas con su fuente** y de todo lo que quedó marcado como pendiente o supuesto.

## 6. Reglas

- Español de Chile, frases cortas, sin jerga innecesaria. Mismo tono que la tesis.
- Toda cifra coincide con la tesis. Si encuentras una inconsistencia entre la tesis y el deck actual, avísame antes de elegir una.
- No exageres el estado del prototipo: lo simulado se dice como simulado.
- Trabaja por etapas y muéstrame cada una: storyboard → previews de estilo → bloque 1 → bloque 2 → bloque 3 → guion → PDF.
