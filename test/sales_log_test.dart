import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:alfakhama/data/storage.dart';
import 'package:alfakhama/main.dart';
import 'package:alfakhama/models/sale_entry.dart';
import 'package:alfakhama/state/app_state.dart';

void main() {
  test('total uses net weight or crates like the Excel sheet', () {
    final byWeight = SaleEntry(
      id: '1',
      date: DateTime(2026, 11, 27),
      customer: 'أحمد البركة',
      item: 'سبلة',
      crates: 30,
      grossWeight: 210,
      netWeight: SaleEntry.netFrom(210, 30),
      price: 1050,
    );
    expect(byWeight.netWeight, 201);
    expect(byWeight.total, 211050);

    final byCrate = SaleEntry(
      id: '2',
      date: DateTime(2026, 11, 25),
      customer: 'أحمد البركة',
      item: 'كيل',
      crates: 3,
      price: 13000,
    );
    expect(byCrate.total, 39000);
    expect(SaleEntry.fromJson(byWeight.toJson()).total, 211050);
  });

  testWidgets('a sale is added from the sales page', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final state = AppState(MemoryStorage());
    await state.load();
    await tester.pumpWidget(AlfakhamaApp(state: state));
    await tester.pumpAndSettle();

    await tester.tap(find.text('سجل المبيعات').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('بيع جديد').first);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'اسم الزبون'),
      'أحمد البركة',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'اسم الصنف'),
      'سبلة',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'عدد الكراتين'),
      '30',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'الوزن الإجمالي (كغ)'),
      '210',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'سعر البيع'),
      '1050',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();

    final sale = state.sales.single;
    expect(sale.netWeight, 201);
    expect(sale.total, 211050);
    expect(sale.operation, SaleOperation.credit);
    expect(find.text('أحمد البركة'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
