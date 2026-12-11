import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// يطلب رمز وصول Google Drive من نافذة Google. [silent] يحاول بلا نافذة
/// (لمن وافق من قبل). يُرجع الرمز، أو null إذا رفض المستخدم أو تعذّر الطلب.
Future<String?> requestGoogleToken({
  required String clientId,
  required String scope,
  required bool silent,
}) {
  final done = Completer<String?>();
  void finish(String? token) {
    if (!done.isCompleted) done.complete(token);
  }

  final config = JSObject()
    ..setProperty('client_id'.toJS, clientId.toJS)
    ..setProperty('scope'.toJS, scope.toJS)
    ..setProperty(
      'callback'.toJS,
      ((JSObject response) {
        final r = _TokenResponse(response);
        finish(r.error == null ? r.accessToken?.toDart : null);
      }).toJS,
    )
    ..setProperty('error_callback'.toJS, ((JSAny? _) => finish(null)).toJS);

  final client = _initTokenClient(config);
  final overrides = JSObject()
    ..setProperty('prompt'.toJS, (silent ? 'none' : '').toJS);
  client.requestAccessToken(overrides);

  return done.future.timeout(
    Duration(seconds: silent ? 20 : 180),
    onTimeout: () => null,
  );
}

@JS('google.accounts.oauth2.initTokenClient')
external _TokenClient _initTokenClient(JSObject config);

extension type _TokenClient(JSObject _) implements JSObject {
  external void requestAccessToken(JSObject overrides);
}

extension type _TokenResponse(JSObject _) implements JSObject {
  @JS('access_token')
  external JSString? get accessToken;
  external JSString? get error;
}
