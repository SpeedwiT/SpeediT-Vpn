import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../services/api/kara_api_client.dart';
import '../../theme/kara/kara_colors.dart';
import '../../widgets/kara_kit.dart';

/// اعلان‌های اپ — the in-app feed the bot writes to.
///
/// Every event the operator produces in Telegram (payment confirmed, ticket
/// answered, ad approved, subscription expiring) lands here as a notification,
/// so the user sees the same history in the app as in the chat.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> with WidgetsBindingObserver {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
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
      _load(silent: true);
    } else if (state == AppLifecycleState.paused) {
      _poll?.cancel();
    }
  }

  /// Poll so a notification created by the bot/operator shows up without a
  /// manual refresh — the same "instant" feel as the ticket thread.
  void _startPolling() {
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 8), (_) {
      if (mounted && !_loading) _load(silent: true);
    });
  }

  Future<void> _load({bool silent = false}) async {
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'برای دیدن اعلان‌ها ابتدا وارد حساب خود شوید.';
        });
      }
      return;
    }
    try {
      final items = await app.api.getNotifications();
      if (!mounted) return;
      setState(() {
        _items = items;
        _error = null;
        _loading = false;
      });
    } on KaraApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = silent ? _error : e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = silent ? _error : 'دریافت اعلان‌ها ممکن نشد.';
        _loading = false;
      });
    }
  }

  /// Mark a notification as read on the server, then reflect it locally.
  Future<void> _markRead(Map<String, dynamic> item) async {
    if (item['read'] == true) return;
    final id = item['id'];
    if (id is! int) return;
    final app = context.read<AppProvider>();
    setState(() {
      item['read'] = true;
    });
    try {
      await app.api.markNotificationRead(id);
    } catch (_) {
      // The unread badge is cosmetic — a failed write is not worth an error dialog.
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
        title: const Text('اعلان‌ها', style: TextStyle(fontFamily: 'Estedad', fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'به‌روزرسانی',
            onPressed: _load,
            icon: Icon(Icons.refresh_rounded, color: c.primary),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: c.primary))
          : _error != null && _items.isEmpty
              ? ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    KaraErrorBanner(message: _error!, onRetry: _load),
                    const SizedBox(height: 16),
                    KaraEmpty(
                      icon: Icons.notifications_none_rounded,
                      title: 'اعلانی وجود ندارد',
                      message: 'پس از ورود به حساب، اعلان‌های شما اینجا نمایش داده می‌شود.',
                      action: KaraGhostButton(label: 'تلاش دوباره', icon: Icons.refresh_rounded, onPressed: _load),
                    ),
                  ],
                )
              : _items.isEmpty
                  ? const KaraEmpty(
                      icon: Icons.notifications_active_outlined,
                      title: 'اعلانی وجود ندارد',
                      message: 'اعلان‌های مربوط به پرداخت، تیکت و آگهی‌های شما در این بخش قرار می‌گیرد.',
                    )
                  : RefreshIndicator(
                      color: c.primary,
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: _items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, i) => _NotificationTile(
                          item: _items[i],
                          index: i,
                          onRead: _markRead,
                        ),
                      ),
                    ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final Map<String, dynamic> item;
  final int index;
  final ValueChanged<Map<String, dynamic>> onRead;
  const _NotificationTile({required this.item, required this.index, required this.onRead});

  static const _icons = <String, IconData>{
    'payment': Icons.payments_rounded,
    'payment_ok': Icons.check_circle_rounded,
    'payment_fail': Icons.error_rounded,
    'purchase': Icons.shopping_bag_rounded,
    'renewal': Icons.autorenew_rounded,
    'topup': Icons.account_balance_wallet_rounded,
    'ticket': Icons.support_agent_rounded,
    'ticket_new': Icons.mark_email_unread_rounded,
    'ad': Icons.storefront_rounded,
    'ad_new': Icons.campaign_rounded,
    'stay': Icons.hotel_rounded,
    'vpn': Icons.shield_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final event = '${item['event'] ?? ''}';
    final unread = item['read'] != true;
    final icon = _icons[event] ?? Icons.notifications_rounded;
    final color = event.contains('fail') ? c.danger : (event.startsWith('payment') || event.contains('ok') ? c.success : c.primary);

    return KaraCard(
      padding: const EdgeInsets.all(14),
      borderColor: unread ? c.primary.withValues(alpha: 0.45) : null,
      onTap: unread ? () => onRead(item) : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: color, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${item['title'] ?? 'اعلان'}',
                        style: TextStyle(
                          fontFamily: 'Estedad',
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                    if (unread)
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(color: c.primary, shape: BoxShape.circle),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${item['body'] ?? ''}'.trim(),
                  style: TextStyle(fontFamily: 'Estedad', fontSize: 12.5, height: 1.7, color: c.textSecondary),
                ),
                if ('${item['created_jalali'] ?? ''}'.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    '${item['created_jalali']}',
                    style: TextStyle(fontFamily: 'Estedad', fontSize: 11, color: c.textSecondary.withValues(alpha: 0.75)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    )
        .animate()
        .fadeIn(duration: 320.ms, delay: (40 * index).ms)
        .slideY(begin: 0.06, end: 0, duration: 320.ms, curve: Curves.easeOutCubic);
  }
}
