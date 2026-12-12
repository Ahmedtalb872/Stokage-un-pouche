/// يحوّل ملف PDF إلى صورة PNG واحدة (الصفحات تحت بعضها)، لتُرسل الفاتورة
/// صورةً تظهر مباشرة في واتساب.
///
/// الرسم والترميز يتمّان بمحرك Flutter نفسه (سريع ولا يجمّد الشاشة)، بدل
/// ترميز الصورة بكود Dart بطيء على الويب.
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:printing/printing.dart';

Future<Uint8List> pdfToImage(Uint8List pdf, {double dpi = 150}) async {
  final pages = <ui.Image>[];
  await for (final page in Printing.raster(pdf, dpi: dpi)) {
    pages.add(await page.toImage());
  }
  if (pages.isEmpty) throw StateError('تعذّر تحويل الفاتورة إلى صورة');
  var image = pages.first;
  if (pages.length > 1) {
    final width = pages.map((p) => p.width).reduce((a, b) => a > b ? a : b);
    final height = pages.fold<int>(0, (h, p) => h + p.height);
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec);
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      ui.Paint()..color = const ui.Color(0xFFFFFFFF),
    );
    var y = 0.0;
    for (final p in pages) {
      canvas.drawImage(p, ui.Offset(0, y), ui.Paint());
      y += p.height;
    }
    image = await rec.endRecording().toImage(width, height);
  }
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  for (final p in pages) {
    p.dispose();
  }
  if (data == null) throw StateError('تعذّر تحويل الفاتورة إلى صورة');
  return data.buffer.asUint8List();
}
