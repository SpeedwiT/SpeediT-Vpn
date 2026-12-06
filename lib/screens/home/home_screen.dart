import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../../providers/app_provider.dart';
import '../../theme/kara/kara_brand.dart';
import '../../theme/kara/kara_colors.dart';
import '../../widgets/kara_update_banner.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Map<String, dynamic>? _dashboard;
  Map<String, dynamic>? _license;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadDashboard();
    _loadLicense();
  }

  Future<void> _loadLicense() async {
    final app = context.read<AppProvider>();
    try {
      final data = await app.api.getLicense();
      if (mounted) {
        setState(() {
          _license = (data['license'] as Map?)?.cast<String, dynamic>() ?? data;
        });
      }
    } catch (_) {
      // The license is optional here — the home screen works without it.
    }
  }

  Future<void> _loadDashboard() async {
    final app = context.read<AppProvider>();
    // A guest has a pass but no account, so there is no dashboard to show.
    if (!app.isLoggedIn || app.isGuest) {
      setState(() => _loading = false);
      return;
    }
    try {
      final data = await app.api.getDashboard();
      if (mounted) setState(() { _dashboard = data; _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final app = context.watch<AppProvider>();

    return Scaffold(
      backgroundColor: c.bg,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 140,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              background: _AppBarBg(c: c, dashboard: _dashboard, phone: app.phone),
            ),
            actions: [
              IconButton(
                icon: Icon(app.isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded, color: c.textPrimary),
                onPressed: app.toggleTheme,
              ),
              const SizedBox(width: 4),
            ],
          ),
          if (_loading)
            SliverFillRemaining(
              child: Center(child: CircularProgressIndicator(color: c.primary)),
            )
          else ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(0, 12, 0, 0),
              sliver: SliverToBoxAdapter(child: KaraUpdateBanner()),
            ),
            if (_license != null && _license!['active'] != true)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                sliver: SliverToBoxAdapter(
                  child: _LicenseBanner(license: _license!)
                      .animate()
                      .fadeIn(duration: 400.ms)
                      .slideY(begin: 0.1, end: 0),
                ),
              ),
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverGrid.count(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.1,
                children: [
                  _HomeCard(icon: Icons.shield_rounded, label: 'VPN', subtitle: 'اتصال امن', color: const Color(0xFF3B82F6), onTap: () => _goTab(context, 1)),
                  _HomeCard(icon: Icons.account_balance_wallet_rounded, label: 'کیف‌پول', subtitle: 'پرداخت و شارژ', color: const Color(0xFF10B981), onTap: () => _goTab(context, 2)),
                  _HomeCard(icon: Icons.storefront_rounded, label: 'آگهی‌ها', subtitle: 'خرید و فروش', color: const Color(0xFFF59E0B), onTap: () => _goTab(context, 3)),
                  _HomeCard(icon: Icons.sell_rounded, label: 'فروشگاه من', subtitle: 'محصول و سفارش', color: const Color(0xFFFF8A3D), onTap: () => _openRoute(context, '/my-shop')),
                  _HomeCard(icon: Icons.hotel_rounded, label: 'رزرو اقامت', subtitle: 'هتل و اجاره', color: const Color(0xFF8B5CF6), onTap: () => _openRoute(context, '/stay')),
                  _HomeCard(icon: Icons.currency_exchange_rounded, label: 'نرخ ارز', subtitle: 'طلا و کریپتو', color: const Color(0xFFEC4899), onTap: () => _openRoute(context, '/rates')),
                  _HomeCard(icon: Icons.smart_toy_rounded, label: 'پشتیبانی AI', subtitle: 'چت هوشمند', color: const Color(0xFF06B6D4), onTap: () => _openRoute(context, '/ai-chat')),
                  _HomeCard(icon: Icons.support_agent_rounded, label: 'تیکت‌ها', subtitle: 'سیستم پشتیبانی', color: KaraBrand.primary, onTap: () => _openRoute(context, '/tickets')),
                  _HomeCard(icon: Icons.admin_panel_settings_rounded, label: 'پنل ادمین', subtitle: 'مدیریت کامل', color: const Color(0xFF64748B), onTap: () => _openRoute(context, '/admin')),
                  _HomeCard(icon: Icons.vpn_key_rounded, label: 'لایسنس ربات', subtitle: 'وضعیت و تمدید', color: const Color(0xFF06B6D4), onTap: () => _openRoute(context, '/license')),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _goTab(BuildContext context, int index) {
    context.read<AppProvider>().goTab(index);
  }

  void _openRoute(BuildContext context, String route) {
    Navigator.of(context).pushNamed(route);
  }
}

class _AppBarBg extends StatelessWidget {
  final KaraColors c;
  final Map<String, dynamic>? dashboard;
  final String? phone;

  const _AppBarBg({required this.c, this.dashboard, this.phone});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [c.surface, c.bg],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 56, 16, 16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text('خوش آمدید', style: TextStyle(color: c.textSecondary, fontSize: 13, fontFamily: 'Estedad')),
                  const SizedBox(height: 2),
                  Text(phone ?? 'کاربر کارا', style: TextStyle(color: c.textPrimary, fontSize: 18, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
                ],
              ),
            ),
            if (dashboard != null)
              _BalanceChip(c: c, balance: dashboard!['balance']?.toString() ?? '0'),
          ],
        ),
      ),
    );
  }
}

class _BalanceChip extends StatelessWidget {
  final KaraColors c;
  final String balance;
  const _BalanceChip({required this.c, required this.balance});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: c.primary.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.primary.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.account_balance_wallet_rounded, size: 16, color: c.primary),
          const SizedBox(width: 6),
          Text('$balance تومان', style: TextStyle(color: c.primary, fontSize: 12, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
        ],
      ),
    );
  }
}

class _LicenseBanner extends StatelessWidget {
  final Map<String, dynamic> license;
  const _LicenseBanner({required this.license});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final remaining = license['remaining_days'];
    final days = remaining is int ? remaining : null;

    return GestureDetector(
      onTap: () => Navigator.of(context).pushNamed('/license'),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: c.danger.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: c.danger.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Icon(Icons.gpp_maybe_rounded, color: c.danger, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'لایسنس ربات شما به پایان رسیده است',
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Estedad',
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    days != null
                        ? '$days روز باقی مانده — برای استفاده از بخش‌های فروش باید لایسنس خریداری کنید.'
                        : 'برای استفاده از بخش‌های فروش باید لایسنس خریداری کنید.',
                    style: TextStyle(color: c.textSecondary, fontSize: 11.5, height: 1.7, fontFamily: 'Estedad'),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_left_rounded, color: c.textSecondary, size: 20),
          ],
        ),
      ),
    );
  }
}

class _HomeCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _HomeCard({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: c.cardBorder),
          boxShadow: c.shadow,
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const Spacer(),
              Text(label, style: TextStyle(color: c.textPrimary, fontSize: 15, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
              const SizedBox(height: 2),
              Text(subtitle, style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Estedad')),
            ],
          ),
        ),
      )
          .animate()
          .fadeIn(duration: 400.ms)
          .scale(begin: const Offset(0.95, 0.95), end: const Offset(1, 1), duration: 300.ms),
    );
  }
}
