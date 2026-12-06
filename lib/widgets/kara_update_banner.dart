import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/app_provider.dart';
import '../theme/kara/kara_colors.dart';

/// Compares two dotted version numbers. Returns true when [latest] is newer than
/// [current].
///
/// It lives outside the widget so it can be tested on its own. Missing parts count as
/// zero, so "2.1" and "2.1.0" are the same version.
bool karaIsBehind(String latest, String current) {
  if (latest.isEmpty) return false;
  if (current.isEmpty) return true;
  List<int> parts(String value) {
    final out = <int>[];
    for (final chunk in value.split('.')) {
      final digits = RegExp(r'^\d+').firstMatch(chunk)?.group(0) ?? '';
      out.add(int.tryParse(digits) ?? 0);
    }
    return out.isEmpty ? [0] : out;
  }

  final a = parts(latest);
  final b = parts(current);
  for (var i = 0; i < 8; i++) {
    final x = i < a.length ? a[i] : 0;
    final y = i < b.length ? b[i] : 0;
    if (x != y) return x > y;
  }
  return false;
}

/// A bar that tells the customer a newer build of the app is out.
///
/// It appears at the top of the home screen and, for the admin, in the admin panel.
/// Tapping it opens the download link, so nobody has to hunt for it.
class KaraUpdateBanner extends StatefulWidget {
  /// Shown next to the version, e.g. "نسخه ۲.۱.۰".
  final String? subtitle;

  const KaraUpdateBanner({super.key, this.subtitle});

  @override
  State<KaraUpdateBanner> createState() => _KaraUpdateBannerState();
}

class _KaraUpdateBannerState extends State<KaraUpdateBanner> {
  Map<String, dynamic>? _info;
  bool _checked = false;
  String _currentVersion = '';

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final app = context.read<AppProvider>();
    // The running build's own version decides whether it is behind, not the number
    // the server has stored for it.
    var current = '';
    try {
      current = (await PackageInfo.fromPlatform()).version;
    } catch (_) {
      current = '';
    }
    try {
      final data = await app.api.checkAppVersion();
      if (!mounted) return;
      setState(() {
        _info = data;
        _currentVersion = current;
        _checked = true;
      });
    } catch (_) {
      // A failed check is not worth a message: the app works fine without it.
      if (mounted) setState(() => _checked = true);
    }
  }

  /// Opens the download link. The browser takes it from there, so the phone's own
  /// download manager handles the file and asks before installing it.
  Future<void> _openDownload(String url) async {
    final messenger = ScaffoldMessenger.of(context);
    final uri = Uri.tryParse(url);
    if (uri == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('لینک دانلود درست نیست.')),
      );
      return;
    }
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
    if (!opened) {
      messenger.showSnackBar(
        const SnackBar(content: Text('مرورگر باز نشد. لینک را دستی باز کنید.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    if (!_checked) return const SizedBox.shrink();
    final info = _info;
    if (info == null) return const SizedBox.shrink();
    final latest = '${info['latest_version'] ?? ''}';
    final behind = karaIsBehind(latest, _currentVersion);
    if (!behind) return const SizedBox.shrink();
    final url = '${info['url'] ?? ''}';

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            c.primary.withValues(alpha: 0.22),
            c.primary.withValues(alpha: 0.08),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.primary.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          Icon(Icons.system_update_rounded, color: c.primary, size: 21),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'نسخه جدید کارا منتشر شد',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    fontFamily: 'Estedad',
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  widget.subtitle ??
                      'نسخه $latest آماده دانلود است'
                      '${_currentVersion.isEmpty ? '' : ' (نصب شده: $_currentVersion)'}'
                      '. برای به‌روزرسانی ضربه بزنید.',
                  style: TextStyle(
                    color: c.textSecondary,
                    fontSize: 11.5,
                    height: 1.6,
                    fontFamily: 'Estedad',
                  ),
                ),
              ],
            ),
          ),
          if (url.isNotEmpty)
            IconButton(
              icon: Icon(Icons.download_rounded, color: c.primary, size: 21),
              onPressed: () => _openDownload(url),
              tooltip: 'دانلود نسخه جدید',
            ),
        ],
      ),
    );
  }
}
