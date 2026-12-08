/// يحوّل ملف PDF إلى صورة JPEG واحدة (الصفحات تحت بعضها)، لتُرسل الفاتورة
/// صورةً تظهر مباشرة في واتساب.
library;

import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:printing/printing.dart';

Future<Uint8List> pdfToJpeg(Uint8List pdf, {double dpi = 150}) async {
  final pages = <img.Image>[];
  await for (final page in Printing.raster(pdf, dpi: dpi)) {
    pages.add(
      img.Image.fromBytes(
        width: page.width,
        height: page.height,
        bytes: page.pixels.buffer,
        bytesOffset: page.pixels.offsetInBytes,
        numChannels: 4,
      ),
    );
  }
  if (pages.isEmpty) throw StateError('تعذّر تحويل الفاتورة إلى صورة');
  final width = pages.map((p) => p.width).reduce((a, b) => a > b ? a : b);
  final height = pages.fold<int>(0, (h, p) => h + p.height);
  final out = img.Image(width: width, height: height);
  img.fill(out, color: img.ColorRgb8(255, 255, 255));
  var y = 0;
  for (final p in pages) {
    img.compositeImage(out, p, dstY: y);
    y += p.height;
  }
  return img.encodeJpg(out, quality: 90);
}
