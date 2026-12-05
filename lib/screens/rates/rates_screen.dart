import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../widgets/kara_kit.dart';

/// نرخ‌های زنده بازار: دلار، طلا، ارز و رمزارز.
///
/// All quotes come from the server (`/api/rates`), which pulls live data from
/// CoinGecko, a gold price API and an open FX API, then converts everything to
/// Toman using the bot's own USD rate. That way the app and the Telegram bot
/// always show the same numbers.
class RatesScreen extends StatefulWidget {
  const RatesScreen({super.key});

  @override
  State<RatesScreen> createState() => _RatesScreenState();
}

class _RatesScreenState extends State<RatesScreen> with SingleTickerProviderStateMixin {
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;

  late final AnimationController _refreshCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _refreshCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn) {
      setState(() {
        _error = 'برای دیدن نرخ‌های زنده ابتدا وارد حساب خود شوید.';
        _loading = false;
      });
      return;
    }
    try {
      final data = await app.api.getExchangeRates();
      if (!mounted) return;
      setState(() {
        _data = data;
        _error = null;
        _loading = false;
      });
      _refreshCtrl.forward(from: 0);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'دریافت نرخ‌ها ممکن نشد. اتصال اینترنت را بررسی کنید.';
        _loading = false;
      });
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
        centerTitle: true,
        title: const Text('نرخ‌های زنده', style: TextStyle(fontFamily: 'Estedad', fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'به‌روزرسانی',
            onPressed: _loading ? null : _load,
            icon: RotationTransition(
              turns: _refreshCtrl,
              child: Icon(Icons.refresh_rounded, color: c.primary),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _loading
          ? _LoadingView()
          : _error != null
              ? ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    KaraErrorBanner(message: _error!, onRetry: _load),
                    const SizedBox(height: 16),
                    KaraEmpty(
                      icon: Icons.wifi_off_rounded,
                      title: 'نرخ‌ها در دسترس نیست',
                      message: 'پس از برقراری ارتباط با سرور، نرخ‌های زنده نمایش داده می‌شوند.',
                      action: KaraGhostButton(label: 'تلاش دوباره', icon: Icons.refresh_rounded, onPressed: _load),
                    ),
                  ],
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  color: c.primary,
                  backgroundColor: c.card,
                  child: _RatesBody(data: _data ?? const {}),
                ),
    );
  }
}

class _RatesBody extends StatelessWidget {
  final Map<String, dynamic> data;
  const _RatesBody({required this.data});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final usdRate = data['usd_rate'];
    final crypto = _list(data['crypto']);
    final gold = _list(data['gold']);
    final forex = _list(data['forex']);
    final updated = (data['updated_jalali'] ?? '').toString();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        if (usdRate != null && '$usdRate'.isNotEmpty && '$usdRate' != '0')
          _UsdHero(
            rate: usdRate,
            updated: updated,
          ).animate().fadeIn(duration: 420.ms).slideY(begin: 0.08, end: 0),
        if (forex.isNotEmpty) ...[
          const SizedBox(height: 22),
          KaraSectionTitle(
            title: 'ارزهای خارجی',
            subtitle: 'نرخ خرید ارز در بازار ایران',
            icon: Icons.currency_exchange_rounded,
          ),
          _RateGrid(items: forex, accent: const Color(0xFF3B82F6), delay: 0),
        ],
        if (gold.isNotEmpty) ...[
          const SizedBox(height: 22),
          KaraSectionTitle(
            title: 'طلا و نقره',
            subtitle: 'قیمت هر گرم طلای ۱۸ عیار و هر اونس نقره',
            icon: Icons.workspace_premium_rounded,
          ),
          _RateGrid(items: gold, accent: const Color(0xFFFFB800), delay: 60),
        ],
        if (crypto.isNotEmpty) ...[
          const SizedBox(height: 22),
          KaraSectionTitle(
            title: 'رمزارزها',
            subtitle: 'قیمت لحظه‌ای بر پایه دلار آزاد',
            icon: Icons.currency_bitcoin_rounded,
          ),
          _RateGrid(items: crypto, accent: const Color(0xFF8B5CF6), delay: 120),
        ],
        if (crypto.isEmpty && gold.isEmpty && forex.isEmpty)
          const KaraEmpty(
            icon: Icons.cloud_off_rounded,
            title: 'نرخی در دسترس نیست',
            message: 'در حال حاضر سرویس‌های نرخ‌دهی پاسخ نمی‌دهند. لطفاً کمی بعد دوباره تلاش کنید.',
          ),
        const SizedBox(height: 24),
        Center(
          child: Text(
            'منبع داده: سرور کارا — نرخ‌ها هر بار با بازار به‌روز می‌شوند.',
            textAlign: TextAlign.center,
            style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Estedad'),
          ),
        ),
      ],
    );
  }
}

class _UsdHero extends StatelessWidget {
  final Object? rate;
  final String updated;
  const _UsdHero({required this.rate, required this.updated});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return KaraCard(
      glowing: true,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: c.primary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.attach_money_rounded, color: c.primary, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'دلار آمریکا',
                      style: TextStyle(
                        color: c.textSecondary,
                        fontSize: 12.5,
                        fontFamily: 'Estedad',
                      ),
                    ),
                    Text(
                      'نرخ پایه محاسبه همه ارزها',
                      style: TextStyle(color: c.textPrimary, fontSize: 13, fontFamily: 'Estedad'),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  karaDigits(karaMoney(num.tryParse('$rate') ?? 0)),
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 34,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Estedad',
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'تومان',
                  style: TextStyle(color: c.textSecondary, fontSize: 14, fontFamily: 'Estedad'),
                ),
              ],
            ),
          ),
          if (updated.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.schedule_rounded, size: 13, color: c.textSecondary),
                const SizedBox(width: 5),
                Text(
                  'آخرین به‌روزرسانی: $updated',
                  style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Estedad'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _RateGrid extends StatelessWidget {
  final List<Map<String, dynamic>> items;
  final Color accent;
  final int delay;
  const _RateGrid({required this.items, required this.accent, this.delay = 0});

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1.62,
      ),
      itemCount: items.length,
      itemBuilder: (context, i) => _RateTile(
        item: items[i],
        accent: accent,
      )
          .animate(delay: (delay + i * 45).ms)
          .fadeIn(duration: 380.ms)
          .slideY(begin: 0.10, end: 0, curve: Curves.easeOutCubic),
    );
  }
}

class _RateTile extends StatelessWidget {
  final Map<String, dynamic> item;
  final Color accent;
  const _RateTile({required this.item, required this.accent});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final price = num.tryParse('${item['price'] ?? 0}') ?? 0;
    final change = (item['change'] as num?)?.toDouble() ?? 0;
    final up = change >= 0;

    return KaraCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${item['symbol'] ?? ''}',
                  style: TextStyle(
                    color: accent,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Estedad',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${item['name'] ?? ''}',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Estedad'),
                ),
              ),
            ],
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              karaDigits(karaMoney(price)),
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 19,
                fontWeight: FontWeight.bold,
                fontFamily: 'Estedad',
              ),
            ),
          ),
          Row(
            children: [
              Icon(
                up ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                size: 14,
                color: up ? c.success : c.danger,
              ),
              const SizedBox(width: 4),
              Text(
                '${up ? '+' : ''}${(change).toStringAsFixed(2)}٪',
                style: TextStyle(
                  color: up ? c.success : c.danger,
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Estedad',
                ),
              ),
              const Spacer(),
              Text(
                'تومان',
                style: TextStyle(color: c.textSecondary, fontSize: 10.5, fontFamily: 'Estedad'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LoadingView extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const KaraSkeleton(height: 130, radius: 20),
        const SizedBox(height: 22),
        for (var i = 0; i < 4; i++) ...[
          const KaraSkeleton(height: 96, radius: 20),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: 8),
        Center(
          child: CircularProgressIndicator(color: c.primary),
        ),
      ],
    );
  }
}

List<Map<String, dynamic>> _list(Object? raw) {
  if (raw is! List) return const [];
  return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
}
