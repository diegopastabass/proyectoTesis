/// Fallas al cargar: el mensaje que se muestra, los reintentos automáticos y el botón
/// "Reintentar", que funciona desde cualquier pantalla.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;

/// Reintentos solos ante un problema pasajero: cuatro, en unos 3 segundos. Después se
/// muestra la falla con su botón, en vez de seguir en "Cargando…".
Duration? retryQuickly(int count, Object error) => ProviderContainer.defaultRetry(count, error, maxRetries: 4);

/// Recuerda qué datos no se pudieron cargar, para volver a pedirlos todos juntos: una
/// pantalla junta varios y no sabe cuál falló.
final class FailedProviders extends ProviderObserver {
  final _failed = <ProviderBase<Object?>>{};

  @override
  void providerDidFail(ProviderObserverContext context, Object error, StackTrace stackTrace) => _failed.add(context.provider);

  void retry(WidgetRef ref) {
    final again = _failed.toList();
    _failed.clear();
    again.forEach(ref.invalidate);
  }
}

final failedProviders = FailedProviders();

final _code = RegExp(r'^\[([\w-]+)/([\w-]+)\]');

const _offline = 'No hay conexión. Revisa tu internet y prueba otra vez.';

/// Lo que se le dice al usuario. Los errores de Firebase y de la red llegan en inglés y
/// con códigos: se traducen los que puede resolver, y el resto queda en una frase simple.
String errorMessage(Object e) {
  final text = '$e'.replaceFirst(RegExp(r'^(Exception|Bad state): '), '');
  final code = _code.firstMatch(text)?[2];
  if (code == null) {
    final network = text.startsWith('SocketException') || text.startsWith('ClientException') || text.contains('Failed host lookup') || text.startsWith('TimeoutException');
    return network ? _offline : text;
  }
  return switch (code) {
    'unavailable' || 'network-request-failed' || 'deadline-exceeded' => _offline,
    'permission-denied' || 'unauthenticated' || 'user-token-expired' => 'Tu sesión ya no tiene acceso a estos datos. Cierra sesión en Ajustes y vuelve a entrar.',
    'resource-exhausted' || 'too-many-requests' => 'Hoy se alcanzó el límite de uso. Prueba más tarde.',
    _ => 'Algo falló ($code). Prueba otra vez.',
  };
}
