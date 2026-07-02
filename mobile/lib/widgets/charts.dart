import 'dart:math';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../services/formatters.dart';

class ChartPoint {
  final double y;
  final String label;
  final String valueText;
  ChartPoint(this.y, this.label, this.valueText);
}

/// Trend area+line chart with tap tooltip (matches trendChart).
class TrendChart extends StatefulWidget {
  final List<ChartPoint> points;
  final double height;
  const TrendChart({super.key, required this.points, this.height = 200});

  @override
  State<TrendChart> createState() => _TrendChartState();
}

class _TrendChartState extends State<TrendChart> {
  int? sel;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    if (widget.points.length < 2) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Text(
          "Your trend line appears once you've saved a couple of monthly check-ins.",
          style: TextStyle(color: c.text2),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, cons) {
        final w = cons.maxWidth;
        final h = widget.height;
        const padL = 8.0, padR = 8.0, padT = 18.0, padB = 26.0;
        final ys = widget.points.map((p) => p.y).toList();
        double mn = ys.reduce(min), mx = ys.reduce(max);
        if (mn == mx) {
          mn -= 1;
          mx += 1;
        }
        final range = mx - mn, pad = range * 0.18;
        mn -= pad;
        mx += pad;
        double xAt(int i) =>
            padL + (i / (widget.points.length - 1)) * (w - padL - padR);
        double yAt(double v) =>
            padT + (1 - (v - mn) / (mx - mn)) * (h - padT - padB);

        final summary =
            'Line chart of ${widget.points.length} points, from ${widget.points.first.valueText} in ${widget.points.first.label} to ${widget.points.last.valueText} in ${widget.points.last.label}.';

        return Semantics(
          label: summary,
          child: GestureDetector(
            onTapDown: (d) {
              final x = d.localPosition.dx;
              int best = 0;
              double bd = double.infinity;
              for (int i = 0; i < widget.points.length; i++) {
                final dd = (xAt(i) - x).abs();
                if (dd < bd) {
                  bd = dd;
                  best = i;
                }
              }
              setState(() => sel = (sel == best) ? null : best);
            },
            child: SizedBox(
              width: w,
              height: h,
              child: CustomPaint(
                painter: _TrendPainter(
                  points: widget.points,
                  xAt: xAt,
                  yAt: yAt,
                  accent: c.accent,
                  surface: c.surface,
                  text3: c.text3,
                  h: h,
                  padL: padL,
                  padB: padB,
                  sel: sel,
                ),
                foregroundPainter: null,
                child: sel != null
                    ? _Tooltip(
                        x: xAt(sel!),
                        y: yAt(widget.points[sel!].y),
                        month: widget.points[sel!].label,
                        value: widget.points[sel!].valueText,
                        maxWidth: w,
                      )
                    : null,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Tooltip extends StatelessWidget {
  final double x, y, maxWidth;
  final String month, value;
  const _Tooltip({
    required this.x,
    required this.y,
    required this.month,
    required this.value,
    required this.maxWidth,
  });
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    const tw = 120.0;
    final maxLeft = (maxWidth - tw).clamp(0.0, double.infinity);
    final left = (x - tw / 2).clamp(0.0, maxLeft);
    return Stack(
      children: [
        Positioned(
          left: left,
          top: (y - 52).clamp(0, 9999).toDouble(),
          width: tw,
          child: IgnorePointer(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(
                color: c.text,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    month,
                    style: TextStyle(
                      color: c.bg.withValues(alpha: 0.7),
                      fontSize: 10.5,
                    ),
                  ),
                  Text(
                    value,
                    style: TextStyle(color: c.bg, fontSize: 12),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TrendPainter extends CustomPainter {
  final List<ChartPoint> points;
  final double Function(int) xAt;
  final double Function(double) yAt;
  final Color accent, surface, text3;
  final double h, padL, padB;
  final int? sel;
  _TrendPainter({
    required this.points,
    required this.xAt,
    required this.yAt,
    required this.accent,
    required this.surface,
    required this.text3,
    required this.h,
    required this.padL,
    required this.padB,
    required this.sel,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final line = Path();
    for (int i = 0; i < points.length; i++) {
      final x = xAt(i), y = yAt(points[i].y);
      if (i == 0) {
        line.moveTo(x, y);
      } else {
        line.lineTo(x, y);
      }
    }
    final area = Path.from(line)
      ..lineTo(xAt(points.length - 1), h - padB)
      ..lineTo(padL, h - padB)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [accent.withValues(alpha: 0.16), accent.withValues(alpha: 0)],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    for (int i = 0; i < points.length; i++) {
      final r = (sel == i) ? 4.6 : 3.2;
      final x = xAt(i), y = yAt(points[i].y);
      canvas.drawCircle(Offset(x, y), r, Paint()..color = surface);
      canvas.drawCircle(
        Offset(x, y),
        r,
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    // x labels
    final step = (points.length / 5).ceil();
    for (int i = 0; i < points.length; i++) {
      if (i % step == 0 || i == points.length - 1) {
        final tp = TextPainter(
          text: TextSpan(
            text: points[i].label,
            style: TextStyle(color: text3, fontSize: 11),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        double tx = xAt(i);
        if (i == 0) {
          tx = xAt(i);
        } else if (i == points.length - 1) {
          tx = xAt(i) - tp.width;
        } else {
          tx = xAt(i) - tp.width / 2;
        }
        tp.paint(canvas, Offset(tx, h - 18));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TrendPainter old) =>
      old.sel != sel || old.points != points;
}

/// Donut chart with center value + legend.
class Donut extends StatelessWidget {
  final List<({Color color, String label, double value})> slices;
  final double centerVal;
  const Donut({super.key, required this.slices, required this.centerVal});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final total = slices.fold(0.0, (s, x) => s + x.value);
    if (total <= 0) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(
          "Add some assets to see how they're spread.",
          style: TextStyle(color: c.text2),
        ),
      );
    }
    final summary =
        'Asset allocation donut chart: ${slices.map((s) => '${s.label} ${(s.value / total * 100).round()}%').join(', ')}.';
    return Semantics(
      label: summary,
      child: Wrap(
        spacing: 20,
        runSpacing: 16,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 140,
            height: 140,
            child: CustomPaint(
              painter: _DonutPainter(slices, total, c),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Net worth',
                      style: TextStyle(color: c.text3, fontSize: 10),
                    ),
                    Text(
                      fmtCompact(centerVal),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 150, maxWidth: 260),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: slices.map((s) {
                final pc = (s.value / total * 100).round();
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4.5),
                  child: Row(
                    children: [
                      Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: s.color,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          s.label,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: c.text2, fontSize: 13.5),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '$pc%',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<({Color color, String label, double value})> slices;
  final double total;
  final AppColors c;
  _DonutPainter(this.slices, this.total, this.c);

  @override
  void paint(Canvas canvas, Size size) {
    const r = 58.0, sw = 18.0;
    final center = Offset(size.width / 2, size.height / 2);
    double start = -pi / 2;
    for (final s in slices) {
      final sweep = (s.value / total) * 2 * pi;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: r),
        start,
        sweep,
        false,
        Paint()
          ..color = s.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = sw,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) => old.slices != slices;
}

/// A simple line chart (net worth + optional dashed moving average).
class LineChart extends StatelessWidget {
  final List<double> series;
  final List<double>? dashed;
  final Color color;
  final List<String> labels;
  final double height;
  const LineChart({
    super.key,
    required this.series,
    this.dashed,
    required this.color,
    required this.labels,
    this.height = 200,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      label: series.isEmpty
          ? 'Line chart, no data yet.'
          : 'Line chart of ${series.length} points, from ${money(series.first)} to ${money(series.last)}.',
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(
          painter: _LinePainter(series, dashed, color, labels, c.text3, height),
        ),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  final List<double> series;
  final List<double>? dashed;
  final Color color;
  final List<String> labels;
  final Color text3;
  final double h;
  _LinePainter(
    this.series,
    this.dashed,
    this.color,
    this.labels,
    this.text3,
    this.h,
  );

  @override
  void paint(Canvas canvas, Size size) {
    const padL = 8.0, padR = 8.0, padT = 18.0, padB = 26.0;
    final all = [...series, ...?dashed];
    double mn = all.reduce(min), mx = all.reduce(max);
    if (mn == mx) {
      mn -= 1;
      mx += 1;
    }
    final range = mx - mn, pad = range * 0.18;
    mn -= pad;
    mx += pad;
    double xAt(int i) =>
        padL +
        (series.length > 1 ? i / (series.length - 1) : 0) *
            (size.width - padL - padR);
    double yAt(double v) =>
        padT + (1 - (v - mn) / (mx - mn)) * (size.height - padT - padB);

    Path pathOf(List<double> vals) {
      final p = Path();
      for (int i = 0; i < vals.length; i++) {
        if (i == 0) {
          p.moveTo(xAt(i), yAt(vals[i]));
        } else {
          p.lineTo(xAt(i), yAt(vals[i]));
        }
      }
      return p;
    }

    canvas.drawPath(
      pathOf(series),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    if (dashed != null) {
      final dp = _dash(pathOf(dashed!), 5, 4);
      canvas.drawPath(
        dp,
        Paint()
          ..color = text3
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round,
      );
    }
    _drawLabels(canvas, size, xAt);
  }

  void _drawLabels(Canvas canvas, Size size, double Function(int) xAt) {
    final step = (labels.length / 5).ceil();
    for (int i = 0; i < labels.length; i++) {
      if (i % step == 0 || i == labels.length - 1) {
        final tp = TextPainter(
          text: TextSpan(
            text: labels[i],
            style: TextStyle(color: text3, fontSize: 11),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        double tx = xAt(i);
        if (i == 0) {
          tx = xAt(i);
        } else if (i == labels.length - 1) {
          tx = xAt(i) - tp.width;
        } else {
          tx = xAt(i) - tp.width / 2;
        }
        tp.paint(canvas, Offset(tx, size.height - 18));
      }
    }
  }

  Path _dash(Path src, double on, double off) {
    final dest = Path();
    for (final metric in src.computeMetrics()) {
      double dist = 0;
      while (dist < metric.length) {
        final len = min(on, metric.length - dist);
        dest.addPath(metric.extractPath(dist, dist + len), Offset.zero);
        dist += on + off;
      }
    }
    return dest;
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) => old.series != series;
}

/// Cash flow chart: net line + zero baseline + colored dots.
class CashflowChart extends StatelessWidget {
  final List<double> net;
  final List<String> labels;
  const CashflowChart({super.key, required this.net, required this.labels});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final positive = net.where((v) => v >= 0).length;
    return Semantics(
      label:
          'Cash flow chart over ${net.length} months; net was positive in $positive of them.',
      child: SizedBox(
        height: 190,
        width: double.infinity,
        child: CustomPaint(painter: _CashflowPainter(net, labels, c)),
      ),
    );
  }
}

class _CashflowPainter extends CustomPainter {
  final List<double> net;
  final List<String> labels;
  final AppColors c;
  _CashflowPainter(this.net, this.labels, this.c);

  @override
  void paint(Canvas canvas, Size size) {
    const padL = 8.0, padR = 8.0, padT = 16.0, padB = 26.0;
    final all = [...net, 0.0];
    double mn = all.reduce(min), mx = all.reduce(max);
    if (mn == mx) {
      mn -= 1;
      mx += 1;
    }
    final range = mx - mn, pad = range * 0.16;
    mn -= pad;
    mx += pad;
    double xAt(int i) =>
        padL +
        (net.length > 1 ? i / (net.length - 1) : 0) *
            (size.width - padL - padR);
    double yAt(double v) =>
        padT + (1 - (v - mn) / (mx - mn)) * (size.height - padT - padB);
    final zeroY = yAt(0);
    canvas.drawLine(
      Offset(padL, zeroY),
      Offset(size.width - padR, zeroY),
      Paint()
        ..color = c.divider2
        ..strokeWidth = 1,
    );
    final p = Path();
    for (int i = 0; i < net.length; i++) {
      if (i == 0) {
        p.moveTo(xAt(i), yAt(net[i]));
      } else {
        p.lineTo(xAt(i), yAt(net[i]));
      }
    }
    canvas.drawPath(
      p,
      Paint()
        ..color = c.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    for (int i = 0; i < net.length; i++) {
      final col = net[i] >= 0 ? c.gain : c.decline;
      canvas.drawCircle(
        Offset(xAt(i), yAt(net[i])),
        2.6,
        Paint()..color = c.surface,
      );
      canvas.drawCircle(
        Offset(xAt(i), yAt(net[i])),
        2.6,
        Paint()
          ..color = col
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    final step = (labels.length / 5).ceil();
    for (int i = 0; i < labels.length; i++) {
      if (i % step == 0 || i == labels.length - 1) {
        final tp = TextPainter(
          text: TextSpan(
            text: labels[i],
            style: TextStyle(color: c.text3, fontSize: 11),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        double tx = xAt(i);
        if (i == labels.length - 1) {
          tx = xAt(i) - tp.width;
        } else if (i != 0) {
          tx = xAt(i) - tp.width / 2;
        }
        tp.paint(canvas, Offset(tx, size.height - 18));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CashflowPainter old) => old.net != net;
}

/// Tiny sparkline.
class Sparkline extends StatelessWidget {
  final List<double> vals;
  final Color color;
  const Sparkline({super.key, required this.vals, required this.color});

  @override
  Widget build(BuildContext context) {
    if (vals.length < 2) return const SizedBox.shrink();
    return Semantics(
      label:
          'Sparkline of ${vals.length} points, from ${money(vals.first)} to ${money(vals.last)}.',
      child: SizedBox(
        height: 44,
        width: double.infinity,
        child: CustomPaint(painter: _SparkPainter(vals, color)),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  final List<double> vals;
  final Color color;
  _SparkPainter(this.vals, this.color);
  @override
  void paint(Canvas canvas, Size size) {
    double mn = vals.reduce(min), mx = vals.reduce(max);
    if (mn == mx) {
      mn -= 1;
      mx += 1;
    }
    double xAt(int i) => (i / (vals.length - 1)) * size.width;
    double yAt(double v) => 4 + (1 - (v - mn) / (mx - mn)) * (size.height - 8);
    final p = Path();
    for (int i = 0; i < vals.length; i++) {
      if (i == 0) {
        p.moveTo(xAt(i), yAt(vals[i]));
      } else {
        p.lineTo(xAt(i), yAt(vals[i]));
      }
    }
    canvas.drawPath(
      p,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _SparkPainter old) => old.vals != vals;
}
