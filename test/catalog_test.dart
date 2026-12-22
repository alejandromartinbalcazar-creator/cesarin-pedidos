import 'package:cesarin_pedidos/catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('los tamales regulares cuestan seis soles', () {
    expect(catalog.singleWhere((product) => product.name == 'Tamal de chancho').price, 6);
    expect(catalog.singleWhere((product) => product.name == 'Tamal de pollo').price, 6);
  });

  test('el Tamal XL de mesa cuesta nueve soles', () {
    final tamalXl = catalog.singleWhere((product) => product.name == 'Tamal XL');
    expect(tamalXl.price, 9);
    expect(priceForOrderLocation(tamalXl, 'Mesa 4'), 9);
  });

  test('Para llevar y Delivery aplican tarifa especial a tamales', () {
    final chancho =
        catalog.singleWhere((product) => product.name == 'Tamal de chancho');
    final pollo =
        catalog.singleWhere((product) => product.name == 'Tamal de pollo');
    final tamalXl = catalog.singleWhere((product) => product.name == 'Tamal XL');

    for (final location in ['Para llevar', 'Delivery']) {
      expect(priceForOrderLocation(chancho, location), 5);
      expect(priceForOrderLocation(pollo, location), 5);
      expect(priceForOrderLocation(tamalXl, location), 8);
    }
  });

  test('la tarifa especial tolera detalles añadidos a la modalidad', () {
    final chancho =
        catalog.singleWhere((product) => product.name == 'Tamal de chancho');
    final tamalXl = catalog.singleWhere((product) => product.name == 'Tamal XL');

    expect(priceForOrderLocation(chancho, ' Para llevar · Ana '), 5);
    expect(priceForOrderLocation(tamalXl, 'Delivery - Calle 123'), 8);
  });

  test('un producto renombrado conserva la tarifa especial por su id', () {
    const renamed = Product(
        id: 'tamal_de_chancho',
        name: 'Tamal Césarín de chancho',
        price: 6,
        category: 'Tamales');

    expect(priceForOrderLocation(renamed, 'Para llevar'), 5);
  });

  test('un producto desactivado no se ofrece en el catálogo combinado', () {
    final tamal =
        catalog.singleWhere((product) => product.name == 'Tamal de pollo');
    final products = mergeCatalogWithOverrides([
      Product(
          id: tamal.productId,
          name: tamal.name,
          price: tamal.price,
          category: tamal.category,
          active: false),
    ]);

    expect(products.any((product) => product.productId == tamal.productId),
        isFalse);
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

  test('incluye sarsas en la categoría Extras', () {
    final chico = catalog.singleWhere(
      (product) => product.name == 'Sarsa (Cebolla) taper chico',
    );
    final mediano = catalog.singleWhere(
      (product) => product.name == 'Sarsa (Cebolla) taper mediano',
    );
    expect(chico.price, 2);
    expect(mediano.price, 3);
    expect(chico.category, 'Extras');
    expect(mediano.category, 'Extras');
  });
}
