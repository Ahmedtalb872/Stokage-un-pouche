import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/debt.dart';
import '../models/invoice.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../utils/format.dart' as fmt;
import '../widgets/common.dart';
import '../widgets/data_table_card.dart';
import 'business_actions.dart';
import 'suppliers_screen.dart';

/// الديون: ما لنا عند الزبائن وما علينا للموردين، مع التسديدات.
class DebtsScreen extends StatefulWidget {
  const DebtsScreen({super.key});

  @override
  State<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends State<DebtsScreen> {
  DebtDirection? _direction;
  String _query = '';
  bool _invoicesTab = false;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final now = DateTime.now();
    final q = _query.trim();
    final items = s.debts
        .where((d) => _direction == null || d.direction == _direction)
        .where(
          (d) => q.isEmpty || d.personName.contains(q) || d.phone.contains(q),
        )
        .toList();
    // فواتير البيع التي بقي على أصحابها مبلغ.
    final owed = [
      for (final i in s.invoices)
        if (i.type == InvoiceType.sale &&
            (s.debtForInvoice(i.id)?.remaining ?? 0) > 0 &&
            (q.isEmpty || i.partyName.contains(q) || i.number.contains(q)))
          i,
    ];

    return ListView(
      padding: pagePadding,
      children: [
        PageHeader(
          title: 'الديون',
          icon: Icons.account_balance_wallet_outlined,
          subtitle: 'ما لك عند الآخرين وما عليك لهم، مع كل تسديد',
        ),
        const SizedBox(height: 8),
        // بطاقتان: علينا (بيضاء) ولنا (كحلية). الضغط يعرض ما يخصها في الجدول.
        Row(
          children: [
            Expanded(
              child: _DebtTotal(
                label: 'علينا للموردين',
                value: s.debtsRemaining(DebtDirection.weOwe),
                icon: Icons.local_shipping_outlined,
                onTap: () => setState(() {
                  _direction = DebtDirection.weOwe;
                  _invoicesTab = false;
                }),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _DebtTotal(
                label: 'لنا عند الزبناء',
                value: s.debtsRemaining(DebtDirection.theyOwe),
                icon: Icons.groups_outlined,
                dark: true,
                onTap: () => setState(() {
                  _direction = DebtDirection.theyOwe;
                  _invoicesTab = false;
                }),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: () => startDeal(context, sale: true),
          icon: const Icon(Icons.add_shopping_cart),
          label: const Text('فاتورة بيع'),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.good,
            minimumSize: const Size.fromHeight(52),
          ),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: OutlinedButton.icon(
            onPressed: () => showDebtForm(context),
            icon: const Icon(Icons.person_add_alt_1),
            label: const Text('فتح حساب'),
          ),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: Text(
                _invoicesTab ? 'الفواتير المستحقة' : 'الحسابات',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w900),
              ),
            ),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('الحسابات')),
                ButtonSegment(value: true, label: Text('الفواتير')),
              ],
              selected: {_invoicesTab},
              onSelectionChanged: (v) => setState(() => _invoicesTab = v.first),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          onChanged: (v) => setState(() => _query = v),
          decoration: const InputDecoration(
            hintText: 'بحث بالاسم أو الهاتف أو رقم الفاتورة',
            prefixIcon: Icon(Icons.search),
          ),
        ),
        const SizedBox(height: 12),
        if (_invoicesTab)
          DataTableCard<Invoice>(
            columns: const ['الفاتورة', 'الزبون', 'التاريخ', 'المتبقي'],
            items: owed,
            emptyMessage: 'لا توجد فواتير مستحقة',
            cells: (i) => [
              Text(
                i.number,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(i.partyName.isEmpty ? '-' : i.partyName),
              Text(fmt.date(i.date)),
              Text(
                fmt.money(s.debtForInvoice(i.id)?.remaining ?? 0),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
            extraActions: (i) {
              final d = s.debtForInvoice(i.id);
              return [
                if (d != null)
                  TableAction(
                    tooltip: 'تسجيل تسديد',
                    icon: Icons.payments_outlined,
                    color: AppColors.income.last,
                    onTap: () => showDebtPaymentForm(context, d),
                  ),
              ];
            },
          )
        else ...[
          SegmentedButton<DebtDirection?>(
            segments: const [
              ButtonSegment(value: null, label: Text('الكل')),
              ButtonSegment(value: DebtDirection.theyOwe, label: Text('لنا')),
              ButtonSegment(value: DebtDirection.weOwe, label: Text('علينا')),
            ],
            selected: {_direction},
            onSelectionChanged: (v) => setState(() => _direction = v.first),
          ),
          const SizedBox(height: 12),
          DataTableCard<Debt>(
            columns: const [
              'الاسم',
              'النوع',
              'الهاتف',
              'المبلغ',
              'المسدَّد',
              'المتبقي',
              'الاستحقاق',
              'الحالة',
            ],
            items: items,
            emptyMessage: 'لا توجد ديون مسجلة',
            cells: (d) => [
              Text(
                d.personName,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                d.direction.label,
                style: TextStyle(
                  color: d.direction == DebtDirection.theyOwe
                      ? AppColors.income.last
                      : AppColors.expense.last,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(d.phone, textDirection: TextDirection.ltr),
              Text(fmt.money(d.amount)),
              Text(fmt.money(d.paid)),
              Text(
                fmt.money(d.remaining),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(d.dueDate == null ? '-' : fmt.date(d.dueDate!)),
              _DebtStatus(debt: d, now: now),
            ],
            extraActions: (d) => [
              TableAction(
                tooltip: 'كشف الدين والدفعات',
                icon: Icons.account_balance_outlined,
                color: AppColors.brand,
                onTap: () => showDebtStatement(context, d.id),
              ),
              TableAction(
                tooltip: 'تسجيل تسديد',
                icon: Icons.payments_outlined,
                color: AppColors.income.last,
                onTap: d.isSettled
                    ? null
                    : () => showDebtPaymentForm(context, d),
              ),
            ],
            onEdit: (d) => showDebtForm(context, existing: d),
            onDelete: (d) async {
              if (await confirmDelete(context, 'دين ${d.personName}')) {
                try {
                  await s.deleteDebt(d.id);
                } on StateError catch (e) {
                  if (context.mounted) _snack(context, e.message);
                }
              }
            },
          ),
        ],
        const SizedBox(height: 28),
        const SuppliersSection(),
      ],
    );
  }
}

/// بطاقة إجمالي دين: بيضاء، أو كحلية (الشركة) عند [dark].
class _DebtTotal extends StatelessWidget {
  final String label;
  final double value;
  final IconData icon;
  final bool dark;
  final VoidCallback onTap;
  const _DebtTotal({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
    this.dark = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = dark ? Colors.white : AppColors.brand;
    return Material(
      color: dark ? AppColors.brand : Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.brand.withValues(alpha: 0.12)),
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
                        color: fg,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  Icon(icon, color: fg, size: 20),
                ],
              ),
              const SizedBox(height: 12),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  fmt.money(value),
                  style: TextStyle(
                    color: fg,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DebtStatus extends StatelessWidget {
  final Debt debt;
  final DateTime now;
  const _DebtStatus({required this.debt, required this.now});

  @override
  Widget build(BuildContext context) {
    final (label, color) = debt.isSettled
        ? ('مسدَّد', AppColors.income.last)
        : debt.isOverdue(now)
        ? ('متأخر', AppColors.expense.last)
        : debt.paid > 0
        ? ('مسدَّد جزئياً', AppColors.profit.last)
        : ('غير مسدَّد', Theme.of(context).colorScheme.onSurfaceVariant);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontWeight: FontWeight.bold),
      ),
    );
  }
}

void _snack(BuildContext context, String msg) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

Future<void> showDebtForm(BuildContext context, {Debt? existing}) {
  final s = context.read<AppState>();
  final key = GlobalKey<FormState>();
  var direction = existing?.direction ?? DebtDirection.theyOwe;
  final name = TextEditingController(text: existing?.personName);
  final phone = TextEditingController(text: existing?.phone);
  final amount = TextEditingController(
    text: existing == null ? '' : fmt.number(existing.amount),
  );
  final note = TextEditingController(text: existing?.note);
  var date = existing?.date ?? DateTime.now();
  DateTime? due = existing?.dueDate;

  return showFormDialog(
    context: context,
    formKey: key,
    title: existing == null ? 'دين جديد' : 'تعديل الدين',
    fields: (setState) => [
      SegmentedButton<DebtDirection>(
        segments: const [
          ButtonSegment(
            value: DebtDirection.theyOwe,
            label: Text('لنا (شخص يدين لنا)'),
          ),
          ButtonSegment(
            value: DebtDirection.weOwe,
            label: Text('علينا (ندين لشخص)'),
          ),
        ],
        selected: {direction},
        onSelectionChanged: (v) => setState(() => direction = v.first),
      ),
      TextFormField(
        controller: name,
        decoration: InputDecoration(labelText: 'اسم ${direction.partyLabel}'),
        validator: requiredText,
      ),
      TextFormField(
        controller: phone,
        decoration: const InputDecoration(labelText: 'الهاتف'),
        keyboardType: TextInputType.phone,
      ),
      TextFormField(
        controller: amount,
        // مبلغ دين الفاتورة يُعدَّل من الفاتورة نفسها.
        enabled: existing?.invoiceId == null,
        decoration: InputDecoration(
          labelText: 'مبلغ الدين',
          helperText: existing?.invoiceId == null
              ? null
              : 'مرتبط بفاتورة؛ يُعدَّل المبلغ من الفاتورة',
        ),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        validator: numberValidator(min: 0.01),
      ),
      DateField(
        label: 'تاريخ الدين',
        value: date,
        onChanged: (d) => setState(() => date = d),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('له تاريخ استحقاق'),
        value: due != null,
        onChanged: (v) => setState(
          () => due = v ? DateTime(date.year, date.month + 1, date.day) : null,
        ),
      ),
      if (due != null)
        DateField(
          label: 'تاريخ الاستحقاق',
          value: due!,
          onChanged: (d) => setState(() => due = d),
        ),
      TextFormField(
        controller: note,
        decoration: const InputDecoration(labelText: 'ملاحظات'),
        maxLines: 2,
      ),
    ],
    onSave: () async {
      try {
        await s.saveDebt(
          Debt(
            id: existing?.id ?? newId(),
            direction: direction,
            personName: name.text.trim(),
            phone: phone.text.trim(),
            amount: fmt.parseNumber(amount.text)!,
            date: date,
            dueDate: due,
            note: note.text.trim(),
            payments: existing?.payments ?? const [],
            invoiceId: existing?.invoiceId,
          ),
        );
      } on StateError catch (e) {
        if (context.mounted) _snack(context, e.message);
      }
    },
  );
}

Future<void> showDebtPaymentForm(BuildContext context, Debt debt) {
  final s = context.read<AppState>();
  final key = GlobalKey<FormState>();
  final amount = TextEditingController(text: fmt.number(debt.remaining));
  final note = TextEditingController();
  var date = DateTime.now();
  final muted = Theme.of(context).colorScheme.onSurfaceVariant;

  return showFormDialog(
    context: context,
    formKey: key,
    title: 'تسديد دين ${debt.personName}',
    fields: (setState) => [
      Row(
        children: [
          Expanded(child: Text('المتبقي: ${fmt.money(debt.remaining)}')),
          Text('من ${fmt.money(debt.amount)}', style: TextStyle(color: muted)),
        ],
      ),
      if (debt.payments.isNotEmpty)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('التسديدات السابقة', style: TextStyle(color: muted)),
            for (final p in debt.payments)
              Text(
                '${fmt.date(p.date)}  •  ${fmt.money(p.amount)}'
                '${p.note.isEmpty ? '' : '  •  ${p.note}'}',
              ),
          ],
        ),
      TextFormField(
        controller: amount,
        decoration: const InputDecoration(labelText: 'المبلغ المسدَّد'),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        validator: numberValidator(min: 0.01, max: debt.remaining),
      ),
      DateField(
        label: 'تاريخ التسديد',
        value: date,
        onChanged: (d) => setState(() => date = d),
      ),
      TextFormField(
        controller: note,
        decoration: const InputDecoration(labelText: 'ملاحظات'),
      ),
    ],
    onSave: () => s.addDebtPayment(
      debt.id,
      DebtPayment(
        amount: fmt.parseNumber(amount.text)!,
        date: date,
        note: note.text.trim(),
      ),
    ),
  );
}

/// كشف الدين: الأصل، ما سُدّد، والباقي، ثم كل دفعة مع الباقي بعدها.
Future<void> showDebtStatement(BuildContext context, String debtId) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => ChangeNotifierProvider.value(
      value: context.read<AppState>(),
      child: _DebtStatement(debtId: debtId),
    ),
  );
}

class _DebtStatement extends StatelessWidget {
  final String debtId;
  const _DebtStatement({required this.debtId});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final d = s.debtById(debtId);
    if (d == null) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Text('هذا الدين لم يعد موجوداً'),
      );
    }
    final theyOwe = d.direction == DebtDirection.theyOwe;
    // الباقي بعد كل دفعة، من الأصل إلى الأحدث.
    final rows = <(DebtPayment, double)>[];
    var left = d.amount;
    for (final p in d.payments) {
      left -= p.amount;
      rows.add((p, left < 0 ? 0 : left));
    }
    final history = rows.reversed.toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${d.personName} • ${d.direction.label}',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w900),
          ),
          if (d.phone.isNotEmpty)
            Text(d.phone, textDirection: TextDirection.ltr),
          const SizedBox(height: 14),
          StatGrid(
            children: [
              StatCard(
                label: 'الأصل',
                value: fmt.money(d.amount),
                icon: Icons.receipt_long_outlined,
                colors: AppColors.capital,
              ),
              StatCard(
                label: 'المسدَّد',
                value: fmt.money(d.paid),
                icon: Icons.payments_outlined,
                colors: AppColors.cash,
              ),
              StatCard(
                label: theyOwe ? 'الباقي عليه' : 'الباقي علينا',
                value: fmt.money(d.remaining),
                icon: Icons.account_balance_wallet_outlined,
                colors: d.isSettled ? AppColors.ok : AppColors.expense,
              ),
            ],
          ),
          const SizedBox(height: 16),
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            leading: const Icon(Icons.flag_outlined),
            title: Text('الدين بتاريخ ${fmt.date(d.date)}'),
            subtitle: Text('الأصل ${fmt.money(d.amount)}'),
          ),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'الدفعات والباقي بعد كل دفعة',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
              FilledButton.icon(
                onPressed: d.isSettled
                    ? null
                    : () => showDebtPaymentForm(context, d),
                icon: const Icon(Icons.add),
                label: const Text('تسجيل دفعة'),
              ),
            ],
          ),
          if (history.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('لم تُسجَّل دفعات بعد'),
            )
          else
            for (final (p, after) in history)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  '${fmt.money(p.amount)}'
                  '${p.note.isEmpty ? '' : '  •  ${p.note}'}',
                ),
                subtitle: Text(fmt.date(p.date)),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text('الباقي', style: TextStyle(fontSize: 11)),
                    Text(
                      fmt.money(after),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
