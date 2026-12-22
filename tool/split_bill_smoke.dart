import '../lib/split_bill.dart';

void expect(bool condition, String name) {
  if (!condition) throw StateError('FAIL: $name');
  print('PASS: $name');
}

void rejects(void Function() test, String name) {
  try { test(); } on FormatException { print('PASS: $name'); return; }
  throw StateError('FAIL: $name');
}

void main() {
  final order = <String, dynamic>{'total': 28.50, 'items': [
    {'name': 'Tamal', 'quantity': 3, 'unitPrice': 6},
    {'name': 'Chicharrón', 'quantity': 1, 'unitPrice': 8},
    {'name': 'Café', 'quantity': 1, 'unitPrice': 2.5},
  ]};
  var bill = SplitBill.fromOrder(order);
  expect(bill.units.length == 5 && bill.pendingCents == 2850, 'unidades y centimos');
  bill = bill.addGroup().move('0:0', 1).move('1:0', 1).move('0:1', 2).move('2:0', 2).move('0:2', 3);
  expect(bill.groupTotal(1) == 1400 && bill.groupTotal(2) == 850 && bill.groupTotal(3) == 600, 'totales por grupo');
  expect(bill.pendingCents == 0 && !bill.canClose, 'asignar no equivale a cobrar');
  bill = bill.move('0:2', 0);
  expect(bill.pendingCents == 600 && bill.groupTotal(3) == 0, 'devolver unidad');
  bill = bill.move('0:2', 3).pay(1, 'Mesero', DateTime.utc(2026));
  rejects(() => bill.move('0:0', 2), 'no mover desde grupo pagado');
  rejects(() => bill.move('0:1', 1), 'no mover hacia grupo pagado');
  rejects(() => bill.pay(1, 'Mesero', DateTime.utc(2026)), 'no duplicar cobro');
  expect(bill.paidCents == 1400 && !bill.canClose, 'cobro parcial');
  final restored = SplitBill.fromOrder({...order, 'splitPayment': bill.toMap()});
  expect(restored.paidCents == 1400 && restored.revision == bill.revision, 'recuperar division persistida');
  bill = restored.pay(2, 'Mesero', DateTime.utc(2026)).pay(3, 'Mesero', DateTime.utc(2026));
  expect(bill.canClose && bill.paidCents == 2850, 'cierre solo al cuadrar y cobrar');
  rejects(() => SplitBill.fromOrder({...order, 'total': 29}), 'rechazar total con recargo no asignado');
  rejects(() => SplitBill.fromOrder({...order, 'items': [{'name':'Otro','quantity':1,'unitPrice':28.50}], 'splitPayment': bill.toMap()}), 'rechazar pedido modificado');
  final bad = bill.toMap(); (bad['groups'] as Map)['2']['units'] = ['0:0'];
  rejects(() => SplitBill.fromOrder({...order, 'splitPayment': bad}), 'rechazar asignacion duplicada');
}
