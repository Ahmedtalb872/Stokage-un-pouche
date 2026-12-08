import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../models/supplier.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../utils/format.dart' as fmt;
import '../widgets/common.dart';
import '../widgets/data_table_card.dart';
import 'business_actions.dart';

/// الموردون: من نشتري منهم، مع مجموع المشتريات والباقي لهم علينا.
///
/// المورد الجديد في فاتورة شراء يُضاف هنا تلقائياً.
class SuppliersScreen extends StatelessWidget {
  const SuppliersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final list = s.suppliers;
    final purchased = list.fold<double>(0, (a, x) => a + s.purchasedFrom(x));
    final owed = list.fold<double>(0, (a, x) => a + s.owedTo(x));

    return ListView(
      padding: pagePadding,
      children: [
        PageHeader(
          title: 'الموردون',
          icon: Icons.local_shipping_outlined,
          subtitle: 'من نشتري منهم البضاعة، وكم اشترينا، وكم بقي لهم علينا',
          actionLabel: 'إضافة مورد',
          onAction: () => showSupplierForm(context),
        ),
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
              tooltip: 'فاتورة شراء من هذا المورد',
              icon: Icons.add_shopping_cart,
              color: AppColors.good,
              onTap: () => startDeal(context, sale: false, supplier: x),
            ),
          ],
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
        decoration: const InputDecoration(labelText: 'الهاتف'),
        keyboardType: TextInputType.phone,
      ),
      TextFormField(
        controller: address,
        decoration: const InputDecoration(labelText: 'المدينة / العنوان'),
      ),
      TextFormField(
        controller: goods,
        decoration: const InputDecoration(
          labelText: 'ما يورّده',
          hintText: 'مثل: تمر، حليب، عصير',
        ),
      ),
      TextFormField(
        controller: notes,
        decoration: const InputDecoration(labelText: 'ملاحظات'),
        maxLines: 2,
      ),
    ],
    onSave: () => s.saveSupplier(
      Supplier(
        id: existing?.id ?? newId(),
        name: name.text.trim(),
        phone: phone.text.trim(),
        address: address.text.trim(),
        goods: goods.text.trim(),
        notes: notes.text.trim(),
      ),
    ),
  );
}
