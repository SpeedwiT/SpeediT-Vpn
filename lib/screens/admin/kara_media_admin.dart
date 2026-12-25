import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';

/// پنل ادمین بخش مولتی‌مدیا (فیلم و کلیپ) با قابلیت اشتراک ماهانه و سوییچ رایگان انتخابی.
class KaraMediaAdminPanel extends StatefulWidget {
  const KaraMediaAdminPanel({super.key});

  @override
  State<KaraMediaAdminPanel> createState() => _KaraMediaAdminPanelState();
}

class _KaraMediaAdminPanelState extends State<KaraMediaAdminPanel> {
  bool _loading = true;
  bool _globalFree = false;
  final _globalPriceCtrl = TextEditingController();
  List<Map<String, dynamic>> _cats = [];
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _globalPriceCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await context.read<AppProvider>().api.get('/api/admin/media');
      if (!mounted) return;
      setState(() {
        _globalFree = res['global_free'] == true;
        _globalPriceCtrl.text = '${res['monthly_price'] ?? 0}';
        _cats = ((res['categories'] as List?) ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        _items = ((res['items'] as List?) ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _saveGlobal() async {
    await context.read<AppProvider>().api.post('/api/admin/media/settings', {
      'global_free': _globalFree,
      'monthly_price': int.tryParse(_globalPriceCtrl.text.trim()) ?? 0,
    });
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تنظیمات مولتی‌مدیا ذخیره شد.')),
    );
  }

  Future<void> _addCategory() async {
    final titleCtrl = TextEditingController();
    final priceCtrl = TextEditingController(text: '0');
    bool isFree = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('افزودن دسته‌بندی مولتی‌مدیا', style: TextStyle(fontFamily: 'Estedad')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'نام دسته / سریال')),
              TextField(
                controller: priceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'مبلغ اشتراک ماهانه (تومان)'),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('رایگان باشد', style: TextStyle(fontFamily: 'Estedad')),
                value: isFree,
                onChanged: (v) => setD(() => isFree = v),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ثبت')),
          ],
        ),
      ),
    );
    if (ok != true || titleCtrl.text.trim().isEmpty || !mounted) return;
    await context.read<AppProvider>().api.post('/api/admin/media/category', {
      'title': titleCtrl.text.trim(),
      'monthly_price': int.tryParse(priceCtrl.text.trim()) ?? 0,
      'is_free': isFree,
    });
    await _load();
  }

  Future<void> _addItem(String catId) async {
    final titleCtrl = TextEditingController();
    final urlCtrl = TextEditingController();
    bool isFree = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('افزودن فیلم / کلیپ', style: TextStyle(fontFamily: 'Estedad')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'عنوان ویدیو')),
              TextField(controller: urlCtrl, decoration: const InputDecoration(labelText: 'لینک مستقیم ویدیو')),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('این ویدیو رایگان باشد', style: TextStyle(fontFamily: 'Estedad')),
                value: isFree,
                onChanged: (v) => setD(() => isFree = v),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ثبت')),
          ],
        ),
      ),
    );
    if (ok != true || titleCtrl.text.trim().isEmpty || urlCtrl.text.trim().isEmpty || !mounted) return;
    await context.read<AppProvider>().api.post('/api/admin/media/item', {
      'category_id': catId,
      'title': titleCtrl.text.trim(),
      'url': urlCtrl.text.trim(),
      'is_free': isFree,
    });
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    if (_loading) return const Center(child: CircularProgressIndicator());
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('رایگان‌بودن کل بخش مولتی‌مدیا', style: TextStyle(fontFamily: 'Estedad', fontWeight: FontWeight.w700)),
          value: _globalFree,
          activeThumbColor: const Color(0xFFFF6B00),
          onChanged: (v) async {
            setState(() => _globalFree = v);
            await _saveGlobal();
          },
        ),
        TextField(
          controller: _globalPriceCtrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'قیمت اشتراک ماهانه کل آرشیو (تومان)',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF6B00), foregroundColor: Colors.white),
                onPressed: _saveGlobal,
                icon: const Icon(Icons.save_rounded),
                label: const Text('ذخیره تنظیمات', style: TextStyle(fontFamily: 'Estedad')),
              ),
            ),
            const SizedBox(width: 10),
            ElevatedButton.icon(
              onPressed: _addCategory,
              icon: const Icon(Icons.create_new_folder_rounded),
              label: const Text('دسته جدید', style: TextStyle(fontFamily: 'Estedad')),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (_cats.isEmpty)
          Text('هنوز دسته‌بندی مولتی‌مدیا ثبت نشده است.', style: TextStyle(fontFamily: 'Estedad', color: c.textSecondary))
        else
          for (final cat in _cats)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ExpansionTile(
                title: Text('${cat['title']}', style: const TextStyle(fontFamily: 'Estedad', fontWeight: FontWeight.w700)),
                subtitle: Text(
                  cat['is_free'] == true ? 'رایگان' : 'ماهانه: ${cat['monthly_price'] ?? 0} تومان',
                  style: const TextStyle(fontFamily: 'Estedad', fontSize: 12),
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.add_circle_outline_rounded, color: Color(0xFFFF6B00)),
                  onPressed: () => _addItem('${cat['id']}'),
                ),
                children: [
                  for (final it in _items.where((e) => '${e['category_id']}' == '${cat['id']}'))
                    ListTile(
                      dense: true,
                      leading: Icon(it['is_free'] == true ? Icons.lock_open_rounded : Icons.movie_rounded),
                      title: Text('${it['title']}', style: const TextStyle(fontFamily: 'Estedad')),
                      subtitle: Text('${it['url']}', maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                ],
              ),
            ),
      ],
    );
  }
}
