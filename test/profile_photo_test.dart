import 'package:cesarin_pedidos/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('agrega una versión a la foto sin perder sus parámetros', () {
    final refreshed = Uri.parse(
      cacheBustedPhotoUrl(
        'https://lh3.googleusercontent.com/photo?size=96',
        1234,
      ),
    );

    expect(refreshed.queryParameters['size'], '96');
    expect(refreshed.queryParameters['cesarin_refresh'], '1234');
  });

  test('reemplaza la versión anterior al volver a actualizar', () {
    final refreshed = Uri.parse(
      cacheBustedPhotoUrl(
        'https://lh3.googleusercontent.com/photo?cesarin_refresh=1',
        2,
      ),
    );

    expect(refreshed.queryParameters['cesarin_refresh'], '2');
  });
}
