import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';

// ---------------------------------------------------------------------------
// Categories
// ---------------------------------------------------------------------------

class _KCategory {
  final String id;
  final String label;
  final IconData icon;

  const _KCategory(this.id, this.label, this.icon);
}

const List<_KCategory> _kCategories = [
  _KCategory('all', 'همه', Icons.apps_rounded),
  _KCategory('realestate', 'املاک', Icons.home_work_rounded),
  _KCategory('cars', 'وسایل نقلیه', Icons.directions_car_rounded),
  _KCategory('mobile', 'موبایل و تبلت', Icons.smartphone_rounded),
  _KCategory('electronics', 'کامپیوتر و الکترونیک', Icons.devices_rounded),
  _KCategory('home', 'لوازم خانگی', Icons.chair_rounded),
  _KCategory('clothes', 'پوشاک', Icons.checkroom_rounded),
  _KCategory('jobs', 'استخدام', Icons.work_rounded),
  _KCategory('services', 'خدمات', Icons.handyman_rounded),
  _KCategory('pets', 'حیوانات', Icons.pets_rounded),
  _KCategory('other', 'سایر', Icons.more_horiz_rounded),
];

_KCategory _catOf(String id) => _kCategories.firstWhere(
      (e) => e.id == id,
      orElse: () => _kCategories.last,
    );

// ---------------------------------------------------------------------------
// Formatting helpers (Persian digits + thousands separators)
// ---------------------------------------------------------------------------

const String _faDigitsSource = '۰۱۲۳۴۵۶۷۸۹';

/// Converts every ASCII digit of [input] to its Persian counterpart.
String faDigits(String input) {
  final buf = StringBuffer();
  for (final ch in input.split('')) {
    final code = ch.codeUnitAt(0);
    if (code >= 48 && code <= 57) {
      buf.write(_faDigitsSource[code - 48]);
    } else {
      buf.write(ch);
    }
  }
  return buf.toString();
}

/// Formats an int with thousands separators and Persian digits.
String formatFa(int value) {
  final s = value.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    buf.write(s[i]);
    final remaining = s.length - 1 - i;
    if (remaining > 0 && remaining % 3 == 0) buf.write(',');
  }
  return faDigits('${value < 0 ? '-' : ''}$buf');
}

/// Price label: "۱,۲۵۰,۰۰۰ تومان" or "توافقی" when the price is zero.
String formatPrice(int price) {
  if (price <= 0) return 'توافقی';
  return '${formatFa(price)} تومان';
}

/// Safe string access for ad payloads coming from the server.
String _str(dynamic v, [String fallback = '']) => v is String ? v : fallback;

/// Safe int access for ad payloads coming from the server.
int _int(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v.replaceAll(',', '')) ?? fallback;
  return fallback;
}

/// Relative timestamp. Uses the Jalali calendar for anything older than a month.
String timeAgo(String? iso) {
  if (iso == null || iso.isEmpty) return 'لحظاتی پیش';
  final dt = DateTime.tryParse(iso);
  if (dt == null) return 'لحظاتی پیش';
  final diff = DateTime.now().difference(dt);
  if (diff.isNegative || diff.inMinutes < 1) return 'لحظاتی پیش';
  if (diff.inMinutes < 60) return '${formatFa(diff.inMinutes)} دقیقه پیش';
  if (diff.inHours < 24) return '${formatFa(diff.inHours)} ساعت پیش';
  if (diff.inDays < 30) return '${formatFa(diff.inDays)} روز پیش';
  final j = Jalali.fromDateTime(dt);
  return '${faDigits(j.day.toString())} ${j.formatter.mN} ${faDigits(j.year.toString())}';
}

/// Jalali long date, e.g. "۱۲ آذر ۱۴۰۵".
String jalaliDate(String? iso) {
  if (iso == null || iso.isEmpty) return '';
  final dt = DateTime.tryParse(iso);
  if (dt == null) return '';
  final j = Jalali.fromDateTime(dt);
  return '${faDigits(j.day.toString())} ${j.formatter.mN} ${faDigits(j.year.toString())}';
}

// ---------------------------------------------------------------------------
// Locations
// ---------------------------------------------------------------------------

const Map<String, List<String>> _kCities = {
  'تهران': ['سعادت‌آباد', 'ونک', 'دورهمی', 'نارمک', 'پونک', 'یوسف‌آباد', 'شهرک غرب'],
  'اصفهان': ['مرداویج', 'چهارباغ', 'مرزدار', 'خانه اصفهان'],
  'شیراز': ['قصرالدشت', 'معالی‌آباد', 'زند', 'بلوار چمران'],
  'مشهد': ['احمدآباد', 'سجاد', 'الهیه', 'طبرسی'],
  'تبریز': ['ولیعصر', 'آزادی', 'امامرضا', 'باغ شمالی'],
  'کرج': ['گوهردشت', 'مهرشهر', 'عظیمیه', 'کوثر'],
  'رشت': ['سعدیه', 'فرزانگر', 'بازار'],
  'یزد': ['صفائیه', 'چهره‌زرد', 'امیرالمؤمنین'],
  'اهواز': ['عاشور', 'کوثر', 'نادری'],
  'بندرعباس': ['معلی‌آباد', 'حسنیه', 'امیرآباد'],
};

List<String> _cityNames() => _kCities.keys.toList();

List<String> _neighborhoodsOf(String? city) {
  if (city == null || city.isEmpty) return const [];
  return _kCities[city] ?? const [];
}

// ---------------------------------------------------------------------------
// Screen
// ---------------------------------------------------------------------------

class ClassifiedsScreen extends StatefulWidget {
  const ClassifiedsScreen({super.key});

  @override
  State<ClassifiedsScreen> createState() => _ClassifiedsScreenState();
}

class _ClassifiedsScreenState extends State<ClassifiedsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  List<Map<String, dynamic>> _ads = [];
  bool _loading = true;
  bool _usingDemo = false;
  String _category = 'all';
  String _query = '';

  // Active filters
  String? _city;
  String? _neighborhood;
  int? _minPrice;
  int? _maxPrice;
  bool _onlyWithPhoto = false;

  @override
  void initState() {
    super.initState();
    _loadAds();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------ data

  Future<void> _loadAds() async {
    if (mounted) setState(() => _loading = true);
    final app = context.read<AppProvider>();
    try {
      final data = await app.api.getClassifieds(
        category: _category == 'all' ? null : _category,
        query: _query.isEmpty ? null : _query,
        city: _city,
        neighborhood: _neighborhood,
      );
      final list = _parseAds(data);
      if (!mounted) return;
      setState(() {
        // An unknown payload shape means the endpoint is not reachable in the
        // expected format — fall back to the rich demo data instead of an
        // empty screen.
        _ads = list ?? _demoAds();
        _usingDemo = list == null;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _ads = _demoAds();
        _usingDemo = true;
        _loading = false;
      });
    }
  }

  /// Extracts the ad list from a server payload. Returns null when the shape
  /// is not recognized.
  List<Map<String, dynamic>>? _parseAds(Map<String, dynamic> data) {
    dynamic raw = data['ads'] ?? data['classifieds'] ?? data['items'];
    if (raw == null && data['data'] is Map) {
      raw = (data['data'] as Map)['ads'] ??
          (data['data'] as Map)['classifieds'] ??
          (data['data'] as Map)['items'];
    }
    if (raw == null && data['data'] is List) raw = data['data'];
    if (raw is! List) return null;
    final list = <Map<String, dynamic>>[];
    for (final item in raw) {
      if (item is Map) list.add(Map<String, dynamic>.from(item));
    }
    return list;
  }

  List<Map<String, dynamic>> get _filtered {
    final q = _query.trim();
    return _ads.where((ad) {
      // Only filter by category when the ad actually carries one, so server
      // payloads that omit the field are not silently dropped.
      if (_category != 'all' &&
          ad.containsKey('category') &&
          _str(ad['category']) != _category) {
        return false;
      }
      if (q.isNotEmpty) {
        final title = _str(ad['title']);
        final city = _str(ad['city']);
        final hood = _str(ad['neighborhood']);
        if (!title.contains(q) && !city.contains(q) && !hood.contains(q)) return false;
      }
      if (_city != null && _city!.isNotEmpty && _str(ad['city']) != _city) return false;
      if (_neighborhood != null &&
          _neighborhood!.isNotEmpty &&
          _str(ad['neighborhood']) != _neighborhood) {
        return false;
      }
      final price = _int(ad['price']);
      if (_minPrice != null && price > 0 && price < _minPrice!) return false;
      if (_maxPrice != null && price > 0 && price > _maxPrice!) return false;
      if (_onlyWithPhoto && _adImages(ad).isEmpty) return false;
      return true;
    }).toList();
  }

  bool get _hasActiveFilters =>
      (_city != null && _city!.isNotEmpty) ||
      (_neighborhood != null && _neighborhood!.isNotEmpty) ||
      _minPrice != null ||
      _maxPrice != null ||
      _onlyWithPhoto;

  // ------------------------------------------------------------------ actions

  void _clearCity() {
    setState(() {
      _city = null;
      _neighborhood = null;
    });
    _loadAds();
  }

  void _clearNeighborhood() {
    setState(() => _neighborhood = null);
    _loadAds();
  }

  Future<void> _openFilterSheet() async {
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      backgroundColor: KaraColors.of(context).card,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _FilterSheet(
        city: _city,
        neighborhood: _neighborhood,
        minPrice: _minPrice,
        maxPrice: _maxPrice,
        onlyWithPhoto: _onlyWithPhoto,
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _city = result['city'] as String?;
      _neighborhood = result['neighborhood'] as String?;
      _minPrice = result['min'] as int?;
      _maxPrice = result['max'] as int?;
      _onlyWithPhoto = result['hasPhoto'] as bool? ?? false;
    });
    _loadAds();
  }

  void _openNewAd() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const _NewAdForm()),
    ).then((_) {
      if (mounted) _loadAds();
    });
  }

  void _openDetail(Map<String, dynamic> ad) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => _AdDetail(ad: ad)),
    );
  }

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.bg,
        surfaceTintColor: Colors.transparent,
        title: const Text('آگهی‌ها'),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'ثبت آگهی',
            icon: Icon(Icons.add_circle_rounded, color: c.primary),
            onPressed: _openNewAd,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          _searchBar(c),
          _categoryChips(c),
          if (_hasActiveFilters) _activeFilters(c),
          if (_usingDemo) _demoBanner(c),
          Expanded(child: _list(c)),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openNewAd,
        backgroundColor: c.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'ثبت آگهی',
          style: TextStyle(fontFamily: 'Estedad', fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Widget _searchBar(KaraColors c) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v),
              onSubmitted: (_) => _loadAds(),
              style: TextStyle(color: c.textPrimary, fontFamily: 'Estedad', fontSize: 13),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'جستجو در آگهی‌ها...',
                hintStyle: TextStyle(color: c.textSecondary, fontFamily: 'Estedad', fontSize: 13),
                prefixIcon: Icon(Icons.search_rounded, color: c.textSecondary, size: 20),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _openFilterSheet,
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: _hasActiveFilters ? c.primary.withValues(alpha: 0.12) : c.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _hasActiveFilters ? c.primary : c.cardBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.tune_rounded,
                      size: 18, color: _hasActiveFilters ? c.primary : c.textSecondary),
                  if (_hasActiveFilters) ...[
                    const SizedBox(width: 4),
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(color: c.primary, shape: BoxShape.circle),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _categoryChips(KaraColors c) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _kCategories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final cat = _kCategories[i];
          final selected = _category == cat.id;
          return GestureDetector(
            onTap: () {
              setState(() => _category = cat.id);
              _loadAds();
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                gradient: selected ? c.primaryGradient : null,
                color: selected ? null : c.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: selected ? c.primary : c.cardBorder),
                boxShadow: selected ? c.shadow : null,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(cat.icon,
                      size: 16,
                      color: selected ? Colors.white : c.textSecondary),
                  const SizedBox(width: 6),
                  Text(
                    cat.label,
                    style: TextStyle(
                      color: selected ? Colors.white : c.textSecondary,
                      fontSize: 12,
                      fontFamily: 'Estedad',
                      fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _demoBanner(KaraColors c) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: c.warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.warning.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, size: 15, color: c.warning),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'نمایش آگهی‌های نمونه — اتصال به سرور برقرار نشد.',
              style: TextStyle(color: c.warning, fontSize: 11, fontFamily: 'Estedad'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _activeFilters(KaraColors c) {
    final chips = <Widget>[];
    if (_city != null && _city!.isNotEmpty) {
      chips.add(_filterChip(c, _city!, Icons.location_city_rounded, _clearCity));
    }
    if (_neighborhood != null && _neighborhood!.isNotEmpty) {
      chips.add(_filterChip(c, _neighborhood!, Icons.map_rounded, _clearNeighborhood));
    }
    if (_minPrice != null || _maxPrice != null) {
      final label = _minPrice != null && _maxPrice != null
          ? '${formatFa(_minPrice!)} تا ${formatFa(_maxPrice!)}'
          : (_minPrice != null ? 'از ${formatFa(_minPrice!)}' : 'تا ${formatFa(_maxPrice!)}');
      chips.add(_filterChip(c, label, Icons.payments_rounded, () {
        setState(() {
          _minPrice = null;
          _maxPrice = null;
        });
        _loadAds();
      }));
    }
    if (_onlyWithPhoto) {
      chips.add(_filterChip(c, 'فقط عکس‌دار', Icons.photo_camera_rounded, () {
        setState(() => _onlyWithPhoto = false);
        _loadAds();
      }));
    }

    return SizedBox(
      height: 42,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        children: [
          ...chips,
          GestureDetector(
            onTap: () {
              setState(() {
                _city = null;
                _neighborhood = null;
                _minPrice = null;
                _maxPrice = null;
                _onlyWithPhoto = false;
              });
              _loadAds();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: c.danger.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: c.danger.withValues(alpha: 0.4)),
              ),
              child: Text(
                'حذف همه',
                style: TextStyle(
                    color: c.danger, fontSize: 11, fontFamily: 'Estedad', fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(KaraColors c, String label, IconData icon, VoidCallback onRemove) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: c.primary.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: c.primary.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: c.primary),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                  color: c.primary, fontSize: 11, fontFamily: 'Estedad', fontWeight: FontWeight.bold),
            ),
            const SizedBox(width: 5),
            GestureDetector(
              onTap: onRemove,
              child: Icon(Icons.close_rounded, size: 14, color: c.primary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _list(KaraColors c) {
    if (_loading) {
      return Center(child: CircularProgressIndicator(color: c.primary));
    }
    final ads = _filtered;
    if (ads.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadAds,
        color: c.primary,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(height: MediaQuery.of(context).size.height * 0.12),
            _EmptyState(c: c),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _loadAds,
      color: c.primary,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        itemCount: ads.length,
        itemBuilder: (context, i) => _AdCard(
          c: c,
          ad: ads[i],
          onTap: () => _openDetail(ads[i]),
        ).animate().fadeIn(duration: 350.ms).slideY(begin: 0.08, end: 0),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Empty state
// ---------------------------------------------------------------------------

class _EmptyState extends StatelessWidget {
  final KaraColors c;
  const _EmptyState({required this.c});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [c.primary.withValues(alpha: 0.25), c.primary.withValues(alpha: 0.05)],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                borderRadius: BorderRadius.circular(40),
              ),
              child: Icon(Icons.search_off_rounded, size: 56, color: c.primary),
            ),
            const SizedBox(height: 20),
            Text(
              'آگهی‌ای پیدا نشد',
              style: TextStyle(
                  color: c.textPrimary, fontSize: 17, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
            ),
            const SizedBox(height: 8),
            Text(
              'فیلترها را تغییر دهید یا عبارت دیگری را جستجو کنید.',
              textAlign: TextAlign.center,
              style: TextStyle(color: c.textSecondary, fontSize: 13, fontFamily: 'Estedad'),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Ad card
// ---------------------------------------------------------------------------

List<String> _adImages(Map<String, dynamic> ad) {
  final out = <String>[];
  final images = ad['images'];
  if (images is List) {
    for (final i in images) {
      if (i is String && i.isNotEmpty) out.add(i);
    }
  }
  final single = ad['image'];
  if (single is String && single.isNotEmpty && !out.contains(single)) out.add(single);
  return out;
}

class _AdCard extends StatelessWidget {
  final KaraColors c;
  final Map<String, dynamic> ad;
  final VoidCallback onTap;

  const _AdCard({required this.c, required this.ad, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final title = _str(ad['title'], 'بدون عنوان');
    final price = _int(ad['price']);
    final city = _str(ad['city']);
    final hood = _str(ad['neighborhood']);
    final category = _str(ad['category'], 'other');
    final featured = ad['featured'] == true;
    final cat = _catOf(category);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: featured ? c.primary.withValues(alpha: 0.5) : c.cardBorder),
          boxShadow: c.shadow,
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                _AdImage(c: c, ad: ad, height: 168),
                if (featured)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        gradient: c.primaryGradient,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'ویژه',
                        style: TextStyle(
                            color: Colors.white, fontSize: 10, fontFamily: 'Estedad', fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                Positioned(
                  bottom: 8,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      timeAgo(_str(ad['created_at'])),
                      style: const TextStyle(
                          color: Colors.white, fontSize: 10, fontFamily: 'Estedad', fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: c.textPrimary, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        formatPrice(price),
                        style: TextStyle(
                            color: c.primary, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(cat.icon, size: 13, color: c.textSecondary),
                      const SizedBox(width: 5),
                      Text(
                        cat.label,
                        style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Estedad'),
                      ),
                      const SizedBox(width: 10),
                      Icon(Icons.location_on_rounded, size: 13, color: c.textSecondary),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          [city, hood].where((e) => e.isNotEmpty).join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Estedad'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Photo area (network image or branded gradient placeholder)
// ---------------------------------------------------------------------------

class _AdImage extends StatelessWidget {
  final KaraColors c;
  final Map<String, dynamic> ad;
  final double height;

  const _AdImage({required this.c, required this.ad, this.height = 200});

  @override
  Widget build(BuildContext context) {
    final images = _adImages(ad);
    final category = _str(ad['category'], 'other');
    final icon = _catOf(category).icon;

    if (images.isEmpty) {
      return Container(
        height: height,
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              c.primary.withValues(alpha: 0.28),
              c.primary.withValues(alpha: 0.06),
              c.surface,
            ],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 44, color: c.primary.withValues(alpha: 0.85)),
              const SizedBox(height: 8),
              Text(
                'بدون تصویر',
                style: TextStyle(
                    color: c.textSecondary, fontSize: 11, fontFamily: 'Estedad', fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      );
    }

    return SizedBox(
      height: height,
      width: double.infinity,
      child: CachedNetworkImage(
        imageUrl: images.first,
        fit: BoxFit.cover,
        placeholder: (_, __) => Container(
          height: height,
          color: c.surface,
          child: Center(child: CircularProgressIndicator(color: c.primary, strokeWidth: 2)),
        ),
        errorWidget: (_, __, ___) => Container(
          height: height,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [c.primary.withValues(alpha: 0.28), c.surface],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
          ),
          child: Center(child: Icon(icon, size: 40, color: c.primary.withValues(alpha: 0.8))),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Filter sheet
// ---------------------------------------------------------------------------

class _FilterSheet extends StatefulWidget {
  final String? city;
  final String? neighborhood;
  final int? minPrice;
  final int? maxPrice;
  final bool onlyWithPhoto;

  const _FilterSheet({
    required this.city,
    required this.neighborhood,
    required this.minPrice,
    required this.maxPrice,
    required this.onlyWithPhoto,
  });

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late String? _city = widget.city;
  late String? _hood = widget.neighborhood;
  late final TextEditingController _minCtrl =
      TextEditingController(text: widget.minPrice != null ? formatFa(widget.minPrice!) : '');
  late final TextEditingController _maxCtrl =
      TextEditingController(text: widget.maxPrice != null ? formatFa(widget.maxPrice!) : '');
  late bool _hasPhoto = widget.onlyWithPhoto;

  @override
  void initState() {
    super.initState();
    // Guard against a stale neighborhood that no longer belongs to the city.
    if (_hood != null && !_neighborhoodsOf(_city).contains(_hood)) {
      _hood = null;
    }
  }

  @override
  void dispose() {
    _minCtrl.dispose();
    _maxCtrl.dispose();
    super.dispose();
  }

  int? _parsePrice(String raw) {
    final cleaned = raw.replaceAll(',', '').replaceAll('۰', '0')
        .replaceAll('۱', '1')
        .replaceAll('۲', '2')
        .replaceAll('۳', '3')
        .replaceAll('۴', '4')
        .replaceAll('۵', '5')
        .replaceAll('۶', '6')
        .replaceAll('۷', '7')
        .replaceAll('۸', '8')
        .replaceAll('۹', '9')
        .trim();
    if (cleaned.isEmpty) return null;
    return int.tryParse(cleaned);
  }

  void _apply() {
    Navigator.pop(context, {
      'city': _city,
      'neighborhood': _hood,
      'min': _parsePrice(_minCtrl.text),
      'max': _parsePrice(_maxCtrl.text),
      'hasPhoto': _hasPhoto,
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final neighborhoods = _neighborhoodsOf(_city);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'فیلترها',
                    style: TextStyle(
                        color: c.textPrimary, fontSize: 17, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                  ),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Icon(Icons.close_rounded, color: c.textSecondary, size: 22),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              _label(c, 'شهر'),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: _city,
                isExpanded: true,
                dropdownColor: c.surface,
                decoration: InputDecoration(
                  prefixIcon: Icon(Icons.location_city_rounded, color: c.textSecondary, size: 20),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
                style: TextStyle(color: c.textPrimary, fontFamily: 'Estedad', fontSize: 13),
                hint: Text('همه شهرها',
                    style: TextStyle(color: c.textSecondary, fontFamily: 'Estedad', fontSize: 13)),
                items: [
                  ..._cityNames().map((name) => DropdownMenuItem<String>(
                        value: name,
                        child: Text(name, style: TextStyle(color: c.textPrimary, fontFamily: 'Estedad', fontSize: 13)),
                      )),
                ],
                onChanged: (v) => setState(() {
                  _city = v;
                  _hood = null;
                }),
              ),
              const SizedBox(height: 16),
              _label(c, 'محله'),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: _hood,
                isExpanded: true,
                dropdownColor: c.surface,
                decoration: InputDecoration(
                  prefixIcon: Icon(Icons.map_rounded, color: c.textSecondary, size: 20),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
                style: TextStyle(color: c.textPrimary, fontFamily: 'Estedad', fontSize: 13),
                hint: Text(
                  _city == null ? 'ابتدا شهر را انتخاب کنید' : 'همه محله‌ها',
                  style: TextStyle(color: c.textSecondary, fontFamily: 'Estedad', fontSize: 13),
                ),
                items: [
                  ...neighborhoods.map((name) => DropdownMenuItem<String>(
                        value: name,
                        child: Text(name, style: TextStyle(color: c.textPrimary, fontFamily: 'Estedad', fontSize: 13)),
                      )),
                ],
                onChanged: _city == null ? null : (v) => setState(() => _hood = v),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: _priceField(c, _minCtrl, 'حداقل قیمت (تومان)')),
                  const SizedBox(width: 12),
                  Expanded(child: _priceField(c, _maxCtrl, 'حداکثر قیمت (تومان)')),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: c.cardBorder),
                ),
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _hasPhoto,
                  onChanged: (v) => setState(() => _hasPhoto = v),
                  activeColor: c.primary,
                  title: Text(
                    'فقط آگهی‌های عکس‌دار',
                    style: TextStyle(color: c.textPrimary, fontSize: 13, fontFamily: 'Estedad'),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              GestureDetector(
                onTap: _apply,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  decoration: BoxDecoration(gradient: c.primaryGradient, borderRadius: BorderRadius.circular(16)),
                  child: const Center(
                    child: Text(
                      'اعمال فیلتر',
                      style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(KaraColors c, String text) => Text(
        text,
        style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Estedad', fontWeight: FontWeight.bold),
      );

  Widget _priceField(KaraColors c, TextEditingController ctrl, String hint) {
    return TextField(
      controller: ctrl,
      keyboardType: TextInputType.number,
      style: TextStyle(color: c.textPrimary, fontFamily: 'Estedad', fontSize: 13),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: c.textSecondary, fontFamily: 'Estedad', fontSize: 11),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Ad detail
// ---------------------------------------------------------------------------

class _AdDetail extends StatefulWidget {
  final Map<String, dynamic> ad;
  const _AdDetail({required this.ad});

  @override
  State<_AdDetail> createState() => _AdDetailState();
}

class _AdDetailState extends State<_AdDetail> {
  late final PageController _pageCtrl = PageController();
  late int _page = 0;
  late bool _favorite = widget.ad['favorite'] == true;
  bool _favoriteBusy = false;

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  int get _adId {
    final raw = widget.ad['id'];
    if (raw is int) return raw;
    return int.tryParse(raw?.toString() ?? '') ?? 0;
  }

  Future<void> _toggleFavorite() async {
    if (_favoriteBusy) return;
    // A guest has no account, so there is nothing to save the favourite to. Say so
    // instead of showing a failure that looks like a server problem.
    final app = context.read<AppProvider>();
    if (app.isGuest || !app.isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'برای ذخیرهٔ علاقه‌مندی وارد حساب خود شوید.',
            style: TextStyle(fontFamily: 'Estedad'),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      await Navigator.of(context).pushNamed('/login');
      return;
    }
    final next = !_favorite;
    setState(() {
      _favorite = next;
      _favoriteBusy = true;
    });
    try {
      await context.read<AppProvider>().api.favoriteClassified(_adId, next);
    } catch (_) {
      if (mounted) {
        setState(() => _favorite = !next);
        final c = KaraColors.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('ثبت علاقه‌مندی ناموفق بود', style: TextStyle(fontFamily: 'Estedad')),
            backgroundColor: c.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
    if (mounted) setState(() => _favoriteBusy = false);
  }

  Future<void> _callSeller() async {
    final seller = widget.ad['seller'];
    final phone = seller is Map ? _str(seller['phone']) : '';
    if (phone.isEmpty) {
      if (!mounted) return;
      final c = KaraColors.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('شماره تماس فروشنده ثبت نشده است', style: TextStyle(fontFamily: 'Estedad')),
          backgroundColor: c.warning,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    try {
      await launchUrl(Uri.parse('tel:$phone'));
    } catch (_) {
      if (!mounted) return;
      final c = KaraColors.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تماس با $phone', style: const TextStyle(fontFamily: 'Estedad')),
          backgroundColor: c.primary,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _chatSeller() {
    final c = KaraColors.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('گفتگو با فروشنده به‌زودی فعال می‌شود', style: TextStyle(fontFamily: 'Estedad')),
        backgroundColor: c.primary,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final ad = widget.ad;
    final images = _adImages(ad);
    final title = _str(ad['title']);
    final price = _int(ad['price']);
    final city = _str(ad['city']);
    final hood = _str(ad['neighborhood']);
    final category = _str(ad['category'], 'other');
    final cat = _catOf(category);
    final description = _str(ad['description'], 'توضیحاتی برای این آگهی ثبت نشده است.');
    final specs = ad['specs'];
    final seller = ad['seller'];

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.bg,
        surfaceTintColor: Colors.transparent,
        title: const Text('جزئیات آگهی'),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: _toggleFavorite,
            icon: Icon(
              _favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: _favorite ? c.danger : c.textSecondary,
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 110),
        children: [
          _gallery(c, images),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: c.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: c.primary.withValues(alpha: 0.35)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(cat.icon, size: 13, color: c.primary),
                          const SizedBox(width: 5),
                          Text(
                            cat.label,
                            style: TextStyle(
                                color: c.primary, fontSize: 11, fontFamily: 'Estedad', fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Text(
                      timeAgo(_str(ad['created_at'])),
                      style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Estedad'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  title,
                  style: TextStyle(
                      color: c.textPrimary, fontSize: 18, fontWeight: FontWeight.bold, fontFamily: 'Estedad', height: 1.5),
                ),
                const SizedBox(height: 10),
                Text(
                  formatPrice(price),
                  style: TextStyle(color: c.primary, fontSize: 17, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(Icons.location_on_rounded, size: 16, color: c.textSecondary),
                    const SizedBox(width: 4),
                    Text(
                      [city, hood].where((e) => e.isNotEmpty).join(' · '),
                      style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Estedad'),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                _sectionTitle(c, 'توضیحات'),
                const SizedBox(height: 8),
                Text(
                  description,
                  style: TextStyle(color: c.textPrimary, fontSize: 13, fontFamily: 'Estedad', height: 1.9),
                ),
                if (specs is Map && specs.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  _sectionTitle(c, 'مشخصات'),
                  const SizedBox(height: 10),
                  _specTable(c, specs),
                ],
                const SizedBox(height: 22),
                _sectionTitle(c, 'موقعیت'),
                const SizedBox(height: 10),
                _mapBlock(c, hood.isNotEmpty ? hood : city),
                const SizedBox(height: 22),
                _sectionTitle(c, 'فروشنده'),
                const SizedBox(height: 10),
                _sellerCard(c, seller),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 22),
        decoration: BoxDecoration(
          color: c.surface,
          border: Border(top: BorderSide(color: c.cardBorder)),
        ),
        child: Row(
          children: [
            GestureDetector(
              onTap: _toggleFavorite,
              child: Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: _favorite ? c.danger.withValues(alpha: 0.12) : c.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _favorite ? c.danger : c.cardBorder),
                ),
                child: Icon(
                  _favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  color: _favorite ? c.danger : c.textSecondary,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GestureDetector(
                onTap: _callSeller,
                child: Container(
                  height: 52,
                  decoration: BoxDecoration(gradient: c.primaryGradient, borderRadius: BorderRadius.circular(16)),
                  child: const Center(
                    child: Text(
                      'تماس با فروشنده',
                      style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _gallery(KaraColors c, List<String> images) {
    return SizedBox(
      height: 260,
      child: Stack(
        children: [
          PageView.builder(
            controller: _pageCtrl,
            itemCount: images.isEmpty ? 1 : images.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (context, i) {
              if (images.isEmpty) {
                return _AdImage(c: c, ad: widget.ad, height: 260);
              }
              return CachedNetworkImage(
                imageUrl: images[i],
                fit: BoxFit.cover,
                placeholder: (_, __) => Container(
                  height: 260,
                  color: c.surface,
                  child: Center(child: CircularProgressIndicator(color: c.primary, strokeWidth: 2)),
                ),
                errorWidget: (_, __, ___) => _AdImage(c: c, ad: widget.ad, height: 260),
              );
            },
          ),
          if (images.isNotEmpty)
            Positioned(
              top: 14,
              left: 14,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${formatFa(_page + 1)}/${formatFa(images.length)}',
                  style: const TextStyle(
                      color: Colors.white, fontSize: 11, fontFamily: 'Estedad', fontWeight: FontWeight.bold),
                ),
              ),
            ),
          if (images.length > 1)
            Positioned(
              bottom: 14,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(images.length, (i) {
                  final active = i == _page;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: active ? 18 : 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: active ? c.primary : Colors.white.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  );
                }),
              ),
            ),
        ],
      ),
    );
  }

  Widget _sectionTitle(KaraColors c, String text) => Row(
        children: [
          Container(width: 4, height: 16, decoration: BoxDecoration(color: c.primary, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 8),
          Text(
            text,
            style: TextStyle(color: c.textPrimary, fontSize: 15, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
          ),
        ],
      );

  Widget _specTable(KaraColors c, Map specs) {
    final entries = specs.entries.toList();
    return Container(
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.cardBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: List.generate(entries.length, (i) {
          final e = entries[i];
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: i.isOdd ? c.surface.withValues(alpha: 0.5) : Colors.transparent,
              border: i == entries.length - 1 ? null : Border(bottom: BorderSide(color: c.cardBorder)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${e.key}',
                    style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Estedad'),
                  ),
                ),
                Expanded(
                  child: Text(
                    '${e.value}',
                    textAlign: TextAlign.end,
                    style: TextStyle(
                        color: c.textPrimary, fontSize: 12, fontFamily: 'Estedad', fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _mapBlock(KaraColors c, String hood) {
    return Container(
      height: 150,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.cardBorder),
        gradient: LinearGradient(
          colors: [c.primary.withValues(alpha: 0.10), c.surface],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _GridPainter(c)),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.location_on_rounded, size: 38, color: c.primary),
                const SizedBox(height: 6),
                Text(
                  hood,
                  style: TextStyle(color: c.textPrimary, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                ),
                const SizedBox(height: 2),
                Text(
                  'مشاهده روی نقشه',
                  style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Estedad'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sellerCard(KaraColors c, dynamic seller) {
    final name = seller is Map ? _str(seller['name'], 'کاربر کارا') : 'کاربر کارا';
    final phone = seller is Map ? _str(seller['phone']) : '';
    final initials = name.trim().isEmpty ? '؟' : name.trim().substring(0, 1);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.cardBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              gradient: c.primaryGradient,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                initials,
                style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: TextStyle(color: c.textPrimary, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                ),
                const SizedBox(height: 2),
                Text(
                  phone.isEmpty ? 'شماره تماس ثبت نشده' : phone,
                  style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Estedad'),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: _callSeller,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: c.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.primary.withValues(alpha: 0.4)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.call_rounded, size: 15, color: c.primary),
                  const SizedBox(width: 5),
                  Text(
                    'تماس',
                    style: TextStyle(color: c.primary, fontSize: 11, fontFamily: 'Estedad', fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _chatSeller,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.cardBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.chat_bubble_outline_rounded, size: 15, color: c.textSecondary),
                  const SizedBox(width: 5),
                  Text(
                    'چت',
                    style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Estedad', fontWeight: FontWeight.bold),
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

class _GridPainter extends CustomPainter {
  final KaraColors c;
  _GridPainter(this.c);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = c.cardBorder.withValues(alpha: 0.6)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 32) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += 32) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _GridPainter oldDelegate) => false;
}

// ---------------------------------------------------------------------------
// Dynamic field registry (new ad form)
// ---------------------------------------------------------------------------

class _AdField {
  final String key;
  final String label;
  final String type; // text | number | dropdown | checkbox | textarea
  final List<String>? options;
  final bool required;
  final String? hint;

  const _AdField({
    required this.key,
    required this.label,
    required this.type,
    this.options,
    this.required = false,
    this.hint,
  });
}

const Map<String, List<_AdField>> _kFieldRegistry = {
  'realestate': [
    _AdField(key: 'area', label: 'متراژ', type: 'number', required: true, hint: 'مثال: ۸۵'),
    _AdField(key: 'build_year', label: 'سال ساخت', type: 'number', hint: 'مثال: ۱۴۰۲'),
    _AdField(
      key: 'property_type',
      label: 'نوع ملک',
      type: 'dropdown',
      required: true,
      options: ['آپارتمان', 'ویلایی', 'زمین', 'مغازه', 'دفتر'],
    ),
    _AdField(key: 'rooms', label: 'تعداد اتاق', type: 'number'),
    _AdField(key: 'floor', label: 'طبقه', type: 'number'),
    _AdField(key: 'parking', label: 'پارکینگ دارد', type: 'checkbox'),
    _AdField(key: 'elevator', label: 'آسانسور دارد', type: 'checkbox'),
  ],
  'cars': [
    _AdField(
      key: 'car_model',
      label: 'مدل خودرو',
      type: 'dropdown',
      required: true,
      options: ['پژو ۲۰۶', 'پژو ۲۰۷', 'سمند', 'دنا', 'شاهین', 'تیبا', 'پراید', 'سایر'],
    ),
    _AdField(key: 'car_year', label: 'سال ساخت', type: 'number', hint: 'مثال: ۱۴۰۲'),
    _AdField(key: 'mileage', label: 'کیلومتر راه‌رفته', type: 'number'),
    _AdField(key: 'car_condition', label: 'وضعیت', type: 'dropdown', options: ['نو', 'دست دوم']),
    _AdField(key: 'gearbox', label: 'گیربکس', type: 'dropdown', options: ['دستی', 'اتومات']),
    _AdField(key: 'color', label: 'رنگ', type: 'text'),
  ],
  'mobile': [
    _AdField(key: 'brand', label: 'برند', type: 'dropdown', required: true, options: ['سامسونگ', 'اپل', 'شیائومی', 'هواوی', 'سونی', 'نوکیا', 'موتورولا', 'سایر']),
    _AdField(key: 'model', label: 'مدل', type: 'text'),
    _AdField(key: 'storage', label: 'حافظه داخلی', type: 'text', hint: 'مثال: ۲۵۶ گیگ'),
    _AdField(key: 'ram', label: 'رم', type: 'text', hint: 'مثال: ۸ گیگ'),
    _AdField(key: 'color', label: 'رنگ', type: 'text'),
    _AdField(key: 'device_condition', label: 'وضعیت', type: 'dropdown', options: ['نو', 'کارکرده', 'در حد نو']),
  ],
  'electronics': [
    _AdField(key: 'brand', label: 'برند', type: 'dropdown', required: true, options: ['ایسوس', 'اچ‌پی', ' لنوو', 'دل', 'سونی', 'سامسونگ', 'جی‌ال‌ایکس', 'سایر']),
    _AdField(key: 'model', label: 'مدل', type: 'text'),
    _AdField(key: 'device_condition', label: 'وضعیت', type: 'dropdown', options: ['نو', 'کارکرده', 'در حد نو']),
    _AdField(key: 'warranty', label: 'گارانتی', type: 'text'),
  ],
  'home': [
    _AdField(key: 'brand', label: 'برند', type: 'text'),
    _AdField(key: 'device_condition', label: 'وضعیت', type: 'dropdown', options: ['نو', 'کارکرده', 'در حد نو']),
    _AdField(key: 'color', label: 'رنگ', type: 'text'),
  ],
  'clothes': [
    _AdField(key: 'size', label: 'سایز', type: 'dropdown', options: ['S', 'M', 'L', 'XL', 'XXL', 'بزرگ']),
    _AdField(key: 'gender', label: 'جنسیت', type: 'dropdown', options: ['مردانه', 'زنانه', 'بچگانه', 'مشترک']),
    _AdField(key: 'device_condition', label: 'وضعیت', type: 'dropdown', options: ['نو', 'کارکرده']),
  ],
  'jobs': [
    _AdField(key: 'job_title', label: 'عنوان شغل', type: 'text', required: true),
    _AdField(key: 'experience', label: 'سابقه کار', type: 'text', hint: 'مثال: ۳ سال'),
    _AdField(key: 'salary', label: 'حقوق پیشنهادی', type: 'text'),
    _AdField(key: 'work_type', label: 'نوع همکاری', type: 'dropdown', options: ['تمام‌وقت', 'پاره‌وقت', 'دورکاری', 'پروژه‌ای']),
  ],
  'services': [
    _AdField(key: 'service_type', label: 'نوع خدمت', type: 'text', required: true),
    _AdField(key: 'area', label: 'محدوده', type: 'text'),
    _AdField(key: 'availability', label: 'زمان در دسترس', type: 'dropdown', options: ['همه روزه', 'صبح', 'عصر', 'شب']),
  ],
  'pets': [
    _AdField(key: 'pet_type', label: 'نوع حیوان', type: 'dropdown', required: true, options: ['سگ', 'گربه', 'پرنده', 'خرگوش', 'ماهی', 'سایر']),
    _AdField(key: 'age', label: 'سن', type: 'text'),
    _AdField(key: 'gender', label: 'جنسیت', type: 'dropdown', options: ['نر', 'ماده']),
  ],
  'other': [
    _AdField(key: 'brand', label: 'برند / سازنده', type: 'text'),
    _AdField(key: 'device_condition', label: 'وضعیت', type: 'dropdown', options: ['نو', 'کارکرده', 'در حد نو']),
  ],
};

// ---------------------------------------------------------------------------
// New ad form
// ---------------------------------------------------------------------------

class _NewAdForm extends StatefulWidget {
  const _NewAdForm();

  @override
  State<_NewAdForm> createState() => _NewAdFormState();
}

class _NewAdFormState extends State<_NewAdForm> {
  final PageController _pageCtrl = PageController();
  final ImagePicker _picker = ImagePicker();
  final Map<String, TextEditingController> _controllers = {};

  int _step = 0;
  String? _category;
  final Map<String, dynamic> _values = {};
  final List<String> _photos = [];

  String? _city;
  String? _neighborhood;

  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _priceCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();

  bool _submitting = false;
  String? _error;

  static const int _minPhotos = 10;

  @override
  void dispose() {
    _pageCtrl.dispose();
    _titleCtrl.dispose();
    _priceCtrl.dispose();
    _descCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    for (final ctrl in _controllers.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  TextEditingController _ctrlFor(String key) {
    return _controllers.putIfAbsent(key, () => TextEditingController());
  }

  // ------------------------------------------------------------------ photos

  Future<void> _pickPhoto() async {
    try {
      final picked = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 82);
      if (picked == null) return;
      setState(() {
        _photos.add(picked.path);
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      final c = KaraColors.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('انتخاب عکس ممکن نشد', style: TextStyle(fontFamily: 'Estedad')),
          backgroundColor: c.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _removePhoto(int index) {
    setState(() => _photos.removeAt(index));
  }

  // ------------------------------------------------------------------ steps

  Future<void> _goToStep(int step) async {
    setState(() => _step = step);
    await _pageCtrl.animateToPage(
      step,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  bool _validateStep(int step) {
    if (step == 0 && _category == null) {
      setState(() => _error = 'یک دسته‌بندی انتخاب کنید.');
      return false;
    }
    if (step == 1) {
      if (_titleCtrl.text.trim().isEmpty) {
        setState(() => _error = 'عنوان آگهی را وارد کنید.');
        return false;
      }
      for (final field in _fieldsFor(_category)) {
        if (!field.required) continue;
        final v = _values[field.key];
        if (v == null || (v is String && v.trim().isEmpty)) {
          setState(() => _error = 'فیلد «${field.label}» الزامی است.');
          return false;
        }
      }
    }
    if (step == 3) {
      if (_titleCtrl.text.trim().isEmpty) {
        setState(() => _error = 'عنوان آگهی را وارد کنید.');
        return false;
      }
      if (_city == null || _city!.isEmpty) {
        setState(() => _error = 'شهر را انتخاب کنید.');
        return false;
      }
      if (_descCtrl.text.trim().isEmpty) {
        setState(() => _error = 'توضیحات آگهی را بنویسید.');
        return false;
      }
    }
    setState(() => _error = null);
    return true;
  }

  List<_AdField> _fieldsFor(String? category) {
    if (category == null) return const [];
    return _kFieldRegistry[category] ?? const [];
  }

  void _next() {
    if (!_validateStep(_step)) return;
    if (_step < 3) {
      _goToStep(_step + 1);
    } else {
      _submit();
    }
  }

  Future<void> _submit() async {
    if (!_validateStep(3)) return;
    setState(() {
      _submitting = true;
      _error = null;
    });

    final app = context.read<AppProvider>();
    final price = int.tryParse(
          _priceCtrl.text
              .replaceAll(',', '')
              .replaceAll('۰', '0')
              .replaceAll('۱', '1')
              .replaceAll('۲', '2')
              .replaceAll('۳', '3')
              .replaceAll('۴', '4')
              .replaceAll('۵', '5')
              .replaceAll('۶', '6')
              .replaceAll('۷', '7')
              .replaceAll('۸', '8')
              .replaceAll('۹', '9')
              .trim(),
        ) ??
        0;

    final specs = <String, dynamic>{};
    final specsFa = <String, dynamic>{};
    for (final field in _fieldsFor(_category)) {
      final v = _values[field.key];
      if (v != null) {
        specs[field.key] = v;
        specsFa[field.label] = v;
      }
    }

    final payload = <String, dynamic>{
      'category': _category,
      'title': _titleCtrl.text.trim(),
      'price': price,
      'city': _city ?? '',
      'neighborhood': _neighborhood ?? '',
      'description': _descCtrl.text.trim(),
      'contact_name': _nameCtrl.text.trim(),
      'contact_phone': _phoneCtrl.text.trim(),
      'specs': specs,
      'specs_labels': specsFa,
      'images_count': _photos.length,
      'below_minimum_photos': _photos.length < _minPhotos,
    };

    try {
      final res = await app.api.createClassified(payload);
      final rawId = res['id'] ?? res['classified_id'];
      final id = rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');
      if (id != null && _photos.isNotEmpty) {
        try {
          await app.api.createClassifiedPhotos(id, _photos);
        } catch (_) {
          // Photos could not be uploaded; the ad itself is already created.
        }
      }
      if (!mounted) return;
      final c = KaraColors.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _photos.length < _minPhotos
                ? 'آگهی ثبت شد (کمتر از حداقل عکس)'
                : 'آگهی شما با موفقیت ثبت شد',
            style: const TextStyle(fontFamily: 'Estedad'),
          ),
          backgroundColor: c.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = 'ثبت آگهی ناموفق بود. لطفاً دوباره تلاش کنید.';
      });
    }
  }

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    const titles = ['دسته‌بندی', 'مشخصات', 'تصاویر', 'جزئیات و انتشار'];

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.bg,
        surfaceTintColor: Colors.transparent,
        title: const Text('ثبت آگهی جدید'),
        centerTitle: true,
      ),
      body: Column(
        children: [
          _stepIndicator(c, titles),
          if (_error != null)
            Container(
              margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: c.danger.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.danger.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline_rounded, size: 16, color: c.danger),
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
          Expanded(
            child: PageView(
              controller: _pageCtrl,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _stepCategory(c),
                _stepFields(c),
                _stepPhotos(c),
                _stepDetails(c),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        decoration: BoxDecoration(
          color: c.surface,
          border: Border(top: BorderSide(color: c.cardBorder)),
        ),
        child: Row(
          children: [
            if (_step > 0) ...[
              GestureDetector(
                onTap: () => _goToStep(_step - 1),
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: c.cardBorder),
                  ),
                  child: Icon(Icons.arrow_forward_rounded, color: c.textSecondary),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: GestureDetector(
                onTap: _submitting ? null : _next,
                child: Container(
                  height: 52,
                  decoration: BoxDecoration(gradient: c.primaryGradient, borderRadius: BorderRadius.circular(16)),
                  child: Center(
                    child: _submitting
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                          )
                        : Text(
                            _step == 3 ? 'ثبت آگهی' : 'مرحله بعد',
                            style: const TextStyle(
                                color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepIndicator(KaraColors c, List<String> titles) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
      child: Row(
        children: List.generate(titles.length, (i) {
          final done = i < _step;
          final active = i == _step;
          return Expanded(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: done || active ? c.primary : c.surface,
                          border: Border.all(color: done || active ? c.primary : c.cardBorder),
                        ),
                        child: Center(
                          child: done
                              ? const Icon(Icons.check_rounded, size: 13, color: Colors.white)
                              : Text(
                                  formatFa(i + 1),
                                  style: TextStyle(
                                    color: active ? Colors.white : c.textSecondary,
                                    fontSize: 10,
                                    fontFamily: 'Estedad',
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                      ),
                      if (i < titles.length - 1)
                        Expanded(
                          child: Container(
                            height: 2,
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            decoration: BoxDecoration(
                              color: done ? c.primary : c.cardBorder,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    titles[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: active ? c.primary : c.textSecondary,
                      fontSize: 10,
                      fontFamily: 'Estedad',
                      fontWeight: active ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _stepCategory(KaraColors c) {
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.95,
      ),
      itemCount: _kCategories.length - 1,
      itemBuilder: (context, i) {
        final cat = _kCategories[i + 1];
        final selected = _category == cat.id;
        return GestureDetector(
          onTap: () => setState(() {
            _category = cat.id;
            _values.clear();
            for (final ctrl in _controllers.values) {
              ctrl.clear();
            }
            _error = null;
          }),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            decoration: BoxDecoration(
              gradient: selected ? c.primaryGradient : null,
              color: selected ? null : c.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: selected ? c.primary : c.cardBorder),
              boxShadow: selected ? c.shadow : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(cat.icon, size: 28, color: selected ? Colors.white : c.primary),
                const SizedBox(height: 10),
                Text(
                  cat.label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? Colors.white : c.textPrimary,
                    fontSize: 12,
                    fontFamily: 'Estedad',
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _stepFields(KaraColors c) {
    final fields = _fieldsFor(_category);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Text(
          'عنوان آگهی',
          style: TextStyle(color: c.textPrimary, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _titleCtrl,
          style: TextStyle(color: c.textPrimary, fontFamily: 'Estedad', fontSize: 13),
          decoration: InputDecoration(
            hintText: 'مثال: آپارتمان ۸۵ متری در سعادت‌آباد',
            hintStyle: TextStyle(color: c.textSecondary, fontFamily: 'Estedad', fontSize: 12),
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          ),
        ),
        const SizedBox(height: 22),
        Text(
          'مشخصات ${_category != null ? _catOf(_category!).label : ''}',
          style: TextStyle(color: c.textPrimary, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
        ),
        const SizedBox(height: 4),
        Text(
          'فیلدها بر اساس دسته‌بندی انتخابی شما نمایش داده می‌شوند.',
          style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Estedad'),
        ),
        const SizedBox(height: 14),
        if (fields.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.cardBorder),
            ),
            child: Text(
              'برای این دسته‌بندی فیلد اختصاصی تعریف نشده است. در مرحله بعد جزئیات را وارد کنید.',
              style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Estedad'),
            ),
          ),
        ...fields.map((f) => _buildField(c, f)),
      ],
    );
  }

  Widget _buildField(KaraColors c, _AdField f) {
    switch (f.type) {
      case 'dropdown':
        final current = _values[f.key] as String?;
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _fieldLabel(c, f),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: current,
                isExpanded: true,
                dropdownColor: c.surface,
                style: TextStyle(color: c.textPrimary, fontFamily: 'Estedad', fontSize: 13),
                decoration: InputDecoration(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  hintText: f.label,
                  hintStyle: TextStyle(color: c.textSecondary, fontFamily: 'Estedad', fontSize: 13),
                ),
                items: (f.options ?? const <String>[])
                    .map((o) => DropdownMenuItem<String>(
                          value: o,
                          child: Text(o, style: TextStyle(color: c.textPrimary, fontFamily: 'Estedad', fontSize: 13)),
                        ))
                    .toList(),
                onChanged: (v) => setState(() => _values[f.key] = v),
              ),
            ],
          ),
        );
      case 'checkbox':
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Container(
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.cardBorder),
            ),
            child: SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
              value: _values[f.key] == true,
              onChanged: (v) => setState(() => _values[f.key] = v),
              activeColor: c.primary,
              title: Text(
                f.label,
                style: TextStyle(color: c.textPrimary, fontSize: 13, fontFamily: 'Estedad'),
              ),
            ),
          ),
        );
      case 'textarea':
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _fieldLabel(c, f),
              const SizedBox(height: 8),
              TextField(
                controller: _ctrlFor(f.key),
                maxLines: 4,
                style: TextStyle(color: c.textPrimary, fontFamily: 'Estedad', fontSize: 13),
                decoration: InputDecoration(
                  hintText: f.hint ?? f.label,
                  hintStyle: TextStyle(color: c.textSecondary, fontFamily: 'Estedad', fontSize: 12),
                ),
                onChanged: (v) => _values[f.key] = v,
              ),
            ],
          ),
        );
      default:
        final isNumber = f.type == 'number';
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _fieldLabel(c, f),
              const SizedBox(height: 8),
              TextField(
                controller: _ctrlFor(f.key),
                keyboardType: isNumber ? TextInputType.number : TextInputType.text,
                style: TextStyle(color: c.textPrimary, fontFamily: 'Estedad', fontSize: 13),
                decoration: InputDecoration(
                  hintText: f.hint ?? f.label,
                  hintStyle: TextStyle(color: c.textSecondary, fontFamily: 'Estedad', fontSize: 12),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                ),
                onChanged: (v) => _values[f.key] = v,
              ),
            ],
          ),
        );
    }
  }

  Widget _fieldLabel(KaraColors c, _AdField f) {
    return Row(
      children: [
        Text(
          f.label,
          style: TextStyle(color: c.textPrimary, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
        ),
        if (f.required)
          Text(
            ' *',
            style: TextStyle(color: c.danger, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
          ),
      ],
    );
  }

  Widget _stepPhotos(KaraColors c) {
    final remaining = _minPhotos - _photos.length;
    final warn = _photos.length < _minPhotos;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'تصاویر آگهی',
              style: TextStyle(color: c.textPrimary, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
            ),
            Text(
              '${formatFa(_photos.length)} از ${formatFa(_minPhotos)} عکس',
              style: TextStyle(
                color: warn ? c.danger : c.success,
                fontSize: 12,
                fontFamily: 'Estedad',
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'برای آگهی‌های پرطرفدار حداقل ۱۰ عکس باکیفیت توصیه می‌شود.',
          style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Estedad'),
        ),
        const SizedBox(height: 14),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1,
          ),
          itemCount: _minPhotos,
          itemBuilder: (context, i) {
            if (i < _photos.length) {
              return Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.file(
                      File(_photos[i]),
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(color: c.surface, child: Icon(Icons.broken_image_rounded, color: c.textSecondary)),
                    ),
                  ),
                  Positioned(
                    top: 4,
                    left: 4,
                    child: GestureDetector(
                      onTap: () => _removePhoto(i),
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.close_rounded, size: 14, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              );
            }
            return GestureDetector(
              onTap: _pickPhoto,
              child: Container(
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: c.cardBorder, width: 1.2),
                ),
                child: Center(
                  child: Icon(Icons.add_a_photo_rounded, color: c.textSecondary, size: 24),
                ),
              ),
            );
          },
        ),
        if (warn) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: c.danger.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: c.danger.withValues(alpha: 0.4)),
            ),
            child: Row(
              children: [
                Icon(Icons.warning_amber_rounded, size: 18, color: c.danger),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${formatFa(remaining)} عکس دیگر لازم است. ثبت آگهی بدون حداقل عکس ممکن است امکان‌پذیر نباشد.',
                    style: TextStyle(color: c.danger, fontSize: 11, fontFamily: 'Estedad'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _stepDetails(KaraColors c) {
    final neighborhoods = _neighborhoodsOf(_city);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Text('موقعیت', style: TextStyle(color: c.textPrimary, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: _city,
          isExpanded: true,
          dropdownColor: c.surface,
          style: TextStyle(color: c.textPrimary, fontFamily: 'Estedad', fontSize: 13),
          decoration: InputDecoration(
            prefixIcon: Icon(Icons.location_city_rounded, color: c.textSecondary, size: 20),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            hintText: 'شهر را انتخاب کنید',
            hintStyle: TextStyle(color: c.textSecondary, fontFamily: 'Estedad', fontSize: 13),
          ),
          items: _cityNames()
              .map((name) => DropdownMenuItem<String>(
                    value: name,
                    child: Text(name, style: TextStyle(color: c.textPrimary, fontFamily: 'Estedad', fontSize: 13)),
                  ))
              .toList(),
          onChanged: (v) => setState(() {
            _city = v;
            _neighborhood = null;
          }),
        ),
        const SizedBox(height: 14),
        DropdownButtonFormField<String>(
          value: _neighborhood,
          isExpanded: true,
          dropdownColor: c.surface,
          style: TextStyle(color: c.textPrimary, fontFamily: 'Estedad', fontSize: 13),
          decoration: InputDecoration(
            prefixIcon: Icon(Icons.map_rounded, color: c.textSecondary, size: 20),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            hintText: _city == null ? 'ابتدا شهر را انتخاب کنید' : 'محله را انتخاب کنید',
            hintStyle: TextStyle(color: c.textSecondary, fontFamily: 'Estedad', fontSize: 13),
          ),
          items: neighborhoods
              .map((name) => DropdownMenuItem<String>(
                    value: name,
                    child: Text(name, style: TextStyle(color: c.textPrimary, fontFamily: 'Estedad', fontSize: 13)),
                  ))
              .toList(),
          onChanged: _city == null ? null : (v) => setState(() => _neighborhood = v),
        ),
        const SizedBox(height: 18),
        Text('قیمت (تومان)', style: TextStyle(color: c.textPrimary, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
        const SizedBox(height: 8),
        TextField(
          controller: _priceCtrl,
          keyboardType: TextInputType.number,
          style: TextStyle(color: c.textPrimary, fontFamily: 'Estedad', fontSize: 13),
          decoration: InputDecoration(
            hintText: 'برای قیمت توافقی عدد ۰ را وارد کنید',
            hintStyle: TextStyle(color: c.textSecondary, fontFamily: 'Estedad', fontSize: 12),
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          ),
        ),
        const SizedBox(height: 18),
        Text('توضیحات', style: TextStyle(color: c.textPrimary, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
        const SizedBox(height: 8),
        TextField(
          controller: _descCtrl,
          maxLines: 5,
          style: TextStyle(color: c.textPrimary, fontFamily: 'Estedad', fontSize: 13, height: 1.8),
          decoration: InputDecoration(
            hintText: 'جزئیات بیشتری درباره آگهی بنویسید...',
            hintStyle: TextStyle(color: c.textSecondary, fontFamily: 'Estedad', fontSize: 12),
          ),
        ),
        const SizedBox(height: 18),
        Text('اطلاعات تماس', style: TextStyle(color: c.textPrimary, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
        const SizedBox(height: 8),
        TextField(
          controller: _nameCtrl,
          style: TextStyle(color: c.textPrimary, fontFamily: 'Estedad', fontSize: 13),
          decoration: InputDecoration(
            hintText: 'نام و نام خانوادگی',
            hintStyle: TextStyle(color: c.textSecondary, fontFamily: 'Estedad', fontSize: 12),
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _phoneCtrl,
          keyboardType: TextInputType.phone,
          style: TextStyle(color: c.textPrimary, fontFamily: 'Estedad', fontSize: 13),
          decoration: InputDecoration(
            hintText: 'شماره تماس',
            hintStyle: TextStyle(color: c.textSecondary, fontFamily: 'Estedad', fontSize: 12),
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          ),
        ),
        if (_photos.length < _minPhotos) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: c.warning.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: c.warning.withValues(alpha: 0.4)),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded, size: 16, color: c.warning),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'آگهی با ${formatFa(_photos.length)} عکس ثبت می‌شود (کمتر از حداقل).',
                    style: TextStyle(color: c.warning, fontSize: 11, fontFamily: 'Estedad'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Demo data
// ---------------------------------------------------------------------------

List<Map<String, dynamic>> _demoAds() {
  final now = DateTime.now();
  return [
    {
      'id': 1,
      'title': 'آپارتمان ۸۵ متری برج ستاره',
      'price': 4200000000,
      'city': 'تهران',
      'neighborhood': 'سعادت‌آباد',
      'category': 'realestate',
      'featured': true,
      'favorite': false,
      'description': 'آپارتمان لوکس ۸۵ متری در طبقه هشتم برج ستاره، نورگیر کامل، ویوی باز، پارکینگ اختصاصی و آسانسور، نزدیک به مراکز خرید و دسترسی آسان به بزرگراه.',
      'images': <String>[],
      'specs': {'متراژ': '۸۵ متر', 'سال ساخت': '۱۳۹۸', 'نوع ملک': 'آپارتمان', 'تعداد اتاق': '۳', 'پارکینگ': 'دارد', 'آسانسور': 'دارد'},
      'created_at': now.subtract(const Duration(hours: 2)).toIso8601String(),
      'seller': {'name': 'امیر رضایی', 'phone': '09121234567'},
    },
    {
      'id': 2,
      'title': 'پراید ۱۴۰۲ مدل تیپ ۲ بیمه کامل',
      'price': 580000000,
      'city': 'اصفهان',
      'neighborhood': 'مرداویج',
      'category': 'cars',
      'featured': false,
      'favorite': true,
      'description': 'پراید یک سالگی بدون تصادف، بیمه یک ساله، سرویس دوره‌ای انجام شده، لاستیک نو و کاملاً فنی سالم.',
      'images': <String>[],
      'specs': {'مدل خودرو': 'پژو ۲۰۶', 'سال ساخت': '۱۴۰۲', 'کیلومتر راه‌رفته': '۲۵,۰۰۰', 'وضعیت': 'دست دوم', 'گیربکس': 'دستی', 'رنگ': 'سفید'},
      'created_at': now.subtract(const Duration(minutes: 35)).toIso8601String(),
      'seller': {'name': 'حسین مرادی', 'phone': '09351112233'},
    },
    {
      'id': 3,
      'title': 'آیفون ۱۵ پرو مکس ۲۵۶ گیگ',
      'price': 82000000,
      'city': 'تهران',
      'neighborhood': 'ونک',
      'category': 'mobile',
      'featured': true,
      'favorite': false,
      'description': 'آیفون ۱۵ پرو مکس ۲۵۶ گیگ، رجیستری، بدون خط و خش، گارانتی شرکتی، با جعبه و کابل اصلی.',
      'images': <String>[],
      'specs': {'برند': 'اپل', 'مدل': '۱۵ پرو مکس', 'حافظه داخلی': '۲۵۶ گیگ', 'رم': '۸ گیگ', 'رنگ': 'تیتانیوم طبیعی', 'وضعیت': 'کارکرده'},
      'created_at': now.subtract(const Duration(days: 1, hours: 4)).toIso8601String(),
      'seller': {'name': 'سارا احمدی', 'phone': '09197778899'},
    },
    {
      'id': 4,
      'title': 'لپ‌تاپ ایسوس TUF RTX4060',
      'price': 54000000,
      'city': 'شیراز',
      'neighborhood': 'قصرالدشت',
      'category': 'electronics',
      'featured': false,
      'favorite': false,
      'description': 'لپ‌تاپ گیمینگ ایسوس TUF با پردازنده Core i7 و گرافیک RTX 4060، رم ۱۶ گیگ، تازه تعویض شده و کارکرده بسیار کم.',
      'images': <String>[],
      'specs': {'برند': 'ایسوس', 'مدل': 'TUF Gaming A15', 'وضعیت': 'در حد نو', 'گارانتی': '۶ ماه'},
      'created_at': now.subtract(const Duration(days: 3)).toIso8601String(),
      'seller': {'name': 'محمد کریمی', 'phone': '09123456789'},
    },
    {
      'id': 5,
      'title': 'مبل راحتی ۷ نفره با روکش چرم',
      'price': 28000000,
      'city': 'مشهد',
      'neighborhood': 'احمدآباد',
      'category': 'home',
      'featured': false,
      'favorite': false,
      'description': 'مبل راحتی ۷ نفره روکش چرم طبیعی، اسفنج سالم و سالم، قابل استفاده در آپارتمان و ویلا.',
      'images': <String>[],
      'specs': {'برند': 'صنایع چوب آریا', 'وضعیت': 'در حد نو', 'رنگ': 'قهوه‌ای'},
      'created_at': now.subtract(const Duration(days: 6)).toIso8601String(),
      'seller': {'name': 'زهرا کاظمی', 'phone': '09365554433'},
    },
    {
      'id': 6,
      'title': 'استخدام برنامه‌نویس Flutter',
      'price': 0,
      'city': 'تهران',
      'neighborhood': 'دورهمی',
      'category': 'jobs',
      'featured': true,
      'favorite': false,
      'description': 'یک شرکت فناوری به برنامه‌نویس Flutter با حداقل ۳ سال سابقه نیاز دارد. دورکاری یا حضوری، بیمه و بیمه تکمیلی، پروژه‌های متنوع.',
      'images': <String>[],
      'specs': {'عنوان شغل': 'برنامه‌نویس Flutter', 'سابقه کار': '۳ سال', 'حقوق پیشنهادی': 'توافقی', 'نوع همکاری': 'تمام‌وقت'},
      'created_at': now.subtract(const Duration(days: 1)).toIso8601String(),
      'seller': {'name': 'استخدام کارا', 'phone': '02191000000'},
    },
    {
      'id': 7,
      'title': 'نصب و تعمیر کولر گازی در محل',
      'price': 450000,
      'city': 'کرج',
      'neighborhood': 'گوهردشت',
      'category': 'services',
      'featured': false,
      'favorite': false,
      'description': 'نصب، سرویس و شارژ گاز کولر گازی اسپلیت و کولر آبی با ضمانت خدمات، حضور سریع در کرج و شهرهای اطراف.',
      'images': <String>[],
      'specs': {'نوع خدمت': 'نصب و تعمیر کولر گازی', 'محدوده': 'کرج و حومه', 'زمان در دسترس': 'همه روزه'},
      'created_at': now.subtract(const Duration(hours: 9)).toIso8601String(),
      'seller': {'name': 'سرویس کارا', 'phone': '09121239988'},
    },
    {
      'id': 8,
      'title': 'کت و شلوار مردانه کلاسیک',
      'price': 3200000,
      'city': 'اصفهان',
      'neighborhood': 'چهارباغ',
      'category': 'clothes',
      'featured': false,
      'favorite': false,
      'description': 'کت و شلوار مردانه کلاسیک، پارچه پشمی، سایز L، کاملاً نو و پوشیده نشده.',
      'images': <String>[],
      'specs': {'سایز': 'L', 'جنسیت': 'مردانه', 'وضعیت': 'نو'},
      'created_at': now.subtract(const Duration(days: 9)).toIso8601String(),
      'seller': {'name': 'رضا صادقی', 'phone': '09129876543'},
    },
    {
      'id': 9,
      'title': 'گربه نر بهداشتی شیرازی',
      'price': 1500000,
      'city': 'تبریز',
      'neighborhood': 'ولیعصر',
      'category': 'pets',
      'featured': false,
      'favorite': false,
      'description': 'گربه نر شیرازی بهداشتی، واکسیناسیون شده،-socialized و آماده برای نگهداری در خانه.',
      'images': <String>[],
      'specs': {'نوع حیوان': 'گربه', 'سن': '۶ ماه', 'جنسیت': 'نر'},
      'created_at': now.subtract(const Duration(days: 12)).toIso8601String(),
      'seller': {'name': 'نگین توکلی', 'phone': '09354443322'},
    },
    {
      'id': 10,
      'title': 'صندلی اداری چرمی ارگونومیک',
      'price': 7800000,
      'city': 'یزد',
      'neighborhood': 'صفائیه',
      'category': 'other',
      'featured': false,
      'favorite': false,
      'description': 'صندلی اداری ارگونومیک با تنظیم ارتفاع، پشتی مش تنفسی و دسته‌های قابل تنظیم، مناسب کار طولانی.',
      'images': <String>[],
      'specs': {'برند / سازنده': 'ایران‌چوب', 'وضعیت': 'کارکرده'},
      'created_at': now.subtract(const Duration(days: 20)).toIso8601String(),
      'seller': {'name': 'فروشگاه کارا', 'phone': '02155667788'},
    },
  ];
}
