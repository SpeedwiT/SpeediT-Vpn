import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'kara_brand.dart';

/// The KARA mark: a geometric "K" built from three angular shards.
///
/// It is drawn with a painter rather than shipped as a bitmap, so it stays sharp at every
/// size and can be recoloured for the light and the dark theme.
///
/// The geometry is the same as the brand files (`docs/logo.svg`, `docs/icon.svg`) and as
/// the launcher icon, so the mark looks the same everywhere it appears.
class KaraLogo extends StatelessWidget {
  /// The side of the badge (the square that holds the mark). The mark itself is 62% of it.
  final double size;

  /// `badge` — the app icon look: a gradient rounded square with the mark inside it.
  /// `mark` — the bare shards, for headers and list rows.
  final KaraLogoVariant variant;

  /// Draws the mark in white instead of the brand orange, for a dark background.
  final bool glass;

  const KaraLogo({
    super.key,
    this.size = 96,
    this.variant = KaraLogoVariant.badge,
    this.glass = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: KaraLogoPainter(variant: variant, glass: glass),
      ),
    );
  }
}

enum KaraLogoVariant { badge, mark }

/// Paints the KARA "K" — three shards that read as a letterform but stay geometric.
class KaraLogoPainter extends CustomPainter {
  final KaraLogoVariant variant;

  /// When true the shards are drawn in white, for a dark or glassy background.
  final bool glass;

  KaraLogoPainter({required this.variant, this.glass = false});

  static const _orange = KaraBrand.primary;
  static const _orangeLight = KaraBrand.primaryLight;
  static const _orangeDeep = KaraBrand.primaryDeep;

  /// The ink colour of the mark inside the badge. The mark is dark on the orange badge,
  /// the same way the launcher icon and the brand files are.
  static const _ink = Color(0xFF0B0E14);

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);

    if (variant == KaraLogoVariant.badge) {
      _paintBadge(canvas, s);
      // The mark sits in the middle of the badge, in ink so it reads against the orange.
      final side = s * 0.62;
      canvas.save();
      canvas.translate((s - side) / 2, (s - side) / 2);
      _paintMark(canvas, side, const [_ink, _ink, _ink]);
      canvas.restore();
      return;
    }

    _paintMark(canvas, s, glass ? const [Colors.white, Colors.white, Colors.white] : const [_orangeDeep, _orangeLight, _orange]);
  }

  void _paintBadge(Canvas canvas, double s) {
    final rect = Offset.zero & Size(s, s);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(s * 0.28));
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFFF8A3D), _orange, Color(0xFFE25500)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ).createShader(rect),
    );
    // A soft highlight along the top edge gives the badge a lit, dimensional look.
    canvas.save();
    canvas.clipRRect(rrect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(-s * 0.2, -s * 0.9, s * 1.4, s * 1.4),
        Radius.circular(s * 0.4),
      ),
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0.22),
            Colors.white.withValues(alpha: 0.0),
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Rect.fromLTWH(0, 0, s, s)),
    );
    canvas.restore();
  }

  /// The three shards, in a box of side [m]. [tones] gives each shard its colour.
  void _paintMark(Canvas canvas, double m, List<Color> tones) {
    // The stem — a vertical bar.
    final stem = Path()
      ..moveTo(m * 0.0, m * 0.0)
      ..lineTo(m * 0.30, m * 0.0)
      ..lineTo(m * 0.30, m * 1.0)
      ..lineTo(m * 0.0, m * 1.0)
      ..close();
    canvas.drawPath(stem, Paint()..color = tones[0]);

    // The upper arm — a diagonal shard running up to the right.
    final upper = Path()
      ..moveTo(m * 0.32, m * 0.5)
      ..lineTo(m * 0.80, m * 0.0)
      ..lineTo(m * 1.0, m * 0.0)
      ..lineTo(m * 0.52, m * 0.5)
      ..close();
    canvas.drawPath(upper, Paint()..color = tones[1]);

    // The lower arm — the mirror of it, running down to the right.
    final lower = Path()
      ..moveTo(m * 0.32, m * 0.5)
      ..lineTo(m * 0.80, m * 1.0)
      ..lineTo(m * 1.0, m * 1.0)
      ..lineTo(m * 0.52, m * 0.5)
      ..close();
    canvas.drawPath(lower, Paint()..color = tones[2]);
  }

  @override
  bool shouldRepaint(covariant KaraLogoPainter old) =>
      old.variant != variant || old.glass != glass;
}

/// The logo with the wordmark next to it — used in the app bars and headers.
class KaraLogoWordmark extends StatelessWidget {
  final double size;
  final bool showTagline;

  const KaraLogoWordmark({super.key, this.size = 44, this.showTagline = false});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final textColor = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final muted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        KaraLogo(size: size),
        const SizedBox(width: 12),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'کارا',
              style: TextStyle(
                fontFamily: 'Estedad',
                fontSize: size * 0.44,
                fontWeight: FontWeight.w900,
                color: textColor,
                height: 1.1,
              ),
            ),
            if (showTagline)
              Text(
                'سوپر اپلیکیشن شما',
                style: TextStyle(
                  fontFamily: 'Estedad',
                  fontSize: size * 0.24,
                  color: muted,
                  height: 1.4,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
