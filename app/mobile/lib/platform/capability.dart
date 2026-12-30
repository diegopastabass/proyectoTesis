/// Funciones del sistema que la app puede usar y su estado de permiso.
///
/// Cada función del sistema se expone con un servicio abstracto
/// (`HealthService`, `LocationService`, `PedometerService`) y se elige la
/// implementación en `platform_providers.dart`. Las pantallas nunca llaman a
/// HealthKit ni a CoreLocation directamente: así se pueden probar con dobles,
/// usar en la web (que no tiene esas APIs) y cambiar de paquete sin tocar la UI.
library;

import '../l10n/l10n.dart';

enum Capability {
  /// Apple Salud: pasos, frecuencia cardiaca, entrenamientos del Apple Watch.
  health,

  /// Podómetro del teléfono (CoreMotion), en vivo.
  pedometer,

  /// GPS para registrar rutas de cardio.
  location,

  /// Cámara para leer códigos de barras.
  camera,

  /// Recordatorios locales para registrar comidas y entrenar.
  notifications;

  String get label => l10n.terms.capability(this);

  String get purpose => l10n.terms.capabilityPurpose(this);
}

enum CapabilityStatus {
  /// La plataforma no la ofrece (por ejemplo, Apple Salud en la web).
  unsupported,

  /// Prevista en la arquitectura, pero aún no hay implementación nativa.
  notImplemented,

  /// Aún no se pide permiso.
  notDetermined,

  /// El usuario negó el permiso (se puede cambiar en Ajustes de iOS).
  denied,

  granted;

  bool get usable => this == CapabilityStatus.granted;
}

/// Error común de los servicios de plataforma.
class CapabilityException implements Exception {
  const CapabilityException(this.capability, this.status, [this.message]);

  final Capability capability;
  final CapabilityStatus status;
  final String? message;

  @override
  String toString() => message ?? '${capability.label}: ${status.name}';
}
