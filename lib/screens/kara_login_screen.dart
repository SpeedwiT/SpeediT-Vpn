import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:pin_code_fields/pin_code_fields.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';
import '../services/api/kara_api_client.dart';
import '../theme/kara/kara_colors.dart';
import '../theme/kara/kara_logo.dart';
import '../widgets/kara_glass.dart';

/// The app's entrance: sign in with a phone code, a Google account or an email + password.
///
/// The layout follows the glassmorphism reference: a dark geometric backdrop, a frosted
/// panel that slides in, and the KARA mark on top of it.
class KaraLoginScreen extends StatefulWidget {
  const KaraLoginScreen({super.key});

  @override
  State<KaraLoginScreen> createState() => _KaraLoginScreenState();
}

enum _AuthMode { phone, email }

enum _Stage { credentials, otp }

class _KaraLoginScreenState extends State<KaraLoginScreen> {
  final _phoneCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();

  _AuthMode _mode = _AuthMode.phone;
  _Stage _stage = _Stage.credentials;
  bool _register = false;
  bool _loading = false;
  bool _verified = false;
  String? _error;
  int _resendSeconds = 0;

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }


/// Turns a server error into a Persian sentence the customer can act on.
///
/// The server already sends Persian messages; the code in `code` says what kind of
/// problem it was, and some of them (a sign-in method that is switched off) need a
/// sentence of their own rather than the raw server text.
String _friendlyError(Object error) {
  if (error is KaraApiException) {
    switch (error.code) {
      case 'disabled':
        return 'این روش ورود الان فعال نیست. از روش دیگر استفاده کنید یا از مدیر سرور بخواهید آن را روشن کند.';
      case 'not_enabled':
        return 'این روش ورود الان فعال نیست. از روش دیگر استفاده کنید یا از مدیر سرور بخواهید آن را روشن کند.';
      case 'bad_phone':
        return 'شماره موبایل معتبر نیست.';
      case 'bad_email':
        return 'ایمیل معتبر نیست.';
      case 'bad_password':
        return 'رمز عبور درست نیست.';
      case 'email_taken':
        return 'این ایمیل قبلاً ثبت شده است. وارد شوید.';
      case 'rate_limit':
        return 'تعداد درخواست‌ها بیش از حد مجاز است. کمی بعد دوباره تلاش کنید.';
      case 'no_token':
        return 'نشست شما تمام شده است. دوباره وارد شوید.';
      case 'bad_token':
        return 'نشست شما معتبر نیست. دوباره وارد شوید.';
      case 'expired':
        return 'نشست شما منقضی شده است. دوباره وارد شوید.';
      case 'forbidden':
        return 'برای این کار باید وارد حساب خود شوید.';
      case 'network':
      case 'connection':
        return 'به سرور وصل نشدیم. اینترنت یا آدرس سرور را بررسی کنید.';
      case 'timeout':
        return 'سرور جواب نداد. کمی بعد دوباره تلاش کنید.';
    }
    final message = error.message.trim();
    if (message.isNotEmpty) return message;
    return 'خطایی رخ داد. کمی بعد دوباره تلاش کنید.';
  }
  final text = error.toString();
  if (text.contains('SocketException') || text.contains('Failed host lookup')) {
    return 'به سرور وصل نشدیم. اینترنت یا آدرس سرور را بررسی کنید.';
  }
  if (text.contains('TimeoutException')) {
    return 'سرور جواب نداد. کمی بعد دوباره تلاش کنید.';
  }
  return 'خطایی رخ داد. کمی بعد دوباره تلاش کنید.';
}

  // ---------------------------------------------------------------- phone + code

  Future<void> _sendOtp() async {
    final phone = _phoneCtrl.text.trim();
    if (phone.length < 10) {
      setState(() => _error = 'شماره موبایل معتبر نیست');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final app = context.read<AppProvider>();
    try {
      await app.api.loginWithPhone(phone);
      if (!mounted) return;
      setState(() {
        _stage = _Stage.otp;
        _loading = false;
        _resendSeconds = 90;
      });
      _startResendTimer();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _friendlyError(e);
      });
    }
  }

  void _startResendTimer() async {
    while (_resendSeconds > 0 && mounted) {
      await Future.delayed(const Duration(seconds: 1));
      if (mounted) setState(() => _resendSeconds--);
    }
  }

  Future<void> _verifyOtp(String otp) async {
    if (otp.length < 5) return;
    final phone = _phoneCtrl.text.trim();
    setState(() {
      _loading = true;
      _error = null;
    });
    final app = context.read<AppProvider>();
    try {
      final result = await app.api.verifyOtp(phone, otp);
      final token = result['token'] as String? ?? result['access_token'] as String? ?? '';
      if (token.isEmpty) throw Exception('خطا در دریافت توکن');
      await app.setToken(token, phone);
      if (!mounted) return;
      setState(() {
        _verified = true;
        _loading = false;
      });
      await Future.delayed(const Duration(milliseconds: 1500));
      if (!mounted) return;
      Navigator.pushReplacementNamed(context, '/home');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _friendlyError(e);
        _otpCtrl.clear();
      });
    }
  }

  // ---------------------------------------------------------------- email + password

  Future<void> _submitEmail() async {
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;
    if (email.isEmpty || password.isEmpty) {
      setState(() => _error = 'ایمیل و رمز عبور را وارد کنید.');
      return;
    }
    if (_register && password.length < 8) {
      setState(() => _error = 'رمز عبور باید حداقل ۸ کاراکتر باشد.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final app = context.read<AppProvider>();
    try {
      final result = _register
          ? await app.api.registerWithEmail(
              email: email,
              password: password,
              name: _nameCtrl.text.trim(),
            )
          : await app.api.loginWithEmail(email: email, password: password);
      final token = result['token'] as String? ?? result['access_token'] as String? ?? '';
      if (token.isEmpty) throw Exception('خطا در دریافت توکن ورود.');
      await app.setToken(token, email);
      if (!mounted) return;
      Navigator.pushReplacementNamed(context, '/home');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _friendlyError(e);
      });
    }
  }

  // ---------------------------------------------------------------- guest

  Future<void> _guestSignIn() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final app = context.read<AppProvider>();
    try {
      final result = await app.api.loginAsGuest();
      final token = result['token'] as String? ?? '';
      if (token.isEmpty) throw Exception('توکن ورود دریافت نشد.');
      await app.setGuest(token);
      if (!mounted) return;
      Navigator.pushReplacementNamed(context, '/home');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _friendlyError(e);
      });
    }
  }

  // ---------------------------------------------------------------- google

  Future<void> _googleSignIn() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final app = context.read<AppProvider>();
    try {
      // google_sign_in 6.x: on Android the client id comes from the native
      // config (google-services.json → default_web_client_id). A value passed
      // with --dart-define=GOOGLE_SERVER_CLIENT_ID=... overrides it, which is
      // handy for staging builds that use a different OAuth client.
      const override = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
      final google = GoogleSignIn(
        scopes: <String>['email', 'profile'],
        serverClientId: override.isEmpty ? null : override,
      );
      GoogleSignInAccount? account;
      try {
        // If the user closed the account chooser, fall back to a silent
        // sign-in so a previously-linked Google account still gets them in.
        account = await google.signIn() ?? await google.signInSilently();
      } on Exception catch (e) {
        throw Exception(_googleErrorText(e));
      }
      if (account == null) {
        setState(() {
          _loading = false;
          _error = 'ورود با گوگل انجام نشد. دوباره تلاش کنید.';
        });
        return;
      }
      final auth = await account.authentication;
      final idToken = auth.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw Exception('توکن گوگل دریافت نشد. لطفاً دوباره تلاش کنید.');
      }
      final result = await app.api.loginWithGoogle(
        idToken: idToken,
        subject: account.id,
        email: account.email,
        name: account.displayName,
        photoUrl: account.photoUrl,
      );
      final token = result['token'] as String? ?? result['access_token'] as String? ?? '';
      if (token.isEmpty) throw Exception('خطا در دریافت توکن ورود.');
      final user = result['user'];
      final phone = (user is Map && user['phone'] != null)
          ? '${user['phone']}'
          : account.email;
      await app.setToken(token, phone);
      if (!mounted) return;
      Navigator.pushReplacementNamed(context, '/home');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e is KaraApiException
            ? e.message
            : e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  /// Turns the platform errors of google_sign_in into readable Persian text.
  String _googleErrorText(Exception e) {
    final text = e.toString();
    if (text.contains('canceled') || text.contains('cancel')) {
      return 'ورود با گوگل لغو شد.';
    }
    if (text.contains('network_error') || text.contains('Failed host lookup')) {
      return 'اتصال اینترنت برقرار نشد. دوباره تلاش کنید.';
    }
    if (text.contains('sign_in_failed')) {
      return 'ورود با گوگل ناموفق بود. تنظیمات SHA-1 برنامه را بررسی کنید.';
    }
    if (text.contains('no') && text.contains('client')) {
      return 'ورود با گوگل روی این ساخت تنظیم نشده است. از ایمیل یا شماره موبایل وارد شوید.';
    }
    return 'ورود با گوگل ناموفق بود. دوباره تلاش کنید.';
  }

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final isDark = c.isDark;

    return Scaffold(
      backgroundColor: c.bg,
      body: KaraGeoBackground(
        animate: false,
        child: SafeArea(
          child: Stack(
            children: [
              SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 64, 20, 28),
                child: Column(
                  children: [
                    const KaraLogo(size: 86)
                        .animate()
                        .scale(
                          begin: const Offset(0.88, 0.88),
                          end: const Offset(1, 1),
                          duration: 380.ms,
                          curve: Curves.easeOutCubic,
                        )
                        .fadeIn(duration: 300.ms),
                    const SizedBox(height: 14),
                    Text(
                      'کارا',
                      style: TextStyle(
                        fontFamily: 'Estedad',
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'سوپر اپلیکیشن کارا',
                      style: TextStyle(
                        fontFamily: 'Estedad',
                        fontSize: 12.5,
                        color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569),
                      ),
                    ),
                    const SizedBox(height: 26),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 180),
                      switchInCurve: Curves.easeOutCubic,
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: child,
                      ),
                      child: _verified
                          ? _VerifiedSheet(
                              key: const ValueKey('verified'),
                              message: 'شماره شما با موفقیت تأیید شد.',
                            )
                          : _stage == _Stage.otp
                          ? _OtpPanel(
                              key: const ValueKey('otp'),
                              ctrl: _otpCtrl,
                              loading: _loading,
                              error: _error,
                              phone: _phoneCtrl.text.trim(),
                              resendSeconds: _resendSeconds,
                              onComplete: _verifyOtp,
                              onResend: () {
                                _otpCtrl.clear();
                                _sendOtp();
                              },
                              onBack: () => setState(() {
                                _stage = _Stage.credentials;
                                _error = null;
                              }),
                            )
                          : _CredentialsPanel(
                              key: const ValueKey('credentials'),
                              mode: _mode,
                              register: _register,
                              phoneCtrl: _phoneCtrl,
                              emailCtrl: _emailCtrl,
                              passwordCtrl: _passwordCtrl,
                              nameCtrl: _nameCtrl,
                              loading: _loading,
                              error: _error,
                              onModeChanged: (m) {
                                if (_mode == m) return;
                                setState(() {
                                  _mode = m;
                                  _error = null;
                                });
                              },
                              onToggleRegister: () => setState(() {
                                _register = !_register;
                                _error = null;
                              }),
                              onSendOtp: _sendOtp,
                              onSubmitEmail: _submitEmail,
                              onGoogle: _googleSignIn,
                              onGuest: _guestSignIn,
                            ),
                    ),
                  ],
                ),
              ),
              // Placed AFTER SingleChildScrollView so taps are never swallowed by the scroll view.
              PositionedDirectional(
                top: 8,
                end: 14,
                child: _ThemeToggle(
                  isDark: isDark,
                  onTap: () => context.read<AppProvider>().toggleTheme(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The sun/moon switch in the top corner of the login screen.
class _ThemeToggle extends StatelessWidget {
  final bool isDark;
  final VoidCallback onTap;

  const _ThemeToggle({required this.isDark, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.white,
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.16)
                : const Color(0xFFCBD5E1),
          ),
          boxShadow: isDark
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: Icon(
            isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            key: ValueKey(isDark),
            size: 19,
            color: isDark ? const Color(0xFFFFB800) : const Color(0xFF334155),
          ),
        ),
      ),
    );
  }
}

/// The frosted sign-in panel: the mode switch, the fields and the actions.
class _CredentialsPanel extends StatelessWidget {
  final _AuthMode mode;
  final bool register;
  final TextEditingController phoneCtrl;
  final TextEditingController emailCtrl;
  final TextEditingController passwordCtrl;
  final TextEditingController nameCtrl;
  final bool loading;
  final String? error;
  final ValueChanged<_AuthMode> onModeChanged;
  final VoidCallback onToggleRegister;
  final VoidCallback onSendOtp;
  final VoidCallback onSubmitEmail;
  final VoidCallback onGoogle;
  final VoidCallback onGuest;

  const _CredentialsPanel({
    super.key,
    required this.mode,
    required this.register,
    required this.phoneCtrl,
    required this.emailCtrl,
    required this.passwordCtrl,
    required this.nameCtrl,
    required this.loading,
    this.error,
    required this.onModeChanged,
    required this.onToggleRegister,
    required this.onSendOtp,
    required this.onSubmitEmail,
    required this.onGoogle,
    required this.onGuest,
  });

  @override
  Widget build(BuildContext context) {
    return KaraGlass(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ModeSwitch(mode: mode, onChanged: onModeChanged),
          const SizedBox(height: 20),
          if (mode == _AuthMode.phone) ...[
            const KaraGreetingBlock(
              title: 'خوش آمدید!',
              subtitle: 'شماره موبایل خود را وارد کنید تا کد تأیید برایتان ارسال شود.',
            ),
            const SizedBox(height: 20),
            KaraGlassField(
              controller: phoneCtrl,
              hint: '09xxxxxxxxx',
              label: 'شماره موبایل',
              icon: Icons.phone_iphone_rounded,
              keyboardType: TextInputType.phone,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(11),
              ],
              action: TextInputAction.done,
              onSubmitted: (_) => onSendOtp(),
            ),
            const SizedBox(height: 14),
            KaraGlassButton(
              label: 'دریافت کد تأیید',
              icon: Icons.sms_rounded,
              loading: loading,
              onTap: onSendOtp,
            ),
          ] else ...[
            const KaraGreetingBlock(
              title: 'خوش آمدید!',
              subtitle: 'با ایمیل و رمز عبور وارد شوید، یا حساب تازه‌ای بسازید.',
            ),
            const SizedBox(height: 20),
            if (register) ...[
              KaraGlassField(
                controller: nameCtrl,
                hint: 'نام و نام خانوادگی',
                label: 'نام',
                icon: Icons.badge_outlined,
                action: TextInputAction.next,
              ),
              const SizedBox(height: 14),
            ],
            KaraGlassField(
              controller: emailCtrl,
              hint: 'you@example.com',
              label: 'ایمیل',
              icon: Icons.alternate_email_rounded,
              keyboardType: TextInputType.emailAddress,
              action: TextInputAction.next,
            ),
            const SizedBox(height: 14),
            KaraGlassField(
              controller: passwordCtrl,
              hint: 'رمز عبور',
              label: 'رمز عبور',
              icon: Icons.lock_outline_rounded,
              obscure: true,
              action: TextInputAction.done,
              onSubmitted: (_) => onSubmitEmail(),
            ),
            const SizedBox(height: 18),
            KaraGlassButton(
              label: register ? 'ساخت حساب کاربری' : 'ورود',
              icon: register ? Icons.person_add_alt_1_rounded : Icons.login_rounded,
              loading: loading,
              onTap: onSubmitEmail,
            ),
            const SizedBox(height: 12),
            _LinkLine(
              text: register ? 'قبلاً حساب ساخته‌اید؟' : 'حساب کاربری ندارید؟',
              action: register ? 'وارد شوید' : 'ثبت‌نام کنید',
              onTap: onToggleRegister,
            ),
          ],
          if (error != null) ...[
            const SizedBox(height: 14),
            _ErrorLine(message: error!),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(child: Divider(color: Colors.white.withValues(alpha: 0.10), height: 1)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  'یا',
                  style: TextStyle(
                    fontFamily: 'Estedad',
                    fontSize: 11.5,
                    color: Colors.white.withValues(alpha: 0.45),
                  ),
                ),
              ),
              Expanded(child: Divider(color: Colors.white.withValues(alpha: 0.10), height: 1)),
            ],
          ),
          const SizedBox(height: 18),
          _GoogleButton(onTap: loading ? null : onGoogle),
          const SizedBox(height: 10),
          _GuestButton(onTap: loading ? null : onGuest),
        ],
      ),
    );
  }
}

/// "Continue without an account" — the visitor can look around before deciding to
/// sign in, and the parts that need an account ask for it when they are reached.
class _GuestButton extends StatelessWidget {
  final VoidCallback? onTap;

  const _GuestButton({this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 50,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withValues(alpha: 0.05)
              : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.12)
                : const Color(0xFFCBD5E1),
          ),
        ),
        child: Text(
          'ورود به‌عنوان مهمان',
          style: TextStyle(
            fontFamily: 'Estedad',
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: isDark ? Colors.white70 : const Color(0xFF334155),
          ),
        ),
      ),
    );
  }
}

/// The phone-code / email switch at the top of the panel.
class _ModeSwitch extends StatelessWidget {
  final _AuthMode mode;
  final ValueChanged<_AuthMode> onChanged;

  const _ModeSwitch({required this.mode, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.black.withValues(alpha: 0.26)
            : const Color(0xFFE2E8F0),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : const Color(0xFFCBD5E1),
        ),
      ),
      child: Row(
        children: [
          _Segment(
            label: 'شماره موبایل',
            icon: Icons.phone_iphone_rounded,
            active: mode == _AuthMode.phone,
            onTap: () => onChanged(_AuthMode.phone),
          ),
          _Segment(
            label: 'ایمیل',
            icon: Icons.alternate_email_rounded,
            active: mode == _AuthMode.email,
            onTap: () => onChanged(_AuthMode.email),
          ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  const _Segment({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final inactiveColor = isDark ? Colors.white.withValues(alpha: 0.65) : const Color(0xFF475569);
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOutCubic,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: active
                  ? const LinearGradient(
                      colors: [Color(0xFFFF8A3D), Color(0xFFFF6B00)],
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                    )
                  : null,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 15,
                  color: active ? Colors.white : inactiveColor,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: 'Estedad',
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: active ? Colors.white : inactiveColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The "your code is on its way" panel — the glass sheet from the second reference.
class _OtpPanel extends StatelessWidget {
  final TextEditingController ctrl;
  final bool loading;
  final String? error;
  final String phone;
  final int resendSeconds;
  final ValueChanged<String> onComplete;
  final VoidCallback onResend;
  final VoidCallback onBack;

  const _OtpPanel({
    super.key,
    required this.ctrl,
    required this.loading,
    this.error,
    required this.phone,
    required this.resendSeconds,
    required this.onComplete,
    required this.onResend,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return KaraGlass(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: GestureDetector(
              onTap: onBack,
              child: const Icon(Icons.arrow_forward_rounded, color: Color(0xFF94A3B8), size: 22),
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'کد تأیید',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Estedad',
              fontSize: 19,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'کد ۵ رقمی ارسال‌شده به $phone را وارد کنید',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Estedad',
              fontSize: 12,
              color: Color(0xFF94A3B8),
            ),
          ),
          const SizedBox(height: 22),
          Directionality(
            textDirection: TextDirection.ltr,
            child: PinCodeTextField(
              controller: ctrl,
              length: 5,
              appContext: context,
              autoFocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              pinTheme: PinTheme(
                shape: PinCodeFieldShape.box,
                borderRadius: BorderRadius.circular(14),
                fieldHeight: 56,
                fieldWidth: 50,
                activeColor: const Color(0xFFFF6B00),
                inactiveColor: Colors.white.withValues(alpha: 0.10),
                selectedColor: const Color(0xFFFF6B00),
                activeFillColor: Colors.black.withValues(alpha: 0.30),
                inactiveFillColor: Colors.black.withValues(alpha: 0.30),
                selectedFillColor: Colors.black.withValues(alpha: 0.30),
              ),
              textStyle: const TextStyle(
                fontFamily: 'Estedad',
                fontSize: 21,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
              onChanged: (_) {},
              onCompleted: onComplete,
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: 14),
            _ErrorLine(message: error!),
          ],
          const SizedBox(height: 18),
          if (loading)
            const Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(color: Color(0xFFFF6B00), strokeWidth: 2.4),
              ),
            )
          else if (resendSeconds > 0)
            Center(
              child: Text(
                'ارسال مجدد تا $resendSeconds ثانیه',
                style: const TextStyle(
                  fontFamily: 'Estedad',
                  fontSize: 12,
                  color: Color(0xFF94A3B8),
                ),
              ),
            )
          else
            Center(
              child: GestureDetector(
                onTap: onResend,
                child: const Text(
                  'ارسال مجدد کد',
                  style: TextStyle(
                    fontFamily: 'Estedad',
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFFF6B00),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The "verified" sheet: a green check inside a glowing rounded square.
class _VerifiedSheet extends StatelessWidget {
  final String message;

  const _VerifiedSheet({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return KaraGlass(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 5,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.20),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(height: 24),
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: const Color(0xFF0E3B2A),
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF10B981).withValues(alpha: 0.45),
                  blurRadius: 26,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: const Icon(Icons.check_rounded, color: Colors.white, size: 36),
          )
              .animate()
              .scale(
                begin: const Offset(0.4, 0.4),
                end: const Offset(1, 1),
                duration: 500.ms,
                curve: Curves.easeOutBack,
              ),
          const SizedBox(height: 20),
          const Text(
            'با موفقیت تأیید شد',
            style: TextStyle(
              fontFamily: 'Estedad',
              fontSize: 19,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Estedad',
              fontSize: 12.5,
              height: 1.8,
              color: Color(0xFF94A3B8),
            ),
          ),
        ],
      ),
    );
  }
}

class _GoogleButton extends StatelessWidget {
  final VoidCallback? onTap;
  const _GoogleButton({this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 50,
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.12)
                : const Color(0xFFCBD5E1),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.g_mobiledata_rounded, size: 26, color: Color(0xFFDB4437)),
            const SizedBox(width: 8),
            Text(
              'ورود با گوگل',
              style: TextStyle(
                fontFamily: 'Estedad',
                fontSize: 13.5,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : const Color(0xFF0F172A),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LinkLine extends StatelessWidget {
  final String text;
  final String action;
  final VoidCallback onTap;

  const _LinkLine({required this.text, required this.action, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            text,
            style: TextStyle(
              fontFamily: 'Estedad',
              fontSize: 12.5,
              color: Theme.of(context).brightness == Brightness.dark
                  ? const Color(0xFF94A3B8)
                  : const Color(0xFF475569),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            action,
            style: const TextStyle(
              fontFamily: 'Estedad',
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              color: Color(0xFFFF6B00),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorLine extends StatelessWidget {
  final String message;
  const _ErrorLine({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: const Color(0xFFEF4444).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.32)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, size: 17, color: Color(0xFFF87171)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontFamily: 'Estedad',
                fontSize: 12,
                color: Color(0xFFFCA5A5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
