import 'package:flutter/material.dart';

import '../data/cloud.dart';
import '../data/drive_store.dart';
import '../data/storage.dart';
import '../data/synced_storage.dart';
import '../main.dart';
import '../models/invoice.dart';
import '../state/app_state.dart';
import '../widgets/brand.dart';

/// بوابة التطبيق المربوط بـ Google Drive: شاشة الدخول، ثم تحميل البيانات،
/// ثم التطبيق. يبقى الدخول محفوظاً على الجهاز حتى «تسجيل الخروج».
class CloudGate extends StatefulWidget {
  const CloudGate({super.key});

  @override
  State<CloudGate> createState() => _CloudGateState();
}

enum _Stage { starting, login, loading, ready }

class _CloudGateState extends State<CloudGate> {
  static const _savedKey = 'cloud_account';

  _Stage _stage = _Stage.starting;
  AppState? _state;
  SyncedStorage? _storage;
  String? _loginError;

  @override
  void initState() {
    super.initState();
    cloudSignOut = _signOut;
    _start();
  }

  @override
  void dispose() {
    _closeStorage();
    cloudSignOut = null;
    super.dispose();
  }

  Future<Storage> get _local => openLocalStorage();

  /// الجلسة المحفوظة على الجهاز تُستعمل مباشرة ما دام رمزها صالحاً. إذا انتهى
  /// نجدده بلا نافذة؛ وإذا تعذّر ذلك نعرض شاشة الدخول.
  Future<void> _start() async {
    final saved = await (await _local).readList(_savedKey);
    if (saved.isEmpty) {
      setState(() => _stage = _Stage.login);
      return;
    }
    setState(() => _stage = _Stage.loading);
    final last = saved.first;
    final token = last['token'] as String?;
    final email = last['email'] as String?;
    final exp = last['exp'] as int?;
    DriveAccount? account;
    if (token != null && email != null && exp != null) {
      final stored = DriveAccount(
        token,
        email,
        DateTime.fromMillisecondsSinceEpoch(exp),
      );
      if (stored.valid) account = stored;
    }
    account ??= await _renew();
    if (!mounted) return;
    if (account == null) {
      setState(() {
        _stage = _Stage.login;
        _loginError = 'انتهت الجلسة أو لا يوجد اتصال، سجّل الدخول من جديد';
      });
      return;
    }
    await _open(account);
  }

  /// تجديد الرمز بلا نافذة، ويُحفظ الجديد على الجهاز.
  Future<DriveAccount?> _renew() async {
    final account = await signInWithGoogle(silent: true);
    if (account != null) await _remember(account);
    return account;
  }

  Future<void> _remember(DriveAccount account) async {
    await (await _local).writeList(_savedKey, [
      {
        'email': account.email,
        'token': account.token,
        'exp': account.expiresAt.millisecondsSinceEpoch,
      },
    ]);
  }

  /// يُرجع رسالة خطأ، أو null عند نجاح الدخول.
  Future<String?> _signIn() async {
    final account = await signInWithGoogle();
    if (!mounted) return null;
    if (account == null) {
      return 'تعذّر الدخول، تأكد من الإنترنت ومن الموافقة على Google Drive';
    }
    setState(() {
      _stage = _Stage.loading;
      _loginError = null;
    });
    await _open(account);
    return null;
  }

  Future<void> _open(DriveAccount account) async {
    await _remember(account);
    final storage = SyncedStorage(
      local: await _local,
      remote: DriveRemoteStore(
        account.token,
        refreshToken: () async {
          final fresh = await _renew();
          return fresh?.token;
        },
      ),
    );
    await storage.init(AppState.storageKeys);
    cloudAccountEmail = account.email;
    final state = AppState(storage);
    await state.load();
    if (!isStockWorker) {
      // بيانات المؤسسة لا تحتاج البيانات التجريبية القديمة.
      await state.removeDemoData();
      await state.ensureDefaultWarehouses();
      await state.ensureDefaultProducts();
    }
    if (!mounted) {
      storage.dispose();
      return;
    }
    _storage = storage..status.addListener(_publishStatus);
    _publishStatus();
    setState(() {
      _state = state;
      _stage = _Stage.ready;
    });
  }

  void _closeStorage() {
    _storage?.status.removeListener(_publishStatus);
    _storage?.dispose();
    _storage = null;
    cloudSync.value = null;
    cloudAccountEmail = null;
  }

  void _publishStatus() => cloudSync.value = _storage?.status.value;

  /// يرفع ما لم يُرفع بعد (بحد أقصى بضع ثوانٍ) ثم يخرج.
  Future<void> _signOut() async {
    try {
      await _storage?.flush().timeout(const Duration(seconds: 8));
    } catch (_) {}
    await (await _local).writeList(_savedKey, const []);
    _closeStorage();
    setState(() {
      _state = null;
      _stage = _Stage.login;
    });
  }

  @override
  Widget build(BuildContext context) => switch (_stage) {
    _Stage.ready => AlfakhamaApp(state: _state!),
    _Stage.login => buildMaterialApp(
      home: LoginScreen(onSignIn: _signIn, initialError: _loginError),
    ),
    _ => buildMaterialApp(
      home: const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BrandLogo(size: 44, name: CompanyInfo.defaultName),
              SizedBox(height: 24),
              CircularProgressIndicator(),
              SizedBox(height: 12),
              Text('جارٍ تحميل البيانات...'),
            ],
          ),
        ),
      ),
    ),
  };
}

/// الدخول بحساب Google: يدخل المستخدم بريده وكلمة مروره عند Google، ثم يوافق
/// على الوصول إلى مساحة التطبيق في Google Drive.
class LoginScreen extends StatefulWidget {
  /// يُرجع رسالة الخطأ، أو null عند النجاح.
  final Future<String?> Function() onSignIn;
  final String? initialError;
  const LoginScreen({super.key, required this.onSignIn, this.initialError});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _error = widget.initialError;
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await widget.onSignIn();
    if (mounted) {
      setState(() {
        _busy = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(
                      child: BrandLogo(size: 44, name: CompanyInfo.defaultName),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'تسجيل الدخول',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'ادخل ببريدك في Google ووافق على الوصول إلى Google Drive. '
                      'تُحفظ بيانات المؤسسة في مساحة مخفية للتطبيق داخل Drive الخاص بحسابك.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: cs.onSurfaceVariant),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 14),
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: cs.error),
                      ),
                    ],
                    const SizedBox(height: 22),
                    FilledButton.icon(
                      onPressed: _busy ? null : _submit,
                      icon: _busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.login),
                      label: const Text('الدخول بحساب Google'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
