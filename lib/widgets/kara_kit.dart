import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../theme/kara/kara_colors.dart';

/// KARA's shared building blocks for the app's secondary screens.
///
/// Everything here follows the app's design rules:
///   * charcoal + orange palette from [KaraColors]
///   * soft borders and shadows instead of heavy elevation
///   * one-shot entrance animations (no permanent repaints, so lists stay smooth)
///   * right-to-left by default (the whole app forces `TextDirection.rtl`)

/// A raised panel with the app's border + shadow treatment.
class KaraCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final double radius;
  final VoidCallback? onTap;
  final Color? borderColor;
  final Color? fill;
  final bool glowing;

  const KaraCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin = EdgeInsets.zero,
    this.radius = 20,
    this.onTap,
    this.borderColor,
    this.fill,
    this.glowing = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final border = borderColor ?? (glowing ? c.primary.withValues(alpha: 0.55) : c.cardBorder);
    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: fill ?? c.card,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border),
        boxShadow: glowing
            ? [...c.shadow, BoxShadow(color: c.primary.withValues(alpha: 0.18), blurRadius: 22, spreadRadius: -4)]
            : c.shadow,
      ),
      child: child,
    );
    if (onTap == null) {
      return Padding(padding: margin, child: content);
    }
    return Padding(
      padding: margin,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: content),
      ),
    );
  }
}

/// A section heading with an optional trailing action.
class KaraSectionTitle extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final IconData? icon;

  const KaraSectionTitle({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: c.primary),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Estedad',
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      subtitle!,
                      style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Estedad'),
                    ),
                  ),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// A small rounded label — used for statuses, categories and tags.
class KaraChip extends StatelessWidget {
  final String label;
  final Color? color;
  final IconData? icon;
  final bool filled;
  final VoidCallback? onTap;

  const KaraChip({
    super.key,
    required this.label,
    this.color,
    this.icon,
    this.filled = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final tone = color ?? c.primary;
    final body = Container(
      padding: EdgeInsets.symmetric(horizontal: icon != null ? 10 : 12, vertical: 6),
      decoration: BoxDecoration(
        color: filled ? tone : tone.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: filled ? tone : tone.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: filled ? Colors.white : tone),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              color: filled ? Colors.white : tone,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              fontFamily: 'Estedad',
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return body;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(999),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: body),
    );
  }
}

/// A compact metric tile (balance, count, health…).
class KaraStatTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final String? hint;

  const KaraStatTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.hint,
  });

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return KaraCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              value,
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.bold,
                fontFamily: 'Estedad',
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'Estedad'),
          ),
          if (hint != null)
            Text(
              hint!,
              style: TextStyle(color: color, fontSize: 10.5, fontFamily: 'Estedad'),
            ),
        ],
      ),
    );
  }
}

/// The app's empty state: an animated icon, a headline and an optional action.
class KaraEmpty extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  const KaraEmpty({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: c.primary.withValues(alpha: 0.10),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 42, color: c.primary),
            )
                .animate(onPlay: (ctrl) => ctrl.repeat(reverse: true))
                .scaleXY(
                  begin: 0.96,
                  end: 1.04,
                  duration: 2200.ms,
                  curve: Curves.easeInOut,
                )
                .fadeIn(duration: 500.ms),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.bold,
                fontFamily: 'Estedad',
              ),
            ),
            if (message != null) ...[
              const SizedBox(height: 8),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: TextStyle(color: c.textSecondary, fontSize: 13, height: 1.7, fontFamily: 'Estedad'),
              ),
            ],
            if (action != null) ...[const SizedBox(height: 20), action!],
          ],
        ),
      ),
    );
  }
}

/// An inline error banner with a retry action.
class KaraErrorBanner extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const KaraErrorBanner({super.key, required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return KaraCard(
      borderColor: c.danger.withValues(alpha: 0.45),
      fill: c.danger.withValues(alpha: 0.08),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline_rounded, color: c.danger, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: c.textPrimary, fontSize: 13, height: 1.6, fontFamily: 'Estedad'),
            ),
          ),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              child: Text(
                'تلاش دوباره',
                style: TextStyle(color: c.primary, fontWeight: FontWeight.bold, fontFamily: 'Estedad'),
              ),
            ),
        ],
      ),
    );
  }
}

/// A shimmering placeholder used while the first page loads.
class KaraSkeleton extends StatelessWidget {
  final double height;
  final double? width;
  final double radius;

  const KaraSkeleton({super.key, this.height = 16, this.width, this.radius = 10});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: c.cardBorder),
      ),
    )
        .animate(onPlay: (ctrl) => ctrl.repeat(reverse: true))
        .fade(begin: 0.45, end: 0.9, duration: 900.ms, curve: Curves.easeInOut);
  }
}

/// The app's primary button: a filled orange CTA with a loading state.
class KaraPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? icon;
  final bool expand;
  final Color? color;

  const KaraPrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.loading = false,
    this.icon,
    this.expand = true,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final tone = color ?? c.primary;
    final child = Container(
      height: 52,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        gradient: color == null ? c.primaryGradient : null,
        color: color,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: tone.withValues(alpha: 0.28), blurRadius: 18, offset: const Offset(0, 8)),
        ],
      ),
      child: loading
          ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 19, color: Colors.white),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Estedad',
                    ),
                  ),
                ),
              ],
            ),
    );
    final button = Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: loading ? null : onPressed,
        child: child,
      ),
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

/// A secondary (outlined) button.
class KaraGhostButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final Color? color;

  const KaraGhostButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.loading = false,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final tone = color ?? c.primary;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: loading ? null : onPressed,
        child: Container(
          height: 50,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            color: tone.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: tone.withValues(alpha: 0.4)),
          ),
          child: loading
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.2, color: tone),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 18, color: tone),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: tone,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Estedad',
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// A pill-shaped filter tab used on the list screens.
class KaraFilterTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;

  const KaraFilterTab({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
  });

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(999),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? c.primary : c.card,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? c.primary : c.cardBorder),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : c.textSecondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'Estedad',
                ),
              ),
              if (count != null && count! > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: selected ? Colors.white.withValues(alpha: 0.25) : c.primary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      color: selected ? Colors.white : c.primary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Estedad',
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A tappable list row with an icon, a title, a subtitle and a chevron.
class KaraListTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? color;

  const KaraListTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final tone = color ?? c.primary;
    return KaraCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: tone.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 19, color: tone),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'Estedad',
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'Estedad'),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) trailing!,
          if (onTap != null) ...[
            const SizedBox(width: 6),
            Icon(Icons.chevron_left_rounded, color: c.textSecondary, size: 20),
          ],
        ],
      ),
    );
  }
}

/// A toast-like inline notice used after an action succeeds.
void karaToast(BuildContext context, String message, {bool error = false}) {
  final c = KaraColors.of(context);
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Row(
        children: [
          Icon(
            error ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded,
            color: error ? c.danger : c.success,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message, style: const TextStyle(fontFamily: 'Estedad', fontSize: 13.5)),
          ),
        ],
      ),
      backgroundColor: c.card,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: error ? c.danger.withValues(alpha: 0.4) : c.success.withValues(alpha: 0.4)),
      ),
      duration: const Duration(seconds: 3),
      margin: const EdgeInsets.all(16),
    ),
  );
}

/// Formats a Toman amount with thousands separators.
String karaMoney(num value) {
  final rounded = value.round().abs();
  final digits = rounded.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('،');
    buffer.write(digits[i]);
  }
  return '${value < 0 ? '-' : ''}$buffer';
}

/// Turns a plain digit string into Persian digits.
String karaDigits(Object? value) {
  const fa = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
  return '${value ?? ''}'.split('').map((ch) {
    final code = ch.codeUnitAt(0);
    return code >= 48 && code <= 57 ? fa[code - 48] : ch;
  }).join();
}
