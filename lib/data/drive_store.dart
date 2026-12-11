import 'dart:convert';

import 'package:http/http.dart' as http;

import 'synced_storage.dart';

/// انتهت صلاحية الدخول (رمز Google الصالح ساعة تقريباً)؛ يلزم الدخول من جديد.
class DriveAuthException implements Exception {
  @override
  String toString() => 'انتهت صلاحية الدخول إلى Google Drive';
}

/// يحفظ كل قائمة في ملف JSON داخل مساحة التطبيق المخفية في Google Drive
/// (appDataFolder). هذه المساحة لا يراها المستخدم في Drive ولا تراها تطبيقات أخرى.
class DriveRemoteStore implements RemoteStore {
  static const _files = 'https://www.googleapis.com/drive/v3/files';
  static const _upload = 'https://www.googleapis.com/upload/drive/v3/files';

  final String token;

  /// معرّف ملف Drive لكل مفتاح، يُملأ عند القراءة ويُحدَّث عند الإنشاء.
  final Map<String, String> _ids = {};

  DriveRemoteStore(this.token);

  Map<String, String> get _auth => {'Authorization': 'Bearer $token'};

  @override
  Future<Map<String, List<Map<String, dynamic>>>> fetchAll() async {
    _ids.clear();
    String? pageToken;
    do {
      final uri = Uri.parse(_files).replace(
        queryParameters: {
          'spaces': 'appDataFolder',
          'fields': 'nextPageToken,files(id,name)',
          'pageSize': '1000',
          if (pageToken != null) 'pageToken': pageToken,
        },
      );
      final body = _decode(await http.get(uri, headers: _auth));
      for (final f in (body['files'] as List? ?? const [])) {
        final name = (f as Map)['name'] as String;
        if (!name.endsWith('.json')) continue;
        _ids[name.substring(0, name.length - 5)] = f['id'] as String;
      }
      pageToken = body['nextPageToken'] as String?;
    } while (pageToken != null);

    final out = <String, List<Map<String, dynamic>>>{};
    for (final entry in _ids.entries) {
      final r = await http.get(
        Uri.parse('$_files/${entry.value}?alt=media'),
        headers: _auth,
      );
      _check(r);
      out[entry.key] = (jsonDecode(utf8.decode(r.bodyBytes)) as List)
          .cast<Map<String, dynamic>>();
    }
    return out;
  }

  @override
  Future<void> put(String key, List<Map<String, dynamic>> items) async {
    final content = utf8.encode(jsonEncode(items));
    final id = _ids[key];
    if (id != null) {
      _check(
        await http.patch(
          Uri.parse('$_upload/$id?uploadType=media'),
          headers: {..._auth, 'Content-Type': 'application/json'},
          body: content,
        ),
      );
      return;
    }
    // ملف جديد: رفع متعدد الأجزاء؛ الجزء الأول الاسم والمكان، والثاني المحتوى.
    const boundary = 'alfakhama_boundary';
    final body = [
      '--$boundary',
      'Content-Type: application/json; charset=UTF-8',
      '',
      jsonEncode({
        'name': '$key.json',
        'parents': ['appDataFolder'],
      }),
      '--$boundary',
      'Content-Type: application/json',
      '',
      jsonEncode(items),
      '--$boundary--',
    ].join('\r\n');
    final r = await http.post(
      Uri.parse('$_upload?uploadType=multipart&fields=id'),
      headers: {
        ..._auth,
        'Content-Type': 'multipart/related; boundary=$boundary',
      },
      body: utf8.encode(body),
    );
    _check(r);
    _ids[key] = _decode(r)['id'] as String;
  }

  static Map<String, dynamic> _decode(http.Response r) {
    _check(r);
    return jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
  }

  static void _check(http.Response r) {
    if (r.statusCode == 401) throw DriveAuthException();
    if (r.statusCode >= 300) {
      throw Exception('Google Drive ${r.statusCode}: ${r.body}');
    }
  }
}
