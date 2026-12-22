import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'split_bill.dart';

class SplitPaymentPage extends StatefulWidget {
  const SplitPaymentPage({
    super.key,
    required this.orderId,
    required this.waiter,
    required this.avatar,
    required this.location,
  });
  final String orderId, waiter, avatar, location;
  @override
  State<SplitPaymentPage> createState() => _SplitPaymentPageState();
}

class _SplitPaymentPageState extends State<SplitPaymentPage> {
  late final ref = FirebaseFirestore.instance
      .collection('orders')
      .doc(widget.orderId);
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> stream = ref
      .snapshots();
  bool busy = false;
  String money(int cents) => 'S/ ${(cents / 100).toStringAsFixed(2)}';

  void message(Object e) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is FormatException
                ? e.message
                : 'No se pudo guardar. Revisa la conexión e inténtalo nuevamente.',
          ),
        ),
      );
  }

  Future<void> mutate(
    SplitBill shown,
    SplitBill Function(SplitBill) action, {
    bool close = false,
    bool discard = false,
  }) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await FirebaseFirestore.instance.runTransaction((tx) async {
        final data = (await tx.get(ref)).data();
        if (data == null || data['status'] != 'open')
          throw const FormatException('Este pedido ya no está abierto.');
        final current = SplitBill.fromOrder(data);
        if (current.signature != shown.signature ||
            current.revision != shown.revision) {
          throw const FormatException(
            'El pedido cambió en otro dispositivo. Inténtalo nuevamente.',
          );
        }
        if (discard) {
          if (current.hasPaid)
            throw const FormatException(
              'No se puede descartar un cobro con pagos registrados.',
            );
          tx.update(ref, {
            'splitPayment': FieldValue.delete(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
          return;
        }
        final next = action(current);
        if (close && !next.canClose)
          throw const FormatException('Faltan productos por asignar o cobrar.');
        tx.update(ref, {
          'splitPayment': next.toMap(),
          'updatedAt': FieldValue.serverTimestamp(),
          if (close) ...{
            'status': 'closed',
            'paymentMethod': 'Por grupos',
            'chargedBy': widget.waiter,
            'chargedByAvatar': widget.avatar,
            'closedAt': FieldValue.serverTimestamp(),
            'amountReceived': FieldValue.delete(),
            'changeDue': FieldValue.delete(),
          },
        });
      });
      if (mounted && (close || discard)) Navigator.pop(context, true);
    } catch (e) {
      message(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> pay(SplitBill bill, SplitGroup group) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('¿Grupo ${group.id} pagado?'),
        content: Text(
          'Confirma que recibiste ${money(bill.groupTotal(group.id))}. Los productos quedarán bloqueados.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    if (yes == true && mounted)
      await mutate(bill, (b) => b.pay(group.id, widget.waiter, DateTime.now()));
  }

  Widget tile(SplitUnit unit, {bool locked = false, bool feedback = false}) =>
      Material(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(10),
        elevation: feedback ? 5 : 0,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            border: Border.all(color: Theme.of(context).dividerColor),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                locked ? Icons.check_circle_outline : Icons.drag_indicator,
                size: 19,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      unit.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      money(unit.cents),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  Widget product(SplitUnit unit, {required bool locked}) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: locked || busy
        ? tile(unit, locked: locked)
        : LongPressDraggable<String>(
            data: unit.id,
            delay: const Duration(milliseconds: 160),
            feedback: SizedBox(width: 152, child: tile(unit, feedback: true)),
            childWhenDragging: Opacity(opacity: .28, child: tile(unit)),
            child: tile(unit),
          ),
  );

  Widget target(
    SplitBill bill,
    int groupId,
    Widget Function(bool) child, {
    bool locked = false,
  }) => DragTarget<String>(
    onWillAcceptWithDetails: (details) =>
        !busy &&
        !locked &&
        bill.groupOf(details.data) != groupId &&
        !bill.groups.any((g) => g.id == bill.groupOf(details.data) && g.paid),
    onAcceptWithDetails: (details) =>
        mutate(bill, (b) => b.move(details.data, groupId)),
    builder: (context, candidates, rejected) => child(candidates.isNotEmpty),
  );

  Widget groupCard(SplitBill bill, SplitGroup group) => target(
    bill,
    group.id,
    (hover) => Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: hover
            ? const Color(0xffffdc91)
            : group.paid
            ? const Color(0xffe5f3e5)
            : Theme.of(context).colorScheme.surface,
        border: Border.all(
          color: hover ? Colors.orange : Theme.of(context).dividerColor,
          width: hover ? 2 : 1,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            children: [
              Text(
                'Grupo ${group.id}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                money(bill.groupTotal(group.id)),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (group.units.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Text('Suelta aquí', textAlign: TextAlign.center),
            ),
          ...bill.units
              .where((u) => group.units.contains(u.id))
              .map((u) => product(u, locked: group.paid)),
          if (group.paid)
            const Text(
              '✓ Pagado',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xff246b35),
                fontWeight: FontWeight.bold,
              ),
            )
          else if (group.units.isNotEmpty)
            FilledButton.tonal(
              onPressed: busy ? null : () => pay(bill, group),
              child: const Text('Marcar pagado'),
            ),
        ],
      ),
    ),
    locked: group.paid,
  );

  Widget board(SplitBill bill) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Por asignar'),
                Text(
                  money(bill.pendingCents),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                const Text('Total pedido'),
                Text(
                  money(bill.total),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: LinearProgressIndicator(
          value: (bill.total - bill.pendingCents) / bill.total,
        ),
      ),
      Padding(
        padding: const EdgeInsets.all(10),
        child: Text(
          bill.unassigned.isEmpty
              ? 'Cuenta cuadrada · Cobrado ${money(bill.paidCents)}'
              : 'Mantén y arrastra cada producto a su grupo.',
          textAlign: TextAlign.center,
        ),
      ),
      if (busy) const LinearProgressIndicator(minHeight: 2),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 43,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Sin asignar',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 7),
                    Expanded(
                      child: target(
                        bill,
                        0,
                        (hover) => Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: hover
                                ? const Color(0xffffdc91)
                                : Theme.of(
                                    context,
                                  ).colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: ListView(
                            children: [
                              if (bill.unassigned.isEmpty)
                                const Padding(
                                  padding: EdgeInsets.all(8),
                                  child: Text(
                                    '✓ Todo asignado. Arrastra aquí para devolver.',
                                  ),
                                ),
                              ...bill.unassigned.map(
                                (u) => product(u, locked: false),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 57,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Grupos de pago',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 7),
                    Expanded(
                      child: ListView(
                        children: [
                          ...bill.groups.map((g) => groupCard(bill, g)),
                          OutlinedButton.icon(
                            onPressed: busy || bill.groups.length >= 20
                                ? null
                                : () => mutate(bill, (b) => b.addGroup()),
                            icon: const Icon(Icons.add),
                            label: const Text('Agregar grupo'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: !busy && bill.canClose
                  ? () => mutate(bill, (b) => b, close: true)
                  : null,
              child: const Text('Cerrar pedido'),
            ),
          ),
        ),
      ),
      if (!bill.hasPaid)
        TextButton(
          onPressed: busy ? null : () => mutate(bill, (b) => b, discard: true),
          child: const Text('Cancelar división'),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('Dividir · ${widget.location}')),
    body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snap) {
        if (snap.hasError)
          return const Center(child: Text('No se pudo cargar el pedido.'));
        if (!snap.hasData)
          return const Center(child: CircularProgressIndicator());
        final data = snap.data!.data();
        if (data == null || data['status'] != 'open')
          return const Center(child: Text('Este pedido ya no está abierto.'));
        try {
          return board(SplitBill.fromOrder(data));
        } on FormatException catch (e) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(e.message, textAlign: TextAlign.center),
            ),
          );
        }
      },
    ),
  );
}
