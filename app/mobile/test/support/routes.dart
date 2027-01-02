/// Pantallas que recorren las pruebas de texto grande y de idioma.
library;

/// Las que funcionan de verdad, con los datos de ejemplo.
const realRoutes = [
  '/', '/diario', '/registrar', '/registrar?ejemplo=1', '/alimentos', '/recetas', '/recetas/nueva', '/progreso', '/progreso/cuerpo', '/objetivos',
  '/fuerza', '/fuerza/historial', '/fuerza/historial/demo-w1', '/fuerza/ejercicios',
  '/fuerza/ejercicios/Barbell_Bench_Press_-_Medium_Grip', '/fuerza/programas', '/fuerza/rutinas/demo-pecho', '/fuerza/rutinas/nueva',
  '/fuerza/previa/demo-pecho', '/fuerza/editar/demo-w1', '/fuerza/importar', '/ajustes/gimnasios', '/ajustes/gimnasios/nuevo',
  '/cardio', '/cardio/manual', '/cardio/equipo', '/cardio/historial', '/cardio/historial/demo-running-1', '/cardio/historial/demo-trekking-6/exportar',
  '/progreso/revision', '/progreso/fuerza', '/progreso/carga', '/progreso/calendario',
  '/progreso/resumenes', '/progreso/resumen/month/2026-01-01', '/progreso/comparar', '/progreso/comparar?sesion=demo-w1', '/progreso/comparar?ruta=demo-running-1',
  '/compartir/sesion/demo-w1', '/compartir/ruta/demo-running-1', '/compartir/marca/Barbell_Bench_Press_-_Medium_Grip', '/compartir/musculos/month',
  '/progreso/musculos', '/progreso/musculos?capa=recovery', '/progreso/musculos?capa=ranks', '/progreso/musculos/chest', '/progreso/musculos/lats',
  '/progreso/logros', '/progreso/logros/rango/pecho', '/progreso/logros/rango/core', '/progreso/logros/medallas', '/progreso/logros/marcas',
  '/ajustes', '/ajustes/creditos', '/perfil', '/notificaciones', '/metas',
  '/bienvenida/terminos?estado=nuevo', '/bienvenida/cuestionario?nuevo=1', '/bienvenida/cuestionario?paso=2&ejemplo=1', '/bienvenida/plan', '/bienvenida/listo', '/semana', '/semana?semana=proxima',
  '/carrera', '/carrera/meta', '/carrera/meta?corro=1', '/carrera/dia',
  '/retos', '/retos/nuevo', '/retos/entrar', '/retos/NOEXISTE',
  '/ia/comida', '/ia/foto', '/ia/fuerza', '/pasos',
];

/// Las de demostración y las que se abren desde otra pantalla.
const otherRoutes = [
  '/metas?dia=descanso', '/ajustes/datos', '/ajustes/datos/eliminar', '/carga/alerta', '/cardio/manual?ejemplo=1',
  '/cardio/reloj', '/cardio/reloj?estado=conectado', '/cardio/archivo', '/premium', '/premium/suscripcion', '/comunidad', '/comunidad/publicar', '/escaner',
  '/ver/fuerza/ejercicios/Barbell_Bench_Press_-_Medium_Grip', '/ver/fuerza/historial/demo-w1', '/ver/cardio/historial/demo-running-1',
  '/ver/progreso/musculos?capa=recovery', '/ver/progreso/musculos/chest', '/ver/progreso/logros/rango/pecho',
  '/fuerza/entrenar', '/cardio/grabar', '/cardio/guardar', '/diario/comida/almuerzo?ejemplo=1',
];

/// Lo que publican las personas de la demostración: su contenido está en español en los dos idiomas.
const peopleRoutes = [
  '/comunidad/buscar', '/comunidad/perfil', '/comunidad/usuario/camila',
  '/comunidad/post/p1', '/comunidad/post/p1/agregar', '/comunidad/post/p2/receta', '/comunidad/post/p3/reportar',
];
