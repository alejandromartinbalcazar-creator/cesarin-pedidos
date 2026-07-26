import 'package:cesarin_pedidos/catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('el catálogo inicial tiene productos y precios positivos', () {
    expect(catalog, isNotEmpty);
    expect(catalog.every((product) => product.price > 0), isTrue);
  });
}
