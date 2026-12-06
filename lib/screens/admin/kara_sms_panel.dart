import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../services/api/kara_api_client.dart';
import '../../theme/kara/kara_colors.dart';
import '../../widgets/kara_kit.dart';

/// The SMS panel: connect the customer to an SMS service, send a test message and read the
/// delivery log.
///
/// The API key is a secret — the server never returns it, only whether it is set. So the field
/// starts empty and a saved key is only replaced when something new is typed.
class KaraSmsPanel extends StatefulWidget {
  const KaraSmsPanel({super.key});

  @override
  State<KaraSmsPanel> createState() => _KaraSmsPanelState();
}

class _KaraSmsPanelState extends State<KaraSmsPanel> {
  static const _providers = <String, String>{
    'kavenegar': 'کاوه‌نگار',
    'niazpak': 'نیازپک',
    'mendipayamak': 'ملی‌پیامک',
    'smsir': 'اس‌ام‌اس‌ایر (sms.ir)',
    'console': 'فقط در لاگ سرور (آزمایشی)',
  };

  static const _events = <String, String>{
    'login': 'کد ورود به اپ',
    'payment': 'پرداخت موفق',
    'vpn': 'خرید سرویس VPN',
    'renew': 'تمدید سرویس',
    'ticket': 'تیکت جدید',
  };

  final _apiBaseCtrl = TextEditingController();
  final _apiKeyCtrl = TextEditingController();
  final _senderCtrl = TextEditingController();
  final _testPhoneCtrl = TextEditingController();
  final _testBodyCtrl = TextEditingController(text: 'سلام! این پیام آزمایشی کارا است.');

  String _provider = 'kavenegar';

  /// The sender field means something different per panel, so the hint says which
  /// value the chosen panel expects.
  String get _senderHint {
    switch (_provider) {
      case 'smsir':
        return 'شماره خط پیامک، مثلاً 30004505000017';
      case 'mendipayamak':
        return 'شماره فرستنده، مثلاً 10008566';
      case 'kavenegar':
      case 'niazpak':
        return 'شماره یا شناسه فرستنده';
      default:
        return 'شماره فرستنده';
    }
  }
  bool _enabled = false;
  bool _keySet = false;
  bool _loading = true;
  bool _saving = false;
  bool _sending = false;
  String? _error;
  String? _ok;
  final Map<String, bool> _eventState = {};
  List<Map<String, dynamic>> _log = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _apiBaseCtrl.dispose();
    _apiKeyCtrl.dispose();
    _senderCtrl.dispose();
    _testPhoneCtrl.dispose();
    _testBodyCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final app = context.read<AppProvider>();
    try {
      final data = await app.api.adminSettings();
      final settings = (data['settings'] as Map?)?.cast<String, dynamic>() ?? data;
      final events = settings['kara_sms_events'];
      if (!mounted) return;
      setState(() {
        _provider = '${settings['kara_sms_provider'] ?? 'kavenegar'}';
        _apiBaseCtrl.text = '${settings['kara_api_base'] ?? ''}';
        _senderCtrl.text = '${settings['kara_sms_sender'] ?? ''}';
        _enabled = settings['kara_sms_enabled'] == true;
        _keySet = settings['kara_sms_api_key_set'] == true;
        if (events is Map) {
          for (final entry in events.entries) {
            _eventState['${entry.key}'] = entry.value == true;
          }
        }
        _loading = false;
        _error = null;
      });
      await _loadLog();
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

  Future<void> _loadLog() async {
    final app = context.read<AppProvider>();
    try {
      final data = await app.api.adminSmsLog();
      final items = (data['items'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? [];
      if (!mounted) return;
      setState(() => _log = items);
    } catch (_) {
      // The log is optional.
    }
  }

  Future<void> _save() async {
    final app = context.read<AppProvider>();
    setState(() {
      _saving = true;
      _error = null;
      _ok = null;
    });
    try {
      final settings = <String, dynamic>{
        'kara_api_base': _apiBaseCtrl.text.trim(),
        'kara_sms_provider': _provider,
        'kara_sms_sender': _senderCtrl.text.trim(),
        'kara_sms_enabled': _enabled,
        'kara_sms_events': _eventState,
      };
      // An empty key means "leave the stored one alone" — the server ignores empty secrets.
      final key = _apiKeyCtrl.text.trim();
      if (key.isNotEmpty) settings['kara_sms_api_key'] = key;

      await app.api.adminSaveSettings(settings);
      if (!mounted) return;
      setState(() {
        _saving = false;
        _ok = 'تنظیمات پیامک ذخیره شد.';
        if (key.isNotEmpty) {
          _apiKeyCtrl.clear();
          _keySet = true;
        }
      });
    } on KaraApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'ذخیره تنظیمات ناموفق بود.';
      });
    }
  }

  Future<void> _sendTest() async {
    final phone = _testPhoneCtrl.text.trim();
    if (phone.length < 10) {
      setState(() => _error = 'شماره موبایل معتبر نیست.');
      return;
    }
    final app = context.read<AppProvider>();
    setState(() {
      _sending = true;
      _error = null;
      _ok = null;
    });
    try {
      final res = await app.api.adminSmsSend(phone, _testBodyCtrl.text.trim());
      if (!mounted) return;
      setState(() {
        _sending = false;
        _ok = '${res['message'] ?? 'پیامک ارسال شد.'}';
      });
      await _loadLog();
    } on KaraApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = 'ارسال پیامک ناموفق بود.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);

    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_error != null) ...[
          KaraErrorBanner(message: _error!, onRetry: _load),
          const SizedBox(height: 12),
        ],
        if (_ok != null) ...[
          _OkBanner(message: _ok!),
          const SizedBox(height: 12),
        ],

        // ---- the API address -----------------------------------------------
        KaraCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const KaraSectionTitle(title: 'آدرس API کارا', icon: Icons.dns_rounded),
              const SizedBox(height: 12),
              Text(
                'این آدرس در اپلیکیشن و روی سرور برای دانلود نسخه جدید و ساخت لینک‌ها استفاده می‌شود. اگر دامنه یا پورت عوض شد، همین‌جا اصلاحش کنید.',
                style: TextStyle(color: c.textSecondary, fontSize: 12, height: 1.8, fontFamily: 'Estedad'),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _apiBaseCtrl,
                keyboardType: TextInputType.url,
                style: TextStyle(color: c.textPrimary, fontSize: 13.5, fontFamily: 'Estedad'),
                decoration: InputDecoration(
                  hintText: 'https://kara.example.com',
                  hintStyle: TextStyle(color: c.textSecondary.withValues(alpha: 0.7), fontSize: 12.5, fontFamily: 'Estedad'),
                  filled: true,
                  fillColor: c.bg,
                  prefixIcon: Icon(Icons.link_rounded, color: c.primary, size: 19),
                  suffixIcon: IconButton(
                    tooltip: 'کپی',
                    icon: Icon(Icons.copy_rounded, size: 17, color: c.textSecondary),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: _apiBaseCtrl.text.trim()));
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('آدرس کپی شد', style: TextStyle(fontFamily: 'Estedad'))),
                      );
                    },
                  ),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 10),
              _Label(c: c, text: 'آدرس فعلی که اپ استفاده می‌کند'),
              const SizedBox(height: 4),
              SelectableText(
                context.read<AppProvider>().baseUrl.isEmpty
                    ? 'هنوز تنظیم نشده'
                    : context.read<AppProvider>().baseUrl,
                style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Estedad'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // ---- the provider -------------------------------------------------
        KaraCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const KaraSectionTitle(title: 'سرویس پیامک', icon: Icons.sms_rounded),
              const SizedBox(height: 12),
              Text(
                'پنل پیامک را انتخاب کنید و کلید API آن را وارد کنید تا کدهای ورود و پیام‌های اطلاع‌رسانی ارسال شود.',
                style: TextStyle(color: c.textSecondary, fontSize: 12, height: 1.8, fontFamily: 'Estedad'),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _providers.entries.map((e) {
                  final active = _provider == e.key;
                  return GestureDetector(
                    onTap: () => setState(() => _provider = e.key),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                      decoration: BoxDecoration(
                        color: active ? c.primary.withValues(alpha: 0.15) : c.bg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: active ? c.primary : c.cardBorder,
                          width: active ? 1.5 : 1,
                        ),
                      ),
                      child: Text(
                        e.value,
                        style: TextStyle(
                          color: active ? c.primary : c.textSecondary,
                          fontSize: 12.5,
                          fontWeight: active ? FontWeight.bold : FontWeight.normal,
                          fontFamily: 'Estedad',
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 18),
              _Label(c: c, text: 'کلید API'),
              const SizedBox(height: 6),
              TextField(
                controller: _apiKeyCtrl,
                obscureText: true,
                style: TextStyle(color: c.textPrimary, fontSize: 14, fontFamily: 'Estedad'),
                decoration: InputDecoration(
                  hintText: _keySet ? 'کلید ذخیره شده — برای تغییر، کلید جدید بنویسید' : 'کلید API پنل پیامک',
                  hintStyle: TextStyle(color: c.textSecondary.withValues(alpha: 0.7), fontSize: 12.5, fontFamily: 'Estedad'),
                  filled: true,
                  fillColor: c.bg,
                  prefixIcon: Icon(Icons.key_rounded, color: c.primary, size: 19),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 14),
              _Label(c: c, text: 'شماره فرستنده'),
              const SizedBox(height: 6),
              TextField(
                controller: _senderCtrl,
                keyboardType: TextInputType.text,
                style: TextStyle(color: c.textPrimary, fontSize: 14, fontFamily: 'Estedad'),
                decoration: InputDecoration(
                  hintText: _senderHint,
                  hintStyle: TextStyle(color: c.textSecondary.withValues(alpha: 0.7), fontSize: 12.5, fontFamily: 'Estedad'),
                  filled: true,
                  fillColor: c.bg,
                  prefixIcon: Icon(Icons.phone_rounded, color: c.primary, size: 19),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 16),
              SwitchListTile.adaptive(
                value: _enabled,
                onChanged: (v) => setState(() => _enabled = v),
                activeColor: c.primary,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'ارسال پیامک فعال باشد',
                  style: TextStyle(color: c.textPrimary, fontSize: 13.5, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                ),
                subtitle: Text(
                  'وقتی خاموش است، کدهای ورود فقط در لاگ سرور نوشته می‌شوند.',
                  style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Estedad'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // ---- the events ----------------------------------------------------
        KaraCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const KaraSectionTitle(title: 'رویدادهای پیامکی', icon: Icons.notifications_active_rounded),
              const SizedBox(height: 10),
              ..._events.entries.map((e) {
                final on = _eventState[e.key] ?? false;
                return SwitchListTile.adaptive(
                  value: on,
                  onChanged: (v) => setState(() => _eventState[e.key] = v),
                  activeColor: c.primary,
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(
                    e.value,
                    style: TextStyle(color: c.textPrimary, fontSize: 13, fontFamily: 'Estedad'),
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 16),
        KaraPrimaryButton(
          label: _saving ? 'در حال ذخیره...' : 'ذخیره تنظیمات پیامک',
          loading: _saving,
          onPressed: _save,
        ),
        const SizedBox(height: 24),

        // ---- the test ------------------------------------------------------
        KaraCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const KaraSectionTitle(title: 'ارسال پیامک آزمایشی', icon: Icons.send_rounded),
              const SizedBox(height: 14),
              _Label(c: c, text: 'شماره گیرنده'),
              const SizedBox(height: 6),
              TextField(
                controller: _testPhoneCtrl,
                keyboardType: TextInputType.phone,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(11)],
                style: TextStyle(color: c.textPrimary, fontSize: 14, fontFamily: 'Estedad'),
                decoration: InputDecoration(
                  hintText: '09xxxxxxxxx',
                  hintStyle: TextStyle(color: c.textSecondary.withValues(alpha: 0.7), fontSize: 12.5, fontFamily: 'Estedad'),
                  filled: true,
                  fillColor: c.bg,
                  prefixIcon: Icon(Icons.phone_iphone_rounded, color: c.primary, size: 19),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 14),
              _Label(c: c, text: 'متن پیام'),
              const SizedBox(height: 6),
              TextField(
                controller: _testBodyCtrl,
                maxLines: 3,
                style: TextStyle(color: c.textPrimary, fontSize: 13.5, height: 1.7, fontFamily: 'Estedad'),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: c.bg,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 16),
              KaraPrimaryButton(
                label: _sending ? 'در حال ارسال...' : 'ارسال پیامک',
                loading: _sending,
                onPressed: _sendTest,
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // ---- the log -------------------------------------------------------
        if (_log.isNotEmpty) ...[
          const KaraSectionTitle(title: 'گزارش پیامک‌ها', icon: Icons.receipt_long_rounded),
          const SizedBox(height: 10),
          ..._log.map((row) => _LogRow(row: row)),
        ],
        const SizedBox(height: 30),
      ],
    );
  }
}

class _LogRow extends StatelessWidget {
  final Map<String, dynamic> row;
  const _LogRow({required this.row});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final status = '${row['status'] ?? ''}';
    final tone = status == 'failed'
        ? c.danger
        : (status == 'logged' ? c.warning : c.success);

    return KaraCard(
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${row['phone'] ?? ''}',
                  style: TextStyle(color: c.textPrimary, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                ),
              ),
              KaraChip(label: status, color: tone, filled: true),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            '${row['body'] ?? ''}',
            style: TextStyle(color: c.textSecondary, fontSize: 12, height: 1.7, fontFamily: 'Estedad'),
          ),
          if ('${row['error'] ?? ''}'.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                '${row['error']}',
                style: TextStyle(color: c.danger, fontSize: 11.5, fontFamily: 'Estedad'),
              ),
            ),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final KaraColors c;
  final String text;
  const _Label({required this.c, required this.text});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(color: c.textSecondary, fontSize: 12, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
    );
  }
}

class _OkBanner extends StatelessWidget {
  final String message;
  const _OkBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: c.success.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.success.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle_outline_rounded, size: 18, color: c.success),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: c.success, fontSize: 12.5, fontFamily: 'Estedad'),
            ),
          ),
        ],
      ),
    );
  }
}
