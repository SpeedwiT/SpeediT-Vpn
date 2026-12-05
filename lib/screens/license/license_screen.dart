import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../services/api/kara_api_client.dart';
import '../../theme/kara/kara_colors.dart';
import '../../widgets/kara_kit.dart';

/// The bot's license, as the customer sees it inside the app.
///
/// It shows the full state (active / expired, the expiry date, the remaining days and why the
/// license is not active), lets the customer enter a license code and activate it right here, and
/// shows the seller's contact details so a new license can be bought without leaving the app.
class LicenseScreen extends StatefulWidget {
  const LicenseScreen({super.key});

  @override
  State<LicenseScreen> createState() => _LicenseScreenState();
}

class _LicenseScreenState extends State<LicenseScreen> {
  Map<String, dynamic>? _license;
  bool _loading = true;
  String? _error;

  final _codeCtrl = TextEditingController();
  bool _activating = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _load({bool check = false}) async {
    final app = context.read<AppProvider>();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = check ? await app.api.checkLicense() : await app.api.getLicense();
      if (!mounted) return;
      setState(() {
        _license = (data['license'] as Map?)?.cast<String, dynamic>() ?? data;
        _loading = false;
      });
    } on KaraApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'ارتباط با سرور برقرار نشد.';
        _loading = false;
      });
    }
  }

  Future<void> _activate() async {
    final code = _codeCtrl.text.trim();
    if (code.isEmpty) {
      karaToast(context, 'کد لایسنس را وارد کنید.', error: true);
      return;
    }
    final app = context.read<AppProvider>();
    setState(() => _activating = true);
    try {
      final data = await app.api.activateLicense(code);
      if (!mounted) return;
      setState(() {
        _license = (data['license'] as Map?)?.cast<String, dynamic>() ?? _license;
        _codeCtrl.clear();
      });
      karaToast(context, 'لایسنس با موفقیت فعال شد.');
    } on KaraApiException catch (e) {
      if (mounted) karaToast(context, e.message, error: true);
    } catch (_) {
      if (mounted) karaToast(context, 'فعال‌سازی ناموفق بود.', error: true);
    } finally {
      if (mounted) setState(() => _activating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final license = _license;
    final active = license?['active'] == true;
    final seller = (license?['seller'] as Map?)?.cast<String, dynamic>() ?? const <String, dynamic>{};

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.bg,
        elevation: 0,
        centerTitle: true,
        title: const Text('لایسنس ربات', style: TextStyle(fontFamily: 'Estedad', fontSize: 16)),
        actions: [
          IconButton(
            tooltip: 'بررسی مجدد',
            onPressed: _loading ? null : () => _load(check: true),
            icon: Icon(Icons.refresh_rounded, color: c.textSecondary),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        color: c.primary,
        onRefresh: () => _load(check: true),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            if (_loading)
              const Padding(
                padding: EdgeInsets.only(top: 60),
                child: Center(child: CircularProgressIndicator(color: Colors.white24)),
              )
            else if (_error != null)
              KaraErrorBanner(message: _error!)
            else if (license != null) ...[
              _StatusCard(license: license)
                  .animate()
                  .fadeIn(duration: 400.ms)
                  .slideY(begin: 0.08, end: 0),
              const SizedBox(height: 16),
              _ExpiryCard(license: license),
              const SizedBox(height: 16),
              if (!active) ...[
                _SellerCard(seller: seller),
                const SizedBox(height: 16),
              ],
              _ActivateCard(
                controller: _codeCtrl,
                loading: _activating,
                onActivate: _activate,
              ),
              const SizedBox(height: 16),
              _InfoCard(license: license),
            ],
          ],
        ),
      ),
    );
  }
}

/// The big card at the top: active or not, and why.
class _StatusCard extends StatelessWidget {
  final Map<String, dynamic> license;
  const _StatusCard({required this.license});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final active = license['active'] == true;
    final tone = active ? c.success : c.danger;
    final reason = '${license['reason'] ?? ''}';

    return KaraCard(
      glowing: active,
      borderColor: tone.withValues(alpha: 0.4),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: tone.withValues(alpha: 0.14),
                ),
                child: Icon(
                  active ? Icons.verified_rounded : Icons.gpp_maybe_rounded,
                  color: tone,
                  size: 28,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      active ? 'لایسنس فعال است' : 'لایسنس فعال نیست',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Estedad',
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${license['message'] ?? ''}',
                      style: TextStyle(color: c.textSecondary, fontSize: 12, height: 1.7, fontFamily: 'Estedad'),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (reason.isNotEmpty && reason != 'none')
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: c.bg.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'وضعیت: $reason',
                  style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Estedad'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// When the license was activated, when it ends, and how many days are left.
class _ExpiryCard extends StatelessWidget {
  final Map<String, dynamic> license;
  const _ExpiryCard({required this.license});

  String _date(String? iso) {
    if (iso == null || iso.isEmpty) return '—';
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return '—';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${parsed.year}/${two(parsed.month)}/${two(parsed.day)}';
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final remaining = license['remaining_days'];
    final permanent = license['permanent'] == true;
    final days = remaining is int ? remaining : null;

    return KaraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const KaraSectionTitle(title: 'جزئیات لایسنس', icon: Icons.info_outline_rounded),
          Row(
            children: [
              Expanded(
                child: KaraStatTile(
                  label: 'تاریخ انقضا',
                  value: permanent ? 'دائمی' : _date(license['expires_at']?.toString()),
                  icon: Icons.event_rounded,
                  color: c.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: KaraStatTile(
                  label: 'روز باقی‌مانده',
                  value: permanent ? '∞' : (days == null ? '—' : '$days روز'),
                  icon: Icons.hourglass_bottom_rounded,
                  color: (days != null && days <= 7) ? c.danger : c.success,
                  hint: (days != null && days <= 7 && !permanent) ? 'نزدیک به پایان' : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          KaraListTile(
            icon: Icons.play_circle_outline_rounded,
            title: 'تاریخ فعال‌سازی',
            subtitle: _date(license['activated_at']?.toString()),
            trailing: const SizedBox.shrink(),
          ),
          const SizedBox(height: 8),
          KaraListTile(
            icon: Icons.verified_user_outlined,
            title: 'تعداد فعال‌سازی‌ها',
            subtitle: '${license['activations'] ?? 0} بار',
            trailing: const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

/// How to reach the seller to buy a new license.
class _SellerCard extends StatelessWidget {
  final Map<String, dynamic> seller;
  const _SellerCard({required this.seller});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final telegram = '${seller['telegram'] ?? ''}';
    final phone = '${seller['phone'] ?? ''}';
    final email = '${seller['email'] ?? ''}';
    final site = '${seller['site'] ?? ''}';
    final note = '${seller['note'] ?? ''}';
    final price = seller['price'];
    final days = seller['days'];

    return KaraCard(
      borderColor: c.primary.withValues(alpha: 0.4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const KaraSectionTitle(
            title: 'خرید لایسنس جدید',
            subtitle: 'برای ادامهٔ استفاده از بخش‌های فروش، لایسنس تهیه کنید.',
            icon: Icons.shopping_bag_rounded,
          ),
          if (price is int && price > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: KaraChip(
                label: '${karaMoney(price)} تومان'
                    '${days is int && days > 0 ? ' • $days روز' : ''}',
                color: c.primary,
                filled: true,
              ),
            ),
          if (telegram.isNotEmpty)
            _ContactRow(
              icon: Icons.telegram_rounded,
              label: telegram,
              onCopy: () => _copy(context, telegram),
            ),
          if (phone.isNotEmpty)
            _ContactRow(
              icon: Icons.phone_rounded,
              label: phone,
              onCopy: () => _copy(context, phone),
            ),
          if (email.isNotEmpty)
            _ContactRow(
              icon: Icons.mail_outline_rounded,
              label: email,
              onCopy: () => _copy(context, email),
            ),
          if (site.isNotEmpty)
            _ContactRow(
              icon: Icons.language_rounded,
              label: site,
              onCopy: () => _copy(context, site),
            ),
          if (telegram.isEmpty && phone.isEmpty && email.isEmpty && site.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'اطلاعات تماس فروشنده در تنظیمات پنل مدیریت ثبت نشده است. با پشتیبانی خود سرور تماس بگیرید.',
                style: TextStyle(color: c.textSecondary, fontSize: 12, height: 1.8, fontFamily: 'Estedad'),
              ),
            ),
          if (note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                note,
                style: TextStyle(color: c.textSecondary, fontSize: 11.5, height: 1.8, fontFamily: 'Estedad'),
              ),
            ),
        ],
      ),
    );
  }

  void _copy(BuildContext context, String value) {
    Clipboard.setData(ClipboardData(text: value));
    karaToast(context, 'کپی شد.');
  }
}

class _ContactRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onCopy;

  const _ContactRow({required this.icon, required this.label, required this.onCopy});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: c.bg.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: c.cardBorder),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: c.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: TextStyle(color: c.textPrimary, fontSize: 13, fontFamily: 'Estedad'),
              ),
            ),
            InkWell(
              onTap: onCopy,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(Icons.copy_rounded, size: 16, color: c.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The form where the customer enters a license code and activates it.
class _ActivateCard extends StatelessWidget {
  final TextEditingController controller;
  final bool loading;
  final VoidCallback onActivate;

  const _ActivateCard({
    required this.controller,
    required this.loading,
    required this.onActivate,
  });

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return KaraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const KaraSectionTitle(
            title: 'فعال‌سازی لایسنس',
            subtitle: 'کد لایسنسی که فروشنده به شما داده را وارد کنید.',
            icon: Icons.vpn_key_rounded,
          ),
          TextField(
            controller: controller,
            textDirection: TextDirection.ltr,
            autocorrect: false,
            style: TextStyle(color: c.textPrimary, fontSize: 14, fontFamily: 'Estedad'),
            decoration: InputDecoration(
              hintText: 'SVL-...',
              hintStyle: TextStyle(color: c.textSecondary, fontSize: 13, fontFamily: 'Estedad'),
              filled: true,
              fillColor: c.bg.withValues(alpha: 0.5),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: c.cardBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: c.primary, width: 2),
              ),
            ),
          ),
          const SizedBox(height: 12),
          KaraPrimaryButton(
            label: 'فعال‌سازی لایسنس',
            icon: Icons.bolt_rounded,
            loading: loading,
            onPressed: onActivate,
          ),
        ],
      ),
    );
  }
}

/// The technical details (last check, the license server…).
class _InfoCard extends StatelessWidget {
  final Map<String, dynamic> license;
  const _InfoCard({required this.license});

  @override
  Widget build(BuildContext context) {
    final server = '${license['server'] ?? ''}';
    final verified = '${license['verified_at'] ?? ''}';

    return KaraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const KaraSectionTitle(title: 'اطلاعات تکمیلی', icon: Icons.manage_search_rounded),
          _Line(label: 'سرور لایسنس', value: server.isEmpty ? 'تنظیم نشده' : server),
          const SizedBox(height: 6),
          _Line(label: 'آخرین تأیید آنلاین', value: verified.isEmpty ? '—' : verified),
          if (license['void_note'] != null && '${license['void_note']}'.isNotEmpty) ...[
            const SizedBox(height: 6),
            _Line(label: 'دلیل لغو', value: '${license['void_note']}'),
          ],
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  final String label;
  final String value;
  const _Line({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$label:',
          style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Estedad'),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            value,
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.left,
            style: TextStyle(color: c.textPrimary, fontSize: 12, fontFamily: 'Estedad'),
          ),
        ),
      ],
    );
  }
}
