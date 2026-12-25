import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../theme/kara/kara_logo.dart';
import '../../widgets/kara_update_banner.dart';

/// صفحه اصلی کارا — طراحی مدرن و روان الهام‌گرفته از سبک «آپ» (Asan Pardakht)
/// با منوی کناری حرفه‌ای، دو کارت سریع، بنر اسلایدر، گرید ۳ ستونه آیکون‌محور و داک شناور.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _bannerCtrl = PageController();
  Timer? _bannerTimer;

  Map<String, dynamic>? _dashboard;
  Map<String, dynamic>? _license;
  bool _loading = true;
  bool _showMore = false;
  int _bannerIndex = 0;

  static const _banners = [
    _PromoBanner(
      title: 'اشتراک ویژه VPN پرسرعت',
      subtitle: 'اتصال پایدار و بدون قطعی در تمام اپراتورها',
      cta: 'مشاهده پلن‌ها',
      colors: [Color(0xFF4C1D95), Color(0xFF7C3AED)],
      icon: Icons.rocket_launch_rounded,
      actionType: 'tab',
      actionTarget: '1',
    ),
    _PromoBanner(
      title: 'مولتی‌مدیا، فیلم و کلیپ',
      subtitle: 'آرشیو روزانه با اشتراک ماهانه و محتوای رایگان',
      cta: 'ورود به بخش',
      colors: [Color(0xFFB45309), Color(0xFFFF6B00)],
      icon: Icons.play_circle_fill_rounded,
      actionType: 'route',
      actionTarget: '/media',
    ),
    _PromoBanner(
      title: 'بازار آگهی‌ها و رزرو اقامتگاه',
      subtitle: 'خرید و فروش سریع با فرم‌های هوشمند و پیشرفته',
      cta: 'مشاهده آگهی‌ها',
      colors: [Color(0xFF0F766E), Color(0xFF14B8A6)],
      icon: Icons.storefront_rounded,
      actionType: 'tab',
      actionTarget: '3',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _loadDashboard();
    _loadLicense();
    _bannerTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !_bannerCtrl.hasClients) return;
      final next = (_bannerIndex + 1) % _banners.length;
      _bannerCtrl.animateToPage(
        next,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _bannerCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadLicense() async {
    final app = context.read<AppProvider>();
    if (!app.isAdmin) return;
    try {
      final data = await app.api.getLicense();
      if (mounted) {
        setState(() {
          _license = (data['license'] as Map?)?.cast<String, dynamic>() ?? data;
        });
      }
    } catch (_) {
      // License is admin-only and optional on home.
    }
  }

  Future<void> _loadDashboard() async {
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn || app.isGuest) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final data = await app.api.getDashboard();
      if (data['is_admin'] == true) {
        await app.setIsAdmin(true);
      } else if (data['is_admin'] == false && (app.api.adminToken == null || app.api.adminToken!.isEmpty)) {
        await app.setIsAdmin(false);
      }
      if (mounted) {
        setState(() {
          _dashboard = data;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _goTab(int index) => context.read<AppProvider>().goTab(index);

  void _openRoute(String route) => Navigator.of(context).pushNamed(route);

  void _handleBanner(_PromoBanner b) {
    if (b.actionType == 'tab') {
      _goTab(int.tryParse(b.actionTarget) ?? 0);
    } else {
      _openRoute(b.actionTarget);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final app = context.watch<AppProvider>();
    final isDark = c.isDark;
    final tileBg = isDark ? const Color(0xFF1A1D23) : Colors.white;
    final balance = _dashboard?['balance']?.toString();

    final tiles = <_ServiceTileData>[
      _ServiceTileData(
        label: 'آگهی‌ها',
        icon: Icons.storefront_rounded,
        color: const Color(0xFFF59E0B),
        onTap: () => _goTab(3),
      ),
      _ServiceTileData(
        label: 'فروشگاه من',
        icon: Icons.shopping_bag_rounded,
        color: const Color(0xFFFF6B00),
        onTap: () => _openRoute('/my-shop'),
      ),
      _ServiceTileData(
        label: 'رزرو اقامت',
        icon: Icons.hotel_rounded,
        color: const Color(0xFF8B5CF6),
        onTap: () => _openRoute('/stay'),
      ),
      _ServiceTileData(
        label: 'مولتی‌مدیا',
        icon: Icons.movie_creation_rounded,
        color: const Color(0xFFE11D48),
        badge: 'جدید',
        onTap: () => _openRoute('/media'),
      ),
      _ServiceTileData(
        label: 'نرخ ارز',
        icon: Icons.currency_exchange_rounded,
        color: const Color(0xFFFBBF24),
        onTap: () => _openRoute('/rates'),
      ),
      _ServiceTileData(
        label: 'پشتیبانی AI',
        icon: Icons.smart_toy_rounded,
        color: const Color(0xFF06B6D4),
        onTap: () => _openRoute('/ai-chat'),
      ),
      _ServiceTileData(
        label: 'تیکت‌ها',
        icon: Icons.support_agent_rounded,
        color: const Color(0xFF3B82F6),
        onTap: () => _openRoute('/tickets'),
      ),
      _ServiceTileData(
        label: 'اعلان‌ها',
        icon: Icons.notifications_active_rounded,
        color: const Color(0xFF10B981),
        onTap: () => _openRoute('/notifications'),
      ),
      _ServiceTileData(
        label: _showMore ? 'کمتر' : 'همه خدمات',
        icon: Icons.grid_view_rounded,
        color: const Color(0xFFFF6B00),
        isAccent: true,
        onTap: () => setState(() => _showMore = !_showMore),
      ),
    ];

    final extraTiles = <_ServiceTileData>[
      _ServiceTileData(
        label: 'فروشگاه',
        icon: Icons.local_mall_rounded,
        color: const Color(0xFFEC4899),
        onTap: () => _openRoute('/shop'),
      ),
      _ServiceTileData(
        label: 'سرویس‌های VPN',
        icon: Icons.shield_rounded,
        color: const Color(0xFF6366F1),
        onTap: () => _goTab(1),
      ),
      _ServiceTileData(
        label: 'پروفایل',
        icon: Icons.person_rounded,
        color: const Color(0xFF14B8A6),
        onTap: () => _goTab(4),
      ),
    ];

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: isDark ? const Color(0xFF0F1115) : const Color(0xFFF3F5F9),
      drawer: _KaraDrawer(
        c: c,
        app: app,
        showMore: _showMore,
        onToggleMore: (v) => setState(() => _showMore = v),
        onGoTab: (i) {
          Navigator.pop(context);
          _goTab(i);
        },
        onOpenRoute: (r) {
          Navigator.pop(context);
          _openRoute(r);
        },
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: c.primary,
          onRefresh: () async {
            await _loadDashboard();
            await _loadLicense();
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            slivers: [
              // ---- Top Bar (آپ style) ----
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'منو',
                        onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                        icon: Icon(Icons.menu_rounded, color: c.textPrimary, size: 28),
                      ),
                      const Spacer(),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const KaraLogo(size: 32),
                          const SizedBox(width: 8),
                          Text(
                            'کارا',
                            style: TextStyle(
                              fontFamily: 'Estedad',
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                              color: c.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'اعلان‌ها',
                        onPressed: () => _openRoute('/notifications'),
                        icon: Icon(Icons.notifications_none_rounded, color: c.textPrimary, size: 24),
                      ),
                      IconButton(
                        tooltip: 'جستجو در آگهی‌ها',
                        onPressed: () => _goTab(3),
                        icon: Icon(Icons.search_rounded, color: c.textPrimary, size: 25),
                      ),
                    ],
                  ),
                ),
              ),

              // ---- Two Quick-Action Pills ----
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: _QuickPill(
                          label: balance != null ? 'کیف پول · $balance ت' : 'کیف پول',
                          icon: Icons.account_balance_wallet_rounded,
                          iconColor: const Color(0xFFFF6B00),
                          bg: tileBg,
                          textColor: c.textPrimary,
                          borderColor: isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE2E8F0),
                          onTap: () => _goTab(2),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _QuickPill(
                          label: 'VPN سریع',
                          icon: Icons.shield_rounded,
                          iconColor: const Color(0xFF3B82F6),
                          bg: tileBg,
                          textColor: c.textPrimary,
                          borderColor: isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE2E8F0),
                          onTap: () => _goTab(1),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // ---- Update Banner ----
              const SliverToBoxAdapter(child: KaraUpdateBanner()),

              // ---- Admin-Only License Warning ----
              if (app.isAdmin && _license != null && _license!['active'] != true)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                    child: _LicenseBanner(license: _license!),
                  ),
                ),

              // ---- Promo Banner Carousel ----
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
                  child: SizedBox(
                    height: 128,
                    child: Stack(
                      alignment: Alignment.bottomCenter,
                      children: [
                        PageView.builder(
                          controller: _bannerCtrl,
                          itemCount: _banners.length,
                          onPageChanged: (i) => setState(() => _bannerIndex = i),
                          itemBuilder: (context, i) => _BannerCard(
                            banner: _banners[i],
                            onTap: () => _handleBanner(_banners[i]),
                          ),
                        ),
                        Positioned(
                          bottom: 10,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: List.generate(
                              _banners.length,
                              (i) => AnimatedContainer(
                                duration: const Duration(milliseconds: 220),
                                margin: const EdgeInsets.symmetric(horizontal: 3),
                                width: _bannerIndex == i ? 18 : 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: _bannerIndex == i
                                      ? Colors.white
                                      : Colors.white.withValues(alpha: 0.45),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // ---- 3-Column Squircle Grid ----
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverGrid(
                  delegate: SliverChildBuilderDelegate(
                    (context, i) {
                      final all = _showMore ? [...tiles, ...extraTiles] : tiles;
                      return _SquircleTile(
                        data: all[i],
                        tileBg: tileBg,
                        isDark: isDark,
                        textColor: c.textPrimary,
                      );
                    },
                    childCount: _showMore ? tiles.length + extraTiles.length : tiles.length,
                  ),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 16,
                    childAspectRatio: 0.90,
                  ),
                ),
              ),

              // ---- Floating Quick Dock (آپ bottom bar style) ----
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF171A20) : Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE2E8F0),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.06),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _DockAction(
                          icon: Icons.credit_card_rounded,
                          label: 'شارژ کیف‌پول',
                          color: const Color(0xFFFF6B00),
                          textColor: c.textPrimary,
                          onTap: () => _goTab(2),
                        ),
                        _DockAction(
                          icon: Icons.movie_filter_rounded,
                          label: 'مولتی‌مدیا',
                          color: const Color(0xFFE11D48),
                          textColor: c.textPrimary,
                          onTap: () => _openRoute('/media'),
                        ),
                        _DockAction(
                          icon: Icons.wifi_tethering_rounded,
                          label: 'اتصال VPN',
                          color: const Color(0xFF3B82F6),
                          textColor: c.textPrimary,
                          onTap: () => _goTab(1),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (_loading)
                const SliverToBoxAdapter(child: SizedBox(height: 8)),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickPill extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color iconColor;
  final Color bg;
  final Color textColor;
  final Color borderColor;
  final VoidCallback onTap;

  const _QuickPill({
    required this.label,
    required this.icon,
    required this.iconColor,
    required this.bg,
    required this.textColor,
    required this.borderColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Container(
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: iconColor),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Estedad',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
              ),
              Icon(Icons.chevron_left_rounded, size: 18, color: textColor.withValues(alpha: 0.55)),
            ],
          ),
        ),
      ),
    );
  }
}

class _PromoBanner {
  final String title;
  final String subtitle;
  final String cta;
  final List<Color> colors;
  final IconData icon;
  final String actionType;
  final String actionTarget;

  const _PromoBanner({
    required this.title,
    required this.subtitle,
    required this.cta,
    required this.colors,
    required this.icon,
    required this.actionType,
    required this.actionTarget,
  });
}

class _BannerCard extends StatelessWidget {
  final _PromoBanner banner;
  final VoidCallback onTap;

  const _BannerCard({required this.banner, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: banner.colors,
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  banner.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Estedad',
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  banner.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Estedad',
                    fontSize: 11.5,
                    color: Colors.white.withValues(alpha: 0.88),
                  ),
                ),
                const SizedBox(height: 10),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onTap,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      banner.cta,
                      style: TextStyle(
                        fontFamily: 'Estedad',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: banner.colors.first,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(banner.icon, color: Colors.white, size: 32),
          ),
        ],
      ),
    );
  }
}

class _ServiceTileData {
  final String label;
  final IconData icon;
  final Color color;
  final String? badge;
  final bool isAccent;
  final VoidCallback onTap;

  const _ServiceTileData({
    required this.label,
    required this.icon,
    required this.color,
    this.badge,
    this.isAccent = false,
    required this.onTap,
  });
}

class _SquircleTile extends StatelessWidget {
  final _ServiceTileData data;
  final Color tileBg;
  final bool isDark;
  final Color textColor;

  const _SquircleTile({
    required this.data,
    required this.tileBg,
    required this.isDark,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: data.onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: tileBg,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: isDark ? Colors.white.withValues(alpha: 0.06) : const Color(0xFFE2E8F0),
                  ),
                  boxShadow: isDark
                      ? null
                      : [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                ),
                child: Center(
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: data.color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(data.icon, color: data.color, size: 26),
                  ),
                ),
              ),
              if (data.badge != null)
                Positioned(
                  top: -6,
                  right: -4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      data.badge!,
                      style: const TextStyle(
                        fontFamily: 'Estedad',
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            data.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Estedad',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: data.isAccent ? const Color(0xFFFF6B00) : textColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _DockAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final Color textColor;
  final VoidCallback onTap;

  const _DockAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.textColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Estedad',
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _KaraDrawer extends StatelessWidget {
  final KaraColors c;
  final AppProvider app;
  final bool showMore;
  final ValueChanged<bool> onToggleMore;
  final ValueChanged<int> onGoTab;
  final ValueChanged<String> onOpenRoute;

  const _KaraDrawer({
    required this.c,
    required this.app,
    required this.showMore,
    required this.onToggleMore,
    required this.onGoTab,
    required this.onOpenRoute,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = c.isDark;
    return Drawer(
      backgroundColor: isDark ? const Color(0xFF171A1F) : Colors.white,
      child: SafeArea(
        child: Column(
          children: [
            // ---- Top Row: User Info + Theme Toggle Pill ----
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onGoTab(4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'حساب کاربری',
                                style: TextStyle(
                                  fontFamily: 'Estedad',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: c.textPrimary,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(Icons.chevron_left_rounded, size: 18, color: c.textSecondary),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            app.phone ?? (app.isGuest ? 'کاربر مهمان' : 'کاربر کارا'),
                            style: TextStyle(
                              fontFamily: 'Estedad',
                              fontSize: 12,
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Theme Toggle Pill (🌙 | ☀️)
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE2E8F0),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _ThemePillIcon(
                          icon: Icons.dark_mode_rounded,
                          active: isDark,
                          onTap: () {
                            if (!isDark) app.toggleTheme();
                          },
                        ),
                        _ThemePillIcon(
                          icon: Icons.light_mode_rounded,
                          active: !isDark,
                          onTap: () {
                            if (isDark) app.toggleTheme();
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Divider(color: isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE2E8F0), height: 1),
            // ---- Menu Items ----
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  _DrawerTile(
                    icon: Icons.receipt_long_rounded,
                    label: 'فهرست تراکنش‌ها',
                    textColor: c.textPrimary,
                    onTap: () => onGoTab(2),
                  ),
                  _DrawerTile(
                    icon: Icons.notifications_none_rounded,
                    label: 'صندوق پیام',
                    textColor: c.textPrimary,
                    onTap: () => onOpenRoute('/notifications'),
                  ),
                  _DrawerTile(
                    icon: Icons.support_agent_rounded,
                    label: 'تیکت‌های پشتیبانی',
                    textColor: c.textPrimary,
                    onTap: () => onOpenRoute('/tickets'),
                  ),
                  _DrawerTile(
                    icon: Icons.settings_outlined,
                    label: 'تنظیمات',
                    textColor: c.textPrimary,
                    onTap: () => onGoTab(4),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    child: Row(
                      children: [
                        Icon(Icons.apps_rounded, color: c.textSecondary, size: 22),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            'نمایش سرویس بیشتر',
                            style: TextStyle(
                              fontFamily: 'Estedad',
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                        Switch(
                          value: showMore,
                          activeThumbColor: const Color(0xFFFF6B00),
                          onChanged: onToggleMore,
                        ),
                      ],
                    ),
                  ),
                  _DrawerTile(
                    icon: Icons.movie_creation_outlined,
                    label: 'مولتی‌مدیا (فیلم و کلیپ)',
                    textColor: c.textPrimary,
                    onTap: () => onOpenRoute('/media'),
                  ),
                  _DrawerTile(
                    icon: Icons.info_outline_rounded,
                    label: 'درباره کارا',
                    textColor: c.textPrimary,
                    onTap: () => onGoTab(4),
                  ),
                  // ---- Admin-Only Section (completely hidden from normal users) ----
                  if (app.isAdmin) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: Divider(
                        color: isDark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFE2E8F0),
                        height: 1,
                      ),
                    ),
                    _DrawerTile(
                      icon: Icons.admin_panel_settings_rounded,
                      label: 'پنل مدیریت ادمین',
                      textColor: const Color(0xFFFF6B00),
                      iconColor: const Color(0xFFFF6B00),
                      onTap: () => onOpenRoute('/admin'),
                    ),
                    _DrawerTile(
                      icon: Icons.vpn_key_rounded,
                      label: 'لایسنس ربات',
                      textColor: const Color(0xFF06B6D4),
                      iconColor: const Color(0xFF06B6D4),
                      onTap: () => onOpenRoute('/license'),
                    ),
                  ],
                ],
              ),
            ),
            // ---- Footer: Version (long-press opens admin login for server owner) ----
            Divider(color: isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE2E8F0), height: 1),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onLongPress: () => onOpenRoute('/admin'),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: Row(
                  children: [
                    Icon(Icons.smartphone_rounded, size: 18, color: c.textSecondary),
                    const SizedBox(width: 8),
                    Text(
                      'نسخه اپلیکیشن ۲.۰.۰',
                      style: TextStyle(
                        fontFamily: 'Estedad',
                        fontSize: 12,
                        color: c.textSecondary,
                      ),
                    ),
                    const Spacer(),
                    const Icon(Icons.check_circle_outline_rounded, size: 20, color: Color(0xFF10B981)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemePillIcon extends StatelessWidget {
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  const _ThemePillIcon({required this.icon, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: active ? const Color(0xFFFF6B00) : Colors.transparent,
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          size: 16,
          color: active ? Colors.white : Colors.grey,
        ),
      ),
    );
  }
}

class _DrawerTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color textColor;
  final Color? iconColor;
  final VoidCallback onTap;

  const _DrawerTile({
    required this.icon,
    required this.label,
    required this.textColor,
    this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: iconColor ?? textColor.withValues(alpha: 0.72), size: 22),
      title: Text(
        label,
        style: TextStyle(
          fontFamily: 'Estedad',
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: textColor,
        ),
      ),
      onTap: onTap,
    );
  }
}

class _LicenseBanner extends StatelessWidget {
  final Map<String, dynamic> license;

  const _LicenseBanner({required this.license});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFEF4444).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: Color(0xFFEF4444)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              license['message']?.toString() ?? 'لایسنس ربات فعال نیست.',
              style: const TextStyle(
                fontFamily: 'Estedad',
                fontSize: 12.5,
                color: Color(0xFFEF4444),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
