/// الأجهزة (غير المتصفح): لا يوجد تسجيل دخول Google، فيُرجع null دائماً.
Future<String?> requestGoogleToken({
  required String clientId,
  required String scope,
  required bool silent,
}) async => null;
