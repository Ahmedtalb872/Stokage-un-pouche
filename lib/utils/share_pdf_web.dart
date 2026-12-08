import 'dart:js_interop';
import 'dart:typed_data';

import 'package:printing/printing.dart';
import 'package:web/web.dart' as web;

/// في المتصفح: على الهاتف والجهاز اللوحي تُفتح قائمة المشاركة بالملف وحده
/// (بدون رابط blob الذي كان يظهر مع الفاتورة في واتساب)، وعلى الحاسوب
/// يُنزَّل الملف.
Future<void> sharePdfFile(Uint8List bytes, String filename) async {
  if (await _shareOnPhone(bytes, filename, 'application/pdf')) return;
  await Printing.sharePdf(bytes: bytes, filename: filename);
}

/// يرسل صورة (الفاتورة كصورة): على الهاتف عبر قائمة المشاركة فتظهر صورةً
/// في واتساب، وعلى الحاسوب تُنزَّل.
///
/// يعيد false على الهاتف إذا رفض المتصفح فتح قائمة المشاركة (مثلاً لأن
/// الضغطة انتهت مهلتها)، فتطلب الواجهة ضغطة جديدة بدل التنزيل.
Future<bool> shareImageFile(Uint8List bytes, String filename) async {
  if (_isPhone && _canShareFiles(filename, 'image/jpeg')) {
    return _shareOnPhone(bytes, filename, 'image/jpeg');
  }
  // متصفح لا يشارك الملفات (أو حاسوب): تُنزَّل الصورة.
  _download(bytes, filename, 'image/jpeg');
  return true;
}

/// هل يستطيع المتصفح مشاركة ملف من هذا النوع مع التطبيقات؟
bool _canShareFiles(String filename, String type) {
  try {
    final probe = web.File(
      <JSAny>[].toJS,
      filename,
      web.FilePropertyBag(type: type),
    );
    return web.window.navigator.canShare(web.ShareData(files: [probe].toJS));
  } catch (_) {
    return false;
  }
}

void _download(Uint8List bytes, String filename, String type) {
  final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: type));
  final url = web.URL.createObjectURL(blob);
  final a = web.HTMLAnchorElement()
    ..href = url
    ..download = filename;
  web.document.body?.append(a);
  a.click();
  a.remove();
  Future.delayed(
    const Duration(seconds: 30),
    () => web.URL.revokeObjectURL(url),
  );
}

/// يفتح قائمة مشاركة الهاتف بالملف وحده؛ يعيد false إذا لم تتوفر.
Future<bool> _shareOnPhone(
  Uint8List bytes,
  String filename,
  String type,
) async {
  if (_isPhone) {
    final file = web.File(
      [bytes.toJS].toJS,
      filename,
      web.FilePropertyBag(type: type),
    );
    final data = web.ShareData(files: [file].toJS);
    bool canShare;
    try {
      canShare = web.window.navigator.canShare(data);
    } catch (_) {
      // متصفحات قديمة بدون Web Share: ننزّل الملف.
      canShare = false;
    }
    if (canShare) {
      try {
        await web.window.navigator.share(data).toDart;
        return true;
      } catch (e) {
        // أغلق المستخدم قائمة المشاركة.
        if ('$e'.contains('AbortError')) return true;
        // رفض المتصفح المشاركة (مثلاً انتهت مهلة الضغطة): ننزّل الملف.
      }
    }
  }
  return false;
}

/// هاتف أو جهاز لوحي. الأجهزة اللوحية تفتح المواقع غالباً بوضع الحاسوب
/// فلا يظهر نوعها في userAgent، فنعتمد أيضاً على شاشة اللمس.
bool get _isPhone {
  final nav = web.window.navigator;
  if (RegExp(
    'Android|iPhone|iPad|iPod|Mobile',
    caseSensitive: false,
  ).hasMatch(nav.userAgent)) {
    return true;
  }
  // iPad بلوحة مفاتيح وفأرة يُظهر نفسه حاسوباً (Macintosh) ومؤشره «دقيق»،
  // لكن شاشته تبقى شاشة لمس، فيكفي وجود اللمس.
  try {
    return nav.maxTouchPoints > 0;
  } catch (_) {
    return false;
  }
}
