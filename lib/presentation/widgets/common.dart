import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Rounded tonal container (`rounded-xl`, soft ambient shadow).
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final VoidCallback? onTap;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpace.lg),
    this.color = AppColors.surfaceContainerLow,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.xl);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D1B382B),
            blurRadius: 20,
            offset: Offset(0, 4),
            spreadRadius: -2,
          ),
        ],
      ),
      child: Material(
        color: color,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Small pill chip used for metadata ("44 / daq", "Maqsad: 40 000").
class Pill extends StatelessWidget {
  final String text;
  final Color background;
  final Color foreground;
  final IconData? icon;
  final bool dot;
  final EdgeInsetsGeometry padding;
  final TextStyle? style;

  const Pill({
    super.key,
    required this.text,
    this.background = AppColors.surfaceContainer,
    this.foreground = AppColors.onSurfaceVariant,
    this.icon,
    this.dot = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    this.style,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                  color: AppColors.secondary, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          if (icon != null) ...[
            Icon(icon, size: 14, color: foreground),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              text,
              style: (style ?? AppText.labelSm).copyWith(color: foreground),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Full-width pill-shaped primary button.
class PrimaryButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool busy;
  final Color color;

  const PrimaryButton({
    super.key,
    required this.label,
    this.icon,
    required this.onPressed,
    this.busy = false,
    this.color = AppColors.primaryContainer,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: Material(
        color: enabled ? color : color.withValues(alpha: 0.5),
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? onPressed : null,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (busy)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: AppColors.onPrimary),
                )
              else if (icon != null)
                Icon(icon, size: 22, color: AppColors.onPrimary),
              const SizedBox(width: AppSpace.sm),
              Flexible(
                child: Text(
                  label,
                  style: AppText.headlineSm.copyWith(
                      color: AppColors.onPrimary, letterSpacing: 0.3),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Quiet text button ("+ Avvalgi seansni qo'shish", "Seansni bekor qilish").
class QuietButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final Color color;
  final TextStyle? style;

  const QuietButton({
    super.key,
    required this.label,
    this.icon,
    required this.onPressed,
    this.color = AppColors.secondary,
    this.style,
  });

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: color,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(label,
                style: (style ?? AppText.labelMd).copyWith(color: color)),
          ),
        ],
      ),
    );
  }
}

/// Circular icon badge used in info cards.
class IconBadge extends StatelessWidget {
  final IconData icon;
  final Color background;
  final Color foreground;
  final double size;

  const IconBadge({
    super.key,
    required this.icon,
    this.background = AppColors.primaryFixed,
    this.foreground = AppColors.onPrimaryFixed,
    this.size = 40,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: Icon(icon, size: size / 2, color: foreground),
    );
  }
}

/// Thin circular progress ring with rounded caps.
class ProgressRing extends StatelessWidget {
  final double fraction;
  final double strokeWidth;
  final Color trackColor;
  final Color color;
  final Widget? child;

  const ProgressRing({
    super.key,
    required this.fraction,
    this.strokeWidth = 7,
    this.trackColor = AppColors.surfaceContainerHigh,
    this.color = AppColors.primaryContainer,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: fraction.clamp(0.0, 1.0)),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOut,
      builder: (context, value, _) => CustomPaint(
        painter: _RingPainter(value, strokeWidth, trackColor, color),
        child: Center(child: child),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double fraction;
  final double stroke;
  final Color track;
  final Color color;
  _RingPainter(this.fraction, this.stroke, this.track, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final r = (math.min(size.width, size.height) - stroke) / 2;
    final c = rect.center;
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawCircle(c, r, base);
    if (fraction <= 0) return;
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2,
        2 * math.pi * fraction, false, arc);
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.fraction != fraction || old.color != color || old.track != track;
}

/// Thin horizontal progress bar.
class ThinBar extends StatelessWidget {
  final double fraction;
  final Color color;
  final Color track;
  final double height;
  const ThinBar({
    super.key,
    required this.fraction,
    this.color = AppColors.secondary,
    this.track = AppColors.surfaceContainerHighest,
    this.height = 6,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        height: height,
        child: Stack(children: [
          Positioned.fill(child: ColoredBox(color: track)),
          FractionallySizedBox(
            widthFactor: fraction.clamp(0.0, 1.0),
            child: ColoredBox(color: color),
          ),
        ]),
      ),
    );
  }
}

/// Segmented chip selector (design: chips & filters).
class ChoiceChips<T> extends StatelessWidget {
  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T>? onChanged;

  const ChoiceChips({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpace.sm,
      runSpacing: AppSpace.sm,
      children: [
        for (final (value, label) in options)
          Material(
            color: value == selected
                ? AppColors.primaryContainer
                : AppColors.surfaceContainer,
            shape: const StadiumBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onChanged == null ? null : () => onChanged!(value),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Text(
                  label,
                  style: AppText.labelLg.copyWith(
                    color: value == selected
                        ? AppColors.surface
                        : AppColors.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Small key/value tile used on statistics and calibration screens.
class StatTile extends StatelessWidget {
  final String label;
  final String value;
  final String? caption;

  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.caption,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppText.labelMd),
          const SizedBox(height: 4),
          Text(value,
              style: AppText.headlineSm.copyWith(fontFeatures: AppText.tabular)),
          if (caption != null) ...[
            const SizedBox(height: 2),
            Text(caption!, style: AppText.labelSm.copyWith(fontWeight: FontWeight.w500)),
          ],
        ],
      ),
    );
  }
}

/// Two-column grid of [StatTile]s.
class StatGrid extends StatelessWidget {
  final List<Widget> tiles;
  const StatGrid({super.key, required this.tiles});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < tiles.length; i += 2) {
      rows.add(IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: tiles[i]),
            const SizedBox(width: AppSpace.sm),
            Expanded(
                child: i + 1 < tiles.length ? tiles[i + 1] : const SizedBox()),
          ],
        ),
      ));
      if (i + 2 < tiles.length) rows.add(const SizedBox(height: AppSpace.sm));
    }
    return Column(children: rows);
  }
}

/// Screen title bar matching the design's fixed header.
class ScreenHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final bool showBack;

  const ScreenHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.showBack = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      padding: EdgeInsets.only(
          left: showBack ? AppSpace.sm : AppSpace.margin, right: AppSpace.sm),
      child: Row(
        children: [
          if (showBack)
            IconButton(
              tooltip: 'Orqaga',
              icon: const Icon(Icons.arrow_back, size: 22),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(title,
                      style: showBack ? AppText.headlineSm : AppText.headlineMd,
                      overflow: TextOverflow.ellipsis),
                ),
                if (subtitle != null) ...[
                  const SizedBox(width: AppSpace.sm),
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: AppColors.secondary.withValues(alpha: 0.6),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Flexible(
                    child: Text(subtitle!.toUpperCase(),
                        style: AppText.eyebrow.copyWith(fontSize: 12),
                        overflow: TextOverflow.ellipsis),
                  ),
                ],
              ],
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

/// Confirmation dialog. Returns true only if the user confirmed.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text('Bekor qilish',
              style: AppText.labelLg.copyWith(color: AppColors.onSurfaceVariant)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel,
              style: AppText.labelLg.copyWith(
                  color: destructive
                      ? AppColors.terracotta
                      : AppColors.primaryContainer)),
        ),
      ],
    ),
  );
  return result ?? false;
}

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
