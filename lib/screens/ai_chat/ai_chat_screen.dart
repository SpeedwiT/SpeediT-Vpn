import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../widgets/kara_kit.dart';

/// چت هوشمند کارا — the in-app AI support assistant.
///
/// The conversation is kept on the device (so it survives navigation) and every
/// turn is sent to `/api/ai/chat`, which uses the bot's own OpenRouter client
/// with a KARA-specific system prompt and the shop's live knowledge base.
class AiChatScreen extends StatefulWidget {
  const AiChatScreen({super.key});

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  final List<_Msg> _messages = [];
  bool _sending = false;
  bool _loading = true;
  String? _error;

  static const _suggestions = [
    'چطور سرویس VPN جدید بخرم؟',
    'موجودی کیف‌پول من چقدر است؟',
    'روش‌های شارژ کیف‌پول کدام‌اند؟',
    'سرویس من چه زمانی تمدید می‌شود؟',
    'چطور یک آگهی ثبت کنم؟',
  ];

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
    if (!app.isLoggedIn) {
      setState(() {
        _loading = false;
        _messages.add(const _Msg(
          role: _Role.assistant,
          text: 'برای شروع گفتگو ابتدا وارد حساب کاربری خود شوید؛ پس از ورود، دستیار هوشمند کارا در خدمت شماست.',
        ));
      });
      return;
    }
    try {
      final data = await app.api.getDashboard();
      if (!mounted) return;
      final name = (data['full_name'] ?? '').toString().trim();
      setState(() {
        _loading = false;
        _messages.add(_Msg(
          role: _Role.assistant,
          text: name.isEmpty
              ? 'سلام! من دستیار هوشمند کارا هستم. هر سوالی درباره سرویس‌ها، کیف‌پول، آگهی‌ها یا اقامتگاه‌ها دارید بپرسید؛ اگر پاسخ را ندانست، شما را به پشتیبانی انسانی وصل می‌کنم.'
              : 'سلام $name! من دستیار هوشمند کارا هستم. هر سوالی درباره سرویس‌ها، کیف‌پول، آگهی‌ها یا اقامتگاه‌ها دارید بپرسید؛ اگر پاسخ را ندانست، شما را به پشتیبانی انسانی وصل می‌کنم.',
        ));
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _messages.add(const _Msg(
          role: _Role.assistant,
          text: 'سلام! من دستیار هوشمند کارا هستم. چطور می‌توانم کمکتان کنم؟',
        ));
      });
    }
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _controller.text).trim();
    if (text.isEmpty || _sending) return;
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn) {
      karaToast(context, 'ابتدا وارد حساب خود شوید.', error: true);
      return;
    }
    setState(() {
      _messages.add(_Msg(role: _Role.user, text: text));
      _controller.clear();
      _sending = true;
      _error = null;
    });
    _scrollToEnd();

    // The API takes the previous turns so the assistant keeps the context.
    final history = _messages
        .take(_messages.length - 1)
        .map((m) => {'role': m.role == _Role.user ? 'user' : 'assistant', 'content': m.text})
        .toList();

    try {
      final data = await app.api.sendAiMessage(text, history);
      if (!mounted) return;
      final reply = (data['reply'] ?? '').toString().trim();
      setState(() {
        _messages.add(_Msg(
          role: _Role.assistant,
          text: reply.isEmpty ? 'پاسخی برای شما ثبت نشد. لطفاً پیام را کمی کامل‌تر بنویسید.' : reply,
        ));
        _sending = false;
      });
      _scrollToEnd();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = 'ارتباط با دستیار هوشمند برقرار نشد. لطفاً دوباره تلاش کنید.';
      });
      _scrollToEnd();
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  void _openTickets() {
    Navigator.of(context).pushNamed('/tickets');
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
        titleSpacing: 0,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                gradient: c.primaryGradient,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.auto_awesome_rounded, size: 18, color: Colors.white),
            )
                .animate(onPlay: (ctrl) => ctrl.repeat(reverse: true))
                .scaleXY(begin: 0.94, end: 1.06, duration: 1400.ms, curve: Curves.easeInOut),
            const SizedBox(width: 10),
            const Text('دستیار هوشمند', style: TextStyle(fontFamily: 'Estedad', fontWeight: FontWeight.bold)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'پشتیبانی انسانی',
            onPressed: _openTickets,
            icon: Icon(Icons.support_agent_rounded, color: c.textSecondary),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _loading
                ? Center(child: CircularProgressIndicator(color: c.primary))
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    itemCount: _messages.length + (_error != null ? 1 : 0),
                    itemBuilder: (context, i) {
                      if (i == _messages.length) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: KaraErrorBanner(message: _error!, onRetry: () => _send()),
                        );
                      }
                      final msg = _messages[i];
                      return _Bubble(msg: msg).animate().fadeIn(duration: 300.ms).slideY(begin: 0.06, end: 0);
                    },
                  ),
          ),
          if (_messages.length <= 2 && !_loading)
            SizedBox(
              height: 46,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _suggestions.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, i) => KaraChip(
                  label: _suggestions[i],
                  icon: Icons.arrow_back_rounded,
                  onTap: () => _send(_suggestions[i]),
                ),
              ),
            ),
          _Composer(
            controller: _controller,
            sending: _sending,
            onSend: _send,
          ),
        ],
      ),
    );
  }
}

enum _Role { user, assistant }

class _Msg {
  final _Role role;
  final String text;
  const _Msg({required this.role, required this.text});
}

class _Bubble extends StatelessWidget {
  final _Msg msg;
  const _Bubble({required this.msg});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final mine = msg.role == _Role.user;
    return Align(
      alignment: mine ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.82),
        padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
        decoration: BoxDecoration(
          color: mine ? c.primary : c.card,
          borderRadius: BorderRadius.only(
            topRight: const Radius.circular(18),
            topLeft: const Radius.circular(18),
            bottomRight: Radius.circular(mine ? 18 : 5),
            bottomLeft: Radius.circular(mine ? 5 : 18),
          ),
          border: mine ? null : Border.all(color: c.cardBorder),
          boxShadow: c.shadow,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!mine) ...[
              Icon(Icons.auto_awesome_rounded, size: 15, color: c.primary),
              const SizedBox(width: 7),
            ],
            Flexible(
              child: Text(
                msg.text,
                style: TextStyle(
                  color: mine ? Colors.white : c.textPrimary,
                  fontSize: 13.5,
                  height: 1.75,
                  fontFamily: 'Estedad',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  final TextEditingController controller;
  final bool sending;
  final void Function([String?]) onSend;

  const _Composer({required this.controller, required this.sending, required this.onSend});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Container(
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
                controller: controller,
                minLines: 1,
                maxLines: 5,
                textInputAction: TextInputAction.send,
                onSubmitted: (v) => onSend(),
                style: TextStyle(color: c.textPrimary, fontSize: 14, fontFamily: 'Estedad'),
                decoration: InputDecoration(
                  hintText: 'پیام خود را بنویسید…',
                  hintStyle: TextStyle(color: c.textSecondary, fontSize: 13, fontFamily: 'Estedad'),
                  prefixIcon: Icon(Icons.chat_bubble_outline_rounded, size: 19, color: c.textSecondary),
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
                  onTap: sending ? null : () => onSend(),
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: c.primaryGradient,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: sending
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
    );
  }
}
