// تسجيل الدخول بحساب Google: على المتصفح عبر Google Identity Services،
// وفي الأجهزة الأخرى لا توجد سحابة فيعمل التطبيق على الجهاز فقط.
export 'google_auth_io.dart'
    if (dart.library.js_interop) 'google_auth_web.dart';
