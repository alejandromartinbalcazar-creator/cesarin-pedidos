import 'package:cesarin_pedidos/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('muestra solo el primer nombre en la interfaz operativa', () {
    expect(firstName('Alejandro Balcázar Antialón'), 'Alejandro');
    expect(firstName('  María   López  '), 'María');
    expect(firstName(null), 'Usuario');
    expect(auditFirstName(null), 'Sin dato');
  });
}
