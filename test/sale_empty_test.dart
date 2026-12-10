import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:alfakhama/data/storage.dart';
import 'package:alfakhama/main.dart';
import 'package:alfakhama/screens/invoices_screen.dart';
import 'package:alfakhama/state/app_state.dart';

void main() {
  testWidgets('sale button on an empty account opens the invoice editor', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final state = AppState(MemoryStorage());
    await state.load();
    await tester.pumpWidget(AlfakhamaApp(state: state));
    await tester.pumpAndSettle();

    await tester.tap(find.text('بيع جديد').first);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(InvoiceEditorPage), findsOneWidget);
  });
}
