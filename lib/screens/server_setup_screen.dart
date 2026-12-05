import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';
import '../services/api/kara_api_client.dart';
import '../theme/kara/kara_colors.dart';

/// The first-run screen: the customer enters the address of their own server.
///
/// The KARA app is sold per customer and each customer runs their own SpeedVipBot server, so
/// the API address cannot be baked into the APK. The installer prints it at the end of the
/// installation ("The KARA API address is: https://…"), and the customer types it here once.
/// The address can be changed later from «پروفایل ← آدرس سرور API».
class ServerSetupScreen extends StatefulWidget {
  /// Set when the screen is opened to *change* the address, not to set it for the first time.
  final bool isEditing;

  const ServerSetupScreen({super.key, this.isEditing = false});

  @override
  State<ServerSetupScreen> createState() => _ServerSetupScreenState();
}

class _ServerSetupScreenState extends State<ServerSetupScreen> {
  final _ctrl = TextEditingController();
  bool _checking = false;
  bool _ok = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppProvider>();
    _ctrl.text = app.baseUrl;
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  /// Checks that the address really answers before it is saved — a typo here would only show up
  /// later as a confusing "connection failed" on the login screen.
  Future<bool> _check(AppProvider app) async {
    final url = AppProvider.normalizeBaseUrl(_ctrl.text);
    if (url.isEmpty) {
      setState(() => _error = 'آدرس سرور را وارد کنید.');
      return false;
    }
    setState(() {
      _checking = true;
      _error = null;
      _ok = false;
    });
    try {
      final res = await KaraApiClient.checkServer(url);
      if (!mounted) return false;
      if (res) {
        setState(() => _ok = true);
        return true;
      }
      setState(() => _error = 'این آدرس به سرور کارا پاسخ نمی‌دهد.');
      return false;
    } catch (e) {
      if (!mounted) return false;
      setState(() => _error = 'اتصال به سرور برقرار نشد. آدرس را بررسی کنید.');
      return false;
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  void _save(AppProvider app) {
    app.setBaseUrl(_ctrl.text);
    if (widget.isEditing) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).pushReplacementNamed('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final app = context.watch<AppProvider>();

    return Scaffold(
      backgroundColor: c.bg,
      appBar: widget.isEditing
          ? AppBar(
              backgroundColor: c.bg,
              elevation: 0,
              centerTitle: true,
              title: const Text('آدرس سرور', style: TextStyle(fontFamily: 'Estedad', fontSize: 16)),
            )
          : null,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 12),
              _Header(c: c)
                  .animate()
                  .fadeIn(duration: 500.ms)
                  .slideY(begin: 0.15, end: 0),
              const SizedBox(height: 28),
              _Field(
                c: c,
                controller: _ctrl,
                error: _error,
                ok: _ok,
                onChanged: () {
                  if (_error != null || _ok) {
                    setState(() {
                      _error = null;
                      _ok = false;
                    });
                  }
                },
              )
                  .animate()
                  .fadeIn(delay: 200.ms, duration: 500.ms)
                  .slideY(begin: 0.15, end: 0),
              const SizedBox(height: 14),
              _Hint(c: c)
                  .animate()
                  .fadeIn(delay: 320.ms, duration: 500.ms),
              const SizedBox(height: 28),
              if (_ok)
                _OkBanner(c: c)
                    .animate()
                    .fadeIn(duration: 350.ms)
                    .scale(begin: const Offset(0.96, 0.96), end: const Offset(1, 1)),
              if (_ok) const SizedBox(height: 16),
              _Actions(
                c: c,
                checking: _checking,
                onCheck: () => _check(app),
                onSave: () => _save(app),
              )
                  .animate()
                  .fadeIn(delay: 420.ms, duration: 500.ms),
              const SizedBox(height: 20),
              if (!widget.isEditing)
                Text(
                  'این آدرس را در پایان نصب سرور به شما نشان داده شده است.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Estedad'),
                ).animate().fadeIn(delay: 520.ms, duration: 500.ms),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final KaraColors c;
  const _Header({required this.c});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 88,
          height: 88,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                c.primary.withValues(alpha: 0.28),
                c.primary.withValues(alpha: 0.0),
              ],
            ),
          ),
          child: Center(
            child: Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: c.card,
                border: Border.all(color: c.primary.withValues(alpha: 0.5), width: 2),
                boxShadow: c.shadow,
              ),
              child: Icon(Icons.dns_rounded, color: c.primary, size: 28),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'آدرس سرور شما',
          style: TextStyle(
            color: c.textPrimary,
            fontSize: 22,
            fontWeight: FontWeight.w900,
            fontFamily: 'Estedad',
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'کارا روی سرور خودتان اجرا می‌شود. آدرسی را وارد کنید که نصب‌کننده در پایان به شما نشان داد.',
          textAlign: TextAlign.center,
          style: TextStyle(color: c.textSecondary, fontSize: 13, height: 1.9, fontFamily: 'Estedad'),
        ),
      ],
    );
  }
}

class _Field extends StatelessWidget {
  final KaraColors c;
  final TextEditingController controller;
  final String? error;
  final bool ok;
  final VoidCallback onChanged;

  const _Field({
    required this.c,
    required this.controller,
    required this.error,
    required this.ok,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final border = error != null
        ? c.danger
        : (ok ? c.success : c.cardBorder);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: controller,
          onChanged: (_) => onChanged(),
          keyboardType: TextInputType.url,
          textDirection: TextDirection.ltr,
          autocorrect: false,
          style: TextStyle(
            color: c.textPrimary,
            fontSize: 15,
            fontFamily: 'Estedad',
          ),
          decoration: InputDecoration(
            hintText: 'https://app.example.com',
            hintStyle: TextStyle(color: c.textSecondary, fontSize: 14, fontFamily: 'Estedad'),
            filled: true,
            fillColor: c.card,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: border, width: 1.4),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: c.primary, width: 2),
            ),
            prefixIcon: Icon(Icons.link_rounded, color: c.textSecondary, size: 20),
            suffixIcon: ok
                ? Icon(Icons.check_circle_rounded, color: c.success, size: 20)
                : (error != null ? Icon(Icons.error_rounded, color: c.danger, size: 20) : null),
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Icons.info_outline_rounded, color: c.danger, size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  error!,
                  style: TextStyle(color: c.danger, fontSize: 12, fontFamily: 'Estedad'),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Hint extends StatelessWidget {
  final KaraColors c;
  const _Hint({required this.c});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.primary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.primary.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.lightbulb_outline_rounded, color: c.primary, size: 17),
              const SizedBox(width: 7),
              Text(
                'آدرس را از کجا بیاورم؟',
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Estedad',
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'بعد از نصب سرور، در انتهای صفحهٔ ترمینال این خط را می‌بینید:\n'
            '«The KARA API address is: https://…»\n\n'
            'همان آدرس را اینجا کپی کنید. اگر دامنه ندارید، چیزی شبیه '
            'http://203.0.113.5:8080 است.',
            style: TextStyle(color: c.textSecondary, fontSize: 11.5, height: 1.95, fontFamily: 'Estedad'),
          ),
        ],
      ),
    );
  }
}

class _OkBanner extends StatelessWidget {
  final KaraColors c;
  const _OkBanner({required this.c});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.success.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.success.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle_rounded, color: c.success, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'سرور کارا پاسخ داد. حالا وارد شوید.',
              style: TextStyle(color: c.textPrimary, fontSize: 12.5, fontFamily: 'Estedad'),
            ),
          ),
        ],
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  final KaraColors c;
  final bool checking;
  final VoidCallback onCheck;
  final VoidCallback onSave;

  const _Actions({
    required this.c,
    required this.checking,
    required this.onCheck,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 52,
          child: ElevatedButton.icon(
            onPressed: checking ? null : onCheck,
            icon: checking
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2.2, color: c.textPrimary),
                  )
                : const Icon(Icons.wifi_tethering_rounded, size: 20),
            label: Text(
              checking ? 'در حال بررسی...' : 'بررسی اتصال',
              style: TextStyle(fontFamily: 'Estedad', fontSize: 15, fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: c.card,
              foregroundColor: c.textPrimary,
              disabledBackgroundColor: c.card,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: c.cardBorder),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 52,
          child: ElevatedButton.icon(
            onPressed: onSave,
            icon: const Icon(Icons.arrow_forward_rounded, size: 20),
            label: const Text(
              'ادامه',
              style: TextStyle(fontFamily: 'Estedad', fontSize: 15, fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: c.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
          ),
        ),
      ],
    );
  }
}
