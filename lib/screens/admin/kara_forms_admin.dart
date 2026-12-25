import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';

/// پنل ادمین فرم‌ساز پویا برای «دیوار / آگهی‌ها» و «رزرو اقامتگاه».
class KaraFormsAdminPanel extends StatefulWidget {
  const KaraFormsAdminPanel({super.key});

  @override
  State<KaraFormsAdminPanel> createState() => _KaraFormsAdminPanelState();
}

class _KaraFormsAdminPanelState extends State<KaraFormsAdminPanel> {
  static const _scopes = <Map<String, String>>[
    {'id': 'stay', 'label': 'رزرو اقامتگاه'},
    {'id': 'classifieds:default', 'label': 'دیوار (پیش‌فرض همه دسته‌ها)'},
    {'id': 'classifieds:real_estate', 'label': 'دیوار: املاک'},
    {'id': 'classifieds:vehicles', 'label': 'دیوار: وسایل نقلیه'},
    {'id': 'classifieds:digital', 'label': 'دیوار: کالای دیجیتال'},
    {'id': 'classifieds:home', 'label': 'دیوار: خانه و آشپزخانه'},
    {'id': 'classifieds:services', 'label': 'دیوار: خدمات'},
  ];

  static const _types = <Map<String, String>>[
    {'id': 'text', 'label': 'متنی تک‌خطی'},
    {'id': 'textarea', 'label': 'متنی چندخطی'},
    {'id': 'number', 'label': 'عددی'},
    {'id': 'select', 'label': 'کشویی (Dropdown)'},
    {'id': 'cascade', 'label': 'آبشاری (وابسته)'},
    {'id': 'multiselect', 'label': 'انتخاب چندتایی'},
    {'id': 'toggle', 'label': 'کلید بله/خیر'},
    {'id': 'date', 'label': 'تاریخ'},
    {'id': 'photo', 'label': 'آپلود عکس'},
    {'id': 'file', 'label': 'آپلود فایل'},
  ];

  String _scope = 'stay';
  List<Map<String, dynamic>> _fields = [];
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await context.read<AppProvider>().api.get('/api/forms/$_scope');
      final list = ((res['fields'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (!mounted) return;
      setState(() {
        _fields = list;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await context.read<AppProvider>().api.post('/api/admin/forms/$_scope', {
        'fields': _fields,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('فرم با موفقیت ذخیره شد.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('خطا در ذخیره فرم: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _editField({Map<String, dynamic>? existing, int? index}) async {
    final keyCtrl = TextEditingController(text: '${existing?['key'] ?? ''}');
    final labelCtrl = TextEditingController(text: '${existing?['label'] ?? ''}');
    final hintCtrl = TextEditingController(text: '${existing?['hint'] ?? ''}');
    final unitCtrl = TextEditingController(text: '${existing?['unit'] ?? ''}');
    final optCtrl = TextEditingController(
      text: ((existing?['options'] as List?) ?? []).map((e) => '$e').join(', '),
    );
    String type = '${existing?['type'] ?? 'text'}';
    bool required = existing?['required'] == true;

    final saved = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(
            existing == null ? 'افزودن فیلد جدید' : 'ویرایش فیلد',
            style: const TextStyle(fontFamily: 'Estedad', fontWeight: FontWeight.w800),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: labelCtrl,
                  decoration: const InputDecoration(labelText: 'عنوان فیلد (نمایشی)'),
                ),
                TextField(
                  controller: keyCtrl,
                  decoration: const InputDecoration(labelText: 'کلید انگلیسی (اختیاری)'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: type,
                  decoration: const InputDecoration(labelText: 'نوع فیلد'),
                  items: _types
                      .map((t) => DropdownMenuItem(value: t['id'], child: Text(t['label']!)))
                      .toList(),
                  onChanged: (v) => setD(() => type = v ?? 'text'),
                ),
                TextField(
                  controller: hintCtrl,
                  decoration: const InputDecoration(labelText: 'متن راهنما (Hint)'),
                ),
                if (type == 'number')
                  TextField(
                    controller: unitCtrl,
                    decoration: const InputDecoration(labelText: 'واحد (مثلاً متر / نفر)'),
                  ),
                if (type == 'select' || type == 'multiselect')
                  TextField(
                    controller: optCtrl,
                    decoration: const InputDecoration(labelText: 'گزینه‌ها (با کاما جدا کنید)'),
                  ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('اجباری باشد', style: TextStyle(fontFamily: 'Estedad')),
                  value: required,
                  onChanged: (v) => setD(() => required = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
            ElevatedButton(
              onPressed: () {
                final label = labelCtrl.text.trim();
                if (label.isEmpty) return;
                final key = keyCtrl.text.trim().isNotEmpty
                    ? keyCtrl.text.trim()
                    : 'f_${DateTime.now().millisecondsSinceEpoch}';
                Navigator.pop(ctx, {
                  'key': key,
                  'label': label,
                  'type': type,
                  'required': required,
                  'hint': hintCtrl.text.trim(),
                  'unit': unitCtrl.text.trim(),
                  'options': optCtrl.text
                      .split(',')
                      .map((e) => e.trim())
                      .where((e) => e.isNotEmpty)
                      .toList(),
                  'cascade_options': existing?['cascade_options'] ?? <String, dynamic>{},
                });
              },
              child: const Text('ثبت'),
            ),
          ],
        ),
      ),
    );

    if (saved == null || !mounted) return;
    setState(() {
      if (index != null) {
        _fields[index] = saved;
      } else {
        _fields.add(saved);
      }
    });
    await _save();
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        DropdownButtonFormField<String>(
          initialValue: _scope,
          decoration: const InputDecoration(
            labelText: 'انتخاب بخش فرم',
            border: OutlineInputBorder(),
          ),
          items: _scopes
              .map((s) => DropdownMenuItem(value: s['id'], child: Text(s['label']!)))
              .toList(),
          onChanged: (v) {
            if (v == null) return;
            setState(() => _scope = v);
            _load();
          },
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF6B00), foregroundColor: Colors.white),
                onPressed: () => _editField(),
                icon: const Icon(Icons.add_rounded),
                label: const Text('افزودن فیلد', style: TextStyle(fontFamily: 'Estedad')),
              ),
            ),
            const SizedBox(width: 10),
            ElevatedButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.save_rounded),
              label: const Text('ذخیره', style: TextStyle(fontFamily: 'Estedad')),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (_loading)
          const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
        else if (_fields.isEmpty)
          Text('هیچ فیلد پویایی برای این بخش ثبت نشده است.', style: TextStyle(fontFamily: 'Estedad', color: c.textSecondary))
        else
          for (var i = 0; i < _fields.length; i++)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                title: Text(
                  '${_fields[i]['label']} ${_fields[i]['required'] == true ? '*' : ''}',
                  style: const TextStyle(fontFamily: 'Estedad', fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  'نوع: ${_fields[i]['type']} · کلید: ${_fields[i]['key']}',
                  style: const TextStyle(fontFamily: 'Estedad', fontSize: 12),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.edit_rounded),
                      onPressed: () => _editField(existing: _fields[i], index: i),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_rounded, color: Colors.red),
                      onPressed: () async {
                        setState(() => _fields.removeAt(i));
                        await _save();
                      },
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}
