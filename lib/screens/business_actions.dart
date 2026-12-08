import 'package:flutter/material.dart';

import '../models/invoice.dart';
import 'invoices_screen.dart';

/// يفتح فاتورة شراء أو بيع جديدة للبضائع.
Future<void> startDeal(BuildContext context, {required bool sale}) =>
    openInvoiceEditor(context, sale ? InvoiceType.sale : InvoiceType.purchase);
