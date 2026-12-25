import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'providers/app_provider.dart';
import 'theme/kara/kara_theme.dart';
import 'theme/kara/kara_colors.dart';
import 'screens/kara_splash_screen.dart';
import 'screens/kara_login_screen.dart';
import 'screens/server_setup_screen.dart';
import 'screens/home/home_screen.dart';
import 'screens/vpn/vpn_screen.dart';
import 'screens/wallet/wallet_screen.dart';
import 'screens/classifieds/classifieds_screen.dart';
import 'screens/profile/profile_screen.dart';
import 'screens/stay/stay_screen.dart';
import 'screens/rates/rates_screen.dart';
import 'screens/ai_chat/ai_chat_screen.dart';
import 'screens/tickets/tickets_screen.dart';
import 'screens/notifications/notifications_screen.dart';
import 'screens/admin/admin_screen.dart';
import 'screens/license/license_screen.dart';
import 'screens/shop/shop_screen.dart';
import 'screens/shop/my_shop_screen.dart';
import 'screens/media/media_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  final appProvider = AppProvider();
  await appProvider.init();

  runApp(
    ChangeNotifierProvider.value(
      value: appProvider,
      child: const KaraApp(),
    ),
  );
}

class KaraApp extends StatelessWidget {
  const KaraApp({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<AppProvider>().isDark;
    return MaterialApp(
      title: 'کارا',
      debugShowCheckedModeBanner: false,
      theme: KaraTheme.light(),
      darkTheme: KaraTheme.dark(),
      themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
      locale: const Locale('fa'),
      supportedLocales: const [Locale('fa'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child!,
      ),
      initialRoute: '/splash',
      routes: {
        '/splash': (_) => const KaraSplashScreen(),
        '/server': (_) => const ServerSetupScreen(),
        '/login': (_) => const KaraLoginScreen(),
        '/home': (_) => const KaraRootShell(),
        '/stay': (_) => const StayScreen(),
        '/rates': (_) => const RatesScreen(),
        '/ai-chat': (_) => const AiChatScreen(),
        '/tickets': (_) => const TicketsScreen(),
        '/notifications': (_) => const NotificationsScreen(),
        '/admin': (_) => const AdminScreen(),
        '/license': (_) => const LicenseScreen(),
        '/shop': (_) => const ShopScreen(),
        '/my-shop': (_) => const MyShopScreen(),
        '/media': (_) => const MediaScreen(),
      },
    );
  }
}

class KaraRootShell extends StatefulWidget {
  const KaraRootShell({super.key});

  @override
  State<KaraRootShell> createState() => _KaraRootShellState();
}

class _KaraRootShellState extends State<KaraRootShell> {
  static const _tabs = [
    _Tab(icon: Icons.home_rounded, label: 'خانه'),
    _Tab(icon: Icons.shield_rounded, label: 'VPN'),
    _Tab(icon: Icons.account_balance_wallet_rounded, label: 'کیف‌پول'),
    _Tab(icon: Icons.storefront_rounded, label: 'آگهی‌ها'),
    _Tab(icon: Icons.person_rounded, label: 'پروفایل'),
  ];

  final _screens = const [
    HomeScreen(),
    VpnScreen(),
    WalletScreen(),
    ClassifiedsScreen(),
    ProfileScreen(),
  ];

  /// The tabs that a guest can open. The rest need an account, so they send the
  /// visitor to the sign-in screen when they are tapped.
  static const _guestTabs = {0, 3};

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final app = context.watch<AppProvider>();
    final index = app.tabIndex;
    final isGuest = app.isGuest;
    return Scaffold(
      body: IndexedStack(
        index: index,
        children: _screens,
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: c.cardBorder)),
        ),
        child: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (i) {
            if (isGuest && !_guestTabs.contains(i)) {
              _askToSignIn();
              return;
            }
            context.read<AppProvider>().goTab(i);
          },
          destinations: _tabs
              .map((t) => NavigationDestination(
                    icon: Icon(t.icon),
                    selectedIcon: Icon(t.icon, color: c.primary),
                    label: t.label,
                  ))
              .toList(),
        ),
      ),
    );
  }

  Future<void> _askToSignIn() async {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      const SnackBar(
        content: Text('برای استفاده از این بخش باید وارد حساب خود شوید.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
    await Navigator.of(context).pushNamed('/login');
  }
}

class _Tab {
  final IconData icon;
  final String label;
  const _Tab({required this.icon, required this.label});
}
