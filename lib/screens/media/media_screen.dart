import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';

/// بخش مولتی‌مدیا (فیلم و کلیپ) — پشتیبانی از اشتراک ماهانه، پرداخت یکباره و حالت رایگان انتخابی ادمین.
class MediaScreen extends StatefulWidget {
  const MediaScreen({super.key});

  @override
  State<MediaScreen> createState() => _MediaScreenState();
}

class _MediaScreenState extends State<MediaScreen> {
  bool _loading = true;
  bool _globalFree = false;
  bool _globalSubscribed = false;
  int _globalPrice = 0;
  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _items = [];
  String? _selectedCatId;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final api = context.read<AppProvider>().api;
    try {
      final data = await api.get('/api/media/categories');
      final cats = ((data['categories'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (!mounted) return;
      setState(() {
        _globalFree = data['global_free'] == true;
        _globalSubscribed = data['global_subscribed'] == true;
        _globalPrice = int.tryParse('${data['monthly_price'] ?? 0}') ?? 0;
        _categories = cats;
        _loading = false;
      });
      if (_selectedCatId != null) {
        await _loadItems(_selectedCatId!);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'خطا در دریافت اطلاعات مولتی‌مدیا';
      });
    }
  }

  Future<void> _loadItems(String catId) async {
    final api = context.read<AppProvider>().api;
    setState(() {
      _selectedCatId = catId;
      _loading = true;
    });
    try {
      final data = await api.get('/api/media/items', {'category_id': catId});
      final list = ((data['items'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (!mounted) return;
      setState(() {
        _items = list;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _subscribe({String? categoryId, String mode = 'monthly'}) async {
    final app = context.read<AppProvider>();
    if (app.isGuest) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('برای تهیه اشتراک ابتدا وارد حساب کاربری شوید.')),
      );
      Navigator.of(context).pushNamed('/login');
      return;
    }
    try {
      await app.api.post('/api/media/subscribe', {
        if (categoryId != null) 'category_id': categoryId,
        'mode': mode,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اشتراک با موفقیت فعال شد!')),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e'.replaceFirst('KaraApiException', 'خطا'))),
      );
    }
  }

  Future<void> _openMedia(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final isDark = c.isDark;
    final cardBg = isDark ? const Color(0xFF1A1D23) : Colors.white;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F1115) : const Color(0xFFF3F5F9),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          _selectedCatId == null ? 'مولتی‌مدیا (فیلم و کلیپ)' : 'لیست ویدیوها',
          style: TextStyle(fontFamily: 'Estedad', fontWeight: FontWeight.w800, color: c.textPrimary),
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: c.textPrimary),
          onPressed: () {
            if (_selectedCatId != null) {
              setState(() {
                _selectedCatId = null;
                _items = [];
              });
            } else {
              Navigator.of(context).pop();
            }
          },
        ),
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: c.primary))
          : _error != null
              ? Center(
                  child: Text(_error!, style: TextStyle(fontFamily: 'Estedad', color: c.textSecondary)),
                )
              : RefreshIndicator(
                  color: c.primary,
                  onRefresh: _load,
                  child: _selectedCatId == null
                      ? _buildCategories(c, cardBg)
                      : _buildItems(c, cardBg),
                ),
    );
  }

  Widget _buildCategories(KaraColors c, Color cardBg) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (!_globalFree && _globalPrice > 0 && !_globalSubscribed)
          Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFB45309), Color(0xFFFF6B00)],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'اشتراک ماهانه کل آرشیو مولتی‌مدیا',
                  style: TextStyle(fontFamily: 'Estedad', fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white),
                ),
                const SizedBox(height: 6),
                Text(
                  'دسترسی ۳۰ روزه به تمام فیلم‌ها و کلیپ‌ها با $_globalPrice تومان',
                  style: TextStyle(fontFamily: 'Estedad', fontSize: 12.5, color: Colors.white.withValues(alpha: 0.9)),
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFFFF6B00),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => _subscribe(mode: 'monthly'),
                  child: const Text('خرید اشتراک ماهانه', style: TextStyle(fontFamily: 'Estedad', fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
        if (_categories.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 80),
            child: Center(
              child: Text(
                'هنوز فیلم یا کلیپی در این بخش ثبت نشده است.',
                style: TextStyle(fontFamily: 'Estedad', color: c.textSecondary, fontSize: 13.5),
              ),
            ),
          ),
        for (final cat in _categories)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.cardBorder),
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.all(14),
              leading: Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: const Color(0xFFE11D48).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.movie_creation_rounded, color: Color(0xFFE11D48), size: 28),
              ),
              title: Text(
                '${cat['title'] ?? ''}',
                style: TextStyle(fontFamily: 'Estedad', fontWeight: FontWeight.w800, color: c.textPrimary),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  cat['is_free'] == true
                      ? 'رایگان · ${cat['items_count'] ?? 0} فایل'
                      : (cat['unlocked'] == true
                          ? 'اشتراک فعال · ${cat['items_count'] ?? 0} فایل'
                          : 'اشتراکی · ${cat['monthly_price'] ?? 0} ت / ماهانه'),
                  style: TextStyle(
                    fontFamily: 'Estedad',
                    fontSize: 12,
                    color: (cat['is_free'] == true || cat['unlocked'] == true)
                        ? const Color(0xFF10B981)
                        : const Color(0xFFFF6B00),
                  ),
                ),
              ),
              trailing: cat['unlocked'] == true
                  ? Icon(Icons.chevron_left_rounded, color: c.textSecondary)
                  : ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF6B00),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () => _subscribe(categoryId: '${cat['id']}', mode: 'monthly'),
                      child: const Text('خرید', style: TextStyle(fontFamily: 'Estedad', fontWeight: FontWeight.w700)),
                    ),
              onTap: () => _loadItems('${cat['id']}'),
            ),
          ),
      ],
    );
  }

  Widget _buildItems(KaraColors c, Color cardBg) {
    if (_items.isEmpty) {
      return Center(
        child: Text('ویدیویی در این دسته ثبت نشده است.', style: TextStyle(fontFamily: 'Estedad', color: c.textSecondary)),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _items.length,
      itemBuilder: (context, i) {
        final it = _items[i];
        final unlocked = it['unlocked'] == true && (it['url']?.toString().isNotEmpty ?? false);
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: c.cardBorder),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.all(14),
            leading: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: (unlocked ? const Color(0xFF10B981) : const Color(0xFF64748B)).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                unlocked ? Icons.play_arrow_rounded : Icons.lock_rounded,
                color: unlocked ? const Color(0xFF10B981) : const Color(0xFF64748B),
                size: 26,
              ),
            ),
            title: Text(
              '${it['title'] ?? ''}',
              style: TextStyle(fontFamily: 'Estedad', fontWeight: FontWeight.w700, color: c.textPrimary),
            ),
            subtitle: Text(
              it['is_free'] == true
                  ? 'رایگان'
                  : (unlocked ? 'قابل پخش و دانلود' : 'نیاز به اشتراک ماهانه'),
              style: TextStyle(fontFamily: 'Estedad', fontSize: 12, color: c.textSecondary),
            ),
            trailing: unlocked
                ? const Icon(Icons.open_in_new_rounded, color: Color(0xFFFF6B00))
                : const Icon(Icons.lock_outline_rounded, color: Colors.grey),
            onTap: () {
              if (unlocked) {
                _openMedia('${it['url']}');
              } else {
                _subscribe(categoryId: _selectedCatId, mode: 'monthly');
              }
            },
          ),
        );
      },
    );
  }
}
