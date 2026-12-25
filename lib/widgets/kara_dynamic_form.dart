import 'package:flutter/material.dart';

import '../theme/kara/kara_colors.dart';

/// رندرکننده پویای فرم‌های دریافت اطلاعات (دیوار / آگهی‌ها و رزرو اقامتگاه)
/// پشتیبانی از: متنی، چندخطی، عددی، کشویی، آبشاری (وابسته)، چندانتخابی، کلید بله/خیر، تاریخ و پیوست.
class KaraDynamicForm extends StatefulWidget {
  final List<Map<String, dynamic>> fields;
  final Map<String, dynamic> values;
  final ValueChanged<Map<String, dynamic>> onChanged;

  const KaraDynamicForm({
    super.key,
    required this.fields,
    required this.values,
    required this.onChanged,
  });

  @override
  State<KaraDynamicForm> createState() => _KaraDynamicFormState();
}

class _KaraDynamicFormState extends State<KaraDynamicForm> {
  void _set(String key, dynamic value) {
    final next = Map<String, dynamic>.from(widget.values);
    next[key] = value;
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    if (widget.fields.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: widget.fields.map((f) {
        final key = '${f['key'] ?? ''}';
        final label = '${f['label'] ?? key}${f['required'] == true ? ' *' : ''}';
        final hint = '${f['hint'] ?? ''}';
        final type = '${f['type'] ?? 'text'}';
        final unit = '${f['unit'] ?? ''}';

        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: switch (type) {
            'textarea' => TextFormField(
                initialValue: '${widget.values[key] ?? ''}',
                maxLines: 3,
                onChanged: (v) => _set(key, v),
                style: TextStyle(fontFamily: 'Estedad', color: c.textPrimary),
                decoration: _deco(c, label, hint),
              ),
            'number' => TextFormField(
                initialValue: '${widget.values[key] ?? ''}',
                keyboardType: TextInputType.number,
                onChanged: (v) => _set(key, num.tryParse(v) ?? v),
                style: TextStyle(fontFamily: 'Estedad', color: c.textPrimary),
                decoration: _deco(c, label, hint, suffix: unit.isEmpty ? null : unit),
              ),
            'select' => _buildSelect(c, key, label, f),
            'cascade' => _buildCascade(c, key, label, f),
            'multiselect' => _buildMultiSelect(c, key, label, f),
            'toggle' => SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(label, style: TextStyle(fontFamily: 'Estedad', color: c.textPrimary, fontSize: 13.5)),
                value: widget.values[key] == true,
                activeThumbColor: const Color(0xFFFF6B00),
                onChanged: (v) => _set(key, v),
              ),
            'date' => _buildDate(c, key, label),
            _ => TextFormField(
                initialValue: '${widget.values[key] ?? ''}',
                onChanged: (v) => _set(key, v),
                style: TextStyle(fontFamily: 'Estedad', color: c.textPrimary),
                decoration: _deco(c, label, hint),
              ),
          },
        );
      }).toList(),
    );
  }

  InputDecoration _deco(KaraColors c, String label, String hint, {String? suffix}) {
    return InputDecoration(
      labelText: label,
      hintText: hint.isEmpty ? null : hint,
      suffixText: suffix,
      labelStyle: TextStyle(fontFamily: 'Estedad', color: c.textSecondary, fontSize: 13),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c.cardBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFFF6B00), width: 1.5),
      ),
    );
  }

  Widget _buildSelect(KaraColors c, String key, String label, Map<String, dynamic> f) {
    final options = ((f['options'] as List?) ?? []).map((e) => '$e').toList();
    final cur = widget.values[key]?.toString();
    return DropdownButtonFormField<String>(
      initialValue: options.contains(cur) ? cur : null,
      items: options
          .map((o) => DropdownMenuItem(value: o, child: Text(o, style: TextStyle(fontFamily: 'Estedad', color: c.textPrimary))))
          .toList(),
      onChanged: (v) => _set(key, v),
      decoration: _deco(c, label, ''),
    );
  }

  Widget _buildCascade(KaraColors c, String key, String label, Map<String, dynamic> f) {
    final rawMap = f['cascade_options'];
    final map = rawMap is Map ? rawMap.map((k, v) => MapEntry('$k', ((v as List?) ?? []).map((e) => '$e').toList())) : <String, List<String>>{};
    final cur = widget.values[key];
    final parent = cur is Map ? cur['parent']?.toString() : null;
    final child = cur is Map ? cur['child']?.toString() : null;
    final children = (parent != null && map.containsKey(parent)) ? map[parent]! : <String>[];

    return Row(
      children: [
        Expanded(
          child: DropdownButtonFormField<String>(
            initialValue: map.containsKey(parent) ? parent : null,
            items: map.keys
                .map((p) => DropdownMenuItem(value: p, child: Text(p, style: TextStyle(fontFamily: 'Estedad', color: c.textPrimary))))
                .toList(),
            onChanged: (v) => _set(key, {'parent': v, 'child': null}),
            decoration: _deco(c, label, ''),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: DropdownButtonFormField<String>(
            initialValue: children.contains(child) ? child : null,
            items: children
                .map((ch) => DropdownMenuItem(value: ch, child: Text(ch, style: TextStyle(fontFamily: 'Estedad', color: c.textPrimary))))
                .toList(),
            onChanged: (v) => _set(key, {'parent': parent, 'child': v}),
            decoration: _deco(c, 'انتخاب زیرمجموعه', ''),
          ),
        ),
      ],
    );
  }

  Widget _buildMultiSelect(KaraColors c, String key, String label, Map<String, dynamic> f) {
    final options = ((f['options'] as List?) ?? []).map((e) => '$e').toList();
    final selected = ((widget.values[key] as List?) ?? []).map((e) => '$e').toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontFamily: 'Estedad', fontSize: 13, fontWeight: FontWeight.w700, color: c.textSecondary)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: options.map((o) {
            final isOn = selected.contains(o);
            return FilterChip(
              label: Text(o, style: TextStyle(fontFamily: 'Estedad', color: isOn ? Colors.white : c.textPrimary)),
              selected: isOn,
              selectedColor: const Color(0xFFFF6B00),
              onSelected: (v) {
                final next = Set<String>.from(selected);
                if (v) {
                  next.add(o);
                } else {
                  next.remove(o);
                }
                _set(key, next.toList());
              },
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildDate(KaraColors c, String key, String label) {
    final val = widget.values[key]?.toString() ?? '';
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: DateTime.now(),
          firstDate: DateTime(2020),
          lastDate: DateTime(2035),
        );
        if (picked != null) {
          _set(key, '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}');
        }
      },
      child: InputDecorator(
        decoration: _deco(c, label, 'انتخاب تاریخ'),
        child: Text(
          val.isEmpty ? 'انتخاب تاریخ' : val,
          style: TextStyle(fontFamily: 'Estedad', color: val.isEmpty ? c.textSecondary : c.textPrimary),
        ),
      ),
    );
  }
}
