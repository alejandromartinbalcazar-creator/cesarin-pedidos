import 'dart:convert';

/// Monetary values are integer cents and each physical unit has its own ID.
class SplitUnit {
  const SplitUnit(this.id, this.name, this.cents);
  final String id;
  final String name;
  final int cents;
}

class SplitGroup {
  const SplitGroup(
    this.id,
    this.units, {
    this.paid = false,
    this.paidBy,
    this.paidAt,
  });
  final int id;
  final List<String> units;
  final bool paid;
  final String? paidBy;
  final String? paidAt;

  Map<String, dynamic> toMap() => {
    'id': id,
    'units': units,
    'paid': paid,
    if (paidBy != null) 'paidBy': paidBy,
    if (paidAt != null) 'paidAt': paidAt,
  };
}

class SplitBill {
  SplitBill._(
    this.units,
    this.total,
    this.signature,
    this.groups,
    this.revision, [
    this.action = const {},
  ]);
  final List<SplitUnit> units;
  final int total;
  final String signature;
  final List<SplitGroup> groups;
  final int revision;
  final Map<String, dynamic> action;

  static int cents(dynamic value) {
    if (value is! num || !value.isFinite || value < 0) {
      throw const FormatException('Importe inválido.');
    }
    final scaled = value * 100;
    if ((scaled - scaled.round()).abs() > 0.00001) {
      throw const FormatException('Importe con más de dos decimales.');
    }
    return scaled.round();
  }

  factory SplitBill.fromOrder(Map<String, dynamic> order) {
    final raw = order['items'];
    if (raw is! List || raw.isEmpty)
      throw const FormatException('Pedido sin productos.');
    final units = <SplitUnit>[];
    for (var i = 0; i < raw.length; i++) {
      final row = raw[i];
      if (row is! Map ||
          row['name'] is! String ||
          row['quantity'] is! num ||
          row['quantity'] <= 0 ||
          row['quantity'] % 1 != 0 ||
          row['quantity'] > 1000) {
        throw const FormatException('Cantidad o producto inválido.');
      }
      final price = cents(row['unitPrice']);
      for (var j = 0; j < (row['quantity'] as num).toInt(); j++) {
        units.add(SplitUnit('$i:$j', row['name'] as String, price));
      }
    }
    final total = cents(order['total']);
    if (total <= 0 || units.fold<int>(0, (s, u) => s + u.cents) != total) {
      throw const FormatException(
        'Los productos no suman el total. Revisa recargos o descuentos antes de dividir.',
      );
    }
    final signature = jsonEncode(
      units.map((u) => [u.id, u.name, u.cents]).toList(),
    );
    final saved = order['splitPayment'];
    if (saved == null) {
      return SplitBill._(units, total, signature, [
        const SplitGroup(1, []),
        const SplitGroup(2, []),
      ], 0);
    }
    if (saved is! Map ||
        saved['version'] != 2 ||
        saved['signature'] != signature ||
        saved['revision'] is! int ||
        saved['groups'] is! Map || saved['action'] is! Map || saved['assignments'] is! Map) {
      throw const FormatException(
        'El pedido cambió o el cobro dividido es inválido.',
      );
    }
    final groups = <SplitGroup>[];
    final ids = <int>{};
    final assigned = <String>{};
    final known = units.map((u) => u.id).toSet();
    final groupMap = saved['groups'] as Map;
    if (groupMap.length < 2 || groupMap.length > 20) {
      throw const FormatException('Cantidad de grupos inválida.');
    }
    for (var i = 1; i <= groupMap.length; i++) {
      final row = groupMap['$i'];
      if (row is! Map ||
          row['id'] is! int ||
          row['id'] != i ||
          !ids.add(row['id'] as int) ||
          row['units'] is! List ||
          row['paid'] is! bool) {
        throw const FormatException('Grupo inválido.');
      }
      final members = <String>[];
      for (final id in row['units'] as List) {
        if (id is! String || !known.contains(id) || !assigned.add(id)) {
          throw const FormatException('Producto duplicado o inválido.');
        }
        members.add(id);
      }
      final amount = units.where((u) => members.contains(u.id)).fold<int>(0, (s, u) => s + u.cents);
      if (row['cents'] != amount) {
        throw const FormatException('Importe de grupo inconsistente.');
      }
      if (row['paid'] == true && members.isEmpty)
        throw const FormatException('Grupo pagado vacío.');
      groups.add(
        SplitGroup(
          row['id'] as int,
          members,
          paid: row['paid'] as bool,
          paidBy: row['paidBy'] as String?,
          paidAt: row['paidAt'] as String?,
        ),
      );
    }
    if (groups.isEmpty) throw const FormatException('No hay grupos.');
    final restored = SplitBill._(
      units, total, signature, groups, saved['revision'] as int,
      Map<String, dynamic>.from(saved['action'] as Map),
    );
    final expected = restored.assignments;
    final recorded = saved['assignments'] as Map;
    if (recorded.length != expected.length ||
        expected.entries.any((e) => recorded[e.key] != e.value) ||
        restored.paidCents != saved['paidCents'] ||
        restored.pendingCents != saved['pendingCents'] ||
        restored.hasPaid != saved['hasPaid'] ||
        restored.canClose != saved['completed']) {
      throw const FormatException('El registro de grupos no cuadra.');
    }
    return restored;
  }

  int groupOf(String id) =>
      groups.where((g) => g.units.contains(id)).firstOrNull?.id ?? 0;
  List<SplitUnit> get unassigned =>
      units.where((u) => groupOf(u.id) == 0).toList();
  int get pendingCents => unassigned.fold(0, (s, u) => s + u.cents);
  int groupTotal(int group) =>
      units.where((u) => groupOf(u.id) == group).fold(0, (s, u) => s + u.cents);
  int get paidCents =>
      groups.where((g) => g.paid).fold(0, (s, g) => s + groupTotal(g.id));
  bool get hasPaid => groups.any((g) => g.paid);
  bool get canClose =>
      unassigned.isEmpty &&
      groups.where((g) => g.units.isNotEmpty).every((g) => g.paid) &&
      paidCents == total;

  Map<String, int> get assignments => {
    for (final group in groups)
      for (final unit in group.units) unit: group.id,
  };

  SplitBill _next(List<SplitGroup> next, Map<String, dynamic> action) =>
      SplitBill._(units, total, signature, next, revision + 1, action);
  SplitBill addGroup() {
    if (groups.length >= 20)
      throw const FormatException('Máximo de 20 grupos.');
    final id = groups.fold<int>(0, (max, g) => g.id > max ? g.id : max) + 1;
    return _next([...groups, SplitGroup(id, const [])], {'type': 'add', 'group': id});
  }

  SplitBill move(String id, int target) {
    if (!units.any((u) => u.id == id))
      throw const FormatException('Producto desconocido.');
    final origin = groupOf(id);
    if (origin == target) return this;
    if (groups.any((g) => (g.id == origin || g.id == target) && g.paid)) {
      throw const FormatException('No se puede modificar un grupo pagado.');
    }
    if (target != 0 && !groups.any((g) => g.id == target))
      throw const FormatException('Grupo desconocido.');
    return _next(
      groups.map((g) {
        if (g.id == target) return SplitGroup(g.id, [...g.units, id]);
        if (g.id == origin)
          return SplitGroup(g.id, g.units.where((u) => u != id).toList());
        return g;
      }).toList(),
      {'type': 'move', 'id': id, 'line': int.parse(id.split(':')[0]), 'unit': int.parse(id.split(':')[1]), 'from': origin, 'to': target},
    );
  }

  SplitBill pay(int id, String by, DateTime at) {
    final group = groups.where((g) => g.id == id).firstOrNull;
    if (group == null || group.units.isEmpty || group.paid)
      throw const FormatException('Grupo vacío o ya pagado.');
    return _next(
      groups
          .map(
            (g) => g.id != id
                ? g
                : SplitGroup(
                    g.id,
                    g.units,
                    paid: true,
                    paidBy: by,
                    paidAt: at.toUtc().toIso8601String(),
                  ),
          )
          .toList(),
      {'type': 'pay', 'group': id},
    );
  }

  Map<String, dynamic> toMap() => {
    'version': 2,
    'signature': signature,
    'revision': revision,
    'groups': {for (final g in groups) '${g.id}': {...g.toMap(), 'cents': groupTotal(g.id)}},
    'assignments': assignments,
    'action': action,
    'paidCents': paidCents,
    'pendingCents': pendingCents,
      'hasPaid': hasPaid,
    'completed': canClose,
  };
}
