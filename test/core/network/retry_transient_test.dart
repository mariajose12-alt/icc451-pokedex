import 'package:flutter_test/flutter_test.dart';
import 'package:pokedex/core/network/network_exceptions.dart';
import 'package:pokedex/core/network/retry_transient.dart';

// RNF-RES-02: reintentos con backoff exponencial y límite máximo de intentos.
void main() {
  // Esperas en cero para que la prueba no tarde segundos de verdad.
  const sinEspera = <Duration>[Duration.zero, Duration.zero, Duration.zero];

  test('las esperas por defecto son exponenciales: 1, 2 y 4 s', () {
    expect(defaultBackoffDelays, const [
      Duration(seconds: 1),
      Duration(seconds: 2),
      Duration(seconds: 4),
    ]);

    // Cada espera es el doble de la anterior.
    for (var i = 1; i < defaultBackoffDelays.length; i++) {
      expect(
        defaultBackoffDelays[i].inSeconds,
        defaultBackoffDelays[i - 1].inSeconds * 2,
      );
    }
  });

  test('un error pasajero se reintenta hasta tener éxito', () async {
    var llamadas = 0;

    final resultado = await retryTransient<String>(
      () async {
        llamadas++;
        if (llamadas < 3) {
          throw const NoConnectionException();
        }
        return 'ok';
      },
      delays: sinEspera,
      what: 'prueba',
    );

    expect(resultado, 'ok');
    expect(llamadas, 3);
  });

  test('respeta el máximo: 1 intento inicial + 3 reintentos', () async {
    var llamadas = 0;

    await expectLater(
      retryTransient<void>(
        () async {
          llamadas++;
          throw const ServerErrorException(503);
        },
        delays: sinEspera,
        what: 'prueba',
      ),
      throwsA(isA<ServerErrorException>()),
    );

    expect(llamadas, 4);
  });

  test('el límite de solicitudes (429) no se reintenta', () async {
    var llamadas = 0;

    await expectLater(
      retryTransient<void>(
        () async {
          llamadas++;
          throw const RateLimitException();
        },
        delays: sinEspera,
        what: 'prueba',
      ),
      throwsA(isA<RateLimitException>()),
    );

    expect(llamadas, 1);
  });
}
