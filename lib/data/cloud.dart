import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'google_auth.dart';
import 'synced_storage.dart';

/// معرّف تطبيق Google (OAuth Client ID للويب). ليس سراً، ويمكن تغييره عند البناء
/// بـ --dart-define=GOOGLE_CLIENT_ID=... والقيمة الفارغة تعني العمل على الجهاز فقط.
const googleClientId = String.fromEnvironment('GOOGLE_CLIENT_ID');

/// الصلاحيات: البريد الإلكتروني، ومساحة التطبيق المخفية في Google Drive فقط.
const _driveScopes =
    'openid email https://www.googleapis.com/auth/drive.appdata';

/// السحابة تعمل على المتصفح ومع معرّف مُعدّ؛ وإلا يعمل التطبيق على الجهاز فقط.
bool get cloudConfigured => kIsWeb && googleClientId.isNotEmpty;

/// حالة المزامنة، أو null عند العمل على الجهاز فقط.
final cloudSync = ValueNotifier<SyncStatus?>(null);

/// يُستدعى من زر «تسجيل الخروج»؛ يعيّنه [CloudGate].
Future<void> Function()? cloudSignOut;

/// بريد الحساب الداخل، أو null عند العمل على الجهاز فقط.
String? cloudAccountEmail;

/// عامل المخزون يرى المخزون فقط. كل حساب Google يملك بياناته، فلا يُفعَّل تلقائياً.
bool isStockWorker = false;

/// حساب الدخول: رمز الوصول للدرايف والبريد.
class DriveAccount {
  final String token;
  final String email;
  const DriveAccount(this.token, this.email);
}

/// يدخل بحساب Google ويطلب صلاحية Google Drive. يُرجع null عند الرفض أو عدم الاتصال.
Future<DriveAccount?> signInWithGoogle({bool silent = false}) async {
  try {
    final token = await requestGoogleToken(
      clientId: googleClientId,
      scope: _driveScopes,
      silent: silent,
    );
    if (token == null) return null;
    final r = await http.get(
      Uri.parse('https://www.googleapis.com/oauth2/v3/userinfo'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (r.statusCode != 200) return null;
    final email = (jsonDecode(r.body) as Map)['email'];
    return email is String ? DriveAccount(token, email) : null;
  } catch (_) {
    return null;
  }
}
