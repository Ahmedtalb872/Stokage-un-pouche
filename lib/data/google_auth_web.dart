import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// يطلب رمز وصول Google Drive من نافذة Google. [silent] يحاول بلا نافذة
/// (لمن وافق من قبل). يُرجع الرمز ومدة صلاحيته، أو null إذا رفض المستخدم
/// أو تعذّر الطلب.
Future<({String token, int expiresIn})?> requestGoogleToken({
  required String clientId,
  required String scope,
  required bool silent,
}) {
  final done = Completer<({String token, int expiresIn})?>();
  void finish(({String token, int expiresIn})? token) {
    if (!done.isCompleted) done.complete(token);
  }

  final config = JSObject()
    ..setProperty('client_id'.toJS, clientId.toJS)
    ..setProperty('scope'.toJS, scope.toJS)
    ..setProperty(
      'callback'.toJS,
      ((JSObject response) {
        final r = _TokenResponse(response);
        final token = r.accessToken?.toDart;
        if (r.error != null || token == null) {
          finish(null);
          return;
        }
        finish((token: token, expiresIn: r.expiresIn?.toDartInt ?? 3600));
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
  @JS('expires_in')
  external JSNumber? get expiresIn;
  external JSString? get error;
}
