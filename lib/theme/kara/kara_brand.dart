import 'package:flutter/material.dart';

/// The brand colours of the app, in one place.
///
/// Everything that carries the brand — the theme, the launcher icon, the logo, the
/// accent colours on the buttons — reads its colour from here. A buyer who forks the
/// app and wants their own brand changes the three values below and rebuilds; nothing
/// else has to be touched.
///
/// The launcher icon is generated from the same values: `tools/make_launcher_icons.py`
/// reads the same hex codes, so the icon and the app never drift apart.
class KaraBrand {
  const KaraBrand._();

  /// The main brand colour. The app's buttons, the logo and the icon's background.
  static const Color primary = Color(0xFFFF6B00);

  /// The lighter shade used in the gradient and for highlights.
  static const Color primaryLight = Color(0xFFFF8833);

  /// The warm second accent.
  static const Color secondary = Color(0xFFFFB800);

  /// The darker shade of [primary], used for the shadowed edge of the logo mark.
  static const Color primaryDeep = Color(0xFFD94E04);

  /// The gradient the brand mark and the primary buttons are filled with.
  static const LinearGradient gradient = LinearGradient(
    colors: [primary, primaryLight],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}
