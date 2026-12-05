import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The KARA mark: a geometric "K" built from three angular shards in the brand oranges.
///
/// It is drawn with a painter rather than shipped as a bitmap, so it stays sharp at every
/// size and can be recoloured for the light and the dark theme.
class KaraLogo extends StatelessWidget {
  /// The side of the badge (the square that holds the mark). The mark itself is 62% of it.
  final double size;

  /// `badge` — the app icon look: a gradient rounded square with the white mark inside.
  /// `mark` — the bare coloured shards, for headers and list rows.
  final KaraLogoVariant variant;

  /// Draws the mark on a transparent background instead of the gradient badge.
  final bool glass;

  const KaraLogo({
    super.key,
    this.size = 96,
    this.variant = KaraLogoVariant.badge,
    this.glass = false,
  });

  @override
  Widget build(BuildContext context) {
    final paint = KaraLogoPainter(variant: variant);
    if (variant == KaraLogoVariant.mark) {
      return SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: paint),
      );
    }
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: paint,
        child: Padding(
          padding: EdgeInsets.all(size * 0.19),
          child: CustomPaint(painter: KaraLogoPainter(variant: KaraLogoVariant.mark)),
        ),
      ),
    );
  }
}

enum KaraLogoVariant { badge, mark }

/// Paints the KARA "K" — three shards that read as a letterform but stay geometric.
///
/// The shards are drawn in one pass over the whole badge, so the gradient that runs across
/// them stays continuous where they overlap.
class KaraLogoPainter extends CustomPainter {
  final KaraLogoVariant variant;

  KaraLogoPainter({required this.variant});

  static const _orange = Color(0xFFFF6B00);
  static const _orangeLight = Color(0xFFFFA04D);
  static const _orangeDeep = Color(0xFFD94E04);

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);

    if (variant == KaraLogoVariant.badge) {
      final rect = Offset.zero & size;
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
            colors: [Colors.white.withValues(alpha: 0.22), Colors.white.withValues(alpha: 0.0)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ).createShader(Rect.fromLTWH(0, 0, s, s)),
      );
      canvas.restore();
      return;
    }

    // The bare mark: three shards, each in its own tone of the brand orange.
    final p = Path();

    // The stem — a vertical bar with its lower-left corner cut away.
    p
      ..moveTo(s * 0.24, s * 0.14)
      ..lineTo(s * 0.40, s * 0.14)
      ..lineTo(s * 0.40, s * 0.86)
      ..lineTo(s * 0.24, s * 0.78)
      ..close();
    canvas.drawPath(p, Paint()..color = _orangeDeep);

    // The upper arm — a diagonal shard running up to the right.
    final upper = Path()
      ..moveTo(s * 0.38, s * 0.52)
      ..lineTo(s * 0.74, s * 0.14)
      ..lineTo(s * 0.86, s * 0.14)
      ..lineTo(s * 0.50, s * 0.52)
      ..close();
    canvas.drawPath(upper, Paint()..color = _orangeLight);

    // The lower arm — the mirror of it, running down to the right.
    final lower = Path()
      ..moveTo(s * 0.38, s * 0.48)
      ..lineTo(s * 0.74, s * 0.86)
      ..lineTo(s * 0.62, s * 0.86)
      ..lineTo(s * 0.38, s * 0.60)
      ..close();
    canvas.drawPath(lower, Paint()..color = _orange);
  }

  @override
  bool shouldRepaint(covariant KaraLogoPainter old) => old.variant != variant;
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
