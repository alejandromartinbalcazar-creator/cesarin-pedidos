class Product {
  const Product(
      {required this.name,
      required this.price,
      required this.category,
      this.description,
      this.id,
      this.active = true});

  final String name;
  final double price;
  final String category;
  final String? description;
  final String? id;
  final bool active;

  /// Mantiene la identidad del producto aunque Gerencia cambie su nombre.
  String get productId => id ?? productKey(name);
}

String productKey(String value) => value
    .toLowerCase()
    .trim()
    .replaceAll(RegExp(r'[^a-z0-9áéíóúñü]+'), '_')
    .replaceAll(RegExp(r'^_+|_+$'), '');

/// Combina el catálogo que viene con la aplicación y los cambios guardados
/// por Gerencia. Los productos inactivos no aparecen al tomar pedidos.
List<Product> mergeCatalogWithOverrides(Iterable<Product> overrides) {
  final pending = <String, Product>{
    for (final product in overrides) product.productId: product,
  };
  final result = <Product>[];
  for (final base in catalog) {
    final product = pending.remove(base.productId) ?? base;
    if (product.active) result.add(product);
  }
  result.addAll(pending.values.where((product) => product.active));
  return result;
}

/// Calcula el precio que se muestra y guarda en una nueva orden según la
/// modalidad de atención. Los demás productos mantienen su precio de lista.
double priceForOrderLocation(Product product, String location) {
  final normalizedLocation =
      location.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  final takeaway = normalizedLocation.contains('para llevar') ||
      normalizedLocation.contains('delivery');
  if (takeaway) {
    switch (product.productId) {
      case 'tamal_de_chancho':
      case 'tamal_de_pollo':
        return 5;
      case 'tamal_xl':
        return 8;
    }
  }
  return product.price;
}

const catalog = <Product>[
  Product(name: 'Tamal de chancho', price: 6, category: 'Tamales'),
  Product(name: 'Tamal de pollo', price: 6, category: 'Tamales'),
  // Precio de mesa. Para llevar y Delivery usan una tarifa especial en
  // OrderEditor: S/ 5 para tamales regulares y S/ 8 para Tamal XL.
  Product(name: 'Tamal XL', price: 9, category: 'Tamales'),
  Product(
      name: '1 kg de chicharrón',
      price: 100,
      category: 'Chicharrón',
      description: 'Incluye chicharrón, camote frito y sarsa'),
  Product(
      name: '1/2 kg de chicharrón',
      price: 50,
      category: 'Chicharrón',
      description: 'Incluye chicharrón, camote frito y sarsa'),
  Product(
      name: '1/4 kg de chicharrón',
      price: 25,
      category: 'Chicharrón',
      description: 'Incluye chicharrón, camote frito y sarsa'),
  Product(
      name: 'Combo Cesarín',
      price: 20,
      category: 'Combos',
      description:
          'Tamal Cesarín, chicharrón, camote frito, sarsa, café y pan'),
  Product(
      name: 'Desayuno maleño',
      price: 9,
      category: 'Combos',
      description: 'Tamal Cesarín, sarsa, pan y café'),
  Product(
      name: 'Combo 10 de 10',
      price: 10,
      category: 'Combos',
      description: 'Pan con chicharrón, sarsa y café o infusión'),
  Product(
      name: 'Pan con chicharrón',
      price: 8,
      category: 'Panes',
      description: 'Chicharrón, camote frito, pan y sarsa'),
  Product(
      name: 'Pan con salchicha',
      price: 6,
      category: 'Panes',
      description: 'Salchicha, camote frito y pan'),
  Product(
      name: 'Pan con relleno',
      price: 5,
      category: 'Panes',
      description: 'Relleno, pan y sarsa'),
  Product(name: 'Café', price: 2.50, category: 'Bebidas'),
  Product(name: 'Pan (2 unidades)', price: 1, category: 'Extras'),
  Product(name: 'Porción de camote', price: 5, category: 'Extras'),
  Product(
      name: 'Sarsa (Cebolla) taper chico', price: 2, category: 'Extras'),
  Product(
      name: 'Sarsa (Cebolla) taper mediano', price: 3, category: 'Extras'),
  Product(name: 'Café con leche', price: 4, category: 'Bebidas'),
  Product(name: 'Infusión', price: 2.50, category: 'Bebidas'),
  Product(name: 'Jugo natural', price: 6, category: 'Bebidas'),
  Product(
      name: 'Porción de chicharrón',
      price: 20,
      category: 'Chicharrón',
      description: 'Incluye chicharrón, camote frito y sarsa'),
];
