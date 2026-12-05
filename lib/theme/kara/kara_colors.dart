import 'package:flutter/material.dart';

class KaraColors {
  final Brightness brightness;
  const KaraColors(this.brightness);

  static KaraColors of(BuildContext context) =>
      KaraColors(Theme.of(context).brightness);

  bool get isDark => brightness == Brightness.dark;

  // Backgrounds - Charcoal Dark
  Color get bg => isDark ? const Color(0xFF0F141C) : const Color(0xFFF1F5F9);
  Color get surface => isDark ? const Color(0xFF18202C) : const Color(0xFFFFFFFF);
  Color get card => isDark ? const Color(0xFF212B3B) : const Color(0xFFFFFFFF);
  Color get cardBorder => isDark ? const Color(0xFF2E3B50) : const Color(0xFFE2E8F0);

  // Accents - Orange Brand
  Color get primary => const Color(0xFFFF6B00); // Main Brand Orange
  Color get primaryLight => const Color(0xFFFF8833);
  Color get secondary => const Color(0xFFFFB800); // Warm Accent

  // Functional
  Color get success => const Color(0xFF10B981);
  Color get warning => const Color(0xFFF59E0B);
  Color get danger => const Color(0xFFEF4444);

  // Ink
  Color get textPrimary => isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
  Color get textSecondary => isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

  // Glassmorphism effect
  Color get glass => isDark
      ? Colors.white.withValues(alpha: 0.04)
      : Colors.black.withValues(alpha: 0.03);

  LinearGradient get primaryGradient => const LinearGradient(
    colors: [Color(0xFFFF6B00), Color(0xFFFF8833)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  List<BoxShadow> get shadow => isDark
      ? [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 16,
            offset: const Offset(0, 8),
          )
        ]
      : [
          BoxShadow(
            color: const Color(0xFF64748B).withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 8),
          )
        ];
}
