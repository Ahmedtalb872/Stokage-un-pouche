import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/invoice.dart';
import '../models/supplier.dart';
import '../state/app_state.dart';
import 'invoices_screen.dart';

/// يفتح فاتورة بيع جديدة، أو فاتورة شراء بعد اختيار المخزن الذي يُشترى له.
///
/// [supplier] يملأ اسم المورد وهاتفه في فاتورة الشراء مسبقاً.
Future<void> startDeal(
  BuildContext context, {
  required bool sale,
  Supplier? supplier,
}) async {
  if (sale) return openInvoiceEditor(context, InvoiceType.sale);
  final s = context.read<AppState>();
  String? warehouseId;
  if (s.warehouses.length > 1) {
    warehouseId = await showDialog<String>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: const Text('اختر المخزن الذي تشتري له'),
        children: [
          for (final w in s.warehouses)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialog, w.id),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              child: Row(
                children: [
                  const Icon(Icons.warehouse_outlined),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(w.name, style: const TextStyle(fontSize: 16)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
    if (warehouseId == null || !context.mounted) return;
  }
  await openInvoiceEditor(
    context,
    InvoiceType.purchase,
    warehouseId: warehouseId,
    supplier: supplier,
  );
}
