import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../models/sale_entry.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../utils/format.dart' as fmt;
import '../widgets/common.dart';
import '../widgets/data_table_card.dart';

/// أعمدة سجل المبيعات بنفس ترتيب جدول Excel.
const saleColumns = [
  'التاريخ',
  'كود الصنف',
  'اسم الزبون',
  'اسم الصنف',
  'عدد الكراتين',
  'الوزن الإجمالي',
  'الوزن الصافي',
  'سعر البيع',
  'السعر الإجمالي',
  'نوع العملية',
  'نوع الدفع',
];

/// خلايا سطر واحد من سجل المبيعات.
List<Widget> saleCells(SaleEntry x) => [
  Text(fmt.date(x.date)),
  Text(x.code, textDirection: TextDirection.ltr),
  Text(x.customer, style: const TextStyle(fontWeight: FontWeight.bold)),
  Text(x.item),
  Text('${x.crates}'),
  Text(x.grossWeight > 0 ? fmt.number(x.grossWeight) : ''),
  Text(fmt.number(x.netWeight)),
  Text(fmt.number(x.price)),
  Text(
    fmt.number(x.total),
    style: const TextStyle(fontWeight: FontWeight.bold),
  ),
  _OperationChip(x.operation),
  Text(x.paymentType),
];

/// سجل المبيعات: كل بيع بالكرتون أو بالوزن، لكل زبون، نقداً أو بالدَّين.
class SalesLogScreen extends StatefulWidget {
  const SalesLogScreen({super.key});

  @override
  State<SalesLogScreen> createState() => _SalesLogScreenState();
}

class _SalesLogScreenState extends State<SalesLogScreen> {
  String _query = '';
  SaleOperation? _operation;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final q = _query.trim();
    final items = s.sales
        .where(
          (x) =>
              (_operation == null || x.operation == _operation) &&
              (q.isEmpty ||
                  x.customer.contains(q) ||
                  x.item.contains(q) ||
                  x.code.contains(q)),
        )
        .toList();
    double sum(Iterable<SaleEntry> l) => l.fold(0, (a, x) => a + x.total);
    final crates = items.fold<int>(0, (a, x) => a + x.crates);
    final weight = items.fold<double>(0, (a, x) => a + x.netWeight);

    return ListView(
      padding: pagePadding,
      children: [
        PageHeader(
          title: 'سجل المبيعات',
          icon: Icons.point_of_sale_outlined,
          subtitle: 'المبيعات بالكرتون أو بالوزن لكل زبون، نقداً أو بالدَّين',
          actionLabel: 'بيع جديد',
          onAction: () => showSaleEntryForm(context),
        ),
        StatGrid(
          children: [
            StatCard(
              label: 'إجمالي المبيعات',
              value: fmt.money(sum(items)),
              icon: Icons.point_of_sale,
              colors: AppColors.income,
            ),
            StatCard(
              label: 'مبيعات بالدَّين (مدين)',
              value: fmt.money(
                sum(items.where((x) => x.operation == SaleOperation.credit)),
              ),
              icon: Icons.account_balance_wallet_outlined,
              colors: AppColors.expense,
            ),
            StatCard(
              label: 'عدد الكراتين',
              value: fmt.number(crates),
              icon: Icons.inventory_2_outlined,
              colors: AppColors.capital,
            ),
            StatCard(
              label: 'الوزن الصافي',
              value: fmt.number(weight),
              unit: 'كغ',
              icon: Icons.scale_outlined,
              colors: AppColors.profit,
            ),
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 320,
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'ابحث بالزبون أو الصنف أو الكود',
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            SegmentedButton<SaleOperation?>(
              segments: [
                const ButtonSegment(value: null, label: Text('الكل')),
                for (final o in SaleOperation.values)
                  ButtonSegment(value: o, label: Text(o.label)),
              ],
              selected: {_operation},
              onSelectionChanged: (v) => setState(() => _operation = v.first),
            ),
          ],
        ),
        const SizedBox(height: 12),
        DataTableCard<SaleEntry>(
          columns: saleColumns,
          items: items,
          emptyMessage: 'لا توجد مبيعات مسجلة بعد',
          cells: saleCells,
          onEdit: (x) => showSaleEntryForm(context, existing: x),
          onDelete: (x) async {
            if (await confirmDelete(
              context,
              'بيع ${x.item} لـ ${x.customer}',
            )) {
              await s.deleteSale(x.id);
            }
          },
        ),
      ],
    );
  }
}

class _OperationChip extends StatelessWidget {
  final SaleOperation operation;
  const _OperationChip(this.operation);

  @override
  Widget build(BuildContext context) {
    final color = operation == SaleOperation.cash
        ? AppColors.income.last
        : AppColors.expense.last;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        operation.label,
        style: TextStyle(color: color, fontWeight: FontWeight.bold),
      ),
    );
  }
}

/// نموذج بيع جديد أو تعديله. الوزن الصافي يُحسب من الإجمالي وعدد الكراتين
/// ويمكن تعديله، والسعر الإجمالي يظهر مباشرة.
Future<void> showSaleEntryForm(BuildContext context, {SaleEntry? existing}) {
  final s = context.read<AppState>();
  final key = GlobalKey<FormState>();
  String text(double v) => v > 0 ? fmt.number(v) : '';
  var date = existing?.date ?? DateTime.now();
  final code = TextEditingController(text: existing?.code);
  final customer = TextEditingController(text: existing?.customer);
  final item = TextEditingController(text: existing?.item);
  final crates = TextEditingController(
    text: existing == null ? '' : '${existing.crates}',
  );
  final gross = TextEditingController(text: text(existing?.grossWeight ?? 0));
  final net = TextEditingController(text: text(existing?.netWeight ?? 0));
  final price = TextEditingController(text: text(existing?.price ?? 0));
  final payment = TextEditingController(text: existing?.paymentType);
  var operation = existing?.operation ?? SaleOperation.credit;

  int cratesValue() => fmt.parseNumber(crates.text)?.toInt() ?? 0;

  void fillNet() {
    final g = fmt.parseNumber(gross.text) ?? 0;
    net.text = g > 0 ? fmt.number(SaleEntry.netFrom(g, cratesValue())) : '';
  }

  SaleEntry build() => SaleEntry(
    id: existing?.id ?? newId(),
    date: date,
    code: code.text.trim(),
    customer: customer.text.trim(),
    item: item.text.trim(),
    crates: cratesValue(),
    grossWeight: fmt.parseNumber(gross.text) ?? 0,
    netWeight: fmt.parseNumber(net.text) ?? 0,
    price: fmt.parseNumber(price.text) ?? 0,
    operation: operation,
    paymentType: payment.text.trim(),
  );

  return showFormDialog(
    context: context,
    formKey: key,
    title: existing == null ? 'بيع جديد' : 'تعديل البيع',
    fields: (setState) => [
      DateField(
        label: 'التاريخ',
        value: date,
        onChanged: (d) => setState(() => date = d),
      ),
      _Suggest(
        controller: customer,
        label: 'اسم الزبون',
        options: s.saleCustomers,
        required: true,
      ),
      _Suggest(
        controller: item,
        label: 'اسم الصنف',
        options: s.saleItems,
        required: true,
        onPicked: (v) => setState(() {
          final last = s.lastSaleOf(v);
          if (last == null) return;
          if (code.text.trim().isEmpty) code.text = last.code;
          if (price.text.trim().isEmpty) price.text = text(last.price);
        }),
      ),
      TextFormField(
        controller: code,
        decoration: const InputDecoration(labelText: 'كود الصنف'),
      ),
      TextFormField(
        controller: crates,
        decoration: const InputDecoration(labelText: 'عدد الكراتين'),
        keyboardType: TextInputType.number,
        validator: numberValidator(min: 1),
        onChanged: (_) => setState(fillNet),
      ),
      TextFormField(
        controller: gross,
        decoration: const InputDecoration(
          labelText: 'الوزن الإجمالي (كغ)',
          helperText: 'اتركه فارغاً للأصناف التي تُباع بالكرتون',
        ),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        validator: numberValidator(required: false),
        onChanged: (_) => setState(fillNet),
      ),
      TextFormField(
        controller: net,
        decoration: InputDecoration(
          labelText: 'الوزن الصافي (كغ)',
          helperText:
              'يُحسب بطرح ${fmt.number(SaleEntry.tarePerCrate)} كغ لكل كرتون',
        ),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        validator: numberValidator(required: false),
        onChanged: (_) => setState(() {}),
      ),
      TextFormField(
        controller: price,
        decoration: InputDecoration(
          labelText: 'سعر البيع',
          helperText: (fmt.parseNumber(net.text) ?? 0) > 0
              ? 'للكيلو (الصنف له وزن)'
              : 'للكرتون',
        ),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        validator: numberValidator(min: 0.01),
        onChanged: (_) => setState(() {}),
      ),
      Text(
        'السعر الإجمالي: ${fmt.money(build().total)}',
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 16,
          color: AppColors.income.last,
        ),
      ),
      const Text('نوع العملية', style: TextStyle(fontWeight: FontWeight.bold)),
      SegmentedButton<SaleOperation>(
        segments: [
          for (final o in SaleOperation.values)
            ButtonSegment(value: o, label: Text(o.label)),
        ],
        selected: {operation},
        onSelectionChanged: (v) => setState(() => operation = v.first),
      ),
      TextFormField(
        controller: payment,
        decoration: const InputDecoration(
          labelText: 'نوع الدفع (اختياري)',
          hintText: 'نقداً، تحويل بنكي، Bankily...',
        ),
      ),
    ],
    onSave: () => s.saveSale(build()),
  );
}

/// حقل نصي يقترح القيم المسجلة سابقاً.
class _Suggest extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final List<String> options;
  final bool required;
  final ValueChanged<String>? onPicked;
  const _Suggest({
    required this.controller,
    required this.label,
    required this.options,
    this.required = false,
    this.onPicked,
  });

  @override
  State<_Suggest> createState() => _SuggestState();
}

class _SuggestState extends State<_Suggest> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RawAutocomplete<String>(
    textEditingController: widget.controller,
    focusNode: _focus,
    optionsBuilder: (v) {
      final q = v.text.trim();
      if (q.isEmpty) return const [];
      return widget.options.where((o) => o.contains(q) && o != q);
    },
    onSelected: (v) => widget.onPicked?.call(v),
    fieldViewBuilder: (context, c, focus, onSubmit) => TextFormField(
      controller: c,
      focusNode: focus,
      decoration: InputDecoration(labelText: widget.label),
      validator: widget.required ? requiredText : null,
      onFieldSubmitted: (_) => onSubmit(),
    ),
    optionsViewBuilder: (context, onSelect, opts) => Align(
      alignment: AlignmentDirectional.topStart,
      child: Material(
        elevation: 4,
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 220, maxWidth: 360),
          child: ListView(
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            children: [
              for (final o in opts)
                ListTile(title: Text(o), onTap: () => onSelect(o)),
            ],
          ),
        ),
      ),
    ),
  );
}
