import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';


/// The dark geometric backdrop from the design references: scattered angular shards with a
/// diagonal light sweep across them.
///
/// It is painted, not stacked from images, so it stays crisp and costs nothing to ship.
class KaraGeoBackground extends StatefulWidget {
  final Widget child;
  final bool animate;

  const KaraGeoBackground({super.key, required this.child, this.animate = true});

  @override
  State<KaraGeoBackground> createState() => _KaraGeoBackgroundState();
}

class _KaraGeoBackgroundState extends State<KaraGeoBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 60),
  );

  @override
  void initState() {
    super.initState();
    // Keep the login screen silky-smooth at 60/120fps on all Android devices:
    // animate only when explicitly requested and wrapped in a RepaintBoundary.
    if (widget.animate) _ctrl.repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  late final _GeoPainter _painter = _GeoPainter(progress: _ctrl);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(
          color: isDark ? const Color(0xFF07090D) : const Color(0xFFF3F5F9),
        ),
        RepaintBoundary(
          child: CustomPaint(
            painter: _painter,
            size: Size.infinite,
            isComplex: true,
            willChange: widget.animate,
          ),
        ),
        IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(-0.85, -0.95),
                radius: 1.1,
                colors: [
                  const Color(0xFFFF6B00).withValues(alpha: isDark ? 0.20 : 0.12),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _GeoPainter extends CustomPainter {
  _GeoPainter({required Animation<double> progress}) : _progress = progress, super(repaint: progress);

  /// The rotation of the shards, in turns.
  final Animation<double> _progress;

  @override
  void paint(Canvas canvas, Size size) {
    final progress = _progress.value;
    // The shards are drawn into a cached picture and the picture is only rotated.
    // Redrawing 40 polygons on every frame is what made the login screen stutter.
    final picture = _shardPicture(size);
    canvas.save();
    final center = size.center(Offset.zero);
    canvas.translate(center.dx, center.dy);
    canvas.rotate(progress * math.pi * 2);
    canvas.translate(-center.dx, -center.dy);
    canvas.drawPicture(picture);
    canvas.restore();

    // A soft diagonal sweep of light across the whole backdrop.
    final sweep = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.055),
          Colors.transparent,
          Colors.white.withValues(alpha: 0.03),
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, sweep);
  }

  /// Builds the shards once per size and keeps them for the life of the painter.
  ui.Picture _shardPicture(Size size) {
    final cached = _picture;
    if (cached != null && _cachedSize == size) return cached;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    _paintShards(canvas, size);
    final picture = recorder.endRecording();
    _picture = picture;
    _cachedSize = size;
    return picture;
  }

  ui.Picture? _picture;
  Size? _cachedSize;

  void _paintShards(Canvas canvas, Size size) {
    final rnd = math.Random(20261205);
    final count = (size.width * size.height / 22000).clamp(12, 42).toInt();

    for (var i = 0; i < count; i++) {
      final cx = rnd.nextDouble() * size.width;
      final cy = rnd.nextDouble() * size.height;
      final scale = 14 + rnd.nextDouble() * 46;
      final sides = 3 + rnd.nextInt(3);
      final phase = rnd.nextDouble() * math.pi * 2;
      final angle = phase;

      final path = Path();
      for (var k = 0; k < sides; k++) {
        final a = angle + (math.pi * 2 / sides) * k;
        final r = scale * (0.6 + rnd.nextDouble() * 0.7);
        final x = cx + math.cos(a) * r;
        final y = cy + math.sin(a) * r * 0.75;
        if (k == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      path.close();

      final light = rnd.nextDouble();
      final color = Color.lerp(
        const Color(0xFF141A22),
        const Color(0xFF2A3440),
        light,
      )!;
      canvas.drawPath(
        path,
        Paint()
          ..color = color.withValues(alpha: 0.35 + light * 0.35)
          ..style = PaintingStyle.fill,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.03 + light * 0.05)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _GeoPainter old) => old._progress != _progress;
}

/// A frosted-glass surface rendered without per-frame BackdropFilter blur so it stays
/// locked at 60/120fps on every Android device while keeping the exact glass look.
class KaraGlass extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final bool tinted;

  const KaraGlass({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(24),
    this.radius = 28,
    this.tinted = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: tinted
              ? [
                  const Color(0xFFFF6B00).withValues(alpha: isDark ? 0.16 : 0.12),
                  const Color(0xFFFF6B00).withValues(alpha: isDark ? 0.08 : 0.05),
                ]
              : (isDark
                  ? [
                      const Color(0xFF1A2029).withValues(alpha: 0.92),
                      const Color(0xFF12161D).withValues(alpha: 0.94),
                    ]
                  : [
                      Colors.white.withValues(alpha: 0.96),
                      const Color(0xFFF8FAFC).withValues(alpha: 0.96),
                    ]),
        ),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.12)
              : const Color(0xFFE2E8F0),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.42 : 0.08),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// A glass text field used across the login and sign-up flow.
class KaraGlassField extends StatefulWidget {
  final TextEditingController controller;
  final String hint;
  final String? label;
  final IconData icon;
  final bool obscure;
  final TextInputType? keyboardType;
  final TextInputAction? action;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final List<TextInputFormatter>? inputFormatters;
  final Widget? suffix;

  const KaraGlassField({
    super.key,
    required this.controller,
    required this.hint,
    this.label,
    this.icon = Icons.person_rounded,
    this.obscure = false,
    this.keyboardType,
    this.action,
    this.onChanged,
    this.onSubmitted,
    this.inputFormatters,
    this.suffix,
  });

  @override
  State<KaraGlassField> createState() => _KaraGlassFieldState();
}

class _KaraGlassFieldState extends State<KaraGlassField> {
  final FocusNode _focusNode = FocusNode();
  bool _hidden = true;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final muted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.label != null) ...[
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 4, bottom: 6),
            child: Text(
              widget.label!,
              style: TextStyle(
                fontFamily: 'Estedad',
                fontSize: 11.5,
                color: muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
        AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          decoration: BoxDecoration(
            color: isDark
                ? Colors.black.withValues(alpha: 0.32)
                : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _focusNode.hasFocus
                  ? const Color(0xFFFF6B00)
                  : (isDark
                      ? Colors.white.withValues(alpha: 0.12)
                      : const Color(0xFFCBD5E1)),
              width: _focusNode.hasFocus ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 14, end: 6),
                child: Icon(
                  widget.icon,
                  size: 19,
                  color: _focusNode.hasFocus ? const Color(0xFFFF6B00) : muted,
                ),
              ),
              Expanded(
                child: TextField(
                  focusNode: _focusNode,
                  controller: widget.controller,
                  obscureText: widget.obscure && _hidden,
                  keyboardType: widget.keyboardType,
                  textInputAction: widget.action,
                  onChanged: widget.onChanged,
                  onSubmitted: widget.onSubmitted,
                  inputFormatters: widget.inputFormatters,
                  style: TextStyle(
                    fontFamily: 'Estedad',
                    fontSize: 14,
                    color: ink,
                    height: 1.5,
                  ),
                  cursorColor: const Color(0xFFFF6B00),
                  decoration: InputDecoration(
                    hintText: widget.hint,
                    hintStyle: TextStyle(
                      fontFamily: 'Estedad',
                      fontSize: 13,
                      color: muted.withValues(alpha: 0.65),
                    ),
                    filled: false,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 17, horizontal: 8),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
              ),
              if (widget.obscure)
                IconButton(
                  onPressed: () => setState(() => _hidden = !_hidden),
                  icon: Icon(
                    _hidden ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                    size: 18,
                    color: muted,
                  ),
                  splashRadius: 18,
                )
              else if (widget.suffix != null)
                Padding(padding: const EdgeInsetsDirectional.only(end: 12), child: widget.suffix),
            ],
          ),
        ),
      ],
    );
  }
}

/// The glass button with the brand gradient.
class KaraGlassButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool loading;
  final bool outlined;
  final IconData? icon;

  const KaraGlassButton({
    super.key,
    required this.label,
    this.onTap,
    this.loading = false,
    this.outlined = false,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: loading ? null : onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 54,
        decoration: BoxDecoration(
          gradient: outlined ? null : const LinearGradient(
            colors: [Color(0xFFFF8A3D), Color(0xFFFF6B00), Color(0xFFE25500)],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          color: outlined ? Colors.white.withValues(alpha: isDark ? 0.06 : 0.16) : null,
          borderRadius: BorderRadius.circular(16),
          border: outlined
              ? Border.all(color: Colors.white.withValues(alpha: isDark ? 0.18 : 0.30))
              : null,
          boxShadow: outlined
              ? null
              : [
                  BoxShadow(
                    color: const Color(0xFFFF6B00).withValues(alpha: 0.32),
                    blurRadius: 22,
                    offset: const Offset(0, 10),
                  ),
                ],
        ),
        child: Center(
          child: loading
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.4),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 18, color: Colors.white),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      label,
                      style: const TextStyle(
                        fontFamily: 'Estedad',
                        fontSize: 14.5,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// The little "HELLO, FRIEND!" panel from the reference — a compact brand block used on the
/// welcome side of the login card.
class KaraGreetingBlock extends StatelessWidget {
  final String title;
  final String subtitle;

  const KaraGreetingBlock({super.key, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final muted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: TextStyle(
            fontFamily: 'Estedad',
            fontSize: 26,
            height: 1.15,
            fontWeight: FontWeight.w900,
            color: ink,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          subtitle,
          style: TextStyle(
            fontFamily: 'Estedad',
            fontSize: 12.5,
            height: 1.85,
            color: muted,
          ),
        ),
      ],
    );
  }
}
