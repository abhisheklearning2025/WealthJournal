import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// A surface card matching `.card` (radius 16, 1px divider border, shadow).
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final bool tight;
  final Color? color;
  final bool dashed;
  const AppCard({
    super.key,
    required this.child,
    this.padding,
    this.tight = false,
    this.color,
    this.dashed = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: padding ?? EdgeInsets.all(tight ? 18 : 22),
      decoration: BoxDecoration(
        color: color ?? c.surface,
        borderRadius: BorderRadius.circular(Radii.card),
        border: Border.all(color: c.divider),
        boxShadow: dark
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.3),
                  blurRadius: 2,
                  offset: const Offset(0, 1),
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ]
            : [
                BoxShadow(
                  color: const Color(0xFF111827).withValues(alpha: 0.04),
                  blurRadius: 2,
                  offset: const Offset(0, 1),
                ),
                BoxShadow(
                  color: const Color(0xFF111827).withValues(alpha: 0.05),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: child,
    );
  }
}

enum BtnVariant { normal, primary, ghost, danger }

class AppButton extends StatelessWidget {
  final String? label;
  final Widget? icon;
  final VoidCallback? onTap;
  final BtnVariant variant;
  final bool large;
  final bool block;
  final Widget? child;
  final bool enabled;
  const AppButton({
    super.key,
    this.label,
    this.icon,
    this.onTap,
    this.variant = BtnVariant.normal,
    this.large = false,
    this.block = false,
    this.child,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    Color bg;
    Color fg;
    Color border;
    switch (variant) {
      case BtnVariant.primary:
        bg = c.accent;
        fg = Colors.white;
        border = c.accent;
        break;
      case BtnVariant.ghost:
        bg = c.surface2;
        fg = c.text;
        border = Colors.transparent;
        break;
      case BtnVariant.danger:
        bg = c.surface;
        fg = c.decline;
        border = c.divider2;
        break;
      case BtnVariant.normal:
        bg = c.surface;
        fg = c.text;
        border = c.divider2;
        break;
    }
    final content =
        child ??
        Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              IconTheme(
                data: IconThemeData(color: fg, size: large ? 20 : 18),
                child: icon!,
              ),
              const SizedBox(width: 8),
            ],
            if (label != null)
              Text(
                label!,
                style: TextStyle(
                  color: fg,
                  fontSize: large ? 16 : 14.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
          ],
        );
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(large ? Radii.btnLg : Radii.btn),
        child: InkWell(
          borderRadius: BorderRadius.circular(large ? Radii.btnLg : Radii.btn),
          onTap: enabled ? onTap : null,
          child: Container(
            width: block ? double.infinity : null,
            constraints: BoxConstraints(minHeight: large ? 52 : 44),
            padding: EdgeInsets.symmetric(
              horizontal: large ? 24 : 18,
              vertical: large ? 14 : 11,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(
                large ? Radii.btnLg : Radii.btn,
              ),
              border: Border.all(color: border),
            ),
            alignment: Alignment.center,
            child: content,
          ),
        ),
      ),
    );
  }
}

/// Section header `.section-h` → uppercase muted h2 + optional trailing.
class SectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final Color? color;
  const SectionHeader(this.title, {super.key, this.trailing, this.color});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Text(
              title.toUpperCase(),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
                color: color ?? c.text2,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Pill chip (up/down/flat).
class StatChip extends StatelessWidget {
  final String dir; // up | down | flat
  final String label;
  final String? pct;
  const StatChip({super.key, required this.dir, required this.label, this.pct});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    Color bg, fg;
    if (dir == 'up') {
      bg = c.gainSoft;
      fg = c.gain;
    } else if (dir == 'down') {
      bg = c.declineSoft;
      fg = c.decline;
    } else {
      bg = c.surface2;
      fg = c.text2;
    }
    final arrow = dir == 'up' ? '▲' : (dir == 'down' ? '▼' : '');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(Radii.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${arrow.isNotEmpty ? '$arrow ' : ''}$label',
            style: TextStyle(
              color: fg,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (pct != null) ...[
            const SizedBox(width: 6),
            Text(
              pct!,
              style: TextStyle(
                color: fg.withValues(alpha: 0.8),
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Bar row `.bar-row` — label + value + rounded track fill.
class BarRow extends StatelessWidget {
  final String label;
  final double value; // for the fill fraction numerator
  final double max;
  final Color color;
  final String display;
  final EdgeInsets margin;
  const BarRow({
    super.key,
    required this.label,
    required this.value,
    required this.max,
    required this.color,
    required this.display,
    this.margin = const EdgeInsets.symmetric(vertical: 14),
  });

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final pct = max > 0 ? (value / max * 100).clamp(0, 100).toDouble() : 0.0;
    return Padding(
      padding: margin,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: TextStyle(color: c.text2, fontSize: 14)),
              Text(
                display,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(Radii.pill),
            child: Container(
              height: 10,
              color: c.surface2,
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: pct / 100,
                child: Container(color: color),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Segmented control (`.seg`).
class Segmented extends StatelessWidget {
  final List<({String value, String label})> options;
  final String selected;
  final ValueChanged<String> onChanged;
  const Segmented({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(Radii.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: options.map((o) {
          final active = o.value == selected;
          return GestureDetector(
            onTap: () => onChanged(o.value),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: active ? c.surface : Colors.transparent,
                borderRadius: BorderRadius.circular(Radii.pill),
                boxShadow: active
                    ? [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 2,
                          offset: const Offset(0, 1),
                        ),
                      ]
                    : null,
              ),
              child: Text(
                o.label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: active ? c.text : c.text2,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// Category / transaction colored dot.
class CatDot extends StatelessWidget {
  final Color color;
  final double size;
  final double inner;
  final BorderRadius? radius;
  final bool round;
  const CatDot(
    this.color, {
    super.key,
    this.size = 30,
    this.inner = 11,
    this.radius,
    this.round = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: radius ?? BorderRadius.circular(9),
      ),
      child: Container(
        width: inner,
        height: inner,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
    );
  }
}

/// Empty state card `.empty`.
class EmptyState extends StatelessWidget {
  final String title;
  final String body;
  final String cta;
  final VoidCallback onCta;
  final IconData icon;
  const EmptyState({
    super.key,
    required this.title,
    required this.body,
    required this.cta,
    required this.onCta,
    this.icon = Icons.add,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 52, horizontal: 24),
      child: Column(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: c.surface2,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: c.text3),
          ),
          const SizedBox(height: 18),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Text(
              body,
              textAlign: TextAlign.center,
              style: TextStyle(color: c.text2),
            ),
          ),
          const SizedBox(height: 20),
          AppButton(
            label: cta,
            variant: BtnVariant.primary,
            large: true,
            onTap: onCta,
          ),
        ],
      ),
    );
  }
}

/// The big view title + subtitle.
class ViewTitle extends StatelessWidget {
  final String title;
  final String? sub;
  const ViewTitle(this.title, {super.key, this.sub});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 28),
        Text(
          title,
          style: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 4),
        if (sub != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 22),
            child: Text(sub!, style: TextStyle(color: c.text2, fontSize: 15)),
          )
        else
          const SizedBox(height: 22),
      ],
    );
  }
}

const numStyle = TextStyle(fontFeatures: [FontFeature.tabularFigures()]);

/// Two-column responsive grid (single column under 720px).
class Grid2 extends StatelessWidget {
  final Widget left;
  final Widget right;
  final double gap;
  const Grid2({
    super.key,
    required this.left,
    required this.right,
    this.gap = 18,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, cons) {
        if (cons.maxWidth <= 720) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              left,
              SizedBox(height: gap),
              right,
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: left),
              SizedBox(width: gap),
              Expanded(child: right),
            ],
          ),
        );
      },
    );
  }
}

/// Dashed rounded-rect outline drawn over [child] (used for derived/auto rows).
class DashedRRect extends StatelessWidget {
  final Widget child;
  final Color color;
  final double radius;
  const DashedRRect({
    super.key,
    required this.child,
    required this.color,
    this.radius = 10,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: _DashedRRectPainter(color: color, radius: radius),
      child: child,
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  final Color color;
  final double radius;
  _DashedRRectPainter({required this.color, required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    const dashWidth = 4.0;
    const dashGap = 3.0;
    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final next = (distance + dashWidth).clamp(0, metric.length).toDouble();
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashWidth + dashGap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}

/// A grid of arbitrary children in 2 columns (single column under 720px).
class WrapGrid extends StatelessWidget {
  final List<Widget> children;
  final double gap;
  const WrapGrid({super.key, required this.children, this.gap = 18});
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, cons) {
        final cols = cons.maxWidth <= 720 ? 1 : 2;
        if (cols == 1) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int i = 0; i < children.length; i++) ...[
                if (i > 0) SizedBox(height: gap),
                children[i],
              ],
            ],
          );
        }
        final rows = <Widget>[];
        for (int i = 0; i < children.length; i += 2) {
          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: children[i]),
                  SizedBox(width: gap),
                  Expanded(
                    child: i + 1 < children.length
                        ? children[i + 1]
                        : const SizedBox(),
                  ),
                ],
              ),
            ),
          );
          if (i + 2 < children.length) rows.add(SizedBox(height: gap));
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: rows,
        );
      },
    );
  }
}
