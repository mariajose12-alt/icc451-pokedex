import 'package:flutter/foundation.dart';
import 'package:pokedex/core/network/network_exceptions.dart';

/// ¿Puede arreglarse solo con esperar y volver a intentar?
/// RateLimit no: insistir solo gastaría más cuota de la hora.
bool isTransientError(PokeApiException error) {
  return switch (error) {
    NoConnectionException() ||
    RequestTimeoutException() ||
    ServerErrorException() => true,
    RateLimitException() ||
    GraphQlResponseException() ||
    UnexpectedNetworkException() => false,
  };
}

/// Esperas por defecto antes de cada reintento: 1, 2 y 4 s.
/// Cada espera es el doble de la anterior (backoff exponencial) y hay
/// 3 como máximo, así que un recurso se intenta 4 veces en total
/// (RNF-RES-02, PS-10). Son esperas cortas a propósito: un fallo pasajero
/// suele resolverse en segundos y el usuario no debe esperar de más.
const List<Duration> defaultBackoffDelays = <Duration>[
  Duration(seconds: 1),
  Duration(seconds: 2),
  Duration(seconds: 4),
];

/// Ejecuta [action] y, si falla por algo pasajero, la repite esperando cada
/// vez más (backoff, RNF-RES-02). Hay un reintento por cada elemento de
/// [delays]. Lo que no se arregla esperando se lanza de inmediato.
Future<T> retryTransient<T>(
  Future<T> Function() action, {
  required List<Duration> delays,
  required String what,
}) async {
  var attempt = 0;

  while (true) {
    try {
      return await action();
    } on PokeApiException catch (error) {
      final canRetry = isTransientError(error) && attempt < delays.length;
      if (!canRetry) {
        rethrow;
      }

      final delay = delays[attempt];
      attempt++;
      debugPrint(
        'Sync: falló $what ($error). '
        'Reintento $attempt/${delays.length} en ${delay.inSeconds} s',
      );
      await Future<void>.delayed(delay);
    }
  }
}
