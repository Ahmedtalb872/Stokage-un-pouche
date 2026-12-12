/// الأجهزة (غير المتصفح): لا يوجد تسجيل دخول Google، فيُرجع null دائماً.
Future<({String token, int expiresIn})?> requestGoogleToken({
  required String clientId,
  required String scope,
  required bool silent,
}) async => null;
