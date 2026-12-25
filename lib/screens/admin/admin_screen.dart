import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../providers/app_provider.dart';
import '../../services/api/kara_api_client.dart';
import '../../theme/kara/kara_colors.dart';
import '../../widgets/kara_kit.dart';
import '../../widgets/kara_update_banner.dart';
import '../shop/my_shop_screen.dart';
import 'kara_sms_panel.dart';
import 'kara_forms_admin.dart';
import 'kara_media_admin.dart';

/// پنل مدیریت کارا — the app's full-ownership admin panel.
///
/// The sign-in is deliberately stricter than the user login:
///   * a username (a Telegram id, or a name listed in `kara_admin_users`)
///   * a password (stored server-side as a bcrypt hash)
///   * an owner key for the first sign-in and for untrusted devices
///   * a lockout after repeated failures, and revocable sessions
/// The token is kept on the device, and the panel can list and revoke its own
/// sessions.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  bool _loggedIn = false;
  bool _checking = true;
  String? _error;

  /// A stable per-install id, so the server can bind a session to this device
  /// and let the owner trust it.
  String _deviceId = '';

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    var deviceId = prefs.getString('kara_admin_device_id');
    if (deviceId == null || deviceId.isEmpty) {
      deviceId = 'app-${DateTime.now().microsecondsSinceEpoch}';
      await prefs.setString('kara_admin_device_id', deviceId);
    }
    _deviceId = deviceId;

    final token = prefs.getString('kara_admin_token');
    if (token == null || token.isEmpty) {
      if (mounted) setState(() => _checking = false);
      return;
    }
    final app = context.read<AppProvider>();
    app.api.adminToken = token;
    try {
      await app.api.adminStats();
      await app.setAdminSession(token);
      if (!mounted) return;
      setState(() { _loggedIn = true; _checking = false; });
    } catch (_) {
      await app.clearAdminSession();
      if (mounted) setState(() { _loggedIn = false; _checking = false; });
    }
  }

  Future<void> _onLoggedIn(String token) async {
    await context.read<AppProvider>().setAdminSession(token);
    if (mounted) setState(() { _loggedIn = true; _error = null; });
  }

  Future<void> _logout() async {
    final app = context.read<AppProvider>();
    try {
      await app.api.adminLogout();
    } catch (_) {
      // The local session is cleared either way.
    }
    await app.clearAdminSession();
    if (mounted) setState(() => _loggedIn = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      body: _checking
          ? Center(child: CircularProgressIndicator(color: c.primary))
          : _loggedIn
              ? _AdminShell(onLogout: _logout)
              : _AdminLogin(onLoggedIn: _onLoggedIn, error: _error, deviceId: _deviceId),
    );
  }
}

// =====================================================================================
// login
// =====================================================================================

class _AdminLogin extends StatefulWidget {
  final Future<void> Function(String token) onLoggedIn;
  final String? error;
  final String deviceId;
  const _AdminLogin({required this.onLoggedIn, this.error, required this.deviceId});

  @override
  State<_AdminLogin> createState() => _AdminLoginState();
}

class _AdminLoginState extends State<_AdminLogin> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _ownerKey = TextEditingController();
  bool _showKey = false;
  bool _trustDevice = false;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _error = widget.error;
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _ownerKey.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading) return;
    setState(() { _loading = true; _error = null; });
    final app = context.read<AppProvider>();
    try {
      final data = await app.api.adminLogin(
        _username.text.trim(),
        _password.text,
        ownerKey: _ownerKey.text.trim(),
        trustDevice: _trustDevice,
        deviceId: widget.deviceId,
      );
      final token = (data['token'] ?? data['access_token'] ?? '').toString();
      if (token.isEmpty) throw const KaraApiException(500, 'no_token', 'پاسخ سر معتبر نبود.');
      app.api.adminToken = token;
      await widget.onLoggedIn(token);
      karaToast(context, 'با موفقیت وارد پنل مدیریت شدید.');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _extractError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      gradient: c.primaryGradient,
                      borderRadius: BorderRadius.circular(26),
                      boxShadow: [
                        BoxShadow(color: c.primary.withValues(alpha: 0.35), blurRadius: 26, offset: const Offset(0, 12)),
                      ],
                    ),
                    child: const Icon(Icons.admin_panel_settings_rounded, size: 40, color: Colors.white),
                  )
                      .animate(onPlay: (ctrl) => ctrl.repeat(reverse: true))
                      .scaleXY(begin: 0.95, end: 1.05, duration: 2600.ms, curve: Curves.easeInOut)
                      .fadeIn(duration: 600.ms),
                ),
                const SizedBox(height: 22),
                Text(
                  'ورود به پنل مدیریت',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: c.textPrimary, fontSize: 22, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                ),
                const SizedBox(height: 8),
                Text(
                  'این بخش فقط برای مالک سرویس است. ورود با نام کاربری، رمز عبور و کلید مالکیت انجام می‌شود.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: c.textSecondary, fontSize: 12.5, height: 1.9, fontFamily: 'Estedad'),
                ),
                const SizedBox(height: 28),
                TextField(
                  controller: _username,
                  textInputAction: TextInputAction.next,
                  style: TextStyle(color: c.textPrimary, fontSize: 14.5, fontFamily: 'Estedad'),
                  decoration: const InputDecoration(
                    labelText: 'نام کاربری مدیر',
                    hintText: 'شناسه عددی تلگرام یا نام کاربری مجاز',
                    prefixIcon: Icon(Icons.person_rounded, size: 19),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _password,
                  obscureText: true,
                  textInputAction: TextInputAction.next,
                  style: TextStyle(color: c.textPrimary, fontSize: 14.5, fontFamily: 'Estedad'),
                  decoration: const InputDecoration(
                    labelText: 'رمز عبور',
                    hintText: 'حداقل ۸ نویسه',
                    prefixIcon: Icon(Icons.lock_rounded, size: 19),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _ownerKey,
                  obscureText: !_showKey,
                  style: TextStyle(color: c.textPrimary, fontSize: 14.5, fontFamily: 'Estedad'),
                  decoration: InputDecoration(
                    labelText: 'کلید مالکیت',
                    hintText: 'در اولین ورود لازم است',
                    prefixIcon: const Icon(Icons.key_rounded, size: 19),
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _showKey = !_showKey),
                      icon: Icon(_showKey ? Icons.visibility_off_rounded : Icons.visibility_rounded, size: 19),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Checkbox(
                      value: _trustDevice,
                      onChanged: (v) => setState(() => _trustDevice = v ?? false),
                      activeColor: c.primary,
                    ),
                    Expanded(
                      child: Text(
                        'این دستگاه را معتبر نگه دار (ورود بعدی فقط با رمز عبور)',
                        style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Estedad'),
                      ),
                    ),
                  ],
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  KaraErrorBanner(message: _error!),
                ],
                const SizedBox(height: 18),
                KaraPrimaryButton(
                  label: 'ورود امن',
                  icon: Icons.lock_open_rounded,
                  loading: _loading,
                  onPressed: _submit,
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.shield_outlined, size: 14, color: c.textSecondary),
                    const SizedBox(width: 6),
                    Text(
                      'پس از چند ورود ناموفق، حساب موقتاً قفل می‌شود.',
                      style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Estedad'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// =====================================================================================
// shell with the 11 tabs
// =====================================================================================

class _AdminShell extends StatefulWidget {
  final VoidCallback onLogout;
  const _AdminShell({required this.onLogout});

  @override
  State<_AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<_AdminShell> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 14, vsync: this);
  int _index = 0;

  static const _tabList = <_AdminTab>[
    _AdminTab('داشبورد', Icons.dashboard_rounded),
    _AdminTab('کاربران', Icons.people_rounded),
    _AdminTab('پلن‌های VPN', Icons.shield_rounded),
    _AdminTab('تیکت‌ها', Icons.support_agent_rounded),
    _AdminTab('آگهی‌ها', Icons.storefront_rounded),
    _AdminTab('پرداخت‌ها', Icons.payments_rounded),
    _AdminTab('رزروها', Icons.hotel_rounded),
    _AdminTab('تنظیمات', Icons.tune_rounded),
    _AdminTab('سرورها', Icons.dns_rounded),
    _AdminTab('سلامت', Icons.monitor_heart_rounded),
    _AdminTab('پشتیبان‌گیری', Icons.backup_rounded),
    _AdminTab('امنیت', Icons.security_rounded),
    _AdminTab('فروشگاه من', Icons.sell_rounded),
    _AdminTab('پیامک و API', Icons.sms_rounded),
    _AdminTab('فرم‌ساز', Icons.dynamic_form_rounded),
    _AdminTab('مولتی‌مدیا', Icons.movie_creation_rounded),
  ];

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.bg,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        title: Text(
          _tabList[_index].label,
          style: const TextStyle(fontFamily: 'Estedad', fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'خروج',
            onPressed: widget.onLogout,
            icon: Icon(Icons.logout_rounded, color: c.danger),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Container(
            height: 46,
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: c.cardBorder)),
            ),
            child: TabBar(
              controller: _tabs,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              onTap: (i) => setState(() => _index = i),
              labelColor: c.primary,
              unselectedLabelColor: c.textSecondary,
              indicatorColor: c.primary,
              indicatorWeight: 3,
              labelStyle: const TextStyle(fontFamily: 'Estedad', fontWeight: FontWeight.bold, fontSize: 12.5),
              unselectedLabelStyle: const TextStyle(fontFamily: 'Estedad', fontSize: 12.5),
              tabs: _tabList.map((t) => Tab(text: t.label)).toList(),
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: const [
                _StatsTab(),
                _UsersTab(),
                _PlansTab(),
                _AdminTicketsTab(),
                _AdsTab(),
                _PaymentsTab(),
                _BookingsTab(),
                _SettingsTab(),
                _ServersTab(),
                _HealthTab(),
                _BackupTab(),
                _SecurityTab(),
                _ShopTab(),
                KaraSmsPanel(),
                const KaraFormsAdminPanel(),
                const KaraMediaAdminPanel(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AdminTab {
  final String label;
  final IconData icon;
  const _AdminTab(this.label, this.icon);
}

// =====================================================================================
// 1. dashboard
// =====================================================================================

class _StatsTab extends StatefulWidget {
  const _StatsTab();

  @override
  State<_StatsTab> createState() => _StatsTabState();
}

class _StatsTabState extends State<_StatsTab> {
  Map<String, dynamic>? _stats;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await context.read<AppProvider>().api.adminStats();
      if (!mounted) return;
      setState(() { _stats = data; _loading = false; _error = null; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = 'دریافت آمار ممکن نشد.'; _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    if (_loading) return Center(child: CircularProgressIndicator(color: c.primary));
    if (_error != null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [KaraErrorBanner(message: _error!, onRetry: _load)],
      );
    }
    final s = _stats ?? {};
    final tiles = <Widget>[
      const KaraUpdateBanner(
        subtitle: 'نسخه جدید کارا برای مشتری‌ها منتشر شد. با دکمه کنارش فایل APK را بگیرید و برایشان بفرستید.',
      ),
      KaraStatTile(
        label: 'کل کاربران',
        value: '${s['users'] ?? 0}',
        icon: Icons.people_rounded,
        color: const Color(0xFF3B82F6),
        hint: '${s['active_users'] ?? 0} فعال این هفته',
      ),
      KaraStatTile(
        label: 'درآمد ۳۰ روز',
        value: karaDigits(karaMoney(num.tryParse('${s['revenue_30d'] ?? 0}') ?? 0)),
        icon: Icons.trending_up_rounded,
        color: c.success,
        hint: 'تومان',
      ),
      KaraStatTile(
        label: 'درآمد امروز',
        value: karaDigits(karaMoney(num.tryParse('${s['revenue_today'] ?? 0}') ?? 0)),
        icon: Icons.today_rounded,
        color: c.primary,
        hint: 'تومان',
      ),
      KaraStatTile(
        label: 'تیکت‌های باز',
        value: '${s['open_tickets'] ?? 0}',
        icon: Icons.support_agent_rounded,
        color: const Color(0xFFF59E0B),
      ),
      KaraStatTile(
        label: 'آگهی‌های در انتظار',
        value: '${s['pending_ads'] ?? 0}',
        icon: Icons.storefront_rounded,
        color: const Color(0xFF8B5CF6),
      ),
      KaraStatTile(
        label: 'سرویس‌های فعال',
        value: '${s['services'] ?? 0}',
        icon: Icons.shield_rounded,
        color: const Color(0xFF06B6D4),
      ),
      KaraStatTile(
        label: 'رزروها',
        value: '${s['bookings'] ?? 0}',
        icon: Icons.hotel_rounded,
        color: const Color(0xFFEC4899),
      ),
      KaraStatTile(
        label: 'کاربران مسدود',
        value: '${s['banned_users'] ?? 0}',
        icon: Icons.block_rounded,
        color: c.danger,
      ),
    ];

    return RefreshIndicator(
      onRefresh: _load,
      color: c.primary,
      backgroundColor: c.card,
      child: ListView(
        padding: const EdgeInsets.all(16),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const KaraSectionTitle(
            title: 'نمای کلی',
            subtitle: 'آمار لحظه‌ای کاربران و درآمد',
            icon: Icons.dashboard_rounded,
          ),
          GridView.count(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.02,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: tiles,
          ),
          const SizedBox(height: 16),
          KaraListTile(
            icon: Icons.history_rounded,
            title: 'گزارش فعالیت مدیریتی',
            subtitle: 'همه عملیات حساس در گزارش ممیزی ثبت می‌شوند',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const _AuditScreen()),
            ),
          ),
        ],
      ),
    );
  }
}

class _AuditScreen extends StatefulWidget {
  const _AuditScreen();

  @override
  State<_AuditScreen> createState() => _AuditScreenState();
}

class _AuditScreenState extends State<_AuditScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await context.read<AppProvider>().api.get('/api/admin/audit');
      if (!mounted) return;
      setState(() {
        _items = _list(data['items']);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.bg,
        surfaceTintColor: Colors.transparent,
        title: const Text('گزارش فعالیت', style: TextStyle(fontFamily: 'Estedad', fontWeight: FontWeight.bold)),
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: c.primary))
          : _items.isEmpty
              ? const KaraEmpty(
                  icon: Icons.receipt_long_rounded,
                  title: 'گزارشی ثبت نشده است',
                  message: 'عملیات مدیریتی شما در این فهرست نمایش داده می‌شود.',
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _items.length,
                  itemBuilder: (context, i) {
                    final it = _items[i];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: KaraCard(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        child: Row(
                          children: [
                            Icon(Icons.bolt_rounded, size: 17, color: c.primary),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${it['action'] ?? ''}',
                                    style: TextStyle(color: c.textPrimary, fontSize: 13.5, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                                  ),
                                  Text(
                                    '${it['detail'] ?? ''} • ${it['ip'] ?? ''}',
                                    style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Estedad'),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '${it['created_at'] ?? ''}'.split('T').first,
                              style: TextStyle(color: c.textSecondary, fontSize: 10.5, fontFamily: 'Estedad'),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}

// =====================================================================================
// 2. users
// =====================================================================================

class _UsersTab extends StatefulWidget {
  const _UsersTab();

  @override
  State<_UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<_UsersTab> {
  List<Map<String, dynamic>> _users = [];
  bool _loading = true;
  String _query = '';
  int _page = 1;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final data = await context.read<AppProvider>().api.adminUsers(page: _page, query: _query);
      if (!mounted) return;
      setState(() {
        _users = _list(data['items']);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleStatus(Map<String, dynamic> user) async {
    final id = int.tryParse('${user['id']}') ?? 0;
    final active = !(user['is_banned'] == true);
    try {
      await context.read<AppProvider>().api.adminSetUserStatus(id, active);
      if (!mounted) return;
      karaToast(context, active ? 'کاربر فعال شد.' : 'کاربر مسدود شد.');
      _load();
    } catch (_) {
      if (mounted) karaToast(context, 'تغییر وضعیت کاربر ناموفق بود.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: TextField(
            onSubmitted: (v) {
              _query = v.trim();
              _page = 1;
              _load();
            },
            style: TextStyle(color: c.textPrimary, fontSize: 14, fontFamily: 'Estedad'),
            decoration: InputDecoration(
              hintText: 'جست‌وجوی کاربر با شناسه یا نام…',
              prefixIcon: Icon(Icons.search_rounded, color: c.textSecondary),
              suffixIcon: IconButton(
                icon: Icon(Icons.arrow_back_rounded, color: c.primary),
                onPressed: () {
                  _query = '';
                  _page = 1;
                  _load();
                },
              ),
            ),
          ),
        ),
        Expanded(
          child: _loading
              ? Center(child: CircularProgressIndicator(color: c.primary))
              : _users.isEmpty
                  ? const KaraEmpty(
                      icon: Icons.person_off_rounded,
                      title: 'کاربری یافت نشد',
                      message: 'با عبارت دیگری جست‌وجو کنید.',
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount: _users.length,
                      itemBuilder: (context, i) {
                        final u = _users[i];
                        final banned = u['is_banned'] == true;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: KaraCard(
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 20,
                                  backgroundColor: (banned ? c.danger : c.primary).withValues(alpha: 0.15),
                                  child: Text(
                                    '${u['full_name'] ?? u['username'] ?? '؟'}'.characters.first,
                                    style: TextStyle(color: banned ? c.danger : c.primary, fontWeight: FontWeight.bold),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${u['full_name'] ?? 'بدون نام'}',
                                        style: TextStyle(color: c.textPrimary, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                                      ),
                                      Text(
                                        '${u['username'] ?? ''} • ${u['id']}',
                                        style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Estedad'),
                                      ),
                                      Text(
                                        'موجودی: ${karaDigits(karaMoney(num.tryParse('${u['balance'] ?? 0}') ?? 0))} تومان',
                                        style: TextStyle(color: c.success, fontSize: 11.5, fontFamily: 'Estedad'),
                                      ),
                                    ],
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => _toggleStatus(u),
                                  child: Text(
                                    banned ? 'رفع مسدودی' : 'مسدود',
                                    style: TextStyle(
                                      color: banned ? c.success : c.danger,
                                      fontWeight: FontWeight.bold,
                                      fontFamily: 'Estedad',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }
}

// =====================================================================================
// 3. VPN plans
// =====================================================================================

class _PlansTab extends StatefulWidget {
  const _PlansTab();

  @override
  State<_PlansTab> createState() => _PlansTabState();
}

class _PlansTabState extends State<_PlansTab> {
  List<Map<String, dynamic>> _plans = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await context.read<AppProvider>().api.adminPlans();
      if (!mounted) return;
      setState(() {
        _plans = _list(data['items'] ?? data['plans']);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit(Map<String, dynamic>? plan) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PlanSheet(plan: plan),
    );
    if (saved == true) _load();
  }

  Future<void> _delete(Map<String, dynamic> plan) async {
    final id = int.tryParse('${plan['id']}') ?? 0;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: KaraColors.of(ctx).card,
        title: const Text('حذف پلن', style: TextStyle(fontFamily: 'Estedad')),
        content: Text(
          'پلن «${plan['name'] ?? ''}» از فهرست خرید کاربران حذف می‌شود. سرویس‌های خریداری‌شده دست‌نخورده می‌مانند.',
          style: const TextStyle(fontFamily: 'Estedad', fontSize: 13.5, height: 1.7),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('حذف', style: TextStyle(color: KaraColors.of(ctx).danger, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await context.read<AppProvider>().api.adminDeletePlan(id);
      if (!mounted) return;
      karaToast(context, 'پلن حذف شد.');
      _load();
    } catch (_) {
      if (mounted) karaToast(context, 'حذف پلن ناموفق بود.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(null),
        backgroundColor: c.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('پلن جدید', style: TextStyle(fontFamily: 'Estedad', fontWeight: FontWeight.bold)),
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: c.primary))
          : _plans.isEmpty
              ? const KaraEmpty(
                  icon: Icons.shield_outlined,
                  title: 'پلنی ثبت نشده است',
                  message: 'با دکمه «پلن جدید» اولین پلن VPN خود را بسازید.',
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 90),
                  itemCount: _plans.length,
                  itemBuilder: (context, i) {
                    final p = _plans[i];
                    final active = p['is_active'] != false;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: KaraCard(
                        onTap: () => _edit(p),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(9),
                              decoration: BoxDecoration(
                                color: (active ? c.primary : c.textSecondary).withValues(alpha: 0.13),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(Icons.shield_rounded, size: 18, color: active ? c.primary : c.textSecondary),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${p['name'] ?? p['title'] ?? ''}',
                                    style: TextStyle(color: c.textPrimary, fontSize: 14.5, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                                  ),
                                  Text(
                                    '${p['traffic'] ?? ''} • ${p['days'] ?? 0} روز • ${p['protocol_labels'] is List ? (p['protocol_labels'] as List).join('، ') : ''}',
                                    style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Estedad'),
                                  ),
                                  Text(
                                    '${karaDigits(karaMoney(num.tryParse('${p['price'] ?? 0}') ?? 0))} تومان',
                                    style: TextStyle(color: c.primary, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () => _delete(p),
                              icon: Icon(Icons.delete_outline_rounded, color: c.danger, size: 20),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}

class _PlanSheet extends StatefulWidget {
  final Map<String, dynamic>? plan;
  const _PlanSheet({this.plan});

  @override
  State<_PlanSheet> createState() => _PlanSheetState();
}

class _PlanSheetState extends State<_PlanSheet> {
  late final _name = TextEditingController(text: '${widget.plan?['name'] ?? widget.plan?['title'] ?? ''}');
  late final _price = TextEditingController(text: '${widget.plan?['price'] ?? ''}');
  late final _dataGb = TextEditingController(text: '${widget.plan?['data_gb'] ?? 0}');
  late final _days = TextEditingController(text: '${widget.plan?['days'] ?? 30}');
  late final _users = TextEditingController(text: '${widget.plan?['user_limit'] ?? 1}');
  late final _description = TextEditingController(text: '${widget.plan?['description'] ?? ''}');
  late final _protocols = <String>{
    ...((widget.plan?['protocols'] as List?)?.map((e) => '$e').toList() ??
        const ['v2ray', 'wireguard', 'openvpn'])
  };
  bool _saving = false;

  static const _allProtocols = {'v2ray': 'V2Ray', 'wireguard': 'WireGuard', 'openvpn': 'OpenVPN'};

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _dataGb.dispose();
    _days.dispose();
    _users.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      karaToast(context, 'نام پلن را وارد کنید.', error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      await context.read<AppProvider>().api.adminSavePlan({
        if (widget.plan != null) 'id': widget.plan!['id'],
        'name': _name.text.trim(),
        'price': int.tryParse(_price.text.trim()) ?? 0,
        'data_gb': int.tryParse(_dataGb.text.trim()) ?? 0,
        'days': int.tryParse(_days.text.trim()) ?? 0,
        'user_limit': int.tryParse(_users.text.trim()) ?? 0,
        'description': _description.text.trim(),
        'protocols': _protocols.toList(),
        'is_active': true,
      });
      if (!mounted) return;
      karaToast(context, 'پلن ذخیره شد.');
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      karaToast(context, 'ذخیره پلن ناموفق بود.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          border: Border.all(color: c.cardBorder),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(4)),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                widget.plan == null ? 'پلن جدید' : 'ویرایش پلن',
                style: TextStyle(color: c.textPrimary, fontSize: 17, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _name,
                style: TextStyle(color: c.textPrimary, fontSize: 14, fontFamily: 'Estedad'),
                decoration: const InputDecoration(labelText: 'نام پلن'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _price,
                      keyboardType: TextInputType.number,
                      style: TextStyle(color: c.textPrimary, fontSize: 14, fontFamily: 'Estedad'),
                      decoration: const InputDecoration(labelText: 'قیمت (تومان)'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _dataGb,
                      keyboardType: TextInputType.number,
                      style: TextStyle(color: c.textPrimary, fontSize: 14, fontFamily: 'Estedad'),
                      decoration: const InputDecoration(labelText: 'حجم (گیگ)'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _days,
                      keyboardType: TextInputType.number,
                      style: TextStyle(color: c.textPrimary, fontSize: 14, fontFamily: 'Estedad'),
                      decoration: const InputDecoration(labelText: 'مدت (روز)'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _users,
                      keyboardType: TextInputType.number,
                      style: TextStyle(color: c.textPrimary, fontSize: 14, fontFamily: 'Estedad'),
                      decoration: const InputDecoration(labelText: 'تعداد دستگاه'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _description,
                maxLines: 3,
                style: TextStyle(color: c.textPrimary, fontSize: 14, height: 1.7, fontFamily: 'Estedad'),
                decoration: const InputDecoration(labelText: 'توضیحات'),
              ),
              const SizedBox(height: 14),
              Text('پروتکل‌ها', style: TextStyle(color: c.textSecondary, fontSize: 12.5, fontFamily: 'Estedad')),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _allProtocols.entries.map((e) {
                  final selected = _protocols.contains(e.key);
                  return KaraChip(
                    label: e.value,
                    color: selected ? c.primary : c.textSecondary,
                    filled: selected,
                    onTap: () => setState(() {
                      if (selected) {
                        _protocols.remove(e.key);
                      } else {
                        _protocols.add(e.key);
                      }
                    }),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              KaraPrimaryButton(
                label: 'ذخیره پلن',
                icon: Icons.save_rounded,
                loading: _saving,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =====================================================================================
// 4. admin tickets
// =====================================================================================

class _AdminTicketsTab extends StatefulWidget {
  const _AdminTicketsTab();

  @override
  State<_AdminTicketsTab> createState() => _AdminTicketsTabState();
}

class _AdminTicketsTabState extends State<_AdminTicketsTab> {
  List<Map<String, dynamic>> _tickets = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await context.read<AppProvider>().api.adminTickets();
      if (!mounted) return;
      setState(() {
        _tickets = _list(data['items']);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _reply(Map<String, dynamic> ticket) async {
    final controller = TextEditingController();
    final sent = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: KaraColors.of(ctx).card,
        title: Text('پاسخ به ${ticket['code'] ?? ''}', style: const TextStyle(fontFamily: 'Estedad')),
        content: TextField(
          controller: controller,
          maxLines: 5,
          style: const TextStyle(fontFamily: 'Estedad'),
          decoration: const InputDecoration(hintText: 'متن پاسخ…'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ارسال')),
        ],
      ),
    );
    if (sent != true || controller.text.trim().isEmpty) return;
    try {
      await context.read<AppProvider>().api.adminReplyTicket(int.tryParse('${ticket['id']}') ?? 0, controller.text.trim());
      if (!mounted) return;
      karaToast(context, 'پاسخ ارسال شد.');
      _load();
    } catch (_) {
      if (mounted) karaToast(context, 'ارسال پاسخ ناموفق بود.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    if (_loading) return Center(child: CircularProgressIndicator(color: c.primary));
    if (_tickets.isEmpty) {
      return const KaraEmpty(
        icon: Icons.inbox_rounded,
        title: 'تیکتی برای پاسخ نیست',
        message: 'تیکت‌های کاربران اینجا فهرست می‌شوند.',
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      color: c.primary,
      backgroundColor: c.card,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: _tickets.length,
        itemBuilder: (context, i) {
          final t = _tickets[i];
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: KaraCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '${t['code'] ?? ''}',
                        style: TextStyle(color: c.primary, fontSize: 12, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                      ),
                      const SizedBox(width: 8),
                      KaraChip(
                        label: '${t['status'] ?? ''}',
                        color: '${t['status']}' == 'closed' ? c.textSecondary : c.primary,
                        filled: true,
                      ),
                      const Spacer(),
                      IconButton(
                        onPressed: () => _reply(t),
                        icon: Icon(Icons.reply_rounded, color: c.primary, size: 20),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${t['subject'] ?? ''}',
                    style: TextStyle(color: c.textPrimary, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                  ),
                  if ('${t['last_message'] ?? ''}'.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      '${t['last_message']}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: c.textSecondary, fontSize: 12.5, height: 1.6, fontFamily: 'Estedad'),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// =====================================================================================
// 5. classifieds moderation
// =====================================================================================

class _AdsTab extends StatefulWidget {
  const _AdsTab();

  @override
  State<_AdsTab> createState() => _AdsTabState();
}

class _AdsTabState extends State<_AdsTab> {
  List<Map<String, dynamic>> _ads = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await context.read<AppProvider>().api.adminAds();
      if (!mounted) return;
      setState(() {
        _ads = _list(data['items']);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _moderate(Map<String, dynamic> ad, String action) async {
    try {
      await context.read<AppProvider>().api.adminModerateAd(int.tryParse('${ad['id']}') ?? 0, action);
      if (!mounted) return;
      karaToast(context, action == 'approve' ? 'آگهی تأیید شد.' : 'آگهی رد شد.');
      _load();
    } catch (_) {
      if (mounted) karaToast(context, 'عملیات ناموفق بود.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    if (_loading) return Center(child: CircularProgressIndicator(color: c.primary));
    if (_ads.isEmpty) {
      return const KaraEmpty(
        icon: Icons.storefront_outlined,
        title: 'آگهی برای بررسی نیست',
        message: 'آگهی‌های در انتظار تأیید اینجا نمایش داده می‌شوند.',
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      color: c.primary,
      backgroundColor: c.card,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: _ads.length,
        itemBuilder: (context, i) {
          final ad = _ads[i];
          final status = '${ad['status'] ?? ''}';
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: KaraCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${ad['title'] ?? ''}',
                          style: TextStyle(color: c.textPrimary, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                        ),
                      ),
                      KaraChip(
                        label: _adStatusLabel(status),
                        color: status == 'approved' ? c.success : (status == 'rejected' ? c.danger : c.warning),
                        filled: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${karaDigits(karaMoney(num.tryParse('${ad['price'] ?? 0}') ?? 0))} تومان • ${ad['city'] ?? ''}',
                    style: TextStyle(color: c.textSecondary, fontSize: 12.5, fontFamily: 'Estedad'),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: KaraGhostButton(
                          label: 'تأیید',
                          icon: Icons.check_rounded,
                          color: c.success,
                          onPressed: () => _moderate(ad, 'approve'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: KaraGhostButton(
                          label: 'رد کردن',
                          icon: Icons.close_rounded,
                          color: c.danger,
                          onPressed: () => _moderate(ad, 'reject'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// =====================================================================================
// 6. payments
// =====================================================================================

class _PaymentsTab extends StatefulWidget {
  const _PaymentsTab();

  @override
  State<_PaymentsTab> createState() => _PaymentsTabState();
}

class _PaymentsTabState extends State<_PaymentsTab> {
  List<Map<String, dynamic>> _payments = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await context.read<AppProvider>().api.adminPayments();
      if (!mounted) return;
      setState(() {
        _payments = _list(data['items']);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _confirm(Map<String, dynamic> p, bool approve) async {
    final api = context.read<AppProvider>().api;
    final id = int.tryParse('${p['id']}') ?? 0;
    try {
      if (approve) {
        await api.adminConfirmPayment(id);
      } else {
        await api.adminRejectPayment(id);
      }
      if (!mounted) return;
      karaToast(context, approve ? 'پرداخت تأیید شد.' : 'پرداخت رد شد.');
      _load();
    } catch (_) {
      if (mounted) karaToast(context, 'عملیات ناموفق بود.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    if (_loading) return Center(child: CircularProgressIndicator(color: c.primary));
    if (_payments.isEmpty) {
      return const KaraEmpty(
        icon: Icons.receipt_long_rounded,
        title: 'پرداختی ثبت نشده است',
        message: 'صورتحساب‌های کاربران در این فهرست نمایش داده می‌شوند.',
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      color: c.primary,
      backgroundColor: c.card,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: _payments.length,
        itemBuilder: (context, i) {
          final p = _payments[i];
          final status = '${p['status'] ?? ''}';
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: KaraCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${p['description'] ?? p['code'] ?? ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: c.textPrimary, fontSize: 13.5, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                        ),
                      ),
                      KaraChip(
                        label: status,
                        color: status == 'paid' ? c.success : (status == 'rejected' ? c.danger : c.warning),
                        filled: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${p['code'] ?? ''} • ${p['method'] ?? ''} • ${p['created_jalali'] ?? ''}',
                    style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Estedad'),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${karaDigits(karaMoney(num.tryParse('${p['amount'] ?? 0}') ?? 0))} تومان',
                    style: TextStyle(color: c.primary, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                  ),
                  if (status == 'review') ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: KaraGhostButton(
                            label: 'تأیید',
                            icon: Icons.check_rounded,
                            color: c.success,
                            onPressed: () => _confirm(p, true),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: KaraGhostButton(
                            label: 'رد کردن',
                            icon: Icons.close_rounded,
                            color: c.danger,
                            onPressed: () => _confirm(p, false),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// =====================================================================================
// 7. bookings
// =====================================================================================

class _BookingsTab extends StatefulWidget {
  const _BookingsTab();

  @override
  State<_BookingsTab> createState() => _BookingsTabState();
}

class _BookingsTabState extends State<_BookingsTab> {
  List<Map<String, dynamic>> _bookings = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await context.read<AppProvider>().api.adminBookings();
      if (!mounted) return;
      setState(() {
        _bookings = _list(data['items']);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    if (_loading) return Center(child: CircularProgressIndicator(color: c.primary));
    if (_bookings.isEmpty) {
      return const KaraEmpty(
        icon: Icons.hotel_outlined,
        title: 'رزروی ثبت نشده است',
        message: 'رزروهای اقامتگاه‌ها در این بخش نمایش داده می‌شوند.',
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      color: c.primary,
      backgroundColor: c.card,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: _bookings.length,
        itemBuilder: (context, i) {
          final b = _bookings[i];
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: KaraCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${b['title'] ?? ''}',
                          style: TextStyle(color: c.textPrimary, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                        ),
                      ),
                      Text(
                        '${b['code'] ?? ''}',
                        style: TextStyle(color: c.primary, fontSize: 12, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${b['guest_name'] ?? ''} • ${b['guest_phone'] ?? ''}',
                    style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Estedad'),
                  ),
                  Text(
                    '${b['check_in_jalali'] ?? ''} تا ${b['check_out_jalali'] ?? ''} • ${b['nights'] ?? 0} شب',
                    style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Estedad'),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${karaDigits(karaMoney(num.tryParse('${b['total'] ?? 0}') ?? 0))} تومان',
                    style: TextStyle(color: c.textPrimary, fontSize: 13.5, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// =====================================================================================
// 8. settings
// =====================================================================================

class _SettingsTab extends StatefulWidget {
  const _SettingsTab();

  @override
  State<_SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<_SettingsTab> {
  final _values = <String, TextEditingController>{};
  final _events = <String, bool>{};
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// The settings the panel exposes, with their Persian labels and the kind of
  /// control they use. Keys are the shared settings keys, so the app and the
  /// Telegram bot always stay in sync.
  static const _fields = <_Field>[
    _Field('kara_brand', 'نام برند (انگلیسی)', _Kind.text),
    _Field('kara_brand_fa', 'نام برند (فارسی)', _Kind.text),
    _Field('kara_api_base', 'آدرس API', _Kind.text),
    _Field('kara_support_phone', 'تلفن پشتیبانی', _Kind.text),
    _Field('kara_support_email', 'ایمیل پشتیبانی', _Kind.text),
    _Field('kara_telegram', 'کانال تلگرام', _Kind.text),
    _Field('kara_instagram', 'اینستاگرام', _Kind.text),
    _Field('kara_otp_enabled', 'ورود با کد یک‌بار مصرف', _Kind.bool),
    _Field('kara_google_enabled', 'ورود با گوگل', _Kind.bool),
    _Field('kara_admin_users', 'کاربران مدیر (جداشده با کاما)', _Kind.text),
    _Field('kara_admin_session_hours', 'مدت نشست ادمین (ساعت)', _Kind.number),
    _Field('kara_classifieds_enabled', 'آگهی‌ها فعال باشد', _Kind.bool),
    _Field('kara_classified_fee', 'هزینه ثبت آگهی (تومان)', _Kind.number),
    _Field('kara_classified_vip_fee', 'هزینه آگهی ویژه', _Kind.number),
    _Field('kara_classified_min_photos', 'حداقل عکس آگهی', _Kind.number),
    _Field('kara_stay_enabled', 'رزرو اقامت فعال باشد', _Kind.bool),
    _Field('kara_stay_service_fee', 'درصد کارمزد اقامت', _Kind.number),
    _Field('kara_sms_enabled', 'پیامک فعال باشد', _Kind.bool),
    _Field('kara_sms_provider', 'سرویس پیامک', _Kind.text),
    _Field('kara_sms_sender', 'شماره فرستنده', _Kind.text),
    _Field('kara_push_enabled', 'اعلان درون‌برنامه‌ای', _Kind.bool),
    _Field('kara_ai_chat_enabled', 'دستیار هوشمند فعال باشد', _Kind.bool),
    _Field('kara_ai_system_prompt', 'دستورالعمل دستیار هوشمند', _Kind.text),
    _Field('kara_wallet_min', 'حداقل شارژ', _Kind.number),
    _Field('kara_wallet_max', 'حداکثر شارژ', _Kind.number),
    _Field('kara_wallet_presets', 'مقادیر پیشنهادی شارژ', _Kind.list),
    _Field('kara_maintenance', 'حالت تعمیرات', _Kind.bool),
    _Field('kara_app_version', 'نسخه اپلیکیشن', _Kind.text),
    _Field('kara_server_version', 'نسخه سرور', _Kind.text),
    _Field('zarinpal_enabled', 'درگاه زرین‌پال', _Kind.bool),
    _Field('zarinpal_sandbox', 'زرین‌پال آزمایشی', _Kind.bool),
    _Field('cubepay_enabled', 'درگاه کوبی‌پی', _Kind.bool),
    _Field('nowpayments_enabled', 'درگاه کریپتو', _Kind.bool),
    _Field('nowpayments_currencies', 'ارزهای کریپتو', _Kind.list),
    _Field('card_enabled', 'پرداخت کارت‌به‌کارت', _Kind.bool),
    _Field('ai_enabled', 'هوش مصنوعی فعال باشد', _Kind.bool),
    _Field('ai_model', 'مدل هوش مصنوعی', _Kind.text),
    _Field('ai_base_url', 'آدرس سرویس هوش مصنوعی', _Kind.text),
    _Field('usd_rate', 'نرخ دلار (تومان)', _Kind.number),
  ];

  /// The SMS events are a map on the server, so they get their own switches
  /// instead of a text box.
  static const _smsEvents = <String, String>{
    'login': 'ورود به حساب',
    'purchase': 'خرید سرویس',
    'renewal': 'تمدید سرویس',
    'payment_ok': 'پرداخت موفق',
    'payment_fail': 'پرداخت ناموفق',
    'ticket_new': 'تیکت جدید',
    'ticket_reply': 'پاسخ پشتیبانی',
    'topup': 'شارژ کیف‌پول',
    'ad_new': 'آگهی جدید',
    'ad_approved': 'تأیید آگهی',
    'ad_rejected': 'رد آگهی',
    'booking': 'رزرو اقامت',
  };

  @override
  void dispose() {
    for (final ctrl in _values.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await context.read<AppProvider>().api.adminSettings();
      final map = (data['settings'] as Map?) ?? const {};
      for (final f in _fields) {
        final value = map[f.key];
        _values[f.key] = TextEditingController(text: _display(f.kind, value));
      }
      final rawEvents = map['kara_sms_events'];
      for (final key in _smsEvents.keys) {
        _events[key] = rawEvents is Map ? rawEvents[key] == true : false;
      }
      if (!mounted) return;
      setState(() => _loading = false);
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Renders a server value for editing: scalars as text, lists as a
  /// comma-separated list.
  static String _display(_Kind kind, Object? value) {
    if (value == null) return '';
    if (kind == _Kind.list) {
      if (value is List) return value.map((e) => '$e').join('، ');
      return '$value';
    }
    return '$value';
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final payload = <String, dynamic>{};
    for (final f in _fields) {
      final ctrl = _values[f.key];
      if (ctrl == null) continue;
      switch (f.kind) {
        case _Kind.bool:
          payload[f.key] = ctrl.text.trim().toLowerCase() == 'true' || ctrl.text.trim() == '1';
          break;
        case _Kind.number:
          payload[f.key] = int.tryParse(ctrl.text.trim()) ?? 0;
          break;
        case _Kind.list:
          payload[f.key] = ctrl.text
              .split(RegExp(r'[،,]'))
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toList();
          break;
        case _Kind.text:
          payload[f.key] = ctrl.text.trim();
          break;
      }
    }
    payload['kara_sms_events'] = Map<String, bool>.from(_events);
    try {
      await context.read<AppProvider>().api.adminSaveSettings(payload);
      if (!mounted) return;
      karaToast(context, 'تنظیمات ذخیره شد.');
    } catch (e) {
      if (mounted) karaToast(context, 'ذخیره تنظیمات ناموفق بود: ${_extractError(e)}', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    if (_loading) return Center(child: CircularProgressIndicator(color: c.primary));
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _saving ? null : _save,
        backgroundColor: c.primary,
        foregroundColor: Colors.white,
        icon: _saving
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : const Icon(Icons.save_rounded),
        label: const Text('ذخیره تنظیمات', style: TextStyle(fontFamily: 'Estedad', fontWeight: FontWeight.bold)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 90),
        children: [
          const KaraSectionTitle(
            title: 'تنظیمات کامل',
            subtitle: 'این مقادیر بین اپلیکیشن، وب‌سایت و ربات مشترک هستند',
            icon: Icons.tune_rounded,
          ),
          ..._fields.map((f) {
            final ctrl = _values[f.key];
            if (ctrl == null) return const SizedBox.shrink();
            final isBool = f.kind == _Kind.bool;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: KaraCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: isBool
                    ? Row(
                        children: [
                          Expanded(
                            child: Text(
                              f.label,
                              style: TextStyle(color: c.textPrimary, fontSize: 13.5, fontFamily: 'Estedad'),
                            ),
                          ),
                          Switch(
                            value: ctrl.text.trim().toLowerCase() == 'true' || ctrl.text.trim() == '1',
                            onChanged: (v) => setState(() => ctrl.text = v ? 'true' : 'false'),
                            activeColor: c.primary,
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            f.label,
                            style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Estedad'),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: ctrl,
                            keyboardType: f.kind == _Kind.number ? TextInputType.number : TextInputType.text,
                            style: TextStyle(color: c.textPrimary, fontSize: 13.5, fontFamily: 'Estedad'),
                            decoration: InputDecoration(
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                              hintText: f.kind == _Kind.list ? 'با کاما جدا کنید' : f.key,
                            ),
                          ),
                        ],
                      ),
              ),
            );
          }),
          const SizedBox(height: 8),
          const KaraSectionTitle(
            title: 'رویدادهای پیامک',
            subtitle: 'تعیین کنید کدام رویدادها برای کاربر پیامک بفرستند',
            icon: Icons.sms_outlined,
          ),
          KaraCard(
            child: Column(
              children: _smsEvents.entries.map((e) {
                final on = _events[e.key] ?? false;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          e.value,
                          style: TextStyle(color: c.textPrimary, fontSize: 13, fontFamily: 'Estedad'),
                        ),
                      ),
                      Switch(
                        value: on,
                        onChanged: (v) => setState(() => _events[e.key] = v),
                        activeColor: c.primary,
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

enum _Kind { text, number, bool, list }

class _Field {
  final String key;
  final String label;
  final _Kind kind;
  const _Field(this.key, this.label, this.kind);
}

// =====================================================================================
// 9. servers
// =====================================================================================

class _ServersTab extends StatefulWidget {
  const _ServersTab();

  @override
  State<_ServersTab> createState() => _ServersTabState();
}

class _ServersTabState extends State<_ServersTab> {
  List<Map<String, dynamic>> _servers = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await context.read<AppProvider>().api.adminServers();
      if (!mounted) return;
      setState(() {
        _servers = _list(data['items']);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    if (_loading) return Center(child: CircularProgressIndicator(color: c.primary));
    if (_servers.isEmpty) {
      return const KaraEmpty(
        icon: Icons.dns_outlined,
        title: 'سروری ثبت نشده است',
        message: 'سرورهای متصل به پنل‌ها در این فهرست نمایش داده می‌شوند.',
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      color: c.primary,
      backgroundColor: c.card,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: _servers.length,
        itemBuilder: (context, i) {
          final s = _servers[i];
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: KaraCard(
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: c.success.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.dns_rounded, size: 18, color: c.success),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${s['ip'] ?? ''}',
                          style: TextStyle(color: c.textPrimary, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                        ),
                        Text(
                          '${s['os'] ?? ''} • ${s['username'] ?? ''}:${s['port'] ?? 22}',
                          style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Estedad'),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '#${s['service_id'] ?? ''}',
                    style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Estedad'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// =====================================================================================
// 10. health + versions + SMS
// =====================================================================================

class _HealthTab extends StatefulWidget {
  const _HealthTab();

  @override
  State<_HealthTab> createState() => _HealthTabState();
}

class _HealthTabState extends State<_HealthTab> {
  Map<String, dynamic>? _health;
  List<Map<String, dynamic>> _versions = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final api = context.read<AppProvider>().api;
    try {
      final health = await api.adminHealth();
      final versions = await api.adminVersions();
      if (!mounted) return;
      setState(() {
        _health = health;
        _versions = _list(versions['items']);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    if (_loading) return Center(child: CircularProgressIndicator(color: c.primary));
    final h = _health ?? {};
    return RefreshIndicator(
      onRefresh: _load,
      color: c.primary,
      backgroundColor: c.card,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const KaraSectionTitle(title: 'سلامت سیستم', icon: Icons.monitor_heart_rounded),
          KaraCard(
            child: Column(
              children: [
                _HealthRow(label: 'API', ok: '${h['api']}' == 'up'),
                _HealthRow(label: 'پایگاه داده', ok: '${h['database']}' == 'up'),
                _HealthRow(label: 'Redis', ok: '${h['redis']}' == 'up'),
                _HealthRow(label: 'سرورها', ok: '${h['servers_status']}' != 'down'),
                const Divider(height: 20),
                Text(
                  'تعداد سرورهای ثبت‌شده: ${h['servers'] ?? 0}',
                  style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Estedad'),
                ),
                const SizedBox(height: 4),
                Text(
                  'آخرین بررسی: ${h['checked_jalali'] ?? ''}',
                  style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Estedad'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const KaraSectionTitle(title: 'نسخه‌ها', icon: Icons.history_rounded),
          KaraCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final v in _versions)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Icon(Icons.tag_rounded, size: 15, color: c.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${v['name'] ?? ''} ${v['version'] ?? ''}',
                            style: TextStyle(color: c.textPrimary, fontSize: 13, fontFamily: 'Estedad'),
                          ),
                        ),
                        Text(
                          '${v['updated_at'] ?? ''}'.split('T').first,
                          style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Estedad'),
                        ),
                      ],
                    ),
                  ),
                if (_versions.isEmpty)
                  Text('اطلاعات نسخه در دسترس نیست.', style: TextStyle(color: c.textSecondary, fontSize: 12.5, fontFamily: 'Estedad')),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const KaraSectionTitle(title: 'پیامک', icon: Icons.sms_rounded),
          const _SmsCard(),
        ],
      ),
    );
  }
}

class _HealthRow extends StatelessWidget {
  final String label;
  final bool ok;
  const _HealthRow({required this.label, required this.ok});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(ok ? Icons.check_circle_rounded : Icons.cancel_rounded, size: 17, color: ok ? c.success : c.danger),
          const SizedBox(width: 9),
          Expanded(
            child: Text(label, style: TextStyle(color: c.textPrimary, fontSize: 13.5, fontFamily: 'Estedad')),
          ),
          Text(
            ok ? 'فعال' : 'قطع',
            style: TextStyle(
              color: ok ? c.success : c.danger,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              fontFamily: 'Estedad',
            ),
          ),
        ],
      ),
    );
  }
}

class _SmsCard extends StatefulWidget {
  const _SmsCard();

  @override
  State<_SmsCard> createState() => _SmsCardState();
}

class _SmsCardState extends State<_SmsCard> {
  final _phone = TextEditingController();
  final _message = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _phone.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_phone.text.trim().isEmpty || _message.text.trim().isEmpty) {
      karaToast(context, 'شماره و متن پیامک را وارد کنید.', error: true);
      return;
    }
    setState(() => _sending = true);
    try {
      await context.read<AppProvider>().api.adminSmsSend(_phone.text.trim(), _message.text.trim());
      if (!mounted) return;
      karaToast(context, 'پیامک ارسال شد.');
      _message.clear();
    } catch (_) {
      if (mounted) karaToast(context, 'ارسال پیامک ناموفق بود.', error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return KaraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            style: TextStyle(color: c.textPrimary, fontSize: 13.5, fontFamily: 'Estedad'),
            decoration: const InputDecoration(labelText: 'شماره گیرنده', isDense: true),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _message,
            maxLines: 3,
            style: TextStyle(color: c.textPrimary, fontSize: 13.5, fontFamily: 'Estedad'),
            decoration: const InputDecoration(labelText: 'متن پیامک', isDense: true),
          ),
          const SizedBox(height: 12),
          KaraPrimaryButton(label: 'ارسال آزمایشی', icon: Icons.send_rounded, loading: _sending, onPressed: _send),
        ],
      ),
    );
  }
}

// =====================================================================================
// 11. backup
// =====================================================================================

class _BackupTab extends StatefulWidget {
  const _BackupTab();

  @override
  State<_BackupTab> createState() => _BackupTabState();
}

class _BackupTabState extends State<_BackupTab> {
  Map<String, dynamic>? _backup;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await context.read<AppProvider>().api.adminBackup();
      if (!mounted) return;
      setState(() {
        _backup = data;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    if (_loading) return Center(child: CircularProgressIndicator(color: c.primary));
    final b = _backup ?? {};
    final items = _list(b['items']);
    return RefreshIndicator(
      onRefresh: _load,
      color: c.primary,
      backgroundColor: c.card,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const KaraSectionTitle(title: 'پشتیبان‌گیری', subtitle: 'نسخه‌های پشتیبان دیتابیس', icon: Icons.backup_rounded),
          KaraCard(
            child: Column(
              children: [
                _InfoRow(label: 'پشتیبان خودکار', value: b['auto_enabled'] == true ? 'فعال' : 'غیرفعال'),
                _InfoRow(label: 'فاصله زمانی (ساعت)', value: '${b['interval_hours'] ?? 24}'),
                _InfoRow(label: 'تعداد نگهداری', value: '${b['keep'] ?? 10}'),
                _InfoRow(label: 'آخرین اجرا', value: '${b['last_at'] ?? '—'}'),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const KaraSectionTitle(title: 'نسخه‌های موجود', icon: Icons.folder_zip_rounded),
          if (items.isEmpty)
            const KaraCard(child: Text('هنوز نسخه پشتیبانی ایجاد نشده است.', style: TextStyle(fontFamily: 'Estedad')))
          else
            ...items.map((it) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: KaraCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(
                      children: [
                        Icon(Icons.archive_rounded, size: 18, color: c.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${it['name'] ?? ''}',
                            style: TextStyle(color: c.textPrimary, fontSize: 13, fontFamily: 'Estedad'),
                          ),
                        ),
                        Text(
                          '${((num.tryParse('${it['size'] ?? 0}') ?? 0) / 1048576).toStringAsFixed(1)} مگابایت',
                          style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Estedad'),
                        ),
                      ],
                    ),
                  ),
                )),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Text(label, style: TextStyle(color: c.textSecondary, fontSize: 12.5, fontFamily: 'Estedad')),
          const Spacer(),
          Text(
            value,
            style: TextStyle(color: c.textPrimary, fontSize: 12.5, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
          ),
        ],
      ),
    );
  }
}

// =====================================================================================
// 12. security — sessions and password
// =====================================================================================

class _SecurityTab extends StatefulWidget {
  const _SecurityTab();

  @override
  State<_SecurityTab> createState() => _SecurityTabState();
}

class _SecurityTabState extends State<_SecurityTab> {
  List<Map<String, dynamic>> _sessions = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await context.read<AppProvider>().api.adminSessions();
      if (!mounted) return;
      setState(() {
        _sessions = _list(data['items']);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _changePassword() async {
    final current = TextEditingController();
    final next = TextEditingController();
    final confirm = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: KaraColors.of(ctx).card,
        title: const Text('تغییر رمز عبور', style: TextStyle(fontFamily: 'Estedad')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: current,
                obscureText: true,
                style: const TextStyle(fontFamily: 'Estedad'),
                decoration: const InputDecoration(labelText: 'رمز عبور فعلی'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: next,
                obscureText: true,
                style: const TextStyle(fontFamily: 'Estedad'),
                decoration: const InputDecoration(labelText: 'رمز عبور جدید (حداقل ۸ نویسه)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: confirm,
                obscureText: true,
                style: const TextStyle(fontFamily: 'Estedad'),
                decoration: const InputDecoration(labelText: 'تکرار رمز عبور جدید'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ثبت')),
        ],
      ),
    );
    if (ok != true) return;
    if (next.text != confirm.text) {
      if (mounted) karaToast(context, 'رمز عبور جدید با تکرار آن یکسان نیست.', error: true);
      return;
    }
    try {
      await context.read<AppProvider>().api.adminChangePassword(
            next.text,
            currentPassword: current.text,
          );
      if (!mounted) return;
      karaToast(context, 'رمز عبور تغییر کرد. سایر نشست‌ها بسته شدند.');
      _load();
    } catch (e) {
      if (mounted) karaToast(context, _extractError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return RefreshIndicator(
      onRefresh: _load,
      color: c.primary,
      backgroundColor: c.card,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const KaraSectionTitle(
            title: 'امنیت پنل',
            subtitle: 'رمز عبور و نشست‌های فعال',
            icon: Icons.security_rounded,
          ),
          KaraCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'رمز عبور پنل به صورت هش bcrypt روی سرور ذخیره می‌شود و هرگز به‌صورت متن ساده منتقل نمی‌گردد.',
                  style: TextStyle(color: c.textSecondary, fontSize: 12.5, height: 1.8, fontFamily: 'Estedad'),
                ),
                const SizedBox(height: 14),
                KaraGhostButton(
                  label: 'تغییر رمز عبور',
                  icon: Icons.password_rounded,
                  color: c.primary,
                  onPressed: _changePassword,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const KaraSectionTitle(title: 'نشست‌های فعال', icon: Icons.devices_rounded),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_sessions.isEmpty)
            const KaraCard(child: Text('نشست فعالی یافت نشد.', style: TextStyle(fontFamily: 'Estedad')))
          else
            ..._sessions.map((s) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: KaraCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(
                      children: [
                        Icon(Icons.smartphone_rounded, size: 18, color: c.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${s['user_agent'] ?? 'دستگاه ناشناس'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: c.textPrimary, fontSize: 12.5, fontFamily: 'Estedad'),
                              ),
                              Text(
                                'IP: ${s['ip'] ?? '—'} • انقضا: ${s['expires_at'] ?? ''}'.split('T').first,
                                style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Estedad'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                )),
          const SizedBox(height: 20),
          const KaraSectionTitle(title: 'گزارش فعالیت', icon: Icons.history_rounded),
          KaraListTile(
            icon: Icons.receipt_long_rounded,
            title: 'مشاهده گزارش ممیزی',
            subtitle: 'همه عملیات حساس مدیریتی',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const _AuditScreen()),
            ),
          ),
        ],
      ),
    );
  }
}

// =====================================================================================
// helpers
// =====================================================================================

String _extractError(Object e) {
  if (e is KaraApiException) return e.message;
  final text = e.toString();
  if (text.contains('SocketException') || text.contains('Connection refused')) {
    return 'اتصال به سرور برقرار نشد. آدرس API را بررسی کنید.';
  }
  if (text.contains('TimeoutException')) {
    return 'پاسخی از سرور دریافت نشد. دوباره تلاش کنید.';
  }
  return 'ورود ناموفق بود. اطلاعات خود را بررسی کنید.';
}

List<Map<String, dynamic>> _list(Object? raw) {
  if (raw is! List) return const [];
  return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
}

String _adStatusLabel(String status) {
  switch (status) {
    case 'approved':
      return 'تأیید شده';
    case 'rejected':
      return 'رد شده';
    default:
      return 'در انتظار';
  }
}

// =====================================================================================
// 13. the customer's own shop (products and orders)
// =====================================================================================

/// The admin panel's own shop: the products the customer registered themselves and the
/// orders waiting for delivery. This path works without a bot license.
class _ShopTab extends StatelessWidget {
  const _ShopTab();

  @override
  Widget build(BuildContext context) {
    return const MyShopScreen();
  }
}
