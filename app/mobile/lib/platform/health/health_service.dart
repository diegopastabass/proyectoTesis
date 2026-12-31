import '../../core/activity/models.dart';
import '../../core/suggestions/readiness.dart' show SleepSpan;
import '../../l10n/l10n.dart';
import '../capability.dart';

/// Tipos de dato de salud que la app podría leer.
enum HealthMetric { steps, heartRate, activeEnergy, workouts, bodyMass, sleep }

/// Acceso a la base de salud del sistema (Apple Salud en iOS, Health Connect en Android).
///
/// Notas de HealthKit que la implementación debe respetar:
/// - Si el usuario niega la lectura, iOS no lo informa: las consultas devuelven
///   vacío. Por eso [status] solo puede afirmar `notDetermined` o "ya se pidió".
/// - Los totales de días pasados cambian cuando el reloj sincroniza más tarde:
///   conviene volver a leer los últimos días al abrir la app.
/// - Los pasos se piden agregados por día (HKStatisticsCollectionQuery), que
///   descuenta duplicados entre el iPhone y el Apple Watch.
abstract interface class HealthService {
  /// Nombre a mostrar: "Apple Salud", "Health Connect".
  String get providerName;

  Future<CapabilityStatus> status();

  /// Muestra la hoja de permisos del sistema para los tipos indicados.
  Future<CapabilityStatus> requestAccess(Set<HealthMetric> metrics);

  /// Total de pasos por día local, entre `from` y `to` (YYYY-MM-DD, inclusive).
  Future<List<DailySteps>> dailySteps({required String from, required String to});

  /// Pasos de cada hora del día `date` (hasta la hora actual si es hoy).
  Future<List<HourlySteps>> hourlySteps(String date);

  Future<List<HeartRateSample>> heartRate({required DateTime from, required DateTime to});

  /// Entrenamientos registrados por el reloj u otras apps.
  Future<List<ActivitySession>> sessions({required DateTime from, required DateTime to});

  /// Tramos de sueño, o de tiempo en la cama si no hay reloj.
  Future<List<SleepSpan>> sleep({required DateTime from, required DateTime to});
}

/// Implementación por defecto mientras no se integre HealthKit (ver docs/arquitectura).
class UnavailableHealthService implements HealthService {
  const UnavailableHealthService({this.currentStatus = CapabilityStatus.notImplemented});

  final CapabilityStatus currentStatus;

  @override
  String get providerName => l10n.common.appleHealth;

  @override
  Future<CapabilityStatus> status() async => currentStatus;

  @override
  Future<CapabilityStatus> requestAccess(Set<HealthMetric> metrics) async => currentStatus;

  @override
  Future<List<DailySteps>> dailySteps({required String from, required String to}) async => const [];

  @override
  Future<List<HourlySteps>> hourlySteps(String date) async => const [];

  @override
  Future<List<HeartRateSample>> heartRate({required DateTime from, required DateTime to}) async => const [];

  @override
  Future<List<ActivitySession>> sessions({required DateTime from, required DateTime to}) async => const [];

  @override
  Future<List<SleepSpan>> sleep({required DateTime from, required DateTime to}) async => const [];
}
