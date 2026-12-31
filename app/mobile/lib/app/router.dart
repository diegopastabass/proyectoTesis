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
import 'providers.dart';
import 'shell.dart';
import 'shell_header.dart';
import 'sim_providers.dart';

/// Pantalla inicial de una sección: como en iOS, sin animación al cambiar. Lo que se abre
/// encima (`routes`) se apila en ella y volver regresa aquí.
///
/// `daily`: muestra cosas de hoy. Se arma de nuevo al cambiar el día, porque las secciones
/// siguen vivas de un día para otro.
GoRoute _tab(String path, Widget Function(GoRouterState s) build, {bool daily = false, List<RouteBase> routes = const []}) => GoRoute(
      path: path,
      pageBuilder: (_, s) => NoTransitionPage(
        child: SectionRoot(
          tabs: moduleOf(allSections.firstWhere((x) => x.path == path)).sections.length > 1,
          child: daily ? _Daily(child: build(s)) : build(s),
        ),
      ),
      routes: routes,
    );

class _Daily extends ConsumerWidget {
  const _Daily({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) => KeyedSubtree(key: ValueKey(ref.watch(todayProvider)), child: child);
}

/// Ocupa toda la pantalla y sube desde abajo: no se cierra deslizando desde el borde.
Page<void> _fullScreen(GoRouterState s, Widget child) => MaterialPage(key: s.pageKey, fullscreenDialog: true, child: child);

/// Marca del salto (ver `newRequest`).
int? _request(GoRouterState s) => s.extra is int ? s.extra! as int : null;

MealSlot? _meal(GoRouterState s) => MealSlot.values.where((m) => m.name == s.uri.queryParameters['m']).firstOrNull;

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
      GoRoute(path: ':id', builder: (_, s) => RecipeEditorPage(id: s.pathParameters['id']!, example: s.uri.queryParameters['ejemplo'] == '1')),
    ]),
    _tab('/objetivos', (_) => const GoalsPage()),
    // Fuerza
    _tab('/fuerza', (_) => const StrengthHomePage(), daily: true, routes: [
      GoRoute(path: 'programas', builder: (_, _) => const ProgramsPage()),
      GoRoute(path: 'rutinas/:id', builder: (_, s) => RoutineEditorPage(id: s.pathParameters['id']!)),
    ]),
    _tab('/fuerza/historial', (_) => const HistoryPage(), routes: [
      GoRoute(
        path: ':id',
        builder: (_, s) => WorkoutDetailPage(id: s.pathParameters['id']!, isNew: s.uri.queryParameters['nuevo'] == '1', exampleNote: s.uri.queryParameters['nota']),
      ),
    ]),
    _tab('/fuerza/ejercicios', (_) => const ExercisesPage(), routes: [
      GoRoute(path: ':id', builder: (_, s) => ExerciseDetailPage(id: s.pathParameters['id']!)),
    ]),
    // Cardio
    _tab('/cardio', (_) => const CardioHomePage()),
    _tab('/cardio/historial', (_) => const CardioHistoryPage(), daily: true, routes: [
      GoRoute(
        path: ':id',
        builder: (_, s) => ActivityDetailPage(id: s.pathParameters['id']!),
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
      (s) => MusclesPage(initialLayer: MapLayer.values.where((l) => l.name == s.uri.queryParameters['capa']).firstOrNull ?? MapLayer.sets),
      daily: true,
      routes: [GoRoute(path: ':id', builder: (_, s) => MusclePage(muscle: s.pathParameters['id']!))],
    ),
    _tab('/progreso/logros', (_) => const AwardsPage(), daily: true, routes: [
      GoRoute(path: 'rango/:part', builder: (_, s) => PartRankPage(part: s.pathParameters['part']!)),
      GoRoute(path: 'medallas', builder: (_, _) => const ShowcasePage()),
      GoRoute(path: 'marcas', builder: (_, _) => const RecordsPage()),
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
      GoRoute(path: '/login', builder: (_, _) => const LoginPage()),
      GoRoute(path: '/ajustes', builder: (_, _) => const SettingsPage()),
      GoRoute(path: '/ajustes/gimnasios', builder: (_, _) => const GymsPage()),
      GoRoute(path: '/ajustes/gimnasios/:id', builder: (_, s) => GymPage(id: s.pathParameters['id']!)),
      GoRoute(path: '/pasos', builder: (_, s) => StepsPage(initialDate: s.uri.queryParameters['d'])),
      GoRoute(path: '/perfil', builder: (_, _) => const BodyProfilePage()),
      GoRoute(path: '/progreso/revision', builder: (_, _) => const WeeklyReviewPage()),
      GoRoute(path: '/progreso/resumenes', builder: (_, _) => const RecapsPage()),
      GoRoute(
        path: '/progreso/resumen/:tipo/:desde',
        redirect: (_, s) => PeriodKind.from(s.pathParameters['tipo']) == null || !isDateKey(s.pathParameters['desde']) ? '/progreso' : null,
        builder: (_, s) => RecapPage(key: ValueKey(s.uri.path), period: Period.of(PeriodKind.from(s.pathParameters['tipo'])!, s.pathParameters['desde']!)),
      ),
      GoRoute(path: '/progreso/comparar', builder: (_, s) => ComparePage(key: ValueKey(s.uri.query), workoutId: s.uri.queryParameters['sesion'], activityId: s.uri.queryParameters['ruta'])),
      GoRoute(
        path: '/compartir/:tipo/:id',
        redirect: (_, s) => ShareKind.from(s.pathParameters['tipo']) == null ? '/' : null,
        builder: (_, s) => SharePage(
          key: ValueKey(s.uri.toString()),
          kind: ShareKind.from(s.pathParameters['tipo'])!,
          id: s.pathParameters['id']!,
          card: RecapCard.values.where((c) => c.name == s.uri.queryParameters['tarjeta']).firstOrNull,
        ),
      ),
      GoRoute(path: '/semana', builder: (_, s) => WeekPage(key: ValueKey(s.uri.query), next: s.uri.queryParameters['semana'] == 'proxima')),
      GoRoute(path: '/carrera', builder: (_, _) => const RacePage()),
      GoRoute(path: '/carrera/meta', builder: (_, s) => RaceFormPage(fixing: s.uri.queryParameters['corro'] == '1')),
      GoRoute(path: '/carrera/dia', builder: (_, _) => const RaceDayPage()),
      GoRoute(path: '/retos', builder: (_, _) => const GroupsPage()),
      GoRoute(path: '/retos/nuevo', builder: (_, _) => const GroupFormPage()),
      GoRoute(path: '/retos/entrar', builder: (_, _) => const GroupJoinPage()),
      GoRoute(path: '/retos/:codigo', builder: (_, s) => GroupPage(s.pathParameters['codigo']!, key: ValueKey(s.uri.path))),
      GoRoute(path: '/notificaciones', builder: (_, _) => const NotificationsPage()),
      // Entrenar, grabar y guardar ocupan toda la pantalla (sin barras), para no tocar nada
      // por error. Al minimizar se vuelve a donde se estaba.
      GoRoute(path: '/fuerza/entrenar', pageBuilder: (_, s) => _fullScreen(s, const WorkoutPage())),
      GoRoute(path: '/fuerza/previa/:id', builder: (_, s) => RoutinePreviewPage(id: s.pathParameters['id']!)),
      GoRoute(path: '/fuerza/editar/:id', builder: (_, s) => EditWorkoutPage(id: s.pathParameters['id']!)),
      GoRoute(path: '/fuerza/importar', builder: (_, _) => const ImportPage()),
      // Lo que se consulta desde la sesión en curso se abre sobre ella (ver `openDetail`).
      GoRoute(path: '/ver/fuerza/ejercicios/:id', builder: (_, s) => Scaffold(body: ExerciseDetailPage(id: s.pathParameters['id']!))),
      GoRoute(path: '/ver/fuerza/historial/:id', builder: (_, s) => Scaffold(body: WorkoutDetailPage(id: s.pathParameters['id']!))),
      GoRoute(path: '/ver/cardio/historial/:id', builder: (_, s) => Scaffold(body: ActivityDetailPage(id: s.pathParameters['id']!))),
      GoRoute(path: '/cardio/grabar', pageBuilder: (_, s) => _fullScreen(s, const RecordingPage())),
      GoRoute(path: '/cardio/guardar', pageBuilder: (_, s) => _fullScreen(s, const SaveActivityPage())),
      // Pantallas de diseño con datos simulados (solo en modo demostración, ver _previewPaths).
      GoRoute(path: '/escaner', builder: (_, _) => const BarcodeScannerPage(simulated: true)),
      GoRoute(path: '/ia/fuerza', builder: (_, s) => AiStrengthPage(estado: s.uri.queryParameters['estado'])),
      GoRoute(
        path: '/ia/comida',
        builder: (_, s) => AiMealTextPage(
          estado: s.uri.queryParameters['estado'],
          initialText: s.uri.queryParameters['texto'],
          target: (date: s.uri.queryParameters['d'], meal: _meal(s)),
        ),
      ),
      GoRoute(
        path: '/ia/foto',
        builder: (_, s) => AiPhotoPage(estado: s.uri.queryParameters['estado'], target: (date: s.uri.queryParameters['d'], meal: _meal(s))),
      ),
      GoRoute(path: '/carga/alerta', builder: (_, _) => const FatigueAlertPage()),
      GoRoute(path: '/carga/alerta/:id', builder: (_, s) => FatigueAlertPage(key: ValueKey(s.pathParameters['id']), id: s.pathParameters['id'])),
      GoRoute(path: '/metas', builder: (_, s) => DayTargetsPage(rest: s.uri.queryParameters['dia'] == 'descanso')),
      GoRoute(
        path: '/diario/comida/:slot',
        builder: (_, s) => MealDetailPage(
          slot: MealSlot.values.where((m) => m.name == s.pathParameters['slot']).firstOrNull ?? MealSlot.almuerzo,
          date: s.uri.queryParameters['d'],
          example: s.uri.queryParameters['ejemplo'] == '1',
        ),
      ),
      GoRoute(path: '/cardio/manual', builder: (_, s) => ManualCardioPage(example: s.uri.queryParameters['ejemplo'] == '1', id: s.uri.queryParameters['id'])),
      GoRoute(path: '/cardio/reloj', builder: (_, s) => WatchImportPage(connected: s.uri.queryParameters['estado'] == 'conectado')),
      GoRoute(path: '/cardio/archivo', builder: (_, s) => FitUploadPage(estado: s.uri.queryParameters['estado'])),
      GoRoute(
        path: _termsPath,
        builder: (_, s) => TermsPage(state: s.uri.queryParameters['estado']),
      ),
      GoRoute(
        path: '/bienvenida/cuestionario',
        builder: (_, s) => OnboardingPage(
          step: (int.tryParse(s.uri.queryParameters['paso'] ?? '') ?? 0).clamp(0, 2),
          example: s.uri.queryParameters['ejemplo'] == '1',
          missing: s.uri.queryParameters['estado'] == 'falta',
          welcome: s.uri.queryParameters['nuevo'] == '1',
        ),
      ),
      GoRoute(
        path: '/bienvenida/plan',
        builder: (_, s) => WeeklyPlanPage(accepted: s.uri.queryParameters['estado'] == 'listo', welcome: s.uri.queryParameters['nuevo'] == '1'),
      ),
      GoRoute(path: '/bienvenida/listo', builder: (_, _) => const FirstLogPage()),
      GoRoute(path: '/ajustes/creditos', builder: (_, _) => const CreditsPage()),
      GoRoute(path: '/ajustes/datos', builder: (_, _) => const PrivacyPage()),
      GoRoute(path: '/ajustes/datos/eliminar', builder: (_, s) => DeleteAccountPage(example: s.uri.queryParameters['ejemplo'] == '1')),
      GoRoute(path: '/premium', builder: (_, s) => PremiumPage(estado: s.uri.queryParameters['estado'])),
      GoRoute(path: '/premium/suscripcion', builder: (_, s) => SubscriptionPage(canceled: s.uri.queryParameters['estado'] == 'cancelada')),
      GoRoute(path: '/comunidad/publicar', builder: (_, s) => ComposePostPage(initialKind: s.uri.queryParameters['tipo'], example: s.uri.queryParameters['ejemplo'] == '1')),
      GoRoute(path: '/comunidad/usuario/:id', builder: (_, s) => UserProfilePage(id: s.pathParameters['id']!)),
      GoRoute(path: '/comunidad/post/:id', builder: (_, s) => PostDetailPage(id: s.pathParameters['id']!)),
      GoRoute(
        path: '/comunidad/post/:id/agregar',
        builder: (_, s) => AddPostPage(id: s.pathParameters['id']!, done: s.uri.queryParameters['estado'] == 'listo', repeated: s.uri.queryParameters['estado'] == 'repetido'),
      ),
      GoRoute(
        path: '/comunidad/post/:id/receta',
        builder: (_, s) => AddRecipePage(id: s.pathParameters['id']!, done: s.uri.queryParameters['estado'] == 'listo', goalsMet: s.uri.queryParameters['estado'] == 'metas'),
      ),
      GoRoute(
        path: '/comunidad/post/:id/reportar',
        builder: (_, s) => ReportPostPage(id: s.pathParameters['id']!, done: s.uri.queryParameters['estado'] == 'listo', selected: int.tryParse(s.uri.queryParameters['motivo'] ?? '')),
      ),
      // Una rama por sección: al cambiar a otra conserva su pantalla, su posición y lo escrito.
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(location: state.uri.path, shell: shell),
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
