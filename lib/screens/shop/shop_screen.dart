import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../services/api/kara_api_client.dart';
import '../../theme/kara/kara_colors.dart';
import '../../widgets/kara_kit.dart';

/// The app's own shop: the products the customer (the shop owner) registered themselves.
///
/// This is the independent selling path — it works with or without a bot license.
class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _products = [];
  Map<String, dynamic>? _orders;
  int? _categoryId;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final app = context.read<AppProvider>();
    setState(() => _loading = true);
    try {
      final cats = await app.api.getShopCategories();
      final items = (cats['items'] as List?) ?? const [];
      final categories = items.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      Map<String, dynamic> productsData = {'items': const []};
      Map<String, dynamic> ordersData = {'items': const []};
      if (categories.isNotEmpty) {
        final cid = _categoryId ?? categories.first['id'] as int;
        productsData = await app.api.getShopProducts(cid);
        _categoryId = cid;
      }
      if (app.isLoggedIn) {
        ordersData = await app.api.getMyShopOrders();
      }
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _products = (productsData['items'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? [];
        _orders = ordersData;
        _loading = false;
        _error = null;
      });
    } on KaraApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'ارتباط با سرور برقرار نشد.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final orders = ((_orders?['items'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.bg,
        elevation: 0,
        centerTitle: true,
        title: const Text('فروشگاه کارا', style: TextStyle(fontFamily: 'Estedad', fontSize: 16)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Colors.white24))
          : (_error != null)
              ? Padding(
                  padding: const EdgeInsets.all(16),
                  child: KaraErrorBanner(message: _error!, onRetry: _load),
                )
              : RefreshIndicator(
                  color: c.primary,
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                    children: [
                      if (_categories.isNotEmpty) ...[
                        KaraSectionTitle(title: 'دسته‌بندی‌ها', icon: Icons.category_rounded),
                        SizedBox(
                          height: 40,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: _categories.map((cat) {
                              final id = cat['id'] as int?;
                              return Padding(
                                padding: const EdgeInsets.only(left: 8),
                                child: KaraChip(
                                  label: '${cat['title'] ?? ''}',
                                  color: c.primary,
                                  filled: _categoryId == id,
                                  onTap: () {
                                    setState(() => _categoryId = id);
                                    _load();
                                  },
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      KaraSectionTitle(title: 'محصولات', icon: Icons.storefront_rounded),
                      if (_products.isEmpty)
                        const KaraEmpty(
                          icon: Icons.shopping_bag_outlined,
                          title: 'محصولی برای فروش نیست',
                          message: 'به‌زودی محصولات این فروشگاه اضافه می‌شود.',
                        )
                      else
                        ..._products.map((p) => _ProductTile(product: p)),
                      if (orders.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        KaraSectionTitle(title: 'سفارش‌های من', icon: Icons.receipt_long_rounded),
                        ...orders.map((o) => _OrderTile(order: o)),
                      ],
                    ],
                  ),
                ),
    );
  }
}

class _ProductTile extends StatelessWidget {
  final Map<String, dynamic> product;
  const _ProductTile({required this.product});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final price = product['price'];
    final stock = product['stock'];

    return KaraCard(
      margin: const EdgeInsets.only(bottom: 10),
      onTap: () => _buy(context),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: c.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.sell_rounded, color: Color(0xFFFF8A3D), size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${product['title'] ?? ''}',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Estedad',
                  ),
                ),
                if ('${product['description'] ?? ''}'.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      '${product['description']}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Estedad'),
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  '${price is int ? karaMoney(price) : 0} تومان'
                  '${stock == null ? '' : ' • موجودی: $stock'}',
                  style: TextStyle(color: c.primary, fontSize: 12, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_left_rounded, color: c.textSecondary, size: 20),
        ],
      ),
    );
  }

  Future<void> _buy(BuildContext context) async {
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn) {
      karaToast(context, 'برای خرید وارد حساب شوید.', error: true);
      return;
    }
    final id = int.tryParse('${product['id']}') ?? 0;
    String? input;
    try {
      final detail = await app.api.getShopProduct(id);
      final prompt = '${detail['input_prompt'] ?? ''}';
      if (prompt.isNotEmpty) {
        input = await _askInput(context, prompt);
        if (input == null) return;
      }
      final result = await app.api.buyShopProduct(id, customerInput: input);
      if (!context.mounted) return;
      karaToast(context, '${result['message'] ?? 'سفارش ثبت شد.'}');
    } on KaraApiException catch (e) {
      if (context.mounted) karaToast(context, e.message, error: true);
    } catch (_) {
      if (context.mounted) karaToast(context, 'خرید ناموفق بود.', error: true);
    }
  }

  Future<String?> _askInput(BuildContext context, String prompt) async {
    final ctrl = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: KaraColors.of(ctx).card,
        title: const Text('اطلاعات خریدار', style: TextStyle(fontFamily: 'Estedad', fontSize: 15)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: TextStyle(color: KaraColors.of(ctx).textPrimary, fontSize: 13.5, fontFamily: 'Estedad'),
          decoration: InputDecoration(
            hintText: prompt,
            hintStyle: TextStyle(color: KaraColors.of(ctx).textSecondary, fontSize: 12.5, fontFamily: 'Estedad'),
            filled: true,
            fillColor: KaraColors.of(ctx).bg,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('انصراف', style: TextStyle(fontFamily: 'Estedad')),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: const Text('ادامه', style: TextStyle(fontFamily: 'Estedad')),
          ),
        ],
      ),
    );
    ctrl.dispose();
    return result;
  }
}

class _OrderTile extends StatelessWidget {
  final Map<String, dynamic> order;
  const _OrderTile({required this.order});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final status = '${order['status'] ?? ''}';
    final delivery = '${order['delivery'] ?? ''}';
    final tone = status == 'active' ? c.success : (status == 'cancelled' ? c.danger : c.primary);

    return KaraCard(
      margin: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '#${order['id']} • ${order['title'] ?? ''}',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Estedad',
                  ),
                ),
              ),
              KaraChip(label: status, color: tone, filled: true),
            ],
          ),
          if (delivery.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: SelectableText(
                delivery,
                style: TextStyle(color: c.textPrimary, fontSize: 12, height: 1.8, fontFamily: 'Estedad'),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'در انتظار تحویل فروشنده',
                style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Estedad'),
              ),
            ),
        ],
      ),
    );
  }
}
