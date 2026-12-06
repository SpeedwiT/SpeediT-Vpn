import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../theme/kara/kara_brand.dart';
import '../theme/kara/kara_colors.dart';
import '../theme/kara/kara_logo.dart';
import '../widgets/kara_glass.dart';

class KaraSplashScreen extends StatefulWidget {
  const KaraSplashScreen({super.key});

  @override
  State<KaraSplashScreen> createState() => _KaraSplashScreenState();
}

class _KaraSplashScreenState extends State<KaraSplashScreen> {
  @override
  void initState() {
    super.initState();
    _navigate();
  }

  Future<void> _navigate() async {
    await Future.delayed(const Duration(milliseconds: 2400));
    if (!mounted) return;
    final app = context.read<AppProvider>();
    if (app.needsServerAddress) {
      // First run: the customer has to point the app at their own server.
      Navigator.of(context).pushReplacementNamed('/server');
    } else if (app.isLoggedIn) {
      Navigator.of(context).pushReplacementNamed('/home');
    } else {
      Navigator.of(context).pushReplacementNamed('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      body: KaraGeoBackground(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const KaraLogo(size: 128)
                  .animate()
                  .scale(
                    begin: const Offset(0.75, 0.75),
                    end: const Offset(1, 1),
                    duration: 800.ms,
                    curve: Curves.easeOutBack,
                  )
                  .fadeIn(duration: 500.ms),
              const SizedBox(height: 24),
              const Text(
                'کارا',
                style: TextStyle(
                  fontFamily: 'Estedad',
                  fontSize: 44,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: 2,
                ),
              )
                  .animate()
                  .fadeIn(delay: 350.ms, duration: 600.ms)
                  .slideY(begin: 0.3, end: 0),
              const SizedBox(height: 8),
              const Text(
                'سوپر اپلیکیشن شما',
                style: TextStyle(
                  fontFamily: 'Estedad',
                  fontSize: 15,
                  color: Color(0xFF94A3B8),
                ),
              )
                  .animate()
                  .fadeIn(delay: 650.ms, duration: 500.ms),
              const SizedBox(height: 48),
              SizedBox(
                width: 36,
                height: 36,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: KaraBrand.primary,
                ),
              )
                  .animate()
                  .fadeIn(delay: 1200.ms, duration: 400.ms),
            ],
          ),
        ),
      ),
    );
  }
}
