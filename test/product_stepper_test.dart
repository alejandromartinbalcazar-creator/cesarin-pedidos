import 'package:cesarin_pedidos/catalog.dart';
import 'package:cesarin_pedidos/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('actualiza una cantidad escrita sin depender de enviar el teclado',
      (tester) async {
    var quantity = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: ProductStepper(
              product: catalog.first,
              quantity: quantity,
              onQuantityChanged: (value) => setState(() => quantity = value),
            ),
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextFormField), '20');
    await tester.pump();

    expect(quantity, 20);
  });
}
