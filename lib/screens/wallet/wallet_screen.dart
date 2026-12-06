import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart' as intl;
import 'package:provider/provider.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../providers/app_provider.dart';
import '../../theme/kara/kara_brand.dart';
import '../../theme/kara/kara_colors.dart';

// ---------------------------------------------------------------------------
// helpers
// ---------------------------------------------------------------------------

final _nf = intl.NumberFormat('#,###');

const List<String> _faDigits = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];

/// Converts ASCII digits inside [input] into Persian digits.
String _fa(String input) {
  return input.replaceAllMapped(RegExp(r'[0-9]'), (m) => _faDigits[int.parse(m.group(0)!)]);
}

/// Formats a Toman amount with thousands separators.
String _toman(num value) => _nf.format(value.round());

/// Parses a user typed amount (may contain Persian/Arabic digits or commas).
int? _parseAmount(String raw) {
  var s = raw.replaceAll(',', '').replaceAll('،', '').trim();
  if (s.isEmpty) return null;
  const fa = '۰۱۲۳۴۵۶۷۸۹';
  const ar = '٠١٢٣٤٥٦٧٨٩';
  final buf = StringBuffer();
  for (final ch in s.split('')) {
    final fi = fa.indexOf(ch);
    final ai = ar.indexOf(ch);
    if (fi >= 0) {
      buf.write(fi);
    } else if (ai >= 0) {
      buf.write(ai);
    } else if ('0123456789'.contains(ch)) {
      buf.write(ch);
    } else {
      return null;
    }
  }
  final v = int.tryParse(buf.toString());
  if (v == null || v <= 0) return null;
  return v;
}

/// Converts a Gregorian date into a readable Jalali label, e.g. «۱۳ آذر ۱۴۰۳».
String _jalaliLabel(DateTime dt) {
  try {
    final jalali = Jalali.fromDateTime(dt);
    final f = JalaliFormatter(jalali);
    return _fa('${f.d} ${f.mN} ${f.yyyy}');
  } catch (_) {
    return _fa('${dt.year}/${dt.month}/${dt.day}');
  }
}

/// Same as [_jalaliLabel] but grouped friendly (short form).
String _jalaliShort(DateTime dt) {
  try {
    final jalali = Jalali.fromDateTime(dt);
    final f = JalaliFormatter(jalali);
    return _fa('${f.yyyy}/${f.mm}/${f.dd}');
  } catch (_) {
    return _fa('${dt.year}/${dt.month}/${dt.day}');
  }
}

DateTime? _txDate(Map<String, dynamic> tx) {
  final raw = tx['created_at'] ?? tx['createdAt'] ?? tx['date'] ?? tx['datetime'];
  if (raw is String && raw.trim().isNotEmpty) {
    final parsed = DateTime.tryParse(raw.trim());
    if (parsed != null) return parsed;
  }
  if (raw is int) {
    return DateTime.fromMillisecondsSinceEpoch(raw < 100000000000 ? raw * 1000 : raw);
  }
  return null;
}

/// Maps the raw transaction type to one of the filter buckets.
String _txBucket(Map<String, dynamic> tx) {
  final raw = (tx['type'] ?? tx['category'] ?? tx['kind'] ?? '').toString().toLowerCase();
  if (raw.contains('withdraw') || raw.contains('برداشت')) return 'withdraw';
  if (raw.contains('receipt') || raw.contains('card')) return 'payment';
  if (raw.contains('purchase') || raw.contains('buy') || raw.contains('plan') || raw.contains('خرید')) return 'purchase';
  if (raw.contains('charge') || raw.contains('deposit') || raw.contains('topup') || raw.contains('شارژ')) return 'charge';
  if (raw.contains('pay') || raw.contains('پرداخت')) return 'payment';
  return 'other';
}

String _txBucketLabel(String bucket) {
  switch (bucket) {
    case 'charge':
      return 'شارژ';
    case 'purchase':
      return 'خرید';
    case 'payment':
      return 'پرداخت';
    case 'withdraw':
      return 'برداشت';
    default:
      return 'سایر';
  }
}

/// Returns the status chip label + color for a transaction.
({String label, Color color}) _txStatus(Map<String, dynamic> tx, KaraColors c) {
  final raw = (tx['status'] ?? tx['state'] ?? 'success').toString().toLowerCase();
  if (raw.contains('fail') || raw.contains('error') || raw.contains('reject') || raw.contains('ناموفق')) {
    return (label: 'ناموفق', color: c.danger);
  }
  if (raw.contains('pend') || raw.contains('wait') || raw.contains('progress') || raw.contains('انتظار')) {
    return (label: 'در انتظار', color: c.warning);
  }
  return (label: 'موفق', color: c.success);
}

// ---------------------------------------------------------------------------
// gateways
// ---------------------------------------------------------------------------

class _Gateway {
  final String id;
  final String name;
  final String caption;
  final Color color;
  final IconData icon;

  const _Gateway({
    required this.id,
    required this.name,
    required this.caption,
    required this.color,
    required this.icon,
  });
}

const List<_Gateway> _gateways = [
  _Gateway(
    id: 'zarinpal',
    name: 'زرین‌پال',
    caption: 'پرداخت آنلاین و امن',
    color: Color(0xFFDDAA33),
    icon: Icons.account_balance_wallet_rounded,
  ),
  _Gateway(
    id: 'cubipal',
    name: 'کیوبی‌پال',
    caption: 'کارت‌های عضو شتاب',
    color: Color(0xFF06B6D4),
    icon: Icons.credit_card_rounded,
  ),
  _Gateway(
    id: 'card',
    name: 'کارت به کارت',
    caption: 'واریز و ارسال رسید',
    color: Color(0xFF10B981),
    icon: Icons.payments_rounded,
  ),
  _Gateway(
    id: 'crypto',
    name: 'ارز دیجیتال',
    caption: 'پرداخت با بیت‌کوین',
    color: Color(0xFFF59E0B),
    icon: Icons.currency_bitcoin_rounded,
  ),
];

_Gateway _gatewayById(String id) => _gateways.firstWhere((g) => g.id == id, orElse: () => _gateways.first);

const String _destinationCard = '6037-9975-1234-5678';
const String _destinationBank = 'بانک ملت — حساب شرکتی کارا';
const String _demoCryptoAddress = 'bc1qkara9x5demo0wallet9address7kara8demo';

// ---------------------------------------------------------------------------
// screen
// ---------------------------------------------------------------------------

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> with WidgetsBindingObserver {
  int _balance = 0;
  List<Map<String, dynamic>> _transactions = [];
  bool _loading = true;
  String _filter = 'all';

  /// A light poll so a payment that the bot confirms reaches the app right
  /// away — the balance and the transaction list stay in sync with the server
  /// without the user pulling to refresh.
  Timer? _poll;
  static const _pollInterval = Duration(seconds: 6);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadWallet();
    _startPolling();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startPolling();
      _loadWallet(silent: true);
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _poll?.cancel();
    }
  }

  void _startPolling() {
    _poll?.cancel();
    _poll = Timer.periodic(_pollInterval, (_) {
      if (mounted && !_loading) _loadWallet(silent: true);
    });
  }

  Future<void> _loadWallet({bool silent = false}) async {
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn) {
      if (!mounted) return;
      setState(() {
        _transactions = _demoTransactions();
        _balance = 1250000;
        _loading = false;
      });
      return;
    }
    try {
      final data = await app.api.getWallet();
      var txs = List<Map<String, dynamic>>.from(data['transactions'] ?? const []);
      if (txs.isEmpty) {
        try {
          final txData = await app.api.getTransactions(page: 1, limit: 50);
          txs = List<Map<String, dynamic>>.from(txData['transactions'] ?? const []);
        } catch (_) {/* keep wallet transactions */}
      }
      if (!mounted) return;
      final balance = (data['balance'] as num?)?.round() ?? 0;
      setState(() {
        // A silent poll must not wipe the screen while the user is reading it.
        if (silent) {
          _balance = balance;
          if (txs.isNotEmpty) _transactions = txs;
          return;
        }
        _balance = balance;
        _transactions = txs;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      if (silent) return;
      setState(() {
        _balance = 1250000;
        _transactions = _demoTransactions();
        _loading = false;
      });
    }
  }

  List<Map<String, dynamic>> _demoTransactions() {
    final now = DateTime.now();
    Map<String, dynamic> t(String title, int amount, String type, String status, DateTime at) => {
          'title': title,
          'description': title,
          'amount': amount,
          'type': type,
          'status': status,
          'created_at': at.toIso8601String(),
        };

    return [
      t('شارژ کیف‌پول از طریق زرین‌پال', 1000000, 'charge', 'success', now.subtract(const Duration(hours: 3))),
      t('خرید پلن VPN طلایی', -220000, 'purchase', 'success', now.subtract(const Duration(days: 1, hours: 2))),
      t('پرداخت قبض برق', -85000, 'payment', 'pending', now.subtract(const Duration(days: 2, hours: 5))),
      t('شارژ کیف‌پول از طریق کارت به کارت', 500000, 'charge', 'success', now.subtract(const Duration(days: 4))),
      t('برداشت به کارت بانک ملت', -300000, 'withdraw', 'success', now.subtract(const Duration(days: 6))),
      t('خرید آگهی ویژه «فروش فوری خودرو»', -50000, 'purchase', 'success', now.subtract(const Duration(days: 8))),
      t('شارژ کیف‌پول با ارز دیجیتال', 750000, 'charge', 'failed', now.subtract(const Duration(days: 11))),
      t('پرداخت هزینه اشتراک کلاس', -120000, 'payment', 'success', now.subtract(const Duration(days: 14))),
      t('خرید پلن VPN نقره‌ای', -120000, 'purchase', 'success', now.subtract(const Duration(days: 21))),
      t('شارژ کیف‌پول از طریق کیوبی‌پال', 2000000, 'charge', 'success', now.subtract(const Duration(days: 30))),
    ];
  }

  List<Map<String, dynamic>> get _filtered {
    if (_filter == 'all') return _transactions;
    return _transactions.where((tx) => _txBucket(tx) == _filter).toList();
  }

  int get _lastChargeAmount {
    for (final tx in _transactions) {
      final amount = (tx['amount'] as num?)?.round() ?? 0;
      if (amount > 0 && _txBucket(tx) == 'charge') return amount;
    }
    return 0;
  }

  String get _lastChargeLabel {
    for (final tx in _transactions) {
      final amount = (tx['amount'] as num?)?.round() ?? 0;
      if (amount > 0 && _txBucket(tx) == 'charge') {
        final d = _txDate(tx);
        return d == null ? '—' : _jalaliShort(d);
      }
    }
    return '—';
  }

  void _openDeposit({String method = 'zarinpal'}) {
    showModalBottomSheet(
      context: context,
      backgroundColor: KaraColors.of(context).card,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => _DepositSheet(initialMethod: method),
    ).then((_) {
      if (mounted) _loadWallet();
    });
  }

  void _openWithdraw() {
    showModalBottomSheet(
      context: context,
      backgroundColor: KaraColors.of(context).card,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => const _WithdrawSheet(),
    ).then((_) {
      if (mounted) _loadWallet();
    });
  }

  void _openReceipts() {
    showModalBottomSheet(
      context: context,
      backgroundColor: KaraColors.of(context).card,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => _ReceiptsSheet(transactions: _transactions),
    );
  }

  void _openMyCard() {
    final app = context.read<AppProvider>();
    showModalBottomSheet(
      context: context,
      backgroundColor: KaraColors.of(context).card,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => _MyCardSheet(holder: app.phone ?? 'کاربر کارا'),
    );
  }

  void _scrollToHistory() {
    final target = _historyKey.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(target, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
    }
  }

  final _historyKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text('کیف‌پول', style: TextStyle(color: c.textPrimary, fontSize: 17, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
        centerTitle: true,
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: c.primary))
          : RefreshIndicator(
              onRefresh: _loadWallet,
              color: c.primary,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  _BalanceCard(
                    c: c,
                    balance: _balance,
                    txCount: _transactions.length,
                    lastChargeAmount: _lastChargeAmount,
                    lastChargeLabel: _lastChargeLabel,
                  ).animate().fadeIn(duration: 500.ms).scale(begin: const Offset(0.96, 0.96), curve: Curves.easeOutCubic),
                  const SizedBox(height: 14),
                  _WithdrawButton(c: c, onTap: _openWithdraw).animate().fadeIn(delay: 80.ms),
                  const SizedBox(height: 14),
                  _QuickActions(
                    c: c,
                    onCharge: _openDeposit,
                    onHistory: _scrollToHistory,
                    onReceipts: _openReceipts,
                    onMyCard: _openMyCard,
                  ).animate().fadeIn(delay: 120.ms, duration: 400.ms),
                  const SizedBox(height: 22),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('درگاه‌های پرداخت', style: TextStyle(color: c.textPrimary, fontSize: 16, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
                      Text('۴ روش پرداخت', style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Estedad')),
                    ],
                  ),
                  const SizedBox(height: 12),
                  GridView.count(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    childAspectRatio: 1.4,
                    children: _gateways.asMap().entries.map((e) {
                      return _GatewayTile(
                        c: c,
                        gateway: e.value,
                        onTap: () => _openDeposit(method: e.value.id),
                      ).animate().fadeIn(delay: (200 + e.key * 80).ms).scale(begin: const Offset(0.94, 0.94));
                    }).toList(),
                  ),
                  const SizedBox(height: 24),
                  KeyedSubtree(
                    key: _historyKey,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('تراکنش‌ها', style: TextStyle(color: c.textPrimary, fontSize: 16, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
                        Text('${_fa(_transactions.length.toString())} مورد', style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Estedad')),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _FilterChips(
                    c: c,
                    selected: _filter,
                    onSelect: (f) => setState(() => _filter = f),
                  ).animate().fadeIn(delay: 300.ms),
                  const SizedBox(height: 14),
                  ..._buildHistory(c),
                ],
              ),
            ),
    );
  }

  List<Widget> _buildHistory(KaraColors c) {
    final txs = _filtered;
    if (txs.isEmpty) {
      return [
        Container(
          padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: c.cardBorder),
          ),
          child: Column(
            children: [
              Icon(Icons.receipt_long_rounded, size: 46, color: c.textSecondary.withValues(alpha: 0.6)),
              const SizedBox(height: 12),
              Text('تراکنشی در این بخش نیست', style: TextStyle(color: c.textPrimary, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
              const SizedBox(height: 6),
              Text('با انتخاب فیلترهای دیگر، تراکنش‌های بیشتری را ببینید', textAlign: TextAlign.center, style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Estedad')),
            ],
          ),
        ),
      ];
    }

    // group by day, preserving the original ordering
    final groups = <String, List<Map<String, dynamic>>>{};
    final groupMeta = <String, DateTime?>{};
    for (final tx in txs) {
      final d = _txDate(tx);
      final key = d == null ? 'نامشخص' : _jalaliShort(d);
      groups.putIfAbsent(key, () => <Map<String, dynamic>>[]).add(tx);
      groupMeta[key] = d;
    }

    final widgets = <Widget>[];
    var index = 0;
    for (final entry in groups.entries) {
      final d = groupMeta[entry.key];
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 8, top: 4),
          child: Row(
            children: [
              Icon(Icons.today_rounded, size: 14, color: c.textSecondary),
              const SizedBox(width: 6),
              Text(
                d == null ? entry.key : _jalaliLabel(d),
                style: TextStyle(color: c.textSecondary, fontSize: 12, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
              ),
              const SizedBox(width: 8),
              Expanded(child: Container(height: 1, color: c.cardBorder)),
            ],
          ),
        ),
      );
      for (final tx in entry.value) {
        widgets.add(
          _TxRow(c: c, tx: tx).animate().fadeIn(delay: (index * 60).ms).slideX(begin: 0.05, end: 0),
        );
        index++;
      }
      widgets.add(const SizedBox(height: 8));
    }
    return widgets;
  }
}

// ---------------------------------------------------------------------------
// balance card
// ---------------------------------------------------------------------------

class _BalanceCard extends StatefulWidget {
  final KaraColors c;
  final int balance;
  final int txCount;
  final int lastChargeAmount;
  final String lastChargeLabel;

  const _BalanceCard({
    required this.c,
    required this.balance,
    required this.txCount,
    required this.lastChargeAmount,
    required this.lastChargeLabel,
  });

  @override
  State<_BalanceCard> createState() => _BalanceCardState();
}

class _BalanceCardState extends State<_BalanceCard> with SingleTickerProviderStateMixin {
  late final AnimationController _shimmer;

  @override
  void initState() {
    super.initState();
    _shimmer = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200))..repeat();
  }

  @override
  void dispose() {
    _shimmer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: c.primaryGradient,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: c.primary.withValues(alpha: 0.3), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      child: Stack(
        clipBehavior: Clip.antiAlias,
        children: [
          Positioned(
            top: -60,
            left: -40,
            child: Container(
              width: 190,
              height: 190,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _shimmer,
                builder: (_, __) {
                  final t = _shimmer.value;
                  return Align(
                    alignment: Alignment(-2.2 + 4.4 * t, -0.4),
                    child: Transform.rotate(
                      angle: -0.32,
                      child: Container(
                        width: 110,
                        height: 420,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.white.withValues(alpha: 0.0),
                              Colors.white.withValues(alpha: 0.18),
                              Colors.white.withValues(alpha: 0.0),
                            ],
                            begin: Alignment.centerRight,
                            end: Alignment.centerLeft,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                    ),
                    child: const Icon(Icons.account_balance_wallet_rounded, color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('موجودی کیف پول', style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13, fontFamily: 'Estedad')),
                        const SizedBox(height: 2),
                        Text(
                          'قابل استفاده برای سرویس‌های کارا',
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.65), fontSize: 10.5, fontFamily: 'Estedad'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      _toman(widget.balance),
                      style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w900, fontFamily: 'Estedad'),
                    ),
                    const SizedBox(width: 6),
                    Text('تومان', style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 15, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _MiniStat(
                        icon: Icons.receipt_long_rounded,
                        label: 'تعداد تراکنش',
                        value: _fa(widget.txCount.toString()),
                      ),
                    ),
                    Container(width: 1, height: 30, color: Colors.white.withValues(alpha: 0.2)),
                    Expanded(
                      child: _MiniStat(
                        icon: Icons.bolt_rounded,
                        label: 'آخرین شارژ',
                        value: widget.lastChargeAmount > 0 ? '${_toman(widget.lastChargeAmount)} • ${widget.lastChargeLabel}' : '—',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _MiniStat({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 13, color: Colors.white.withValues(alpha: 0.7)),
            const SizedBox(width: 5),
            Flexible(
              child: Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 10.5, fontFamily: 'Estedad')),
            ),
          ],
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// withdraw button
// ---------------------------------------------------------------------------

class _WithdrawButton extends StatelessWidget {
  final KaraColors c;
  final VoidCallback onTap;

  const _WithdrawButton({required this.c, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: c.glass,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: c.cardBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: c.danger.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.arrow_upward_rounded, size: 19, color: c.danger),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('برداشت از کیف‌پول', style: TextStyle(color: c.textPrimary, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
                  const SizedBox(height: 2),
                  Text('درخواست واریز به کارت بانکی', style: TextStyle(color: c.textSecondary, fontSize: 10.5, fontFamily: 'Estedad')),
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

// ---------------------------------------------------------------------------
// quick actions
// ---------------------------------------------------------------------------

class _QuickActions extends StatelessWidget {
  final KaraColors c;
  final VoidCallback onCharge;
  final VoidCallback onHistory;
  final VoidCallback onReceipts;
  final VoidCallback onMyCard;

  const _QuickActions({
    required this.c,
    required this.onCharge,
    required this.onHistory,
    required this.onReceipts,
    required this.onMyCard,
  });

  @override
  Widget build(BuildContext context) {
    final items = <_QuickActionItem>[
      _QuickActionItem(icon: Icons.add_circle_rounded, label: 'شارژ کیف‌پول', color: c.primary, onTap: onCharge),
      _QuickActionItem(icon: Icons.history_rounded, label: 'تاریخچه', color: const Color(0xFF06B6D4), onTap: onHistory),
      _QuickActionItem(icon: Icons.receipt_rounded, label: 'رسیدها', color: const Color(0xFF10B981), onTap: onReceipts),
      _QuickActionItem(icon: Icons.credit_card_rounded, label: 'کارت من', color: const Color(0xFF8B5CF6), onTap: onMyCard),
    ];

    return Row(
      children: items.asMap().entries.map((e) {
        return Expanded(
          child: Padding(
            padding: EdgeInsetsDirectional.only(end: e.key == items.length - 1 ? 0 : 8),
            child: _QuickActionTile(c: c, item: e.value),
          ),
        );
      }).toList(),
    );
  }
}

class _QuickActionItem {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionItem({required this.icon, required this.label, required this.color, required this.onTap});
}

class _QuickActionTile extends StatelessWidget {
  final KaraColors c;
  final _QuickActionItem item;

  const _QuickActionTile({required this.c, required this.item});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: item.onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        decoration: BoxDecoration(
          color: c.glass,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: item.color.withValues(alpha: 0.28)),
        ),
        child: Column(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: item.color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(item.icon, size: 19, color: item.color),
            ),
            const SizedBox(height: 7),
            Text(
              item.label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: c.textPrimary, fontSize: 10, height: 1.25, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// gateway tile
// ---------------------------------------------------------------------------

class _GatewayTile extends StatelessWidget {
  final KaraColors c;
  final _Gateway gateway;
  final VoidCallback onTap;

  const _GatewayTile({required this.c, required this.gateway, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: c.glass,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: gateway.color.withValues(alpha: 0.3)),
          boxShadow: [BoxShadow(color: gateway.color.withValues(alpha: 0.12), blurRadius: 14, offset: const Offset(0, 4))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: gateway.color.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(gateway.icon, size: 20, color: gateway.color),
                ),
                Icon(Icons.arrow_back_rounded, size: 16, color: gateway.color.withValues(alpha: 0.7)),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              gateway.name,
              style: TextStyle(color: c.textPrimary, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
            ),
            const SizedBox(height: 2),
            Text(
              gateway.caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: c.textSecondary, fontSize: 10.5, fontFamily: 'Estedad'),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// filter chips
// ---------------------------------------------------------------------------

class _FilterChips extends StatelessWidget {
  final KaraColors c;
  final String selected;
  final ValueChanged<String> onSelect;

  const _FilterChips({required this.c, required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    const filters = [
      ('all', 'همه'),
      ('charge', 'شارژ'),
      ('purchase', 'خرید'),
      ('payment', 'پرداخت'),
      ('withdraw', 'برداشت'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: filters.map((f) {
          final isSelected = selected == f.$1;
          return GestureDetector(
            onTap: () => onSelect(f.$1),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              margin: const EdgeInsetsDirectional.only(end: 8),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                gradient: isSelected ? c.primaryGradient : null,
                color: isSelected ? null : c.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: isSelected ? Colors.transparent : c.cardBorder),
              ),
              child: Text(
                f.$2,
                style: TextStyle(
                  color: isSelected ? Colors.white : c.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Estedad',
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// transaction row
// ---------------------------------------------------------------------------

class _TxRow extends StatelessWidget {
  final KaraColors c;
  final Map<String, dynamic> tx;

  const _TxRow({required this.c, required this.tx});

  @override
  Widget build(BuildContext context) {
    final amount = (tx['amount'] as num?)?.round() ?? 0;
    final isPositive = amount > 0;
    final status = _txStatus(tx, c);
    final bucket = _txBucket(tx);
    final title = (tx['title'] ?? tx['description'] ?? tx['name'] ?? '').toString();
    final date = _txDate(tx);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.cardBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: (isPositive ? c.success : c.danger).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              isPositive ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
              color: isPositive ? c.success : c.danger,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.isEmpty ? _txBucketLabel(bucket) : title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: c.textPrimary, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    Text(
                      date == null ? '—' : _jalaliShort(date),
                      style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Estedad'),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: status.color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        status.label,
                        style: TextStyle(color: status.color, fontSize: 9.5, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${isPositive ? '+' : '-'}${_toman(amount.abs())}',
                style: TextStyle(
                  color: isPositive ? c.success : c.danger,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w900,
                  fontFamily: 'Estedad',
                ),
              ),
              const SizedBox(height: 2),
              Text('تومان', style: TextStyle(color: c.textSecondary, fontSize: 10, fontFamily: 'Estedad')),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// deposit sheet
// ---------------------------------------------------------------------------

class _DepositSheet extends StatefulWidget {
  final String initialMethod;

  const _DepositSheet({required this.initialMethod});

  @override
  State<_DepositSheet> createState() => _DepositSheetState();
}

class _DepositSheetState extends State<_DepositSheet> {
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _payerCardCtrl = TextEditingController();

  late String _method = widget.initialMethod;
  bool _busy = false;
  String? _error;

  // card-to-card
  File? _receipt;

  // crypto
  String? _cryptoAddress;
  double? _cryptoAmount;
  String? _cryptoNetwork;
  int? _expiryMinutes;
  int _secondsLeft = 0;
  Timer? _expiryTimer;
  bool _cryptoDemo = false;

  static const List<({String label, int amount})> _quickAmounts = [
    (label: '۱۰۰ هزار', amount: 100000),
    (label: '۵۰۰ هزار', amount: 500000),
    (label: '۱ میلیون', amount: 1000000),
    (label: '۵ میلیون', amount: 5000000),
  ];

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    _payerCardCtrl.dispose();
    _expiryTimer?.cancel();
    super.dispose();
  }

  int? get _amount => _parseAmount(_amountCtrl.text);

  _Gateway get _gateway => _gatewayById(_method);

  void _snack(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontFamily: 'Estedad')),
        backgroundColor: error ? const Color(0xFFEF4444) : KaraBrand.primary,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _selectMethod(String id) {
    setState(() {
      _method = id;
      _error = null;
      if (id != 'crypto') {
        _expiryTimer?.cancel();
        _expiryTimer = null;
        _cryptoAddress = null;
        _cryptoAmount = null;
        _cryptoNetwork = null;
        _expiryMinutes = null;
        _secondsLeft = 0;
        _cryptoDemo = false;
      }
    });
  }

  void _setQuickAmount(int amount) {
    _amountCtrl.text = amount.toString();
    setState(() => _error = null);
  }

  Future<void> _copy(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    _snack('$label کپی شد');
  }

  // ------------------------------------------------------------ online gates

  Future<void> _payOnline() async {
    final amount = _amount;
    if (amount == null) {
      setState(() => _error = 'مبلغ شارژ را به درستی وارد کنید.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final app = context.read<AppProvider>();
      final res = await app.api.createPaymentIntent(_method, amount);
      final url = (res['redirect_url'] ?? res['payment_url'] ?? res['url'] ?? res['link'])?.toString();
      if (url == null || url.trim().isEmpty) {
        if (!mounted) return;
        setState(() {
          _busy = false;
          _error = 'لینک پرداخت از سرور دریافت نشد. لطفاً دوباره تلاش کنید.';
        });
        return;
      }
      final launched = await launchUrl(Uri.parse(url.trim()), mode: LaunchMode.externalApplication);
      if (!mounted) return;
      setState(() => _busy = false);
      if (launched) {
        _snack('به درگاه پرداخت هدایت شدید.');
      } else {
        _snack('باز کردن لینک پرداخت ممکن نشد.', error: true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'خطا در اتصال به درگاه پرداخت. اتصال اینترنت را بررسی کنید.';
      });
    }
  }

  // ------------------------------------------------------------ crypto

  Future<void> _createCrypto() async {
    final amount = _amount;
    if (amount == null) {
      setState(() => _error = 'مبلغ شارژ را به درستی وارد کنید.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final app = context.read<AppProvider>();
      final res = await app.api.createCryptoPayment(amount, 'BTC');
      final address = (res['pay_address'] ?? res['address'] ?? res['crypto_address'])?.toString();
      if (!mounted) return;
      if (address == null || address.trim().isEmpty) {
        _applyCrypto(
          address: _demoCryptoAddress,
          amount: amount.toDouble() / 1000000,
          network: 'Bitcoin (BTC)',
          expiryMinutes: 30,
          demo: true,
        );
        setState(() => _busy = false);
        _snack('آدرس نمایشی است؛ اتصال به سرور برقرار نشد.', error: true);
        return;
      }
      final cryptoAmount = (res['pay_amount'] ?? res['crypto_amount']) is num
          ? (res['pay_amount'] ?? res['crypto_amount']).toDouble()
          : amount.toDouble() / 1000000;
      final network = (res['network'] ?? res['currency'] ?? 'BTC').toString();
      final expiry = (res['expiry_minutes'] ?? res['expires_in_minutes']) is num
          ? (res['expiry_minutes'] ?? res['expires_in_minutes']).toInt()
          : null;
      _applyCrypto(
        address: address.trim(),
        amount: cryptoAmount,
        network: network,
        expiryMinutes: expiry,
        demo: false,
      );
      setState(() => _busy = false);
    } catch (e) {
      if (!mounted) return;
      _applyCrypto(
        address: _demoCryptoAddress,
        amount: amount.toDouble() / 1000000,
        network: 'Bitcoin (BTC)',
        expiryMinutes: 30,
        demo: true,
      );
      setState(() => _busy = false);
      _snack('آدرس نمایشی است؛ اتصال به سرور برقرار نشد.', error: true);
    }
  }

  void _applyCrypto({
    required String address,
    required double amount,
    required String network,
    int? expiryMinutes,
    bool demo = false,
  }) {
    _expiryTimer?.cancel();
    setState(() {
      _cryptoAddress = address;
      _cryptoAmount = amount;
      _cryptoNetwork = network;
      _expiryMinutes = expiryMinutes;
      _cryptoDemo = demo;
      if (expiryMinutes != null && expiryMinutes > 0) {
        _secondsLeft = expiryMinutes * 60;
        _expiryTimer = Timer.periodic(const Duration(seconds: 1), (t) {
          if (!mounted) {
            t.cancel();
            return;
          }
          if (_secondsLeft <= 1) {
            t.cancel();
            setState(() => _secondsLeft = 0);
          } else {
            setState(() => _secondsLeft -= 1);
          }
        });
      } else {
        _secondsLeft = 0;
      }
    });
  }

  // ------------------------------------------------------------ card to card

  Future<void> _pickReceipt() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 80, maxWidth: 1600);
      if (picked == null) return;
      if (!mounted) return;
      setState(() {
        _receipt = File(picked.path);
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'دسترسی به گالری امکان‌پذیر نشد.');
    }
  }

  Future<void> _submitReceipt() async {
    final amount = _amount;
    if (amount == null) {
      setState(() => _error = 'مبلغ شارژ را به درستی وارد کنید.');
      return;
    }
    final file = _receipt;
    if (file == null) {
      setState(() => _error = 'ابتدا تصویر رسید را انتخاب کنید.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final app = context.read<AppProvider>();
      final note = _noteCtrl.text.trim();
      final payerCard = _payerCardCtrl.text.trim();
      final res = await app.api.submitCardReceipt(
        amount: amount,
        receiptPath: file.path,
        note: note.isEmpty ? 'شارژ کارت به کارت' : note,
        cardNumber: payerCard.isEmpty ? null : payerCard,
      );
      if (!mounted) return;
      final ok = res['success'] != false &&
          (res['status'] ?? '').toString().toLowerCase() != 'failed' &&
          (res['status'] ?? '').toString().toLowerCase() != 'rejected';
      setState(() => _busy = false);
      if (ok) {
        _snack('رسید شما ثبت شد و پس از تایید، به حساب شما اضافه می‌شود.');
        Navigator.of(context).pop();
      } else {
        setState(() => _error = 'ثبت رسید ناموفق بود. لطفاً دوباره تلاش کنید.');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'ارسال رسید ناموفق بود. اتصال اینترنت را بررسی کنید.';
      });
    }
  }

  // ------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final gateway = _gateway;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('شارژ کیف‌پول', style: TextStyle(color: c.textPrimary, fontSize: 17, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Icon(Icons.close_rounded, color: c.textSecondary, size: 22),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // amount
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: c.cardBorder),
                ),
                child: Row(
                  children: [
                    Icon(Icons.payments_rounded, color: c.primary, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _amountCtrl,
                        keyboardType: TextInputType.number,
                        style: TextStyle(color: c.textPrimary, fontSize: 16, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                        onChanged: (_) => setState(() => _error = null),
                        decoration: InputDecoration(
                          hintText: 'مبلغ شارژ',
                          hintStyle: TextStyle(color: c.textSecondary, fontSize: 14, fontFamily: 'Estedad'),
                          border: InputBorder.none,
                          isDense: true,
                          suffixText: 'تومان',
                          suffixStyle: TextStyle(color: c.textSecondary, fontSize: 13, fontFamily: 'Estedad'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _quickAmounts.map((q) {
                  final active = _amount == q.amount;
                  return GestureDetector(
                    onTap: () => _setQuickAmount(q.amount),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        gradient: active ? c.primaryGradient : null,
                        color: active ? null : c.glass,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: active ? Colors.transparent : c.cardBorder),
                      ),
                      child: Text(
                        '${q.label} تومان',
                        style: TextStyle(
                          color: active ? Colors.white : c.textSecondary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Estedad',
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),

              // methods
              Text('روش پرداخت', style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Estedad')),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _gateways.map((g) {
                  final active = _method == g.id;
                  return GestureDetector(
                    onTap: () => _selectMethod(g.id),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        gradient: active
                            ? LinearGradient(colors: [g.color, g.color.withValues(alpha: 0.72)])
                            : null,
                        color: active ? null : c.glass,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: active ? Colors.transparent : c.cardBorder),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(g.icon, size: 16, color: active ? Colors.white : g.color),
                          const SizedBox(width: 6),
                          Text(
                            g.name,
                            style: TextStyle(
                              color: active ? Colors.white : c.textSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'Estedad',
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 18),

              if (_method == 'zarinpal' || _method == 'cubipal') _buildOnline(c, gateway),
              if (_method == 'card') _buildCard(c),
              if (_method == 'crypto') _buildCrypto(c),

              if (_error != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.danger.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.danger.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline_rounded, color: c.danger, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _error!,
                          style: TextStyle(color: c.danger, fontSize: 12, fontFamily: 'Estedad'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 18),
              GestureDetector(
                onTap: _busy || _ctaDisabled
                    ? null
                    : () {
                        switch (_method) {
                          case 'card':
                            _submitReceipt();
                            break;
                          case 'crypto':
                            if (_cryptoAddress == null) {
                              _createCrypto();
                            } else {
                              _snack('آدرس کیف پول را کپی کنید و پرداخت را انجام دهید.');
                            }
                            break;
                          default:
                            _payOnline();
                        }
                      },
                child: Opacity(
                  opacity: _ctaDisabled && !_busy ? 0.55 : 1,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [gateway.color, gateway.color.withValues(alpha: 0.78)],
                      ),
                      borderRadius: BorderRadius.circular(15),
                      boxShadow: [BoxShadow(color: gateway.color.withValues(alpha: 0.3), blurRadius: 16, offset: const Offset(0, 6))],
                    ),
                    child: Center(
                      child: _busy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.4),
                            )
                          : Text(
                              _ctaLabel,
                              style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String get _ctaLabel {
    switch (_method) {
      case 'card':
        return _receipt == null ? 'ابتدا تصویر رسید را انتخاب کنید' : 'ثبت رسید';
      case 'crypto':
        return _cryptoAddress == null ? 'ساخت آدرس پرداخت' : 'آدرس آماده است';
      default:
        return 'پرداخت و شارژ';
    }
  }

  /// The primary CTA stays disabled until the card receipt image is picked.
  bool get _ctaDisabled => _method == 'card' && _receipt == null;

  Widget _buildOnline(KaraColors c, _Gateway gateway) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: gateway.color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: gateway.color.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(gateway.icon, color: gateway.color, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  gateway.name,
                  style: TextStyle(color: c.textPrimary, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                ),
                const SizedBox(height: 3),
                Text(
                  'پس از پرداخت، به درگاه ${gateway.name} هدایت می‌شوید.',
                  style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Estedad'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard(KaraColors c) {
    final amount = _amount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: c.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('شماره کارت مقصد', style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Estedad')),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _fa(_destinationCard),
                      style: TextStyle(color: c.textPrimary, fontSize: 15, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => _copy(_destinationCard, 'شماره کارت'),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: c.glass,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: c.cardBorder),
                      ),
                      child: Icon(Icons.copy_rounded, size: 16, color: c.primary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(_destinationBank, style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Estedad')),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('مبلغ قابل واریز', style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Estedad')),
                  Text(
                    amount == null ? '—' : '${_toman(amount)} تومان',
                    style: TextStyle(color: c.success, fontSize: 13.5, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: c.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('شماره کارت پرداخت‌کننده (اختیاری)', style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Estedad')),
              const SizedBox(height: 8),
              TextField(
                controller: _payerCardCtrl,
                keyboardType: TextInputType.number,
                style: TextStyle(color: c.textPrimary, fontSize: 13, fontFamily: 'Estedad'),
                decoration: InputDecoration(
                  hintText: '6037-....-....-....',
                  hintStyle: TextStyle(color: c.textSecondary, fontSize: 13, fontFamily: 'Estedad'),
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              Text('یادداشت / شماره پیگیری (اختیاری)', style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Estedad')),
              const SizedBox(height: 8),
              TextField(
                controller: _noteCtrl,
                style: TextStyle(color: c.textPrimary, fontSize: 13, fontFamily: 'Estedad'),
                decoration: InputDecoration(
                  hintText: 'مثلاً ۱۲۳۴۵۶',
                  hintStyle: TextStyle(color: c.textSecondary, fontSize: 13, fontFamily: 'Estedad'),
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text('تصویر رسید', style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Estedad')),
        const SizedBox(height: 8),
        if (_receipt == null)
          GestureDetector(
            onTap: _pickReceipt,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 20),
              decoration: BoxDecoration(
                color: c.glass,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: c.cardBorder),
              ),
              child: Column(
                children: [
                  Icon(Icons.cloud_upload_rounded, size: 28, color: c.primary),
                  const SizedBox(height: 8),
                  Text('آپلود تصویر رسید', style: TextStyle(color: c.textPrimary, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
                  const SizedBox(height: 3),
                  Text('تصویر از گالری انتخاب می‌شود', style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Estedad')),
                ],
              ),
            ),
          )
        else
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.cardBorder),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.file(
                    _receipt!,
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      width: 64,
                      height: 64,
                      color: c.glass,
                      child: Icon(Icons.image_not_supported_rounded, color: c.textSecondary),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('رسید انتخاب شد', style: TextStyle(color: c.textPrimary, fontSize: 12.5, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
                      const SizedBox(height: 3),
                      Text('تصویر با فرمت اصلی ارسال می‌شود', style: TextStyle(color: c.textSecondary, fontSize: 10.5, fontFamily: 'Estedad')),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: () => setState(() => _receipt = null),
                  child: Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: c.danger.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.delete_outline_rounded, size: 18, color: c.danger),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildCrypto(KaraColors c) {
    final address = _cryptoAddress;
    if (address == null) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFF59E0B).withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            const Icon(Icons.currency_bitcoin_rounded, color: Color(0xFFF59E0B), size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'پس از ساخت آدرس، مبلغ دقیق و شبکه پرداخت نمایش داده می‌شود.',
                style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Estedad'),
              ),
            ),
          ],
        ),
      );
    }

    final mm = (_secondsLeft ~/ 60).toString().padLeft(2, '0');
    final ss = (_secondsLeft % 60).toString().padLeft(2, '0');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: c.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('آدرس کیف پول', style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Estedad')),
                  if (_expiryMinutes != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: (_secondsLeft > 0 ? c.warning : c.danger).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _secondsLeft > 0 ? 'انقضا: $mm:$ss' : 'منقضی شده',
                        style: TextStyle(
                          color: _secondsLeft > 0 ? c.warning : c.danger,
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Estedad',
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                address,
                style: TextStyle(color: c.textPrimary, fontSize: 12.5, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _CryptoField(
                      c: c,
                      label: 'مبلغ پرداخت',
                      value: '${_cryptoAmount?.toStringAsFixed(6) ?? '-'} ${_cryptoNetwork ?? 'BTC'}',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _CryptoField(
                      c: c,
                      label: 'شبکه',
                      value: _cryptoNetwork ?? 'BTC',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: () => _copy(address, 'آدرس کیف پول'),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.35)),
                  ),
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.copy_rounded, size: 16, color: Color(0xFFF59E0B)),
                        const SizedBox(width: 6),
                        Text(
                          'کپی آدرس',
                          style: TextStyle(color: c.textPrimary, fontSize: 12.5, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (_cryptoDemo) ...[
                const SizedBox(height: 10),
                Text(
                  'این آدرس نمایشی است؛ در صورت برقراری اتصال سرور، آدرس واقعی نمایش داده می‌شود.',
                  style: TextStyle(color: c.warning, fontSize: 11, fontFamily: 'Estedad'),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _CryptoField extends StatelessWidget {
  final KaraColors c;
  final String label;
  final String value;

  const _CryptoField({required this.c, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: c.glass,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: c.textSecondary, fontSize: 10, fontFamily: 'Estedad')),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(color: c.textPrimary, fontSize: 12, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// withdraw sheet
// ---------------------------------------------------------------------------

class _WithdrawSheet extends StatefulWidget {
  const _WithdrawSheet();

  @override
  State<_WithdrawSheet> createState() => _WithdrawSheetState();
}

class _WithdrawSheetState extends State<_WithdrawSheet> {
  final _amountCtrl = TextEditingController();
  final _cardCtrl = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _success;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _cardCtrl.dispose();
    super.dispose();
  }

  int? get _amount => _parseAmount(_amountCtrl.text);

  Future<void> _submit() async {
    final amount = _amount;
    if (amount == null) {
      setState(() => _error = 'مبلغ برداشت را به درستی وارد کنید.');
      return;
    }
    final card = _cardCtrl.text.trim();
    if (card.replaceAll('-', '').length < 12) {
      setState(() => _error = 'شماره کارت مقصد را کامل وارد کنید.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final app = context.read<AppProvider>();
      final res = await app.api.chargeWallet('withdraw', amount);
      if (!mounted) return;
      final status = (res['status'] ?? '').toString().toLowerCase();
      final failed = res['success'] == false ||
          status == 'failed' ||
          status == 'rejected' ||
          status == 'error';
      setState(() => _busy = false);
      if (!failed) {
        setState(() => _success = 'درخواست برداشت ثبت شد و پس از تایید به کارت شما واریز می‌شود.');
      } else {
        setState(() => _error = (res['message'] ?? 'ثبت درخواست برداشت ناموفق بود.').toString());
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'ثبت درخواست برداشت ناموفق بود. اتصال اینترنت را بررسی کنید.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('درخواست برداشت', style: TextStyle(color: c.textPrimary, fontSize: 17, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Icon(Icons.close_rounded, color: c.textSecondary, size: 22),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'مبلغ درخواستی پس از بررسی، به کارت بانکی شما واریز می‌شود.',
                style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Estedad'),
              ),
              const SizedBox(height: 18),
              _WithdrawField(
                c: c,
                label: 'مبلغ برداشت (تومان)',
                hint: 'مثلاً 250,000',
                controller: _amountCtrl,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() => _error = null),
              ),
              const SizedBox(height: 12),
              _WithdrawField(
                c: c,
                label: 'شماره کارت مقصد',
                hint: '6037-....-....-....',
                controller: _cardCtrl,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() => _error = null),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: c.warning.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: c.warning.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline_rounded, color: c.warning, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'زمان بررسی و واریز: ۲۴ تا ۷۲ ساعت کاری.',
                        style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Estedad'),
                      ),
                    ),
                  ],
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: c.danger, fontSize: 12, fontFamily: 'Estedad'),
                ),
              ],
              if (_success != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.success.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.success.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.check_circle_outline_rounded, color: c.success, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _success!,
                          style: TextStyle(color: c.success, fontSize: 12, fontFamily: 'Estedad'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 18),
              GestureDetector(
                onTap: _busy ? null : _submit,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  decoration: BoxDecoration(
                    gradient: c.primaryGradient,
                    borderRadius: BorderRadius.circular(15),
                    boxShadow: [BoxShadow(color: c.primary.withValues(alpha: 0.3), blurRadius: 16, offset: const Offset(0, 6))],
                  ),
                  child: Center(
                    child: _busy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.4),
                          )
                        : const Text(
                            'ثبت درخواست برداشت',
                            style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WithdrawField extends StatelessWidget {
  final KaraColors c;
  final String label;
  final String hint;
  final TextEditingController controller;
  final TextInputType keyboardType;
  final ValueChanged<String> onChanged;

  const _WithdrawField({
    required this.c,
    required this.label,
    required this.hint,
    required this.controller,
    required this.keyboardType,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Estedad')),
          const SizedBox(height: 6),
          TextField(
            controller: controller,
            keyboardType: keyboardType,
            onChanged: onChanged,
            style: TextStyle(color: c.textPrimary, fontSize: 14, fontFamily: 'Estedad'),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(color: c.textSecondary, fontSize: 14, fontFamily: 'Estedad'),
              border: InputBorder.none,
              isDense: true,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// receipts sheet
// ---------------------------------------------------------------------------

class _ReceiptsSheet extends StatelessWidget {
  final List<Map<String, dynamic>> transactions;

  const _ReceiptsSheet({required this.transactions});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final receipts = transactions
        .where((tx) {
          final bucket = _txBucket(tx);
          final raw = (tx['type'] ?? tx['gateway'] ?? tx['method'] ?? '').toString().toLowerCase();
          return bucket == 'payment' || raw.contains('card') || raw.contains('receipt');
        })
        .toList();

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('رسیدها', style: TextStyle(color: c.textPrimary, fontSize: 17, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Icon(Icons.close_rounded, color: c.textSecondary, size: 22),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (receipts.isEmpty)
                Column(
                  children: [
                    Icon(Icons.receipt_long_rounded, size: 44, color: c.textSecondary.withValues(alpha: 0.6)),
                    const SizedBox(height: 10),
                    Text('هنوز رسیدی ثبت نشده است', style: TextStyle(color: c.textPrimary, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
                    const SizedBox(height: 5),
                    Text(
                      'پس از شارژ کارت به کارت، رسید اینجا نمایش داده می‌شود.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Estedad'),
                    ),
                  ],
                )
              else
                ...receipts.map((tx) {
                  final status = _txStatus(tx, c);
                  final amount = (tx['amount'] as num?)?.round() ?? 0;
                  final d = _txDate(tx);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.cardBorder),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: status.color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(Icons.receipt_rounded, size: 18, color: status.color),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (tx['title'] ?? 'رسید شارژ').toString(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: c.textPrimary, fontSize: 12.5, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                d == null ? '—' : _jalaliShort(d),
                                style: TextStyle(color: c.textSecondary, fontSize: 10.5, fontFamily: 'Estedad'),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              _toman(amount),
                              style: TextStyle(color: c.textPrimary, fontSize: 12.5, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              status.label,
                              style: TextStyle(color: status.color, fontSize: 10, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// my card sheet
// ---------------------------------------------------------------------------

class _MyCardSheet extends StatelessWidget {
  final String holder;

  const _MyCardSheet({required this.holder});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('کارت من', style: TextStyle(color: c.textPrimary, fontSize: 17, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Icon(Icons.close_rounded, color: c.textSecondary, size: 22),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF1F2937), Color(0xFF374151)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 20, offset: const Offset(0, 8))],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('KARA', style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 16, fontWeight: FontWeight.w900, fontFamily: 'Estedad', letterSpacing: 2)),
                        Icon(Icons.contactless_rounded, color: Colors.white.withValues(alpha: 0.85), size: 24),
                      ],
                    ),
                    const SizedBox(height: 26),
                    Text(
                      _fa('6037-••••-••••-1234'),
                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold, fontFamily: 'Estedad', letterSpacing: 1.5),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('صاحب کارت', style: TextStyle(color: Colors.white.withValues(alpha: 0.55), fontSize: 9.5, fontFamily: 'Estedad')),
                            const SizedBox(height: 3),
                            Text(holder, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text('کارا', style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 10.5, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: c.glass,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: c.cardBorder),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline_rounded, size: 17, color: c.textSecondary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'این کارت برای پرداخت‌های درون‌برنامه‌ای استفاده می‌شود و رمز دوم آن در اپ قابل مشاهده نیست.',
                        style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Estedad'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
