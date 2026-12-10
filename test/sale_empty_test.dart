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

    final errors = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = errors.add;
    await tester.tap(find.text('بيع جديد').first);
    await tester.pumpAndSettle();
    FlutterError.onError = previous;
    for (final e in errors) {
      // ignore: avoid_print
      print('SALE_ERROR ${e.exception}\n${e.stack}');
    }

    expect(errors, isEmpty);
    expect(tester.takeException(), isNull);
    expect(find.byType(InvoiceEditorPage), findsOneWidget);
  });
}
