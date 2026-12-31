import 'package:flutter/material.dart';

import '../l10n/l10n.dart';

enum ModuleId { hoy, nutricion, fuerza, cardio, progreso, comunidad }

/// Pantalla principal de un módulo: conserva su estado al cambiar a otra (ver router.dart).
class Section {
  const Section(this.path, this.text, {this.exact = false});

  final String path;
  final String Function(L10n t) text;

  /// Solo la marca la ruta exacta (las demás, también sus subrutas).
  final bool exact;

  String get label => text(l10n);

  bool matches(String location) => exact ? location == path : location == path || location.startsWith('$path/');
}

class AppModule {
  const AppModule({required this.id, required this.text, required this.icon, required this.path, required this.sections, this.previewOnly = false});

  final ModuleId id;
  final String Function(L10n t) text;
  final IconData icon;

  /// Prefijo de sus rutas.
  final String path;

  /// Solo se muestra en modo demostración (pantallas de diseño con datos simulados).
  final bool previewOnly;

  /// Con más de una, se eligen en la fila de textos bajo el título.
  final List<Section> sections;

  String get label => text(l10n);
}

/// Los de la barra flotante, en su orden, y Comunidad, que se abre desde el encabezado.
final modules = <AppModule>[
  AppModule(id: ModuleId.hoy, text: (t) => t.nav.today, icon: Icons.wb_sunny_outlined, path: '/', sections: [
    Section('/', (t) => t.nav.today, exact: true),
  ]),
  AppModule(id: ModuleId.nutricion, text: (t) => t.nav.nutrition, icon: Icons.restaurant, path: '/diario', sections: [
    Section('/diario', (t) => t.nav.diary),
    Section('/registrar', (t) => t.nav.log),
    Section('/alimentos', (t) => t.nav.foods),
    Section('/recetas', (t) => t.nav.recipes),
    Section('/objetivos', (t) => t.nav.goals),
  ]),
  AppModule(id: ModuleId.fuerza, text: (t) => t.nav.strength, icon: Icons.fitness_center, path: '/fuerza', sections: [
    Section('/fuerza', (t) => t.nav.train, exact: true),
    Section('/fuerza/historial', (t) => t.nav.history),
    Section('/fuerza/ejercicios', (t) => t.nav.exercises),
  ]),
  AppModule(id: ModuleId.cardio, text: (t) => t.nav.cardio, icon: Icons.monitor_heart_outlined, path: '/cardio', sections: [
    Section('/cardio', (t) => t.nav.record, exact: true),
    Section('/cardio/historial', (t) => t.nav.history),
    Section('/cardio/equipo', (t) => t.route.gearShort),
  ]),
  AppModule(id: ModuleId.progreso, text: (t) => t.nav.progress, icon: Icons.show_chart, path: '/progreso', sections: [
    Section('/progreso', (t) => t.progress.summary, exact: true),
    Section('/progreso/cuerpo', (t) => t.nav.body),
    Section('/progreso/musculos', (t) => t.nav.muscles),
    Section('/progreso/logros', (t) => t.nav.awards),
    Section('/progreso/fuerza', (t) => t.nav.strength),
    Section('/progreso/carga', (t) => t.nav.load),
    Section('/progreso/calendario', (t) => t.nav.calendar),
  ]),
  AppModule(id: ModuleId.comunidad, text: (t) => t.nav.community, icon: Icons.groups_outlined, path: '/comunidad', previewOnly: true, sections: [
    Section('/comunidad', (t) => t.nav.wall, exact: true),
    Section('/comunidad/buscar', (t) => t.nav.search),
    Section('/comunidad/perfil', (t) => t.nav.myProfile),
  ]),
];

/// Módulos de la barra flotante.
final dockModules = [for (final m in modules) if (!m.previewOnly) m];

/// Todas las secciones, en el orden de sus ramas (ver router.dart).
final allSections = [for (final m in modules) ...m.sections];

AppModule moduleById(ModuleId id) => modules.firstWhere((m) => m.id == id);

/// Módulo al que pertenece una sección.
AppModule moduleOf(Section section) => modules.firstWhere((m) => m.sections.contains(section));

/// Rutas que cambiaron de lugar: los avisos ya programados y los enlaces guardados
/// siguen llegando a su pantalla.
const movedRoutes = {
  '/fuerza/progreso': '/progreso/fuerza',
  '/fuerza/carga': '/progreso/carga',
  '/cardio/carga': '/progreso/carga',
  '/carga': '/progreso/carga',
  '/actividad': '/progreso/calendario',
};
