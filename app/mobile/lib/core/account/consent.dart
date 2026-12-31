/// Aceptación de los términos de uso y del tratamiento de los datos de salud (R30.5,
/// RNF-17). Se guarda con la versión del texto y la fecha.
library;

import '../common/date.dart';

/// Versión vigente del texto. Al cambiarlo se sube, y la app vuelve a pedir la aceptación.
///
/// 1.1 (31-12-2026): qué ve el grupo de un reto.
const termsVersion = '1.1';

class Consent {
  const Consent({required this.version, required this.date, this.dataProcessing = true});

  static Consent? fromMap(Object? data) {
    if (data is! Map) return null;
    final version = data['termsVersion'];
    final date = data['grantedAt'];
    if (version is! String || date is! String || !isDateKey(date)) return null;
    return Consent(version: version, date: date, dataProcessing: data['dataProcessing'] == true);
  }

  final String version;

  /// Día en que se aceptó (YYYY-MM-DD).
  final String date;

  /// Aceptó que se traten sus datos de salud.
  final bool dataProcessing;

  /// Vale para la versión vigente.
  bool get current => version == termsVersion && dataProcessing;

  Map<String, dynamic> toMap() => {'termsVersion': version, 'grantedAt': date, 'dataProcessing': dataProcessing};
}
