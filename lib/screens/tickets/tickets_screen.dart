import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../widgets/kara_kit.dart';

/// سیستم تیکت پشتیبانی — the same tickets the Telegram bot's operator sees.
///
/// A ticket is created here, answered by the operator (in Telegram or in the
/// app's admin panel), and the answer appears in this thread. The list polls
/// every few seconds while the screen is open, so a reply shows up without the
/// user having to pull to refresh.
class TicketsScreen extends StatefulWidget {
  const TicketsScreen({super.key});

  @override
  State<TicketsScreen> createState() => _TicketsScreenState();
}

class _TicketsScreenState extends State<TicketsScreen> with WidgetsBindingObserver {
  List<Map<String, dynamic>> _tickets = [];
  Map<String, int> _counts = {};
  bool _loading = true;
  String? _error;
  String _filter = 'all';
  Timer? _poll;

  static const _filters = <String, String>{
    'all': 'همه',
    'open': 'باز',
    'answered': 'پاسخ‌داده',
    'closed': 'بسته',
  };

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

  /// A light poll so a new reply arrives "instantly", the way the bot does it.
  void _startPolling() {
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted && !_loading) _load(silent: true);
    });
  }

  Future<void> _load({bool silent = false}) async {
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn) {
      if (mounted) setState(() { _loading = false; _error = 'برای دیدن تیکت‌ها ابتدا وارد حساب خود شوید.'; });
      return;
    }
    try {
      final data = await app.api.getTickets(status: _filter == 'all' ? null : _filter);
      if (!mounted) return;
      setState(() {
        _tickets = _list(data['items']);
        final raw = data['counts'];
        _counts = raw is Map
            ? raw.map((k, v) => MapEntry('$k', v is int ? v : int.tryParse('$v') ?? 0))
            : <String, int>{};
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = silent ? _error : 'دریافت تیکت‌ها ممکن نشد.';
        _loading = false;
      });
    }
  }

  Future<void> _openCreate() async {
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _NewTicketSheet(),
    );
    if (created == true) _load();
  }

  void _openTicket(Map<String, dynamic> ticket) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => _TicketThread(ticket: ticket, onChanged: () => _load(silent: true))),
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
        centerTitle: true,
        title: const Text('تیکت‌های پشتیبانی', style: TextStyle(fontFamily: 'Estedad', fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'به‌روزرسانی',
            onPressed: () => _load(),
            icon: Icon(Icons.refresh_rounded, color: c.primary),
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreate,
        backgroundColor: c.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('تیکت جدید', style: TextStyle(fontFamily: 'Estedad', fontWeight: FontWeight.bold)),
      ).animate().scaleXY(begin: 0.85, end: 1, duration: 380.ms, curve: Curves.easeOutBack),
      body: Column(
        children: [
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              children: _filters.entries.map((e) {
                final count = e.key == 'all' ? null : _counts[e.key];
                return Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: KaraFilterTab(
                    label: e.value,
                    selected: _filter == e.key,
                    count: count,
                    onTap: () {
                      setState(() => _filter = e.key);
                      _load();
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: _loading
                ? Center(child: CircularProgressIndicator(color: c.primary))
                : _error != null && _tickets.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          KaraErrorBanner(message: _error!, onRetry: _load),
                          const SizedBox(height: 16),
                          KaraEmpty(
                            icon: Icons.support_agent_rounded,
                            title: 'تیکتی در دسترس نیست',
                            message: 'پس از ورود به حساب، می‌توانید درخواست خود را ثبت کنید.',
                            action: KaraGhostButton(label: 'تلاش دوباره', icon: Icons.refresh_rounded, onPressed: _load),
                          ),
                        ],
                      )
                    : _tickets.isEmpty
                        ? KaraEmpty(
                            icon: Icons.inbox_rounded,
                            title: 'هنوز تیکتی ثبت نکرده‌اید',
                            message: 'سوال یا مشکل خود را بنویسید؛ کارشناسان پشتیبانی در کوتاه‌ترین زمان پاسخ می‌دهند.',
                            action: KaraPrimaryButton(
                              label: 'ثبت تیکت جدید',
                              icon: Icons.add_rounded,
                              onPressed: _openCreate,
                              expand: false,
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: _load,
                            color: c.primary,
                            backgroundColor: c.card,
                            child: ListView.builder(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                              itemCount: _tickets.length,
                              itemBuilder: (context, i) => Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _TicketCard(
                                  ticket: _tickets[i],
                                  onTap: () => _openTicket(_tickets[i]),
                                )
                                    .animate(delay: (i * 55).ms)
                                    .fadeIn(duration: 360.ms)
                                    .slideY(begin: 0.08, end: 0, curve: Curves.easeOutCubic),
                              ),
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}

/// One row in the ticket list.
class _TicketCard extends StatelessWidget {
  final Map<String, dynamic> ticket;
  final VoidCallback onTap;
  const _TicketCard({required this.ticket, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final status = '${ticket['status'] ?? 'open'}';
    final priority = '${ticket['priority'] ?? 'medium'}';
    final unread = ticket['unread'] == true;
    final statusColor = _statusColor(status, c);
    final priorityColor = _priorityColor(priority, c);

    return KaraCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      borderColor: unread ? c.primary.withValues(alpha: 0.45) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '${ticket['code'] ?? ''}',
                style: TextStyle(
                  color: c.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Estedad',
                ),
              ),
              const SizedBox(width: 8),
              KaraChip(label: _statusLabel(status), color: statusColor, filled: true),
              const Spacer(),
              if (unread)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: c.primary,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'جدید',
                    style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${ticket['subject'] ?? ''}',
            style: TextStyle(
              color: c.textPrimary,
              fontSize: 14.5,
              fontWeight: FontWeight.bold,
              fontFamily: 'Estedad',
            ),
          ),
          if ('${ticket['last_message'] ?? ''}'.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              '${ticket['last_message'] ?? ''}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: c.textSecondary, fontSize: 12.5, height: 1.6, fontFamily: 'Estedad'),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Icons.priority_high_rounded, size: 14, color: priorityColor),
              const SizedBox(width: 3),
              Text(
                _priorityLabel(priority),
                style: TextStyle(color: priorityColor, fontSize: 11.5, fontWeight: FontWeight.w600, fontFamily: 'Estedad'),
              ),
              const Spacer(),
              Icon(Icons.schedule_rounded, size: 13, color: c.textSecondary),
              const SizedBox(width: 4),
              Text(
                '${ticket['created_jalali'] ?? ''}',
                style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Estedad'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The conversation thread of one ticket.
class _TicketThread extends StatefulWidget {
  final Map<String, dynamic> ticket;
  final VoidCallback onChanged;
  const _TicketThread({required this.ticket, required this.onChanged});

  @override
  State<_TicketThread> createState() => _TicketThreadState();
}

class _TicketThreadState extends State<_TicketThread> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  List<Map<String, dynamic>> _messages = [];
  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final app = context.read<AppProvider>();
    try {
      final data = await app.api.getTicket(int.tryParse('${widget.ticket['id']}') ?? 0);
      if (!mounted) return;
      setState(() {
        _messages = _list(data['messages']);
        _loading = false;
        _error = null;
      });
      _scrollToEnd();
    } catch (e) {
      if (!mounted) return;
      setState(() { _loading = false; _error = 'دریافت پیام‌ها ممکن نشد.'; });
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 340), curve: Curves.easeOutCubic);
      }
    });
  }

  Future<void> _reply() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() { _sending = true; });
    final app = context.read<AppProvider>();
    try {
      await app.api.replyTicket(int.tryParse('${widget.ticket['id']}') ?? 0, text);
      _controller.clear();
      widget.onChanged();
      await _load();
    } catch (e) {
      if (mounted) karaToast(context, 'ارسال پیام ناموفق بود.', error: true);
    } finally {
      if (mounted) setState(() { _sending = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final closed = '${widget.ticket['status']}' == 'closed';
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.bg,
        surfaceTintColor: Colors.transparent,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${widget.ticket['subject'] ?? ''}',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
            ),
            Text(
              '${widget.ticket['code'] ?? ''}',
              style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Estedad'),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: _loading
                ? Center(child: CircularProgressIndicator(color: c.primary))
                : _error != null
                    ? KaraErrorBanner(message: _error!, onRetry: _load)
                    : ListView.builder(
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                        itemCount: _messages.length,
                        itemBuilder: (context, i) {
                          final m = _messages[i];
                          final fromAdmin = '${m['sender']}' == 'admin';
                          return Align(
                            alignment: fromAdmin ? Alignment.centerRight : Alignment.centerLeft,
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.82),
                              padding: const EdgeInsets.all(13),
                              decoration: BoxDecoration(
                                color: fromAdmin ? c.primary : c.card,
                                borderRadius: BorderRadius.circular(16),
                                border: fromAdmin ? null : Border.all(color: c.cardBorder),
                                boxShadow: c.shadow,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    fromAdmin ? 'پشتیبانی' : 'شما',
                                    style: TextStyle(
                                      color: fromAdmin ? Colors.white.withValues(alpha: 0.85) : c.textSecondary,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      fontFamily: 'Estedad',
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${m['text'] ?? ''}',
                                    style: TextStyle(
                                      color: fromAdmin ? Colors.white : c.textPrimary,
                                      fontSize: 13.5,
                                      height: 1.7,
                                      fontFamily: 'Estedad',
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    '${m['created_jalali'] ?? ''}',
                                    style: TextStyle(
                                      color: (fromAdmin ? Colors.white : c.textSecondary).withValues(alpha: 0.7),
                                      fontSize: 10,
                                      fontFamily: 'Estedad',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ).animate().fadeIn(duration: 260.ms).slideY(begin: 0.05, end: 0);
                        },
                      ),
          ),
          if (closed)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              color: c.surface,
              child: Text(
                'این تیکت بسته شده است. برای درخواست جدید، تیکت تازه‌ای ثبت کنید.',
                textAlign: TextAlign.center,
                style: TextStyle(color: c.textSecondary, fontSize: 12.5, fontFamily: 'Estedad'),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(top: BorderSide(color: c.cardBorder)),
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        minLines: 1,
                        maxLines: 4,
                        style: TextStyle(color: c.textPrimary, fontSize: 14, fontFamily: 'Estedad'),
                        decoration: InputDecoration(
                          hintText: 'پاسخ خود را بنویسید…',
                          hintStyle: TextStyle(color: c.textSecondary, fontSize: 13, fontFamily: 'Estedad'),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 50,
                      height: 50,
                      child: Material(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(16),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: _sending ? null : _reply,
                          child: Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(gradient: c.primaryGradient, borderRadius: BorderRadius.circular(16)),
                            child: _sending
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                                  )
                                : const Icon(Icons.send_rounded, color: Colors.white, size: 21),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The sheet that creates a new ticket.
class _NewTicketSheet extends StatefulWidget {
  const _NewTicketSheet();

  @override
  State<_NewTicketSheet> createState() => _NewTicketSheetState();
}

class _NewTicketSheetState extends State<_NewTicketSheet> {
  final _subject = TextEditingController();
  final _message = TextEditingController();
  String _priority = 'medium';
  bool _sending = false;

  static const _priorities = <String, String>{
    'low': 'کم',
    'medium': 'متوسط',
    'high': 'زیاد',
    'urgent': 'فوری',
  };

  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_subject.text.trim().length < 3 || _message.text.trim().isEmpty) {
      karaToast(context, 'موضوع و متن پیام را کامل بنویسید.', error: true);
      return;
    }
    setState(() { _sending = true; });
    final app = context.read<AppProvider>();
    try {
      await app.api.createTicket(_subject.text.trim(), _message.text.trim());
      if (!mounted) return;
      karaToast(context, 'تیکت شما ثبت شد. کارشناسان پشتیبانی پاسخ می‌دهند.');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() { _sending = false; });
      karaToast(context, 'ثبت تیکت ناموفق بود. دوباره تلاش کنید.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          border: Border.all(color: c.cardBorder),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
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
                'ثبت تیکت جدید',
                style: TextStyle(color: c.textPrimary, fontSize: 17, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
              ),
              const SizedBox(height: 4),
              Text(
                'درخواست خود را دقیق بنویسید تا سریع‌تر پاسخ دریافت کنید.',
                style: TextStyle(color: c.textSecondary, fontSize: 12.5, fontFamily: 'Estedad'),
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _subject,
                maxLength: 128,
                style: TextStyle(color: c.textPrimary, fontSize: 14, fontFamily: 'Estedad'),
                decoration: const InputDecoration(
                  labelText: 'موضوع',
                  hintText: 'مثلاً: مشکل در اتصال کانفیگ',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _message,
                minLines: 4,
                maxLines: 8,
                maxLength: 3500,
                style: TextStyle(color: c.textPrimary, fontSize: 14, height: 1.7, fontFamily: 'Estedad'),
                decoration: const InputDecoration(
                  labelText: 'متن پیام',
                  hintText: 'جزئیات مشکل یا درخواست خود را توضیح دهید…',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'اولویت',
                style: TextStyle(color: c.textSecondary, fontSize: 12.5, fontFamily: 'Estedad'),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: _priorities.entries.map((e) {
                  final selected = _priority == e.key;
                  return KaraChip(
                    label: e.value,
                    color: selected ? c.primary : c.textSecondary,
                    filled: selected,
                    onTap: () => setState(() => _priority = e.key),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              KaraPrimaryButton(
                label: 'ثبت و ارسال تیکت',
                icon: Icons.send_rounded,
                loading: _sending,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Color _statusColor(String status, KaraColors c) {
  switch (status) {
    case 'closed':
      return c.textSecondary;
    case 'answered':
      return c.success;
    case 'waiting':
      return c.warning;
    default:
      return c.primary;
  }
}

String _statusLabel(String status) {
  switch (status) {
    case 'closed':
      return 'بسته';
    case 'answered':
      return 'پاسخ داده شده';
    case 'waiting':
      return 'در انتظار';
    default:
      return 'باز';
  }
}

Color _priorityColor(String priority, KaraColors c) {
  switch (priority) {
    case 'urgent':
      return c.danger;
    case 'high':
      return c.warning;
    case 'low':
      return c.textSecondary;
    default:
      return c.primary;
  }
}

String _priorityLabel(String priority) {
  switch (priority) {
    case 'urgent':
      return 'فوری';
    case 'high':
      return 'اولویت زیاد';
    case 'low':
      return 'اولویت کم';
    default:
      return 'اولویت متوسط';
  }
}

List<Map<String, dynamic>> _list(Object? raw) {
  if (raw is! List) return const [];
  return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
}
