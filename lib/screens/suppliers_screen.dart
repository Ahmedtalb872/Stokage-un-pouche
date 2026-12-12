import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/debt.dart';
import '../models/inventory.dart';
import '../models/models.dart';
import '../models/supplier.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../utils/format.dart' as fmt;
import '../widgets/common.dart';
import 'business_actions.dart';
import 'debts_screen.dart';

/// بطاقة الموردين داخل شاشة الديون، تفتح صفحة الموردين.
class SuppliersSection extends StatelessWidget {
  const SuppliersSection({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final owed = s.suppliers.fold<double>(0, (a, x) => a + s.owedTo(x));
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        leading: const CircleAvatar(
          backgroundColor: AppColors.brandLight,
          child: Icon(Icons.local_shipping_outlined, color: AppColors.brand),
        ),
        title: const Text(
          'الموردون',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        subtitle: Text(
          '${s.suppliers.length} مورد • دين علينا ${fmt.money(owed)}',
        ),
        trailing: const Icon(Icons.chevron_left),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const SuppliersPage()),
        ),
      ),
    );
  }
}

/// عدد الموردين الذين عليهم ديون متأخرة لنا.
int _overdueSuppliers(AppState s, DateTime now) => s.suppliers
    .where(
      (x) => s.debts.any(
        (d) =>
            d.direction == DebtDirection.weOwe &&
            x.isNamed(d.personName) &&
            d.remaining > 0.0001 &&
            d.isOverdue(now),
      ),
    )
    .length;

/// صفحة الموردين: ملخص، بحث، وبطاقة لكل مورد.
class SuppliersPage extends StatefulWidget {
  const SuppliersPage({super.key});

  @override
  State<SuppliersPage> createState() => _SuppliersPageState();
}

class _SuppliersPageState extends State<SuppliersPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final now = DateTime.now();
    final owedAll = s.suppliers.fold<double>(0, (a, x) => a + s.owedTo(x));
    final overdue = _overdueSuppliers(s, now);
    final overdueAmount = s.debts
        .where(
          (d) =>
              d.direction == DebtDirection.weOwe &&
              d.remaining > 0.0001 &&
              d.isOverdue(now) &&
              s.suppliers.any((x) => x.isNamed(d.personName)),
        )
        .fold<double>(0, (a, d) => a + d.remaining);
    final q = _query.trim().toLowerCase();
    final list = [
      for (final x in s.suppliers)
        if (q.isEmpty ||
            x.name.toLowerCase().contains(q) ||
            x.phone.contains(q) ||
            x.code.toLowerCase().contains(q))
          x,
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('الموردون'),
        actions: [
          TextButton.icon(
            onPressed: () => showSupplierForm(context),
            icon: const Icon(Icons.add),
            label: const Text('إضافة'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Row(
            children: [
              Expanded(
                child: _SummaryTile(
                  label: 'دين علينا للموردين',
                  value: fmt.money(owedAll),
                  icon: Icons.account_balance_wallet_outlined,
                  colors: AppColors.expense,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SummaryTile(
                  label: 'متأخرة ($overdue)',
                  value: fmt.money(overdueAmount),
                  icon: Icons.warning_amber_rounded,
                  colors: AppColors.profit,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SummaryTile(
                  label: 'عدد الموردين',
                  value: '${s.suppliers.length}',
                  icon: Icons.local_shipping_outlined,
                  colors: AppColors.income,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: const InputDecoration(
              hintText: 'بحث: الاسم، الهاتف، أو الرمز S-000001',
              prefixIcon: Icon(Icons.search),
            ),
          ),
          const SizedBox(height: 14),
          if (list.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Text(
                  'لا يوجد موردون بعد. اضغط «إضافة»، أو اكتب اسم المورد في '
                  'فاتورة شراء فيُضاف تلقائياً',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else
            for (final x in list) _SupplierCard(supplier: x),
        ],
      ),
    );
  }
}

/// بطاقة ملخص صغيرة بلون الشركة.
class _SummaryTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final List<Color> colors;
  const _SummaryTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final c = colors.last;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: c,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(icon, color: c, size: 18),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              value,
              style: TextStyle(
                color: c,
                fontWeight: FontWeight.w900,
                fontSize: 18,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// بطاقة مورد: أيقونة، الاسم والرمز والهاتف، والحالة، ثم التعديل والحذف.
class _SupplierCard extends StatelessWidget {
  final Supplier supplier;
  const _SupplierCard({required this.supplier});

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final x = supplier;
    final owed = s.owedTo(x);
    final paid = s.debts
        .where(
          (d) => d.direction == DebtDirection.weOwe && x.isNamed(d.personName),
        )
        .fold<double>(0, (a, d) => a + d.paid);
    final (status, color) = owed <= 0.0001
        ? ('مسدَّد', AppColors.income.last)
        : paid > 0
        ? ('مسدَّد جزئياً • باقي ${fmt.money(owed)}', AppColors.profit.last)
        : (
            'لم يُدفع شيء بعد • باقي ${fmt.money(owed)}',
            AppColors.expense.last,
          );
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => SupplierStatementPage(supplierId: x.id),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: AppColors.brandLight,
                child: const Icon(
                  Icons.local_shipping_outlined,
                  color: AppColors.brand,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      x.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.good),
                          ),
                          child: Text(
                            x.code,
                            style: const TextStyle(
                              color: AppColors.good,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        if (x.phone.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Text(
                            x.phone,
                            textDirection: TextDirection.ltr,
                            style: TextStyle(color: cs.onSurfaceVariant),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(status, style: TextStyle(color: color, fontSize: 12)),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'تعديل',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => showSupplierForm(context, existing: x),
              ),
              IconButton(
                tooltip: 'حذف',
                icon: Icon(Icons.delete_outline, color: cs.error),
                onPressed: () async {
                  if (await confirmDelete(
                    context,
                    x.name,
                    detail: 'فواتير الشراء وديونه تبقى كما هي.',
                  )) {
                    await s.deleteSupplier(x.id);
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// صفحة حساب المورد: الرصيد، أزرار الدفع والدين، وسجل المعاملات.
class SupplierStatementPage extends StatelessWidget {
  final String supplierId;
  const SupplierStatementPage({super.key, required this.supplierId});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final x = s.supplierById(supplierId);
    if (x == null) {
      return const Scaffold(
        body: Center(child: Text('هذا المورد لم يعد موجوداً')),
      );
    }
    final owed = s.owedTo(x);
    final settled = owed <= 0.0001;

    // سجل المعاملات: الديون علينا، والدفعات، وفواتير الشراء (بلا تكرار الدين المرتبط بها).
    final rows = <(DateTime, String, String, double, bool)>[];
    for (final d in s.debts) {
      if (d.direction != DebtDirection.weOwe || !x.isNamed(d.personName)) {
        continue;
      }
      if (d.invoiceId == null) {
        rows.add((d.date, 'دين علينا', d.note, d.amount, true));
      }
      for (final p in d.payments) {
        rows.add((p.date, 'دفعنا له', p.note, p.amount, false));
      }
    }
    for (final inv in s.purchasesFrom(x)) {
      rows.add((inv.date, 'فاتورة شراء ${inv.number}', '', inv.total, true));
    }
    rows.sort((a, b) => b.$1.compareTo(a.$1));

    return Scaffold(
      appBar: AppBar(
        title: Text(x.name),
        actions: [
          IconButton(
            tooltip: 'الأسعار والدفعات المقدمة',
            icon: const Icon(Icons.tune),
            onPressed: () => showSupplierDetails(context, x.id),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: LinearGradient(
                colors: settled ? AppColors.income : AppColors.expense,
              ),
            ),
            child: Column(
              children: [
                const Text(
                  'الرصيد',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    fmt.money(owed),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  settled ? 'لا شيء علينا له' : 'الباقي علينا له',
                  style: const TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.expense.last,
                  ),
                  onPressed: () => showSupplierCreditForm(context, x),
                  icon: const Icon(Icons.arrow_upward),
                  label: const Text('علي له'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.income.last,
                  ),
                  onPressed: settled
                      ? null
                      : () => showSupplierPaymentForm(context, x),
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text('دفعت له'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: settled
                  ? null
                  : () => showSupplierInvoicePayment(context, x),
              icon: const Icon(Icons.payments_outlined),
              label: const Text('تسجيل دفعة لفاتورة شراء'),
            ),
          ),
          const SizedBox(height: 22),
          const Text(
            'سجل المعاملات',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
          ),
          const SizedBox(height: 6),
          if (rows.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: Text('لا توجد معاملات بعد')),
            )
          else
            for (final (date, title, note, amount, isDebt) in rows)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  isDebt ? Icons.arrow_upward : Icons.arrow_downward,
                  color: isDebt
                      ? AppColors.expense.last
                      : AppColors.income.last,
                ),
                title: Text(title),
                subtitle: Text(
                  '${fmt.date(date)}${note.isEmpty ? '' : '  •  $note'}',
                ),
                trailing: Text(
                  fmt.money(amount),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isDebt
                        ? AppColors.expense.last
                        : AppColors.income.last,
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

/// «دفعت له»: يُوزَّع المبلغ على ديونه الأقدم فالأحدث.
Future<void> showSupplierPaymentForm(BuildContext context, Supplier sup) {
  final s = context.read<AppState>();
  final key = GlobalKey<FormState>();
  final owed = s.owedTo(sup);
  final amount = TextEditingController(text: fmt.number(owed));
  final note = TextEditingController();
  var date = DateTime.now();
  return showFormDialog(
    context: context,
    formKey: key,
    title: 'دفعت له ${sup.name}',
    fields: (setState) => [
      Text('الباقي علينا له: ${fmt.money(owed)}'),
      TextFormField(
        controller: amount,
        decoration: const InputDecoration(labelText: 'المبلغ المدفوع'),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        validator: numberValidator(min: 0.01, max: owed),
      ),
      DateField(
        label: 'تاريخ الدفع',
        value: date,
        onChanged: (d) => setState(() => date = d),
      ),
      TextFormField(
        controller: note,
        decoration: const InputDecoration(labelText: 'ملاحظات'),
      ),
    ],
    onSave: () async {
      var left = fmt.parseNumber(amount.text) ?? 0;
      final open =
          s.debts
              .where(
                (d) =>
                    d.direction == DebtDirection.weOwe &&
                    sup.isNamed(d.personName) &&
                    d.remaining > 0.0001,
              )
              .toList()
            ..sort((a, b) => a.date.compareTo(b.date));
      for (final d in open) {
        if (left <= 0.0001) break;
        final pay = left < d.remaining ? left : d.remaining;
        await s.addDebtPayment(
          d.id,
          DebtPayment(amount: pay, date: date, note: note.text.trim()),
        );
        left -= pay;
      }
    },
  );
}

/// «علي له»: دين جديد علينا للمورد.
Future<void> showSupplierCreditForm(BuildContext context, Supplier sup) {
  final s = context.read<AppState>();
  final key = GlobalKey<FormState>();
  final amount = TextEditingController();
  final note = TextEditingController();
  var date = DateTime.now();
  return showFormDialog(
    context: context,
    formKey: key,
    title: 'علي له: ${sup.name}',
    fields: (setState) => [
      TextFormField(
        controller: amount,
        decoration: const InputDecoration(labelText: 'المبلغ الذي علينا له'),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        validator: numberValidator(min: 0.01),
      ),
      DateField(
        label: 'التاريخ',
        value: date,
        onChanged: (d) => setState(() => date = d),
      ),
      TextFormField(
        controller: note,
        decoration: const InputDecoration(labelText: 'ملاحظات'),
      ),
    ],
    onSave: () => s.saveDebt(
      Debt(
        id: newId(),
        direction: DebtDirection.weOwe,
        personName: sup.name,
        phone: sup.phone,
        amount: fmt.parseNumber(amount.text) ?? 0,
        date: date,
        note: note.text.trim().isEmpty ? 'دين على المحل' : note.text.trim(),
      ),
    ),
  );
}

/// «تسجيل دفعة لفاتورة شراء»: يختار فاتورة لها باقٍ ثم يسجّل الدفعة عليها.
Future<void> showSupplierInvoicePayment(BuildContext context, Supplier sup) {
  final s = context.read<AppState>();
  final open = [
    for (final inv in s.purchasesFrom(sup))
      if ((s.debtForInvoice(inv.id)?.remaining ?? 0) > 0.0001) inv,
  ];
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => ChangeNotifierProvider.value(
      value: s,
      child: SafeArea(
        child: open.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(24),
                child: Text('لا توجد فواتير شراء لها باقٍ'),
              )
            : ListView(
                shrinkWrap: true,
                children: [
                  for (final inv in open)
                    ListTile(
                      title: Text('فاتورة شراء ${inv.number}'),
                      subtitle: Text(
                        'الباقي ${fmt.money(s.debtForInvoice(inv.id)?.remaining ?? 0)}',
                      ),
                      trailing: const Icon(Icons.chevron_left),
                      onTap: () {
                        Navigator.pop(sheetContext);
                        final debt = s.debtForInvoice(inv.id);
                        if (debt != null && context.mounted) {
                          showDebtPaymentForm(context, debt);
                        }
                      },
                    ),
                ],
              ),
      ),
    ),
  );
}

/// نموذج إضافة مورد أو تعديله.
Future<void> showSupplierForm(BuildContext context, {Supplier? existing}) {
  final s = context.read<AppState>();
  final key = GlobalKey<FormState>();
  final name = TextEditingController(text: existing?.name);
  final phone = TextEditingController(text: existing?.phone);
  final address = TextEditingController(text: existing?.address);
  final goods = TextEditingController(text: existing?.goods);
  final notes = TextEditingController(text: existing?.notes);
  // المبلغ الذي نحن مدينون به للمورد عند الإضافة (توريد سابق): يُسجَّل ديناً «علينا».
  final amount = TextEditingController();
  return showFormDialog(
    context: context,
    formKey: key,
    title: existing == null ? 'إضافة مورد' : 'تعديل بيانات المورد',
    fields: (_) => [
      TextFormField(
        controller: name,
        decoration: const InputDecoration(labelText: 'اسم المورد'),
        validator: requiredText,
      ),
      TextFormField(
        controller: phone,
        decoration: const InputDecoration(labelText: 'رقم الهاتف'),
        keyboardType: TextInputType.phone,
      ),
      if (existing == null)
        TextFormField(
          controller: amount,
          decoration: const InputDecoration(
            labelText: 'المبلغ الذي علينا له',
            helperText:
                'اتركه فارغاً إن لم يكن عليك له شيء. يُسجَّل ديناً «علينا»',
            helperMaxLines: 2,
          ),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          validator: numberValidator(required: false),
        ),
      TextFormField(
        controller: goods,
        decoration: const InputDecoration(
          labelText: 'نوع ما يورّده',
          hintText: 'مثل: تمر، حليب، عصير',
        ),
      ),
      TextFormField(
        controller: address,
        decoration: const InputDecoration(labelText: 'المدينة / العنوان'),
      ),
      TextFormField(
        controller: notes,
        decoration: const InputDecoration(labelText: 'ملاحظات'),
        maxLines: 2,
      ),
    ],
    onSave: () async {
      final owed = existing == null ? (fmt.parseNumber(amount.text) ?? 0) : 0.0;
      final sup = Supplier(
        id: existing?.id ?? newId(),
        name: name.text.trim(),
        phone: phone.text.trim(),
        address: address.text.trim(),
        goods: goods.text.trim(),
        notes: notes.text.trim(),
      );
      await s.saveSupplier(sup);
      if (owed > 0) {
        await s.saveDebt(
          Debt(
            id: newId(),
            direction: DebtDirection.weOwe,
            personName: sup.name,
            phone: sup.phone,
            amount: owed,
            date: DateTime.now(),
            note:
                'توريد سابق${goods.text.trim().isEmpty ? '' : ' - ${goods.text.trim()}'}',
          ),
        );
      }
    },
  );
}

/// تفاصيل المورد: أسعاره الأصلية، ودفعاته المقدمة ورصيدها.
Future<void> showSupplierDetails(BuildContext context, String supplierId) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => ChangeNotifierProvider.value(
      value: context.read<AppState>(),
      child: _SupplierDetails(supplierId: supplierId),
    ),
  );
}

class _SupplierDetails extends StatelessWidget {
  final String supplierId;
  const _SupplierDetails({required this.supplierId});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final sup = s.supplierById(supplierId);
    if (sup == null) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Text('هذا المورد لم يعد موجوداً'),
      );
    }
    final balance = s.supplierAdvanceBalance(sup);
    final advances = [...sup.advances]
      ..sort((a, b) => b.date.compareTo(a.date));
    final prices = <(Product, double)>[
      for (final e in sup.prices.entries)
        if (s.productById(e.key) != null) (s.productById(e.key)!, e.value),
    ]..sort((a, b) => a.$1.name.compareTo(b.$1.name));

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            sup.name,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 16),
          StatGrid(
            children: [
              StatCard(
                label: 'المدفوع له مقدماً',
                value: fmt.money(sup.advancesTotal),
                icon: Icons.payments_outlined,
                colors: AppColors.cash,
              ),
              StatCard(
                label: 'رصيد المقدمة المتاح عنده',
                value: fmt.money(balance),
                icon: Icons.savings_outlined,
                colors: AppColors.capital,
              ),
            ],
          ),
          const SizedBox(height: 20),
          _Heading(
            title: 'الأسعار الأصلية',
            action: 'إضافة سعر',
            onAction: () => _priceForm(context, sup),
          ),
          if (prices.isEmpty)
            const _Hint('لا توجد أسعار مسجلة. تُعبّأ تلقائياً في فاتورة الشراء')
          else
            for (final (p, price) in prices)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(p.name),
                subtitle: Text('الوحدة: ${p.unit.isEmpty ? '-' : p.unit}'),
                onTap: () => _priceForm(context, sup, product: p),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      fmt.money(price),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    IconButton(
                      tooltip: 'حذف السعر',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => s.removeSupplierPrice(sup.id, p.id),
                    ),
                  ],
                ),
              ),
          const SizedBox(height: 16),
          const Text(
            'فواتير الشراء',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          if (s.purchasesFrom(sup).isEmpty)
            const _Hint('لا توجد فواتير شراء من هذا المورد بعد')
          else
            for (final inv in s.purchasesFrom(sup))
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('فاتورة ${inv.number}'),
                subtitle: Text(
                  'الأصل ${fmt.money(inv.total)} • الباقي '
                  '${fmt.money(s.debtForInvoice(inv.id)?.remaining ?? 0)}'
                  ' • ${fmt.date(inv.date)}',
                ),
                trailing: TextButton.icon(
                  onPressed: () => showPurchasePayments(context, inv.id),
                  icon: const Icon(Icons.payments_outlined),
                  label: const Text('دفعات'),
                ),
              ),
          const SizedBox(height: 16),
          _Heading(
            title: 'الدفعات المقدمة',
            action: 'دفعة مقدمة',
            onAction: () => _advanceForm(context, sup),
          ),
          if (advances.isEmpty)
            const _Hint('لم تُسجَّل دفعات مقدمة لهذا المورد')
          else
            for (final a in advances)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(fmt.money(a.amount)),
                subtitle: Text(
                  [fmt.date(a.date), if (a.note.isNotEmpty) a.note].join(' • '),
                ),
                trailing: IconButton(
                  tooltip: 'حذف الدفعة',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    if (await confirmDelete(
                      context,
                      'الدفعة ${fmt.money(a.amount)}',
                      detail: 'ستُحذف من المعاملات أيضاً.',
                    )) {
                      await s.removeSupplierAdvance(sup.id, a.id);
                    }
                  },
                ),
              ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  final String title;
  final String action;
  final VoidCallback onAction;
  const _Heading({
    required this.title,
    required this.action,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
      ),
      TextButton.icon(
        onPressed: onAction,
        icon: const Icon(Icons.add),
        label: Text(action),
      ),
    ],
  );
}

class _Hint extends StatelessWidget {
  final String text;
  const _Hint(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text(
      text,
      style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
  );
}

/// سعر أصلي لصنف عند المورد.
Future<void> _priceForm(
  BuildContext context,
  Supplier sup, {
  Product? product,
}) {
  final s = context.read<AppState>();
  final key = GlobalKey<FormState>();
  Product? chosen = product;
  final price = TextEditingController(
    text: product == null ? '' : fmt.number(sup.prices[product.id] ?? 0),
  );
  return showFormDialog(
    context: context,
    formKey: key,
    title: 'السعر الأصلي عند ${sup.name}',
    fields: (setState) => [
      DropdownButtonFormField<String>(
        initialValue: chosen?.id,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'الصنف'),
        items: [
          for (final p in s.products)
            DropdownMenuItem(value: p.id, child: Text(p.name)),
        ],
        validator: (v) => v == null ? 'اختر الصنف' : null,
        onChanged: (v) => setState(() => chosen = s.productById(v)),
      ),
      TextFormField(
        controller: price,
        decoration: InputDecoration(
          labelText: 'السعر الأصلي',
          suffixText: chosen?.unit,
        ),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        validator: numberValidator(),
      ),
    ],
    onSave: () => s.setSupplierPrice(
      sup.id,
      chosen?.id ?? '',
      fmt.parseNumber(price.text) ?? 0,
    ),
  );
}

/// دفعة مقدمة نعطيها للمورد قبل استلام البضاعة.
Future<void> _advanceForm(BuildContext context, Supplier sup) {
  final s = context.read<AppState>();
  final key = GlobalKey<FormState>();
  final amount = TextEditingController();
  final note = TextEditingController();
  var date = DateTime.now();
  return showFormDialog(
    context: context,
    formKey: key,
    title: 'دفعة مقدمة لـ ${sup.name}',
    fields: (setState) => [
      TextFormField(
        controller: amount,
        decoration: const InputDecoration(labelText: 'المبلغ المدفوع'),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        validator: numberValidator(min: 0.01),
      ),
      DateField(
        label: 'التاريخ',
        value: date,
        onChanged: (d) => setState(() => date = d),
      ),
      TextFormField(
        controller: note,
        decoration: const InputDecoration(
          labelText: 'ملاحظة',
          hintText: 'مثل: دفعة لبضاعة الأسبوع القادم',
        ),
      ),
    ],
    onSave: () => s.addSupplierAdvance(
      sup.id,
      SupplierAdvance(
        id: newId(),
        date: date,
        amount: fmt.parseNumber(amount.text) ?? 0,
        note: note.text.trim(),
      ),
    ),
  );
}

/// دفعات فاتورة شراء: الأصل، ما دُفع، والباقي، مع زر لتسجيل دفعة جديدة.
Future<void> showPurchasePayments(BuildContext context, String invoiceId) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => ChangeNotifierProvider.value(
      value: context.read<AppState>(),
      child: _PurchasePayments(invoiceId: invoiceId),
    ),
  );
}

class _PurchasePayments extends StatelessWidget {
  final String invoiceId;
  const _PurchasePayments({required this.invoiceId});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final inv = s.invoiceById(invoiceId);
    if (inv == null) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Text('هذه الفاتورة لم تعد موجودة'),
      );
    }
    final debt = s.debtForInvoice(inv.id);
    final remaining = debt?.remaining ?? 0;
    // المدفوع: المقدمة المخصومة، ثم ما دُفع يوم الشراء، ثم الدفعات اللاحقة.
    final atPurchase = inv.total - inv.prepaid - (debt?.amount ?? 0);
    final later = debt?.paid ?? 0;
    final paid = inv.prepaid + atPurchase + later;
    final payments = [...?debt?.payments]
      ..sort((a, b) => b.date.compareTo(a.date));

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'فاتورة ${inv.number} • ${inv.partyName}',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 14),
          StatGrid(
            children: [
              StatCard(
                label: 'الأصل',
                value: fmt.money(inv.total),
                icon: Icons.receipt_long_outlined,
                colors: AppColors.capital,
              ),
              StatCard(
                label: 'المدفوع',
                value: fmt.money(paid),
                icon: Icons.payments_outlined,
                colors: AppColors.cash,
              ),
              StatCard(
                label: 'الباقي',
                value: fmt.money(remaining),
                icon: Icons.account_balance_wallet_outlined,
                colors: remaining > 0.0001 ? AppColors.expense : AppColors.ok,
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (inv.prepaid > 0)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.savings_outlined),
              title: Text('خصم من الدفعة المقدمة: ${fmt.money(inv.prepaid)}'),
            ),
          if (atPurchase > 0.0001)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.payments_outlined),
              title: Text('دُفع عند الاستلام: ${fmt.money(atPurchase)}'),
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'الدفعات بعد الاستلام',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
              FilledButton.icon(
                onPressed: debt != null && remaining > 0.0001
                    ? () => showDebtPaymentForm(context, debt)
                    : null,
                icon: const Icon(Icons.add),
                label: const Text('تسجيل دفعة'),
              ),
            ],
          ),
          if (payments.isEmpty)
            const _Hint('لم تُسجَّل دفعات بعد')
          else
            for (final p in payments)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(fmt.money(p.amount)),
                subtitle: Text(
                  [fmt.date(p.date), if (p.note.isNotEmpty) p.note].join(' • '),
                ),
              ),
        ],
      ),
    );
  }
}
