import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/nutrition/models.dart';
import '../data/repositories.dart';
import '../core/common/date.dart' show isDateKey;
import '../core/progress/period.dart';
import '../features/groups/group_form_page.dart';
import '../features/groups/group_join_page.dart';
import '../features/groups/group_page.dart';
import '../features/groups/groups_page.dart';
import '../features/progress/compare_page.dart';
import '../features/progress/recap_page.dart';
import '../features/progress/summary_page.dart';
import '../features/race/race_day_page.dart';
import '../features/race/race_form_page.dart';
import '../features/race/race_page.dart';
import '../features/share/card_face.dart';
import '../features/share/share_page.dart';
import '../features/account/account_pages.dart';
import '../features/account/first_log_page.dart';
import '../features/account/onboarding_pages.dart';
import '../features/account/terms_page.dart';
import '../features/activity/activity_page.dart';
import '../features/activity/steps_page.dart';
import '../features/ai/ai_pages.dart';
import '../features/auth/login_page.dart';
import '../features/awards/awards_page.dart';
import '../features/awards/records_page.dart';
import '../features/cardio/activity_detail_page.dart';
import '../features/cardio/cardio_history_page.dart';
import '../features/cardio/cardio_sources_pages.dart';
import '../features/cardio/cardio_home_page.dart';
import '../features/cardio/gear_page.dart';
import '../features/cardio/manual_page.dart';
import '../features/cardio/recording_page.dart';
import '../features/cardio/save_activity_page.dart';
import '../features/community/compose_page.dart';
import '../features/community/post_pages.dart';
import '../features/community/wall_page.dart';
import '../features/load/load_pages.dart';
import '../features/muscles/muscle_page.dart';
import '../features/muscles/muscles_page.dart';
import '../features/nutrition/barcode_scanner_page.dart';
import '../features/nutrition/day_targets_page.dart';
import '../features/nutrition/diary_page.dart';
import '../features/nutrition/foods_page.dart';
import '../features/nutrition/goals_page.dart';
import '../features/nutrition/log_page.dart';
import '../features/nutrition/progress_page.dart';
import '../features/nutrition/recipe_editor_page.dart';
import '../features/nutrition/recipes_page.dart';
import '../features/nutrition/review_page.dart';
import '../features/plan/week_page.dart';
import '../features/settings/body_profile_page.dart';
import '../features/settings/credits_page.dart';
import '../features/settings/notifications_page.dart';
import '../features/settings/settings_page.dart';
import '../features/strength/edit_workout_page.dart';
import '../features/strength/exercise_detail_page.dart';
import '../features/strength/exercises_page.dart';
import '../features/strength/gyms_pages.dart';
import '../features/strength/history_page.dart';
import '../features/strength/import_page.dart';
import '../features/strength/programs_page.dart';
import '../features/strength/routine_editor_page.dart';
import '../features/strength/routine_preview_page.dart';
import '../features/strength/strength_home_page.dart';
import '../features/strength/strength_progress_page.dart';
import '../features/strength/workout_detail_page.dart';
import '../features/strength/workout_page.dart';
import '../features/today/today_page.dart';
import 'modules.dart';
import 'pages.dart';
import 'providers.dart';
import 'shell.dart';
import 'shell_header.dart';
import 'sim_providers.dart';

/// Pantalla que se abre sobre otra: entra deslizándose, y se vuelve deslizando desde el borde.
GoRoute _page(String path, Widget Function(GoRouterState s) build, {GoRouterRedirect? redirect, List<RouteBase> routes = const []}) =>
    GoRoute(path: path, redirect: redirect, pageBuilder: (_, s) => AppPage.of(s, build(s)), routes: routes);

/// Lo mismo dentro del marco, sobre una sección.
GoRoute _detail(String path, Widget Function(GoRouterState s) build, {List<RouteBase> routes = const []}) =>
    _page(path, (s) => Backdrop(child: build(s)), routes: routes);

/// Ocupa toda la pantalla y sube desde abajo: no se cierra deslizando desde el borde.
GoRoute _fullScreen(String path, Widget child) => GoRoute(path: path, pageBuilder: (_, s) => AppPage.of(s, child, fullScreen: true));

/// Pantalla inicial de una sección. Cambiar de sección no se anima, como en iOS; lo que se abre
/// encima (`routes`) se apila en ella y volver regresa aquí.
///
/// `daily`: muestra cosas de hoy. Se arma de nuevo al cambiar el día, porque las secciones
/// siguen vivas de un día para otro.
GoRoute _tab(String path, Widget Function(GoRouterState s) build, {bool daily = false, List<RouteBase> routes = const []}) => _page(
      path,
      (s) {
        final child = daily ? _Daily(child: build(s)) : build(s);
        // Con otra clave, se abrió encima de una pantalla (desde una sesión, «ver mis rangos»).
        return s.pageKey.value == path ? SectionRoot(path: path, child: child) : StackedSection(path: path, child: child);
      },
      routes: routes,
    );

class _Daily extends ConsumerWidget {
  const _Daily({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) => KeyedSubtree(key: ValueKey(ref.watch(todayProvider)), child: child);
}

/// Marca del salto (ver `newRequest`).
int? _request(GoRouterState s) => s.extra is int ? s.extra! as int : null;

MealSlot? _meal(GoRouterState s) => MealSlot.values.where((m) => m.name == s.uri.queryParameters['m']).firstOrNull;

Widget _muscles(GoRouterState s) =>
    MusclesPage(initialLayer: MapLayer.values.where((l) => l.name == s.uri.queryParameters['capa']).firstOrNull ?? MapLayer.sets);

/// Rutas de cada sección de `modules.dart`: su pantalla y lo que se abre encima.
final _tabs = {
  for (final route in [
    _tab('/', (_) => const TodayPage(), daily: true),
    // Nutrición
    _tab('/diario', (s) => DiaryPage(initialDate: s.uri.queryParameters['d'], request: _request(s))),
    _tab(
      '/registrar',
      (s) => LogPage(
        initialDate: s.uri.queryParameters['d'],
        initialMeal: _meal(s),
        returnTo: s.uri.queryParameters['volver'],
        request: _request(s),
        demo: s.uri.queryParameters['ejemplo'],
      ),
    ),
    _tab('/alimentos', (_) => const FoodsPage()),
    _tab('/recetas', (_) => const RecipesPage(), routes: [
      _detail(':id', (s) => RecipeEditorPage(id: s.pathParameters['id']!, example: s.uri.queryParameters['ejemplo'] == '1')),
    ]),
    _tab('/objetivos', (_) => const GoalsPage()),
    // Fuerza
    _tab('/fuerza', (_) => const StrengthHomePage(), daily: true, routes: [
      _detail('programas', (_) => const ProgramsPage()),
      _detail('rutinas/:id', (s) => RoutineEditorPage(id: s.pathParameters['id']!)),
    ]),
    _tab('/fuerza/historial', (_) => const HistoryPage(), routes: [
      _detail(
        ':id',
        (s) => WorkoutDetailPage(id: s.pathParameters['id']!, isNew: s.uri.queryParameters['nuevo'] == '1', exampleNote: s.uri.queryParameters['nota']),
      ),
    ]),
    _tab('/fuerza/ejercicios', (_) => const ExercisesPage(), routes: [
      _detail(':id', (s) => ExerciseDetailPage(id: s.pathParameters['id']!)),
    ]),
    // Cardio
    _tab('/cardio', (_) => const CardioHomePage()),
    _tab('/cardio/historial', (_) => const CardioHistoryPage(), daily: true, routes: [
      _detail(
        ':id',
        (s) => ActivityDetailPage(id: s.pathParameters['id']!),
        routes: [GoRoute(path: 'exportar', redirect: (_, s) => sharePath(ShareKind.ruta, s.pathParameters['id']!))],
      ),
    ]),
    _tab('/cardio/equipo', (_) => const GearPage()),
    // Progreso: todo junto y, en detalle, el cuerpo, los músculos, los rangos, la fuerza, la
    // carga (suma fuerza y cardio) y la constancia.
    _tab('/progreso', (_) => const SummaryPage(), daily: true),
    _tab('/progreso/cuerpo', (_) => const ProgressPage(), daily: true),
    _tab(
      '/progreso/musculos',
      _muscles,
      daily: true,
      routes: [_detail(':id', (s) => MusclePage(muscle: s.pathParameters['id']!))],
    ),
    _tab('/progreso/logros', (_) => const AwardsPage(), daily: true, routes: [
      _detail('rango/:part', (s) => PartRankPage(part: s.pathParameters['part']!)),
      _detail('medallas', (_) => const ShowcasePage()),
      _detail('marcas', (_) => const RecordsPage()),
    ]),
    _tab('/progreso/fuerza', (_) => const StrengthProgressPage(), daily: true),
    _tab('/progreso/carga', (s) => TrainingLoadPage(showShortHistory: s.uri.queryParameters['estado'] == 'faltan'), daily: true),
    _tab('/progreso/calendario', (_) => const ActivityPage(), daily: true),
    // Comunidad
    _tab('/comunidad', (_) => const WallPage()),
    _tab('/comunidad/buscar', (s) => SearchPeoplePage(initialQuery: s.uri.queryParameters['q'])),
    _tab('/comunidad/perfil', (_) => const MyCommunityProfilePage()),
  ])
    route.path: route,
};

/// Rutas de las pantallas de diseño con datos simulados (solo en modo demostración).
const _previewPaths = ['/escaner', '/comunidad', '/premium', '/ajustes/datos', '/cardio/reloj', '/cardio/archivo', '/diario/comida'];

const _termsPath = '/bienvenida/terminos';

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ValueNotifier<AsyncValue<AppUser?>>(ref.read(authStateProvider));
  ref.listen(authStateProvider, (_, next) => auth.value = next);
  final consentPending = ValueNotifier<bool?>(null);
  ref.listen(consentPendingProvider, (_, next) => consentPending.value = next, fireImmediately: true);

  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: Listenable.merge([auth, consentPending]),
    // Una dirección que ya no existe (un aviso o un acceso de una versión anterior) abre «Hoy».
    onException: (_, _, router) => router.go('/'),
    redirect: (context, state) {
      final session = auth.value;
      if (!session.hasValue) return null; // aún se lee la sesión guardada
      final signedIn = session.value != null;
      final atLogin = state.matchedLocation == '/login';
      if (!signedIn) return atLogin ? null : '/login';
      // Una cuenta nueva acepta los términos antes de ver nada (RNF-17). Al ingresar se
      // espera a saberlo; con la sesión ya abierta se sigue y, si hace falta, se piden.
      final pending = consentPending.value;
      if (pending == true) return state.matchedLocation == _termsPath ? null : _termsPath;
      if (atLogin) return pending == null ? null : '/';
      if (movedRoutes[state.uri.path] case final moved?) return state.uri.replace(path: moved).toString();
      // Las pantallas de diseño no tienen backend: con Firebase real se vuelve al inicio.
      final preview = ref.read(previewEnabledProvider);
      return !preview && _previewPaths.any(state.matchedLocation.startsWith) ? '/' : null;
    },
    routes: [
      _page('/login', (_) => const LoginPage()),
      _page('/ajustes', (_) => const SettingsPage()),
      _page('/ajustes/gimnasios', (_) => const GymsPage()),
      _page('/ajustes/gimnasios/:id', (s) => GymPage(id: s.pathParameters['id']!)),
      _page('/pasos', (s) => StepsPage(initialDate: s.uri.queryParameters['d'])),
      _page('/perfil', (_) => const BodyProfilePage()),
      _page('/progreso/revision', (_) => const WeeklyReviewPage()),
      _page('/progreso/resumenes', (_) => const RecapsPage()),
      _page(
        '/progreso/resumen/:tipo/:desde',
        (s) => RecapPage(key: ValueKey(s.uri.path), period: Period.of(PeriodKind.from(s.pathParameters['tipo'])!, s.pathParameters['desde']!)),
        redirect: (_, s) => PeriodKind.from(s.pathParameters['tipo']) == null || !isDateKey(s.pathParameters['desde']) ? '/progreso' : null,
      ),
      _page('/progreso/comparar', (s) => ComparePage(key: ValueKey(s.uri.query), workoutId: s.uri.queryParameters['sesion'], activityId: s.uri.queryParameters['ruta'])),
      _page(
        '/compartir/:tipo/:id',
        (s) => SharePage(
          key: ValueKey(s.uri.toString()),
          kind: ShareKind.from(s.pathParameters['tipo'])!,
          id: s.pathParameters['id']!,
          card: RecapCard.values.where((c) => c.name == s.uri.queryParameters['tarjeta']).firstOrNull,
        ),
        redirect: (_, s) => ShareKind.from(s.pathParameters['tipo']) == null ? '/' : null,
      ),
      _page('/semana', (s) => WeekPage(key: ValueKey(s.uri.query), next: s.uri.queryParameters['semana'] == 'proxima')),
      _page('/carrera', (_) => const RacePage()),
      _page('/carrera/meta', (s) => RaceFormPage(fixing: s.uri.queryParameters['corro'] == '1')),
      _page('/carrera/dia', (_) => const RaceDayPage()),
      _page('/retos', (_) => const GroupsPage()),
      _page('/retos/nuevo', (_) => const GroupFormPage()),
      _page('/retos/entrar', (_) => const GroupJoinPage()),
      _page('/retos/:codigo', (s) => GroupPage(s.pathParameters['codigo']!, key: ValueKey(s.uri.path))),
      _page('/notificaciones', (_) => const NotificationsPage()),
      // Entrenar, grabar y guardar ocupan toda la pantalla (sin barras), para no tocar nada
      // por error. Al minimizar se vuelve a donde se estaba.
      _fullScreen('/fuerza/entrenar', const WorkoutPage()),
      _page('/fuerza/previa/:id', (s) => RoutinePreviewPage(id: s.pathParameters['id']!)),
      _page('/fuerza/editar/:id', (s) => EditWorkoutPage(id: s.pathParameters['id']!)),
      _page('/fuerza/importar', (_) => const ImportPage()),
      // Lo que se consulta desde una pantalla completa se abre sobre ella (ver `openDetail`).
      _page('/ver/fuerza/ejercicios/:id', (s) => Scaffold(body: ExerciseDetailPage(id: s.pathParameters['id']!))),
      _page('/ver/fuerza/historial/:id', (s) => Scaffold(body: WorkoutDetailPage(id: s.pathParameters['id']!))),
      _page('/ver/cardio/historial/:id', (s) => Scaffold(body: ActivityDetailPage(id: s.pathParameters['id']!))),
      _page('/ver/progreso/musculos', (s) => StackedSection(path: '/progreso/musculos', child: _muscles(s))),
      _page('/ver/progreso/musculos/:id', (s) => Scaffold(body: MusclePage(muscle: s.pathParameters['id']!))),
      _page('/ver/progreso/logros/rango/:part', (s) => Scaffold(body: PartRankPage(part: s.pathParameters['part']!))),
      _fullScreen('/cardio/grabar', const RecordingPage()),
      _fullScreen('/cardio/guardar', const SaveActivityPage()),
      // Pantallas de diseño con datos simulados (solo en modo demostración, ver _previewPaths).
      _page('/escaner', (_) => const BarcodeScannerPage(simulated: true)),
      _page('/ia/fuerza', (s) => AiStrengthPage(estado: s.uri.queryParameters['estado'])),
      _page(
        '/ia/comida',
        (s) => AiMealTextPage(
          estado: s.uri.queryParameters['estado'],
          initialText: s.uri.queryParameters['texto'],
          target: (date: s.uri.queryParameters['d'], meal: _meal(s)),
        ),
      ),
      _page(
        '/ia/foto',
        (s) => AiPhotoPage(estado: s.uri.queryParameters['estado'], target: (date: s.uri.queryParameters['d'], meal: _meal(s))),
      ),
      _page('/carga/alerta', (_) => const FatigueAlertPage()),
      _page('/carga/alerta/:id', (s) => FatigueAlertPage(key: ValueKey(s.pathParameters['id']), id: s.pathParameters['id'])),
      _page('/metas', (s) => DayTargetsPage(rest: s.uri.queryParameters['dia'] == 'descanso')),
      _page(
        '/diario/comida/:slot',
        (s) => MealDetailPage(
          slot: MealSlot.values.where((m) => m.name == s.pathParameters['slot']).firstOrNull ?? MealSlot.almuerzo,
          date: s.uri.queryParameters['d'],
          example: s.uri.queryParameters['ejemplo'] == '1',
        ),
      ),
      _page('/cardio/manual', (s) => ManualCardioPage(example: s.uri.queryParameters['ejemplo'] == '1', id: s.uri.queryParameters['id'])),
      _page('/cardio/reloj', (s) => WatchImportPage(connected: s.uri.queryParameters['estado'] == 'conectado')),
      _page('/cardio/archivo', (s) => FitUploadPage(estado: s.uri.queryParameters['estado'])),
      _page(
        _termsPath,
        (s) => TermsPage(state: s.uri.queryParameters['estado']),
      ),
      _page(
        '/bienvenida/cuestionario',
        (s) => OnboardingPage(
          step: (int.tryParse(s.uri.queryParameters['paso'] ?? '') ?? 0).clamp(0, 2),
          example: s.uri.queryParameters['ejemplo'] == '1',
          missing: s.uri.queryParameters['estado'] == 'falta',
          welcome: s.uri.queryParameters['nuevo'] == '1',
        ),
      ),
      _page(
        '/bienvenida/plan',
        (s) => WeeklyPlanPage(accepted: s.uri.queryParameters['estado'] == 'listo', welcome: s.uri.queryParameters['nuevo'] == '1'),
      ),
      _page('/bienvenida/listo', (_) => const FirstLogPage()),
      _page('/ajustes/creditos', (_) => const CreditsPage()),
      _page('/ajustes/datos', (_) => const PrivacyPage()),
      _page('/ajustes/datos/eliminar', (s) => DeleteAccountPage(example: s.uri.queryParameters['ejemplo'] == '1')),
      _page('/premium', (s) => PremiumPage(estado: s.uri.queryParameters['estado'])),
      _page('/premium/suscripcion', (s) => SubscriptionPage(canceled: s.uri.queryParameters['estado'] == 'cancelada')),
      _page('/comunidad/publicar', (s) => ComposePostPage(initialKind: s.uri.queryParameters['tipo'], example: s.uri.queryParameters['ejemplo'] == '1')),
      _page('/comunidad/usuario/:id', (s) => UserProfilePage(id: s.pathParameters['id']!)),
      _page('/comunidad/post/:id', (s) => PostDetailPage(id: s.pathParameters['id']!)),
      _page(
        '/comunidad/post/:id/agregar',
        (s) => AddPostPage(id: s.pathParameters['id']!, done: s.uri.queryParameters['estado'] == 'listo', repeated: s.uri.queryParameters['estado'] == 'repetido'),
      ),
      _page(
        '/comunidad/post/:id/receta',
        (s) => AddRecipePage(id: s.pathParameters['id']!, done: s.uri.queryParameters['estado'] == 'listo', goalsMet: s.uri.queryParameters['estado'] == 'metas'),
      ),
      _page(
        '/comunidad/post/:id/reportar',
        (s) => ReportPostPage(id: s.pathParameters['id']!, done: s.uri.queryParameters['estado'] == 'listo', selected: int.tryParse(s.uri.queryParameters['motivo'] ?? '')),
      ),
      // Una rama por sección: al cambiar a otra conserva su pantalla, su posición y lo escrito.
      StatefulShellRoute(
        navigatorContainerBuilder: (_, shell, sections) => SectionStack(open: shell.currentIndex, children: sections),
        pageBuilder: (_, s, shell) => AppPage(key: s.pageKey, child: AppShell(location: s.uri.path, shell: shell)),
        branches: [
          for (final s in allSections) StatefulShellBranch(routes: [_tabs[s.path]!]),
        ],
      ),
    ],
  );
  // Modo de capturas: abre la pantalla pedida cuando ya se leyó la sesión.
  final capture = ref.read(captureProvider);
  if (capture != null) {
    Timer(const Duration(milliseconds: 500), () {
      capture.replace ? router.go(capture.route) : router.push(capture.route);
      // Tiempo para la transición y la entrada escalonada de los bloques.
      Timer(const Duration(milliseconds: 1800), () => capture.onReady?.call());
    });
  }
  ref.onDispose(() {
    router.dispose();
    auth.dispose();
    consentPending.dispose();
  });
  return router;
});
