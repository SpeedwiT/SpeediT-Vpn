import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../providers/app_provider.dart';
import '../../services/api/kara_api_client.dart';
import '../../theme/kara/kara_colors.dart';

class VpnScreen extends StatefulWidget {
  const VpnScreen({super.key});

  @override
  State<VpnScreen> createState() => _VpnScreenState();
}

class _VpnScreenState extends State<VpnScreen> with TickerProviderStateMixin, WidgetsBindingObserver {
  List<Map<String, dynamic>> _plans = [];
  Map<String, dynamic>? _subscription;
  bool _loading = true;
  bool _connected = false;
  bool _connecting = false;
  String _selectedProtocol = 'V2Ray';
  late AnimationController _pulseCtrl;

  /// Polls the subscription so a purchase or renewal confirmed by the bot
  /// shows up in the app immediately, with no manual refresh.
  Timer? _poll;
  static const _pollInterval = Duration(seconds: 6);

  final _protocols = ['V2Ray', 'WireGuard', 'OpenVPN'];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pulseCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat(reverse: true);
    _loadData();
    _startPolling();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startPolling();
      _loadData(silent: true);
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _poll?.cancel();
    }
  }

  void _startPolling() {
    _poll?.cancel();
    _poll = Timer.periodic(_pollInterval, (_) {
      if (mounted && !_loading) _loadData(silent: true);
    });
  }

  Future<void> _loadData({bool silent = false}) async {
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn) {
      setState(() { _loading = false; _plans = _demoPlans(); _subscription = _demoSubscription(); });
      return;
    }
    try {
      final data = await app.api.getVpnPlans();
      if (mounted) {
        setState(() {
          _plans = List<Map<String, dynamic>>.from(data['plans'] ?? []);
          _subscription = data['subscription'] as Map<String, dynamic>?;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted && !silent) setState(() { _plans = _demoPlans(); _subscription = _demoSubscription(); _loading = false; });
    }
  }

  /// Renews the current subscription with the wallet balance. The renewal is
  /// applied server-side in the same request, so the app's poll picks the new
  /// expiry up within a few seconds.
  Future<void> _renew() async {
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn) {
      if (mounted) karaToastLike('برای تمدید ابتدا وارد حساب خود شوید.');
      return;
    }
    final sub = _subscription;
    final planId = int.tryParse('${sub?['plan_id'] ?? ''}') ??
        int.tryParse('${_plans.isNotEmpty ? _plans.first['id'] : ''}') ??
        0;
    if (planId == 0) {
      if (mounted) karaToastLike('پلنی برای تمدید پیدا نشد.');
      return;
    }
    try {
      final data = await app.api.renewVpnPlan(planId);
      if (!mounted) return;
      final message = '${data['message'] ?? 'سرویس شما تمدید شد.'}';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message, style: const TextStyle(fontFamily: 'Estedad')),
          backgroundColor: KaraColors.of(context).success,
          behavior: SnackBarBehavior.floating,
        ),
      );
      _loadData(silent: true);
    } catch (e) {
      if (!mounted) return;
      final message = e is KaraApiException ? e.message : 'تمدید سرویس ناموفق بود.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message, style: const TextStyle(fontFamily: 'Estedad')),
          backgroundColor: KaraColors.of(context).danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void karaToastLike(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontFamily: 'Estedad')),
        backgroundColor: KaraColors.of(context).danger,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  List<Map<String, dynamic>> _demoPlans() => [
    {'id': '1', 'name': 'برنزی', 'traffic': '10 گیگ', 'days': 30, 'price': 50000, 'color': 0xFFCD7F32, 'protocols': ['V2Ray', 'OpenVPN']},
    {'id': '2', 'name': 'نقره‌ای', 'traffic': '30 گیگ', 'days': 30, 'price': 120000, 'color': 0xFF9CA3AF, 'protocols': ['V2Ray', 'WireGuard', 'OpenVPN']},
    {'id': '3', 'name': 'طلایی', 'traffic': 'نامحدود', 'days': 30, 'price': 220000, 'color': 0xFFFFB800, 'protocols': ['V2Ray', 'WireGuard', 'OpenVPN']},
  ];

  Map<String, dynamic> _demoSubscription() => {
    'plan_name': 'نقره‌ای',
    'traffic_used': 12.4,
    'traffic_total': 30.0,
    'days_left': 18,
    'config_v2ray': 'vmess://eyJhZGQiOiIxOTIuMTY4LjEuMSIsInBvcnQiOiI0NDMiLCJpZCI6ImRlbW8tdXVpZC0xMjM0NTY3OCIsIm5ldCI6IndzIn0=',
    'config_wireguard': '[Interface]\nPrivateKey = demo_key\nAddress = 10.0.0.1/24\n\n[Peer]\nPublicKey = demo_pub_key\nEndpoint = 192.168.1.1:51820',
    'server': 'DE-Frankfurt-01',
    'status': 'active',
  };

  Future<void> _toggleConnect() async {
    if (_connecting) return;
    setState(() => _connecting = true);
    await Future.delayed(const Duration(milliseconds: 1500));
    if (mounted) setState(() { _connected = !_connected; _connecting = false; });
  }

  void _showQrSheet(String config, String title) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _QrSheet(config: config, title: title),
    );
  }

  void _showPlanPurchase(Map<String, dynamic> plan) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _PlanPurchaseSheet(plan: plan),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.bg,
        surfaceTintColor: Colors.transparent,
        title: Text('VPN', style: TextStyle(color: c.textPrimary, fontFamily: 'Estedad', fontWeight: FontWeight.bold)),
        centerTitle: true,
        actions: [
          if (_subscription != null)
            IconButton(
              icon: Icon(Icons.qr_code_rounded, color: c.primary),
              onPressed: () {
                final config = _selectedProtocol == 'WireGuard'
                    ? _subscription!['config_wireguard'] as String? ?? ''
                    : _subscription!['config_v2ray'] as String? ?? '';
                _showQrSheet(config, 'کانفیگ $_selectedProtocol');
              },
            ),
        ],
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: c.primary))
          : RefreshIndicator(
              onRefresh: _loadData,
              color: c.primary,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _ConnectCard(
                    c: c,
                    connected: _connected,
                    connecting: _connecting,
                    protocol: _selectedProtocol,
                    subscription: _subscription,
                    pulseCtrl: _pulseCtrl,
                    onToggle: _toggleConnect,
                  ),
                  const SizedBox(height: 16),
                  if (_subscription != null) ...[
                    _SubscriptionCard(
                      c: c,
                      subscription: _subscription!,
                      onQr: _showQrSheet,
                      selectedProtocol: _selectedProtocol,
                      onRenew: _renew,
                    ),
                    const SizedBox(height: 16),
                  ],
                  _ProtocolSelector(c: c, protocols: _protocols, selected: _selectedProtocol, onSelect: (p) => setState(() => _selectedProtocol = p)),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('پلن‌های VPN', style: TextStyle(color: c.textPrimary, fontSize: 17, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
                      Text('انتخاب پلن مناسب', style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Estedad')),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ..._plans.asMap().entries.map((e) => _PlanCard(
                    c: c,
                    plan: e.value,
                    index: e.key,
                    onBuy: () => _showPlanPurchase(e.value),
                  ).animate().fadeIn(delay: (e.key * 100).ms).slideY(begin: 0.1, end: 0)),
                ],
              ),
            ),
    );
  }
}

class _ConnectCard extends StatelessWidget {
  final KaraColors c;
  final bool connected;
  final bool connecting;
  final String protocol;
  final Map<String, dynamic>? subscription;
  final AnimationController pulseCtrl;
  final VoidCallback onToggle;

  const _ConnectCard({
    required this.c,
    required this.connected,
    required this.connecting,
    required this.protocol,
    required this.subscription,
    required this.pulseCtrl,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF10B981);
    final borderColor = connected ? green.withValues(alpha: 0.5) : c.cardBorder;
    final statusColor = connected ? green : connecting ? c.primary : c.textSecondary;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: borderColor),
        boxShadow: connected
            ? [BoxShadow(color: green.withValues(alpha: 0.2), blurRadius: 24, spreadRadius: 2)]
            : c.shadow,
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: statusColor,
                  shape: BoxShape.circle,
                  boxShadow: connected ? [BoxShadow(color: green.withValues(alpha: 0.5), blurRadius: 8)] : [],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                connecting ? 'در حال اتصال...' : connected ? 'متصل' : 'قطع',
                style: TextStyle(color: statusColor, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          GestureDetector(
            onTap: onToggle,
            child: AnimatedBuilder(
              animation: pulseCtrl,
              builder: (_, child) {
                final scale = connected ? (1.0 + pulseCtrl.value * 0.04) : 1.0;
                return Transform.scale(scale: scale, child: child);
              },
              child: Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: connected ? green.withValues(alpha: 0.15) : c.surface,
                  border: Border.all(color: connected ? green : connecting ? c.primary : c.cardBorder, width: 2.5),
                  boxShadow: connected
                      ? [BoxShadow(color: green.withValues(alpha: 0.3), blurRadius: 20)]
                      : [],
                ),
                child: connecting
                    ? Center(child: SizedBox(width: 32, height: 32, child: CircularProgressIndicator(color: c.primary, strokeWidth: 3)))
                    : Icon(
                        Icons.power_settings_new_rounded,
                        size: 40,
                        color: connected ? green : c.textSecondary,
                      ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (subscription != null)
            Text(
              subscription!['server'] as String? ?? '',
              style: TextStyle(color: c.textSecondary, fontSize: 13, fontFamily: 'Estedad'),
            ),
          if (subscription != null) ...[
            const SizedBox(height: 4),
            Text(protocol, style: TextStyle(color: c.primary, fontSize: 12, fontFamily: 'Estedad', fontWeight: FontWeight.bold)),
          ],
        ],
      ),
    );
  }
}

class _SubscriptionCard extends StatelessWidget {
  final KaraColors c;
  final Map<String, dynamic> subscription;
  final Function(String, String) onQr;
  final String selectedProtocol;

  const _SubscriptionCard({
    required this.c,
    required this.subscription,
    required this.onQr,
    required this.selectedProtocol,
    this.onRenew,
  });

  final VoidCallback? onRenew;

  @override
  Widget build(BuildContext context) {
    final used = (subscription['traffic_used'] as num?)?.toDouble() ?? 0.0;
    final total = (subscription['traffic_total'] as num?)?.toDouble() ?? 1.0;
    final percent = (used / total).clamp(0.0, 1.0);
    final daysLeft = subscription['days_left'] as int? ?? 0;
    final isExpiringSoon = daysLeft <= 5;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [c.primary.withValues(alpha: 0.15), c.card],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.primary.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.shield_rounded, color: c.primary, size: 18),
                  const SizedBox(width: 8),
                  Text('اشتراک ${subscription['plan_name']}', style: TextStyle(color: c.textPrimary, fontSize: 15, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isExpiringSoon ? const Color(0xFFEF4444).withValues(alpha: 0.15) : const Color(0xFF10B981).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$daysLeft روز مانده',
                  style: TextStyle(
                    color: isExpiringSoon ? const Color(0xFFEF4444) : const Color(0xFF10B981),
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Estedad',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('ترافیک', style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Estedad')),
              Text('${used.toStringAsFixed(1)} / ${total.toStringAsFixed(0)} گیگ', style: TextStyle(color: c.textPrimary, fontSize: 12, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: percent,
              minHeight: 8,
              backgroundColor: c.cardBorder,
              valueColor: AlwaysStoppedAnimation(percent > 0.8 ? const Color(0xFFEF4444) : c.primary),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _ActionBtn(
                  c: c,
                  icon: Icons.qr_code_rounded,
                  label: 'کد QR',
                  onTap: () {
                    final config = selectedProtocol == 'WireGuard'
                        ? subscription['config_wireguard'] as String? ?? ''
                        : subscription['config_v2ray'] as String? ?? '';
                    onQr(config, 'کانفیگ $selectedProtocol');
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ActionBtn(
                  c: c,
                  icon: Icons.copy_rounded,
                  label: 'کپی کانفیگ',
                  onTap: () {
                    final config = selectedProtocol == 'WireGuard'
                        ? subscription['config_wireguard'] as String? ?? ''
                        : subscription['config_v2ray'] as String? ?? '';
                    Clipboard.setData(ClipboardData(text: config));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('کانفیگ کپی شد', style: const TextStyle(fontFamily: 'Estedad')), backgroundColor: c.primary, behavior: SnackBarBehavior.floating),
                    );
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ActionBtn(
                  c: c,
                  icon: Icons.refresh_rounded,
                  label: 'تمدید',
                  primary: true,
                  onTap: onRenew ?? () {},
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionBtn extends StatelessWidget {
  final KaraColors c;
  final IconData icon;
  final String label;
  final bool primary;
  final VoidCallback onTap;

  const _ActionBtn({required this.c, required this.icon, required this.label, this.primary = false, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: primary ? c.primary : c.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: primary ? c.primary : c.cardBorder),
        ),
        child: Column(
          children: [
            Icon(icon, size: 18, color: primary ? Colors.white : c.primary),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(color: primary ? Colors.white : c.textPrimary, fontSize: 10, fontFamily: 'Estedad', fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}

class _ProtocolSelector extends StatelessWidget {
  final KaraColors c;
  final List<String> protocols;
  final String selected;
  final ValueChanged<String> onSelect;

  const _ProtocolSelector({required this.c, required this.protocols, required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.cardBorder),
      ),
      child: Row(
        children: protocols
            .map((p) => Expanded(
                  child: GestureDetector(
                    onTap: () => onSelect(p),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: selected == p ? c.primary : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        p,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: selected == p ? Colors.white : c.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Estedad',
                        ),
                      ),
                    ),
                  ),
                ))
            .toList(),
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  final KaraColors c;
  final Map<String, dynamic> plan;
  final int index;
  final VoidCallback onBuy;

  const _PlanCard({required this.c, required this.plan, required this.index, required this.onBuy});

  @override
  Widget build(BuildContext context) {
    final color = Color(plan['color'] as int? ?? 0xFFF97316);
    final isTop = index == 2;
    return GestureDetector(
      onTap: onBuy,
      child: Container(
        padding: const EdgeInsets.all(16),
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isTop ? color : c.cardBorder, width: isTop ? 1.5 : 1),
          boxShadow: isTop
              ? [BoxShadow(color: color.withValues(alpha: 0.25), blurRadius: 20)]
              : c.shadow,
        ),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Icons.workspace_premium_rounded, color: color, size: 26),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(plan['name'] as String? ?? '', style: TextStyle(color: c.textPrimary, fontSize: 16, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
                          if (isTop) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(color: color.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(10)),
                              child: Text('پیشنهادی', style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text('ترافیک ${plan['traffic']} • ${plan['days']} روزه', style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Estedad')),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(_formatPrice(plan['price'] as int? ?? 0), style: TextStyle(color: c.textPrimary, fontSize: 15, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
                    const SizedBox(height: 2),
                    Text('تومان', style: TextStyle(color: c.textSecondary, fontSize: 10, fontFamily: 'Estedad')),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: (plan['protocols'] as List<dynamic>? ?? [])
                  .map((p) => Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(8), border: Border.all(color: c.cardBorder)),
                          child: Text(p as String, style: TextStyle(color: c.textSecondary, fontSize: 10, fontFamily: 'Estedad', fontWeight: FontWeight.bold)),
                        ),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: onBuy,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  gradient: isTop ? c.primaryGradient : null,
                  color: isTop ? null : c.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: isTop ? null : Border.all(color: c.primary.withValues(alpha: 0.5)),
                ),
                child: Center(
                  child: Text('خرید پلن', style: TextStyle(color: isTop ? Colors.white : c.primary, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatPrice(int price) {
    final s = price.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      buf.write(s[i]);
      final remaining = s.length - 1 - i;
      if (remaining > 0 && remaining % 3 == 0) buf.write(',');
    }
    return buf.toString();
  }
}

class _QrSheet extends StatelessWidget {
  final String config;
  final String title;

  const _QrSheet({required this.config, required this.title});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: c.cardBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: TextStyle(color: c.textPrimary, fontSize: 16, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: QrImageView(
              data: config,
              size: 220,
              backgroundColor: Colors.white,
              eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Color(0xFF0F141C)),
              dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: Color(0xFF0F141C)),
            ),
          ),
          const SizedBox(height: 20),
          Text('کد را با اپ V2RayNG یا WireGuard اسکن کنید', textAlign: TextAlign.center, style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Estedad')),
          const SizedBox(height: 16),
          GestureDetector(
            onTap: () {
              Clipboard.setData(ClipboardData(text: config));
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('کانفیگ کپی شد', style: const TextStyle(fontFamily: 'Estedad')), backgroundColor: c.primary, behavior: SnackBarBehavior.floating),
              );
            },
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(gradient: c.primaryGradient, borderRadius: BorderRadius.circular(14)),
              child: Center(child: Text('کپی کانفیگ', style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Estedad'))),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanPurchaseSheet extends StatefulWidget {
  final Map<String, dynamic> plan;

  const _PlanPurchaseSheet({required this.plan});

  @override
  State<_PlanPurchaseSheet> createState() => _PlanPurchaseSheetState();
}

class _PlanPurchaseSheetState extends State<_PlanPurchaseSheet> {
  String _method = 'zarinpal';
  bool _paying = false;
  String? _error;

  /// Buys the plan with the wallet balance and shows the delivered config.
  Future<void> _pay() async {
    if (_paying) return;
    setState(() { _paying = true; _error = null; });
    final app = context.read<AppProvider>();
    final planId = int.tryParse('${widget.plan['id']}') ?? 0;
    try {
      final data = await app.api.buyVpnPlan(planId);
      if (!mounted) return;
      final links = (data['links'] as List?)?.whereType<String>().toList() ?? const <String>[];
      final message = '${data['message'] ?? 'سرویس شما فعال شد.'}';
      Navigator.of(context).pop();
      if (links.isNotEmpty) {
        _showResult(
          title: 'سرویس فعال شد',
          message: message,
          links: links,
          subUrl: '${data['sub_url'] ?? ''}',
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message, style: const TextStyle(fontFamily: 'Estedad')),
            backgroundColor: KaraColors.of(context).success,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _paying = false;
        _error = e is KaraApiException ? e.message : 'خرید سرویس ناموفق بود.';
      });
    }
  }

  void _showResult({
    required String title,
    required String message,
    required List<String> links,
    required String subUrl,
  }) {
    final c = KaraColors.of(context);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          border: Border.all(color: c.cardBorder),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(Icons.check_circle_rounded, size: 52, color: c.success)
                .animate()
                .scaleXY(begin: 0.5, end: 1, duration: 480.ms, curve: Curves.elasticOut),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(color: c.textPrimary, fontSize: 17, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: c.textSecondary, fontSize: 13, height: 1.7, fontFamily: 'Estedad'),
            ),
            const SizedBox(height: 16),
            if (subUrl.isNotEmpty)
              GestureDetector(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: subUrl));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('لینک اشتراک کپی شد', style: const TextStyle(fontFamily: 'Estedad')),
                      backgroundColor: c.primary,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    subUrl,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: c.primary, fontSize: 11.5, fontFamily: 'Estedad'),
                  ),
                ),
              ),
            if (links.isNotEmpty) ...[
              const SizedBox(height: 12),
              ...links.map((l) => GestureDetector(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: l));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('کانفیگ کپی شد', style: const TextStyle(fontFamily: 'Estedad')),
                          backgroundColor: c.primary,
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.cardBorder),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.vpn_key_rounded, size: 17, color: c.primary),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              l.length > 60 ? '${l.substring(0, 60)}…' : l,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Estedad'),
                            ),
                          ),
                          Icon(Icons.copy_rounded, size: 15, color: c.textSecondary),
                        ],
                      ),
                    ),
                  )),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final plan = widget.plan;
    final color = Color(plan['color'] as int? ?? 0xFFF97316);
    final methods = [
      {'id': 'zarinpal', 'name': 'زرین‌پال', 'icon': Icons.account_balance_wallet_rounded},
      {'id': 'cubipal', 'name': 'کوبی‌پال', 'icon': Icons.credit_card_rounded},
      {'id': 'card', 'name': 'کارت به کارت', 'icon': Icons.credit_score_rounded},
      {'id': 'crypto', 'name': 'کریپتو (NowPayments)', 'icon': Icons.currency_bitcoin_rounded},
    ];

    return Container(
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: c.cardBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('خرید پلن ${plan['name']}', style: TextStyle(color: c.textPrimary, fontSize: 16, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
              GestureDetector(onTap: () => Navigator.pop(context), child: Icon(Icons.close_rounded, color: c.textSecondary, size: 22)),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(14)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('ترافیک ${plan['traffic']} • ${plan['days']} روزه', style: TextStyle(color: c.textPrimary, fontSize: 12, fontFamily: 'Estedad')),
                Text('${plan['price']} تومان', style: TextStyle(color: color, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text('روش پرداخت', style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Estedad')),
          const SizedBox(height: 10),
          ...methods.map((m) => GestureDetector(
                onTap: () => setState(() => _method = m['id'] as String),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: _method == m['id'] ? c.primary.withValues(alpha: 0.12) : c.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _method == m['id'] ? c.primary : c.cardBorder, width: _method == m['id'] ? 1.5 : 1),
                  ),
                  child: Row(
                    children: [
                      Icon(m['icon'] as IconData, size: 20, color: _method == m['id'] ? c.primary : c.textSecondary),
                      const SizedBox(width: 10),
                      Expanded(child: Text(m['name'] as String, style: TextStyle(color: c.textPrimary, fontSize: 13, fontFamily: 'Estedad', fontWeight: FontWeight.bold))),
                      if (_method == m['id']) Icon(Icons.check_circle_rounded, size: 20, color: c.primary),
                    ],
                  ),
                ),
              )),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: c.danger.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.danger.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline_rounded, size: 17, color: c.danger),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _error!,
                      style: TextStyle(color: c.danger, fontSize: 12.5, height: 1.6, fontFamily: 'Estedad'),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          GestureDetector(
            onTap: _paying ? null : _pay,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(gradient: c.primaryGradient, borderRadius: BorderRadius.circular(14)),
              child: Center(
                child: _paying
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                      )
                    : Text('پرداخت و فعال‌سازی', style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
