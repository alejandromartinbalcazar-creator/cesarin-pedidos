import 'package:cesarin_pedidos/catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('los tamales regulares cuestan seis soles', () {
    expect(catalog.singleWhere((product) => product.name == 'Tamal de chancho').price, 6);
    expect(catalog.singleWhere((product) => product.name == 'Tamal de pollo').price, 6);
  });

  test('el catálogo inicial tiene productos y precios positivos', () {
    expect(catalog, isNotEmpty);
    expect(catalog.every((product) => product.price > 0), isTrue);
  });

  test('los precios del chicharrón están redondeados', () {
    final kilo = catalog.singleWhere(
      (product) => product.name == '1 kg de chicharrón',
    );
    final medioKilo = catalog.singleWhere(
      (product) => product.name == '1/2 kg de chicharrón',
    );

    expect(kilo.price, 100);
    expect(medioKilo.price, 50);
  });

  test('incluye la porción de chicharrón', () {
    final portion = catalog.singleWhere(
      (product) => product.name == 'Porción de chicharrón',
    );
    expect(portion.price, 20);
    expect(portion.category, 'Chicharrón');
  });
}
