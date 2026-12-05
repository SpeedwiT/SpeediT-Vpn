import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../server_setup_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final app = context.watch<AppProvider>();

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(title: const Text('پروفایل'), centerTitle: true),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _AvatarCard(c: c, phone: app.phone).animate().fadeIn().scale(begin: const Offset(0.95, 0.95)),
          const SizedBox(height: 20),
          _Section(c: c, title: 'تنظیمات', children: [
            _SwitchTile(
              c: c,
              icon: Icons.dark_mode_rounded,
              label: 'حالت تیره',
              value: app.isDark,
              onChanged: (_) => app.toggleTheme(),
            ),
            _Divider(c: c),
            _ActionTile(
              c: c,
              icon: Icons.dns_rounded,
              label: 'آدرس سرور API',
              trailing: Text(
                app.baseUrl.isEmpty ? 'تنظیم نشده' : app.baseUrl,
                style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Estedad'),
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ServerSetupScreen(isEditing: true)),
              ),            ),
          ]),
          const SizedBox(height: 16),
          _Section(c: c, title: 'فروشگاه من', children: [
            _ActionTile(
              c: c,
              icon: Icons.sell_rounded,
              label: 'محصولات و سفارش‌ها',
              subtitle: 'محصول خودتان را ثبت کنید و بفروشید',
              onTap: () => Navigator.of(context).pushNamed('/my-shop'),
            ),
            _Divider(c: c),
            _ActionTile(
              c: c,
              icon: Icons.storefront_rounded,
              label: 'فروشگاه کارا',
              onTap: () => Navigator.of(context).pushNamed('/shop'),
            ),
            _Divider(c: c),
            _ActionTile(
              c: c,
              icon: Icons.vpn_key_rounded,
              label: 'لایسنس ربات',
              subtitle: 'وضعیت، تمدید و فعال‌سازی',
              onTap: () => Navigator.of(context).pushNamed('/license'),
            ),
          ]),
          const SizedBox(height: 16),
          _Section(c: c, title: 'حساب کاربری', children: [
            _ActionTile(c: c, icon: Icons.notifications_active_rounded, label: 'اعلان‌ها', onTap: () => Navigator.of(context).pushNamed('/notifications')),
            _Divider(c: c),
            _ActionTile(c: c, icon: Icons.confirmation_number_rounded, label: 'تیکت‌های پشتیبانی', onTap: () => Navigator.of(context).pushNamed('/tickets')),
            _Divider(c: c),
            _ActionTile(c: c, icon: Icons.admin_panel_settings_rounded, label: 'پنل مدیریت', onTap: () => Navigator.of(context).pushNamed('/admin')),
          ]),
          const SizedBox(height: 16),
          if (app.isLoggedIn)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _logout(context, app),
                icon: const Icon(Icons.logout_rounded),
                label: const Text('خروج از حساب', style: TextStyle(fontFamily: 'Estedad')),
                style: OutlinedButton.styleFrom(
                  foregroundColor: c.danger,
                  side: BorderSide(color: c.danger),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            )
          else
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => Navigator.of(context).pushReplacementNamed('/login'),
                icon: const Icon(Icons.login_rounded),
                label: const Text('ورود به حساب', style: TextStyle(fontFamily: 'Estedad')),
                style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              ),
            ),
          const SizedBox(height: 24),
          Text('نسخه ۲.۰.۰', textAlign: TextAlign.center, style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Estedad')),
        ],
      ),
    );
  }

  void _logout(BuildContext context, AppProvider app) {
    // Tell the server first (best effort) so the session is closed there too,
    // then clear the local token and go back to the login screen.
    app.api.logout();
    app.logout();
    Navigator.of(context).pushReplacementNamed('/login');
  }
}

class _AvatarCard extends StatelessWidget {
  final KaraColors c;
  final String? phone;
  const _AvatarCard({required this.c, this.phone});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.cardBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: c.primaryGradient,
            ),
            child: const Icon(Icons.person_rounded, color: Colors.white, size: 32),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(phone ?? 'مهمان', style: TextStyle(color: c.textPrimary, fontSize: 17, fontWeight: FontWeight.bold, fontFamily: 'Estedad')),
                const SizedBox(height: 4),
                Text(phone != null ? 'عضو کارا' : 'وارد نشده', style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Estedad')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final KaraColors c;
  final String title;
  final List<Widget> children;
  const _Section({required this.c, required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 4, bottom: 8),
          child: Text(title, style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Estedad', fontWeight: FontWeight.bold)),
        ),
        Container(
          decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.cardBorder)),
          child: Column(children: children),
        ),
      ],
    );
  }
}

class _ActionTile extends StatelessWidget {
  final KaraColors c;
  final IconData icon;
  final String label;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  const _ActionTile({required this.c, required this.icon, required this.label, this.subtitle, this.trailing, this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Container(width: 36, height: 36, decoration: BoxDecoration(color: c.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)), child: Icon(icon, color: c.primary, size: 20)),
      title: Text(label, style: TextStyle(color: c.textPrimary, fontSize: 14, fontFamily: 'Estedad')),
      subtitle: subtitle == null
          ? null
          : Text(subtitle!, style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Estedad')),
      trailing: trailing ?? Icon(Icons.chevron_right_rounded, color: c.textSecondary, size: 20),
    );
  }
}

class _SwitchTile extends StatelessWidget {
  final KaraColors c;
  final IconData icon;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _SwitchTile({required this.c, required this.icon, required this.label, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(width: 36, height: 36, decoration: BoxDecoration(color: c.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)), child: Icon(icon, color: c.primary, size: 20)),
      title: Text(label, style: TextStyle(color: c.textPrimary, fontSize: 14, fontFamily: 'Estedad')),
      trailing: Switch(value: value, onChanged: onChanged, activeColor: c.primary),
    );
  }
}

class _Divider extends StatelessWidget {
  final KaraColors c;
  const _Divider({required this.c});

  @override
  Widget build(BuildContext context) {
    return Divider(height: 0, indent: 60, color: c.cardBorder);
  }
}
