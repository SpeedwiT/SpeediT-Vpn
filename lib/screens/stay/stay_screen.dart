import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../widgets/kara_kit.dart';

/// رزرو اقامت — hotels, villas and short stays.
///
/// The list, the detail page, the Jalali date picker and the booking are all
/// served by `/api/hotels*`. A confirmed booking returns a voucher code that
/// the guest shows at the property; the same bookings list is available in the
/// "my bookings" tab.
class StayScreen extends StatefulWidget {
  const StayScreen({super.key});

  @override
  State<StayScreen> createState() => _StayScreenState();
}

class _StayScreenState extends State<StayScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  List<Map<String, dynamic>> _listings = [];
  List<Map<String, dynamic>> _bookings = [];
  List<String> _cities = [];
  bool _loading = true;
  String? _error;
  String _city = '';

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn) {
      setState(() {
        _loading = false;
        _error = 'برای دیدن اقامتگاه‌ها و رزرو، ابتدا وارد حساب خود شوید.';
      });
      return;
    }
    try {
      final data = await app.api.getHotels(city: _city.isEmpty ? null : _city);
      if (!mounted) return;
      setState(() {
        _listings = _list(data['items']);
        final raw = data['cities'];
        _cities = raw is List ? raw.map((e) => '$e').toList() : [];
        _error = null;
        _loading = false;
      });
      _loadBookings();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'دریافت اقامتگاه‌ها ممکن نشد. اتصال اینترنت را بررسی کنید.';
        _loading = false;
      });
    }
  }

  Future<void> _loadBookings() async {
    final app = context.read<AppProvider>();
    try {
      final data = await app.api.getBookings();
      if (!mounted) return;
      setState(() => _bookings = _list(data['items']));
    } catch (_) {
      // A failed bookings fetch must not break the listings screen.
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
        title: const Text('رزرو اقامت', style: TextStyle(fontFamily: 'Estedad', fontWeight: FontWeight.bold)),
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
          : Column(
              children: [
                TabBar(
                  controller: _tabCtrl,
                  labelColor: c.primary,
                  unselectedLabelColor: c.textSecondary,
                  indicatorColor: c.primary,
                  indicatorWeight: 3,
                  labelStyle: const TextStyle(fontFamily: 'Estedad', fontWeight: FontWeight.bold, fontSize: 14),
                  unselectedLabelStyle: const TextStyle(fontFamily: 'Estedad', fontSize: 14),
                  tabs: const [Tab(text: 'اقامتگاه‌ها'), Tab(text: 'رزروهای من')],
                ),
                Expanded(
                  child: TabBarView(
                    controller: _tabCtrl,
                    children: [
                      _error != null && _listings.isEmpty
                          ? _ErrorView(message: _error!, onRetry: _load)
                          : _ListingsView(
                              listings: _listings,
                              cities: _cities,
                              selectedCity: _city,
                              onCity: (v) {
                                setState(() => _city = v);
                                _load();
                              },
                              onOpen: _openListing,
                            ),
                      _BookingsView(bookings: _bookings, onRefresh: _loadBookings),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  void _openListing(Map<String, dynamic> listing) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _StayDetail(listing: listing, onBooked: _loadBookings),
      ),
    );
  }
}

/// The list of properties.
class _ListingsView extends StatelessWidget {
  final List<Map<String, dynamic>> listings;
  final List<String> cities;
  final String selectedCity;
  final ValueChanged<String> onCity;
  final ValueChanged<Map<String, dynamic>> onOpen;

  const _ListingsView({
    required this.listings,
    required this.cities,
    required this.selectedCity,
    required this.onCity,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    if (listings.isEmpty) {
      return const KaraEmpty(
        icon: Icons.hotel_rounded,
        title: 'اقامتگاهی برای نمایش نیست',
        message: 'در حال حاضر اقامتگاهی فعال در این شهر ثبت نشده است. کمی دیگر سر بزنید.',
      );
    }
    return RefreshIndicator(
      onRefresh: () async {},
      color: c.primary,
      backgroundColor: c.card,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          if (cities.isNotEmpty) ...[
            SizedBox(
              height: 42,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  KaraFilterTab(label: 'همه شهرها', selected: selectedCity.isEmpty, onTap: () => onCity('')),
                  ...cities.map((city) => Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: KaraFilterTab(
                          label: city,
                          selected: selectedCity == city,
                          onTap: () => onCity(city),
                        ),
                      )),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          ...List.generate(listings.length, (i) {
            final item = listings[i];
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _ListingCard(item: item, onTap: () => onOpen(item))
                  .animate(delay: (i * 60).ms)
                  .fadeIn(duration: 400.ms)
                  .slideY(begin: 0.09, end: 0, curve: Curves.easeOutCubic),
            );
          }),
        ],
      ),
    );
  }
}

/// A property card with its photo gallery.
class _ListingCard extends StatelessWidget {
  final Map<String, dynamic> item;
  final VoidCallback onTap;
  const _ListingCard({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final images = _list(item['images']);
    final price = num.tryParse('${item['price_per_night'] ?? 0}') ?? 0;
    final oldPrice = num.tryParse('${item['old_price'] ?? 0}') ?? 0;
    final discount = num.tryParse('${item['discount_percent'] ?? 0}') ?? 0;
    final rating = num.tryParse('${item['rating'] ?? 0}')?.toDouble() ?? 0;

    return KaraCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            child: SizedBox(
              height: 170,
              child: images.isEmpty
                  ? _NoPhoto(c: c)
                  : PageView.builder(
                      itemCount: images.length,
                      itemBuilder: (_, i) => CachedNetworkImage(
                        imageUrl: '${images[i]}',
                        fit: BoxFit.cover,
                        placeholder: (_, __) => _NoPhoto(c: c),
                        errorWidget: (_, __, ___) => _NoPhoto(c: c),
                      ),
                    ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${item['title'] ?? ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 15.5,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Estedad',
                        ),
                      ),
                    ),
                    if (rating > 0) ...[
                      const Icon(Icons.star_rounded, size: 16, color: Color(0xFFFFB800)),
                      const SizedBox(width: 3),
                      Text(
                        rating.toStringAsFixed(1),
                        style: TextStyle(color: c.textPrimary, fontSize: 12.5, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    Icon(Icons.place_rounded, size: 14, color: c.textSecondary),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        [item['city'], item['neighborhood']].where((e) => '$e'.isNotEmpty).join('، '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: c.textSecondary, fontSize: 12.5, fontFamily: 'Estedad'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    KaraChip(label: _kindLabel('${item['kind'] ?? ''}'), color: const Color(0xFF8B5CF6)),
                    const SizedBox(width: 6),
                    if (item['stars'] != null && '${item['stars']}' != '0')
                      KaraChip(label: '${item['stars']} ستاره', color: const Color(0xFFFFB800)),
                    const Spacer(),
                    if (discount > 0) ...[
                      Text(
                        karaDigits(karaMoney(oldPrice)),
                        style: TextStyle(
                          color: c.textSecondary,
                          fontSize: 11.5,
                          decoration: TextDecoration.lineThrough,
                          fontFamily: 'Estedad',
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      karaDigits(karaMoney(price)),
                      style: TextStyle(
                        color: c.primary,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Estedad',
                      ),
                    ),
                    const SizedBox(width: 3),
                    Text(
                      'تومان / شب',
                      style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Estedad'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The property detail page with the gallery, amenities, rooms and the booking sheet.
class _StayDetail extends StatefulWidget {
  final Map<String, dynamic> listing;
  final VoidCallback onBooked;
  const _StayDetail({required this.listing, required this.onBooked});

  @override
  State<_StayDetail> createState() => _StayDetailState();
}

class _StayDetailState extends State<_StayDetail> {
  final _galleryCtrl = PageController();

  @override
  void dispose() {
    _galleryCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final item = widget.listing;
    final images = _list(item['images']);
    final amenities = _list(item['amenities']);
    final labels = item['amenity_labels'];
    final rooms = _list(item['rooms']);
    final reviews = _list(item['reviews']);

    return Scaffold(
      backgroundColor: c.bg,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 280,
            pinned: true,
            backgroundColor: c.bg,
            foregroundColor: Colors.white,
            iconTheme: const IconThemeData(color: Colors.white),
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  if (images.isEmpty)
                    _NoPhoto(c: c)
                  else
                    PageView.builder(
                      itemCount: images.length,
                      controller: _galleryCtrl,
                      itemBuilder: (_, i) => CachedNetworkImage(
                        imageUrl: '${images[i]}',
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => _NoPhoto(c: c),
                      ),
                    ),
                  if (images.length > 1)
                    Positioned(
                      bottom: 16,
                      left: 0,
                      right: 0,
                      child: SmoothPageIndicator(
                        controller: _galleryCtrl,
                        count: images.length,
                        effect: const ExpandingDotsEffect(activeDotColor: Colors.white, dotColor: Colors.white38),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 110),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                Text(
                  '${item['title'] ?? ''}',
                  style: TextStyle(color: c.textPrimary, fontSize: 20, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.place_rounded, size: 15, color: c.textSecondary),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        '${item['address'] ?? item['city'] ?? ''}',
                        style: TextStyle(color: c.textSecondary, fontSize: 13, fontFamily: 'Estedad'),
                      ),
                    ),
                    if (item['rating'] != null && '${item['rating']}' != '0') ...[
                      const Icon(Icons.star_rounded, size: 16, color: Color(0xFFFFB800)),
                      const SizedBox(width: 3),
                      Text(
                        '${item['rating']}',
                        style: TextStyle(color: c.textPrimary, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    KaraChip(label: _kindLabel('${item['kind'] ?? ''}'), color: const Color(0xFF8B5CF6)),
                    const SizedBox(width: 6),
                    KaraChip(
                      label: 'تا ${item['max_guests'] ?? 1} مهمان',
                      icon: Icons.group_rounded,
                      color: const Color(0xFF3B82F6),
                    ),
                    if (item['stars'] != null && '${item['stars']}' != '0') ...[
                      const SizedBox(width: 6),
                      KaraChip(label: '${item['stars']} ستاره', color: const Color(0xFFFFB800)),
                    ],
                  ],
                ),
                if ('${item['description'] ?? ''}'.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  const KaraSectionTitle(title: 'درباره این اقامتگاه'),
                  Text(
                    '${item['description']}',
                    style: TextStyle(color: c.textSecondary, fontSize: 13.5, height: 2, fontFamily: 'Estedad'),
                  ),
                ],
                if (amenities.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  const KaraSectionTitle(title: 'امکانات'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: amenities.map((a) {
                      final name = labels is Map ? '${labels['$a'] ?? '$a'}' : '$a';
                      return KaraChip(label: name, icon: _amenityIcon('$a'), color: c.textSecondary);
                    }).toList(),
                  ),
                ],
                if (rooms.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  const KaraSectionTitle(title: 'اتاق‌ها و قیمت‌ها'),
                  ...rooms.map((r) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: KaraCard(
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(9),
                                decoration: BoxDecoration(
                                  color: c.primary.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(Icons.bed_rounded, size: 18, color: c.primary),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${r['name'] ?? ''}',
                                      style: TextStyle(color: c.textPrimary, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                                    ),
                                    if ('${r['description'] ?? ''}'.isNotEmpty)
                                      Text(
                                        '${r['description']}',
                                        style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Estedad'),
                                      ),
                                  ],
                                ),
                              ),
                              Text(
                                '${karaDigits(karaMoney(num.tryParse('${r['price'] ?? 0}') ?? 0))} تومان',
                                style: TextStyle(color: c.primary, fontSize: 13.5, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                              ),
                            ],
                          ),
                        ),
                      )),
                ],
                if (reviews.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  const KaraSectionTitle(title: 'نظیر مسافران'),
                  ...reviews.map((r) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: KaraCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${r['name'] ?? 'مسافر'}',
                                      style: TextStyle(color: c.textPrimary, fontSize: 13.5, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                                    ),
                                  ),
                                  ...List.generate(5, (i) {
                                    final on = i < (num.tryParse('${r['rating'] ?? 0}')?.round() ?? 0);
                                    return Icon(
                                      Icons.star_rounded,
                                      size: 14,
                                      color: on ? const Color(0xFFFFB800) : c.cardBorder,
                                    );
                                  }),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${r['text'] ?? ''}',
                                style: TextStyle(color: c.textSecondary, fontSize: 13, height: 1.8, fontFamily: 'Estedad'),
                              ),
                            ],
                          ),
                        ),
                      )),
                ],
              ]),
            ),
          ),
        ],
      ),
      bottomSheet: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: BoxDecoration(
          color: c.surface,
          border: Border(top: BorderSide(color: c.cardBorder)),
          boxShadow: c.shadow,
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    karaDigits(karaMoney(num.tryParse('${item['price_per_night'] ?? 0}') ?? 0)),
                    style: TextStyle(color: c.primary, fontSize: 19, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                  ),
                  Text(
                    'تومان به ازای هر شب',
                    style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Estedad'),
                  ),
                ],
              ),
              const SizedBox(width: 16),
              Expanded(
                child: KaraPrimaryButton(
                  label: 'رزرو و پرداخت',
                  icon: Icons.calendar_month_rounded,
                  onPressed: () => _openBooking(context, item, rooms),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openBooking(BuildContext context, Map<String, dynamic> item, List<Map<String, dynamic>> rooms) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _BookingSheet(listing: item, rooms: rooms, onDone: widget.onBooked),
    );
  }
}

/// The booking sheet: Jalali dates, room, guests and the total.
class _BookingSheet extends StatefulWidget {
  final Map<String, dynamic> listing;
  final List<Map<String, dynamic>> rooms;
  final VoidCallback onDone;
  const _BookingSheet({required this.listing, required this.rooms, required this.onDone});

  @override
  State<_BookingSheet> createState() => _BookingSheetState();
}

class _BookingSheetState extends State<_BookingSheet> {
  Jalali? _checkIn;
  Jalali? _checkOut;
  int _guests = 1;
  String _roomName = '';
  final _name = TextEditingController();
  final _phone = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  int get _nights {
    if (_checkIn == null || _checkOut == null) return 0;
    final diff = _checkOut!.toGregorian().toDateTime().difference(_checkIn!.toGregorian().toDateTime()).inDays;
    return diff < 0 ? 0 : diff;
  }

  int get _price {
    final base = int.tryParse('${widget.listing['price_per_night'] ?? 0}') ?? 0;
    if (_roomName.isEmpty) return base;
    for (final r in widget.rooms) {
      if ('${r['name']}' == _roomName) return int.tryParse('${r['price'] ?? base}') ?? base;
    }
    return base;
  }

  int get _total {
    final sub = _price * _nights;
    return sub + (sub * 9 ~/ 100);
  }

  Future<void> _pickDate({required bool checkIn}) async {
    final now = Jalali.now();
    final initial = checkIn ? (_checkIn ?? now) : (_checkOut ?? (now + 1));
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(initial.year, initial.month, initial.day),
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 1, now.month, now.day),
      helpText: checkIn ? 'انتخاب تاریخ ورود' : 'انتخاب تاریخ خروج',
      locale: const Locale('fa'),
    );
    if (picked == null) return;
    final j = Jalali.fromDateTime(picked);
    setState(() {
      if (checkIn) {
        _checkIn = j;
        if (_checkOut != null && _checkOut!.toGregorian().toDateTime().isBefore(picked)) {
          _checkOut = Jalali.fromDateTime(picked.add(const Duration(days: 1)));
        }
      } else {
        _checkOut = j;
      }
    });
  }

  Future<void> _submit() async {
    if (_checkIn == null || _checkOut == null || _nights < 1) {
      karaToast(context, 'تاریخ ورود و خروج را انتخاب کنید.', error: true);
      return;
    }
    final guests = _guests;
    if (guests > (num.tryParse('${widget.listing['max_guests'] ?? 1}') ?? 1)) {
      karaToast(context, 'تعداد مهمانان بیش از ظرفیت اقامتگاه است.', error: true);
      return;
    }
    setState(() => _sending = true);
    final app = context.read<AppProvider>();
    try {
      final data = await app.api.bookHotel({
        'listing_id': widget.listing['id'],
        'check_in': _checkIn!.toGregorian().toDateTime().toIso8601String().substring(0, 10),
        'check_out': _checkOut!.toGregorian().toDateTime().toIso8601String().substring(0, 10),
        'guests': guests,
        'room_name': _roomName,
        'guest_name': _name.text.trim(),
        'guest_phone': _phone.text.trim(),
      });
      if (!mounted) return;
      final code = '${data['voucher_code'] ?? data['booking']?['code'] ?? ''}';
      widget.onDone();
      karaToast(context, 'رزرو شما قطعی شد. کد واچر: $code');
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      karaToast(context, 'رزرو انجام نشد. دوباره تلاش کنید.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final maxGuests = num.tryParse('${widget.listing['max_guests'] ?? 1}') ?? 1;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          border: Border.all(color: c.cardBorder),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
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
                'رزرو ${widget.listing['title'] ?? ''}',
                style: TextStyle(color: c.textPrimary, fontSize: 17, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: _DateBox(
                      label: 'ورود',
                      value: _checkIn == null ? 'انتخاب تاریخ' : _jalaliLabel(_checkIn!),
                      onTap: () => _pickDate(checkIn: true),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _DateBox(
                      label: 'خروج',
                      value: _checkOut == null ? 'انتخاب تاریخ' : _jalaliLabel(_checkOut!),
                      onTap: () => _pickDate(checkIn: false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              KaraCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    Icon(Icons.group_rounded, size: 19, color: c.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'تعداد مهمانان',
                        style: TextStyle(color: c.textPrimary, fontSize: 13.5, fontFamily: 'Estedad'),
                      ),
                    ),
                    IconButton(
                      onPressed: _guests > 1 ? () => setState(() => _guests--) : null,
                      icon: Icon(Icons.remove_circle_outline_rounded, color: c.textSecondary),
                    ),
                    Text(
                      '$_guests',
                      style: TextStyle(color: c.textPrimary, fontSize: 16, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                    ),
                    IconButton(
                      onPressed: _guests < maxGuests ? () => setState(() => _guests++) : null,
                      icon: Icon(Icons.add_circle_outline_rounded, color: c.primary),
                    ),
                  ],
                ),
              ),
              if (widget.rooms.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  'انتخاب اتاق',
                  style: TextStyle(color: c.textSecondary, fontSize: 12.5, fontFamily: 'Estedad'),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    KaraChip(
                      label: 'اتاق پیش‌فرض',
                      color: _roomName.isEmpty ? c.primary : c.textSecondary,
                      filled: _roomName.isEmpty,
                      onTap: () => setState(() => _roomName = ''),
                    ),
                    ...widget.rooms.map((r) => KaraChip(
                          label: '${r['name'] ?? ''}',
                          color: _roomName == '${r['name']}' ? c.primary : c.textSecondary,
                          filled: _roomName == '${r['name']}',
                          onTap: () => setState(() => _roomName = '${r['name']}'),
                        )),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              TextField(
                controller: _name,
                style: TextStyle(color: c.textPrimary, fontSize: 14, fontFamily: 'Estedad'),
                decoration: const InputDecoration(labelText: 'نام و نام خانوادگی', hintText: 'نام کامل مهمان'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                style: TextStyle(color: c.textPrimary, fontSize: 14, fontFamily: 'Estedad'),
                decoration: const InputDecoration(labelText: 'شماره تماس', hintText: '۰۹۱۲۳۴۵۶۷۸۹'),
              ),
              const SizedBox(height: 18),
              KaraCard(
                fill: c.primary.withValues(alpha: 0.07),
                borderColor: c.primary.withValues(alpha: 0.35),
                child: Column(
                  children: [
                    _CostRow(label: 'قیمت هر شب', value: '${karaDigits(karaMoney(_price))} تومان'),
                    const SizedBox(height: 6),
                    _CostRow(label: 'تعداد شب', value: '${karaDigits(_nights)} شب'),
                    const SizedBox(height: 6),
                    _CostRow(label: 'مالیات (۹٪)', value: '${karaDigits(karaMoney(_price * _nights * 9 ~/ 100))} تومان'),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Divider(height: 1),
                    ),
                    _CostRow(
                      label: 'مبلغ قابل پرداخت',
                      value: '${karaDigits(karaMoney(_total))} تومان',
                      strong: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              KaraPrimaryButton(
                label: 'ثبت رزرو و دریافت واچر',
                icon: Icons.check_circle_rounded,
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

/// The user's own bookings.
class _BookingsView extends StatelessWidget {
  final List<Map<String, dynamic>> bookings;
  final VoidCallback onRefresh;
  const _BookingsView({required this.bookings, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    if (bookings.isEmpty) {
      return const KaraEmpty(
        icon: Icons.confirmation_number_rounded,
        title: 'رزروی ثبت نشده است',
        message: 'پس از رزرو، کد واچر و جزئیات اقامت شما در همین بخش نمایش داده می‌شود.',
      );
    }
    return RefreshIndicator(
      onRefresh: () async => onRefresh(),
      color: c.primary,
      backgroundColor: c.card,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: bookings.length,
        itemBuilder: (context, i) {
          final b = bookings[i];
          final total = num.tryParse('${b['total'] ?? 0}') ?? 0;
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: KaraCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.confirmation_number_rounded, size: 18, color: c.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${b['title'] ?? ''}',
                          style: TextStyle(color: c.textPrimary, fontSize: 14.5, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                        ),
                      ),
                      KaraChip(
                        label: '${b['status'] ?? ''}',
                        color: '${b['status']}' == 'confirmed' ? c.success : c.textSecondary,
                        filled: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'کد واچر: ${b['code'] ?? ''}',
                    style: TextStyle(color: c.primary, fontSize: 13.5, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                  ),
                  const SizedBox(height: 8),
                  _MetaRow(icon: Icons.login_rounded, text: 'ورود: ${b['check_in_jalali'] ?? ''}'),
                  _MetaRow(icon: Icons.logout_rounded, text: 'خروج: ${b['check_out_jalali'] ?? ''}'),
                  _MetaRow(icon: Icons.nights_stay_rounded, text: '${b['nights'] ?? 0} شب • ${b['guests'] ?? 1} مهمان'),
                  const SizedBox(height: 8),
                  Text(
                    '${karaDigits(karaMoney(total))} تومان',
                    style: TextStyle(color: c.textPrimary, fontSize: 14, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                  ),
                ],
              ),
            ),
          ).animate(delay: (i * 55).ms).fadeIn(duration: 340.ms).slideY(begin: 0.07, end: 0);
        },
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  final IconData icon;
  final String text;
  const _MetaRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(icon, size: 14, color: c.textSecondary),
          const SizedBox(width: 6),
          Text(text, style: TextStyle(color: c.textSecondary, fontSize: 12.5, fontFamily: 'Estedad')),
        ],
      ),
    );
  }
}

class _DateBox extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onTap;
  const _DateBox({required this.label, required this.value, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return KaraCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Estedad')),
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(Icons.calendar_today_rounded, size: 15, color: c.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  value,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: c.textPrimary, fontSize: 13, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CostRow extends StatelessWidget {
  final String label;
  final String value;
  final bool strong;
  const _CostRow({required this.label, required this.value, this.strong = false});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Row(
      children: [
        Text(
          label,
          style: TextStyle(
            color: strong ? c.textPrimary : c.textSecondary,
            fontSize: strong ? 14 : 12.5,
            fontWeight: strong ? FontWeight.bold : FontWeight.normal,
            fontFamily: 'Estedad',
          ),
        ),
        const Spacer(),
        Text(
          value,
          style: TextStyle(
            color: strong ? c.primary : c.textPrimary,
            fontSize: strong ? 16 : 13,
            fontWeight: strong ? FontWeight.bold : FontWeight.w600,
            fontFamily: 'Estedad',
          ),
        ),
      ],
    );
  }
}

class _NoPhoto extends StatelessWidget {
  final KaraColors c;
  const _NoPhoto({required this.c});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: c.card,
      alignment: Alignment.center,
      child: Icon(Icons.photo_camera_back_rounded, size: 40, color: c.textSecondary.withValues(alpha: 0.4)),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        KaraErrorBanner(message: message, onRetry: onRetry),
        const SizedBox(height: 20),
        const KaraEmpty(
          icon: Icons.hotel_rounded,
          title: 'اقامتگاهی در دسترس نیست',
          message: 'پس از برقراری ارتباط با سرور، اقامتگاه‌ها نمایش داده می‌شوند.',
        ),
      ],
    );
  }
}

String _jalaliLabel(Jalali j) =>
    '${karaDigits(j.year)}/${karaDigits(j.month.toString().padLeft(2, '0'))}/${karaDigits(j.day.toString().padLeft(2, '0'))}';

String _kindLabel(String kind) {
  switch (kind) {
    case 'villa':
      return 'ویلا';
    case 'apartment':
      return 'آپارتمان';
    case 'rest_house':
      return 'مهمانسرا';
    case 'suite':
      return 'سوئیت';
    default:
      return 'هتل';
  }
}

IconData _amenityIcon(String key) {
  switch (key) {
    case 'wifi':
      return Icons.wifi_rounded;
    case 'parking':
      return Icons.local_parking_rounded;
    case 'pool':
      return Icons.pool_rounded;
    case 'breakfast':
      return Icons.free_breakfast_rounded;
    case 'gym':
      return Icons.fitness_center_rounded;
    case 'kitchen':
      return Icons.kitchen_rounded;
    case 'ac':
      return Icons.ac_unit_rounded;
    case 'pet':
      return Icons.pets_rounded;
    default:
      return Icons.check_circle_outline_rounded;
  }
}

List<Map<String, dynamic>> _list(Object? raw) {
  if (raw is! List) return const [];
  return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
}
