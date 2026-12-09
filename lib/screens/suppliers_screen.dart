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
import '../widgets/data_table_card.dart';
import 'business_actions.dart';
import 'debts_screen.dart';

/// الموردون: من نشتري منهم، مع مجموع المشتريات والباقي لهم علينا.
///
/// قسم الموردين داخل شاشة الديون: من نشتري منهم، وما علينا لهم.
/// المورد الجديد في فاتورة شراء يُضاف هنا تلقائياً.
class SuppliersSection extends StatelessWidget {
  const SuppliersSection({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final list = s.suppliers;
    final purchased = list.fold<double>(0, (a, x) => a + s.purchasedFrom(x));
    final owed = list.fold<double>(0, (a, x) => a + s.owedTo(x));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'الموردون',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w900),
              ),
            ),
            FilledButton.icon(
              onPressed: () => showSupplierForm(context),
              icon: const Icon(Icons.add),
              label: const Text('إضافة مورد'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        const Text('من نشتري منهم البضاعة، وكم اشترينا، وكم بقي لهم علينا'),
        const SizedBox(height: 12),
        StatGrid(
          children: [
            StatCard(
              label: 'عدد الموردين',
              value: '${list.length}',
              icon: Icons.local_shipping_outlined,
              colors: AppColors.people,
            ),
            StatCard(
              label: 'مجموع المشتريات',
              value: fmt.money(purchased),
              icon: Icons.shopping_cart_outlined,
              colors: AppColors.stock,
            ),
            StatCard(
              label: 'الباقي علينا للموردين',
              value: fmt.money(owed),
              icon: Icons.account_balance_wallet_outlined,
              colors: owed > 0 ? AppColors.expense : AppColors.ok,
            ),
          ],
        ),
        const SizedBox(height: 16),
        DataTableCard<Supplier>(
          columns: const [
            'المورد',
            'الهاتف',
            'العنوان',
            'ما يورّده',
            'فواتير الشراء',
            'مجموع المشتريات',
            'الباقي له علينا',
          ],
          items: list,
          emptyMessage:
              'لا يوجد موردون بعد. اضغط «إضافة مورد»، أو اكتب اسم المورد '
              'في فاتورة شراء فيُضاف تلقائياً',
          cells: (x) {
            final owedTo = s.owedTo(x);
            return [
              Text(x.name, style: const TextStyle(fontWeight: FontWeight.bold)),
              Text(x.phone, textDirection: TextDirection.ltr),
              Text(x.address.isEmpty ? '-' : x.address),
              Text(x.goods.isEmpty ? '-' : x.goods),
              Text('${s.purchasesFrom(x).length}'),
              Text(fmt.money(s.purchasedFrom(x))),
              Text(
                fmt.money(owedTo),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: owedTo > 0 ? AppColors.expense.last : AppColors.good,
                ),
              ),
            ];
          },
          extraActions: (x) => [
            TableAction(
              tooltip: 'أسعار المورد ودفعاته المقدمة',
              icon: Icons.account_balance_outlined,
              color: const Color(0xFF274C86),
              onTap: () => showSupplierDetails(context, x.id),
            ),
            TableAction(
              tooltip: 'فاتورة شراء من هذا المورد',
              icon: Icons.add_shopping_cart,
              color: AppColors.good,
              onTap: () => startDeal(context, sale: false, supplier: x),
            ),
          ],
          onRowTap: (x) => showSupplierDetails(context, x.id),
          onEdit: (x) => showSupplierForm(context, existing: x),
          onDelete: (x) async {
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
    );
  }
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
