import 'dart:math' as math;

import 'package:barq_shared/barq_shared.dart';
import 'package:flutter/material.dart';

import 'common.dart';

/// Charts of the dashboard: one chart type per question. Time runs in the reading direction, so the newest point is on
/// the left in Arabic. Everything is drawn at real pixel size, so strokes, dots and bars never stretch.

const double _chartHeight = 120;

/// Softer shades of the primary colour, for the second and third slice or series.
Color shade2(BuildContext context) =>
    Color.lerp(Theme.of(context).colorScheme.primary, Theme.of(context).cardColor, 0.45)!;
Color shade3(BuildContext context) =>
    Color.lerp(Theme.of(context).colorScheme.primary, Theme.of(context).cardColor, 0.75)!;

/// A card: a quiet title, an optional big figure, then the content.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.title,
    this.figure,
    this.child,
    this.fill = false,
    this.padding = const EdgeInsets.all(16),
  });

  final String title;
  final String? figure;
  final Widget? child;

  /// Give the content all the height the card has (a chart then grows to the card's height).
  final bool fill;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
          children: [
            Text(title, style: theme.textTheme.bodyMedium?.copyWith(color: context.tokens.muted)),
            if (figure != null) ...[
              const SizedBox(height: 4),
              Text(isolateLtr(figure!), style: theme.textTheme.headlineMedium),
            ],
            if (child != null) ...[const SizedBox(height: 8), if (fill) Expanded(child: child!) else child!],
          ],
        ),
      ),
    );
  }
}

/// Shows the value under the pointer: the nearest point along the time axis.
class _Hover extends StatefulWidget {
  const _Hover({required this.count, required this.build, required this.label});

  final int count;
  final CustomPainter Function(int? hovered, bool rtl, Color primary, BarqTokens tokens, Color second, Color card)
  build;
  final String Function(int index) label;

  @override
  State<_Hover> createState() => _HoverState();
}

class _HoverState extends State<_Hover> {
  int? _index;

  @override
  void didUpdateWidget(covariant _Hover old) {
    super.didUpdateWidget(old);
    // New data: forget a pointer position left over from before.
    if (old.count != widget.count) _index = null;
  }

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final tokens = context.tokens;
    final primary = Theme.of(context).colorScheme.primary;
    final card = Theme.of(context).cardColor;
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        final height = box.hasBoundedHeight ? math.max(60.0, box.maxHeight - 20) : _chartHeight;
        int? at(double x) {
          if (widget.count == 0) return null;
          if (widget.count == 1) return 0;
          final step = (width - 12) / (widget.count - 1);
          final i = ((rtl ? width - 6 - x : x - 6) / step).round();
          return i.clamp(0, widget.count - 1);
        }

        return MouseRegion(
          onHover: (e) => setState(() => _index = at(e.localPosition.dx)),
          onExit: (_) => setState(() => _index = null),
          child: SizedBox(
            height: height + 20,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 20,
                  height: height,
                  child: CustomPaint(painter: widget.build(_index, rtl, primary, tokens, shade2(context), card)),
                ),
                if (_index != null)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: Text(
                      isolateLtr(widget.label(_index!)),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

abstract class _SeriesPainter extends CustomPainter {
  _SeriesPainter(this.values, this.hovered, this.rtl, this.primary, this.tokens, this.second, this.card);

  final List<double> values;
  final int? hovered;
  final bool rtl;
  final Color primary;
  final BarqTokens tokens;
  final Color second;
  final Color card;

  double top = 1;
  Size area = Size.zero;

  /// Index 0 is the oldest; it sits at the far side of the reading direction (the right in Arabic).
  Offset pos(int i, [double? value]) {
    final n = values.length;
    final step = n <= 1 ? 0.0 : (area.width - 12) / (n - 1);
    final x = rtl ? area.width - 6 - i * step : 6 + i * step;
    final v = value ?? values[i];
    return Offset(x, area.height - 4 - (top == 0 ? 0 : v / top) * (area.height - 8));
  }

  void grid(Canvas canvas) {
    final paint = Paint()
      ..color = tokens.line
      ..strokeWidth = 1;
    for (final k in [0.25, 0.5, 0.75, 1.0]) {
      final y = area.height * k - (k == 1 ? 0.5 : 0);
      canvas.drawLine(Offset(0, y), Offset(area.width, y), paint);
    }
  }

  Path smooth(List<double> a, [int count = -1]) {
    final path = Path();
    final n = count < 0 ? a.length : count;
    for (var i = 0; i < n; i++) {
      final p = pos(i, a[i]);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        final q = pos(i - 1, a[i - 1]);
        final mid = (p.dx + q.dx) / 2;
        path.cubicTo(mid, q.dy, mid, p.dy, p.dx, p.dy);
      }
    }
    return path;
  }

  void dot(Canvas canvas, Offset at, Color fill, Color edge) {
    canvas.drawCircle(at, 4, Paint()..color = fill);
    canvas.drawCircle(
      at,
      4,
      Paint()
        ..color = edge
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  void hoverMark(Canvas canvas) {
    final h = hovered;
    if (h == null || h >= values.length) return;
    final p = pos(h);
    canvas.drawLine(
      Offset(p.dx, 0),
      Offset(p.dx, area.height),
      Paint()
        ..color = tokens.muted.withValues(alpha: 0.5)
        ..strokeWidth = 1,
    );
  }

  Paint get stroke => Paint()
    ..color = primary
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;

  @override
  bool shouldRepaint(covariant _SeriesPainter old) => true;
}

class _AreaPainter extends _SeriesPainter {
  _AreaPainter(
    super.values,
    super.hovered,
    super.rtl,
    super.primary,
    super.tokens,
    super.second,
    super.card,
    this.liveLast,
  );

  final bool liveLast;

  @override
  void paint(Canvas canvas, Size size) {
    area = size;
    top = values.fold<double>(0, math.max) * 1.1;
    grid(canvas);
    if (values.length < 2) return;
    final line = smooth(values);
    final fill = Path.from(line)
      ..lineTo(pos(values.length - 1).dx, size.height)
      ..lineTo(pos(0).dx, size.height)
      ..close();
    canvas.drawPath(fill, Paint()..color = primary.withValues(alpha: 0.13));
    canvas.drawPath(line, stroke);
    hoverMark(canvas);
    if (liveLast) dot(canvas, pos(values.length - 1), tokens.spark, card);
    final h = hovered;
    if (h != null && h < values.length && !(liveLast && h == values.length - 1)) dot(canvas, pos(h), primary, card);
  }
}

class _BarsPainter extends _SeriesPainter {
  _BarsPainter(
    super.values,
    super.hovered,
    super.rtl,
    super.primary,
    super.tokens,
    super.second,
    super.card,
    this.liveLast,
  );

  final bool liveLast;

  @override
  void paint(Canvas canvas, Size size) {
    area = size;
    top = values.fold<double>(0, math.max) * 1.1;
    grid(canvas);
    final n = values.length;
    for (var i = 0; i < n; i++) {
      final p = pos(i);
      final colour = i == n - 1 && liveLast ? tokens.spark : (i == hovered ? primary : second);
      final h = math.max(size.height - p.dy, values[i] == 0 ? 0.0 : 3.0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(p.dx - 3, size.height - h, 6, h), const Radius.circular(3)),
        Paint()..color = colour,
      );
    }
    if (n > 1) {
      final average = [
        for (var i = 0; i < n; i++)
          values.sublist(math.max(0, i - 6), i + 1).reduce((a, b) => a + b) / (i - math.max(0, i - 6) + 1),
      ];
      canvas.drawPath(smooth(average), stroke);
    }
  }
}

class _WeeksPainter extends _SeriesPainter {
  _WeeksPainter(
    super.values,
    super.hovered,
    super.rtl,
    super.primary,
    super.tokens,
    super.second,
    super.card,
    this.hollowLast,
  );

  final bool hollowLast;

  @override
  void paint(Canvas canvas, Size size) {
    area = size;
    top = values.fold<double>(0, math.max) * 1.1;
    grid(canvas);
    final n = values.length;
    if (n == 0) return;
    if (n > 1 && !hollowLast) canvas.drawPath(smooth(values), stroke);
    if (n > 2 && hollowLast) canvas.drawPath(smooth(values, n - 1), stroke);
    if (n > 1 && hollowLast) {
      // The unfinished week is a dashed step to a hollow point.
      final a = pos(n - 2), b = pos(n - 1);
      final length = (b - a).distance;
      for (var d = 0.0; d < length; d += 8) {
        canvas.drawLine(Offset.lerp(a, b, d / length)!, Offset.lerp(a, b, math.min(d + 4, length) / length)!, stroke);
      }
    }
    hoverMark(canvas);
    for (var i = 0; i < n; i++) {
      dot(canvas, pos(i), hollowLast && i == n - 1 ? card : primary, primary);
    }
  }
}

/// A smooth area line: money over time. The last point is spark yellow when it is today.
class AreaChart extends StatelessWidget {
  const AreaChart({super.key, required this.values, required this.label, this.liveLast = true});

  final List<double> values;
  final String Function(int index) label;
  final bool liveLast;

  @override
  Widget build(BuildContext context) => _Hover(
    count: values.length,
    label: label,
    build: (h, rtl, primary, tokens, second, card) =>
        _AreaPainter(values, h, rtl, primary, tokens, second, card, liveLast),
  );
}

/// Thin fixed-width bars with a 7-day average line: counts per day.
class BarsChart extends StatelessWidget {
  const BarsChart({super.key, required this.values, required this.label, this.liveLast = true});

  final List<double> values;
  final String Function(int index) label;
  final bool liveLast;

  @override
  Widget build(BuildContext context) => _Hover(
    count: values.length,
    label: label,
    build: (h, rtl, primary, tokens, second, card) =>
        _BarsPainter(values, h, rtl, primary, tokens, second, card, liveLast),
  );
}

/// A line with a point per week; the last, unfinished week is hollow.
class WeeksChart extends StatelessWidget {
  const WeeksChart({super.key, required this.values, required this.label, this.hollowLast = true});

  /// The last point is an unfinished period (hollow, dashed step).
  final bool hollowLast;

  final List<double> values;
  final String Function(int index) label;

  @override
  Widget build(BuildContext context) => _Hover(
    count: values.length,
    label: label,
    build: (h, rtl, primary, tokens, second, card) =>
        _WeeksPainter(values, h, rtl, primary, tokens, second, card, hollowLast),
  );
}

/// The oldest and the newest label of an axis, the oldest first in the reading direction.
class AxisEnds extends StatelessWidget {
  const AxisEnds({super.key, required this.oldest, required this.newest});

  final String oldest;
  final String newest;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(color: context.tokens.muted);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(isolateLtr(oldest), style: style),
          Text(isolateLtr(newest), style: style),
        ],
      ),
    );
  }
}

/// Every label of an axis, evenly spread, the first one first in the reading direction.
class AxisLabels extends StatelessWidget {
  const AxisLabels({super.key, required this.labels});

  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(color: context.tokens.muted);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [for (final l in labels) Text(l, style: style)],
      ),
    );
  }
}

class DonutSlice {
  const DonutSlice(this.label, this.value, this.text);

  final String label;
  final double value;
  final String text;
}

/// Share of a whole, with the total in the middle and a legend beside it.
class DonutChart extends StatelessWidget {
  const DonutChart({super.key, required this.slices, required this.total, required this.unit});

  final List<DonutSlice> slices;
  final String total;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colours = [theme.colorScheme.primary, shade2(context), shade3(context), context.tokens.muted];
    Color colour(int i) => colours[math.min(i, colours.length - 1)];
    final sum = slices.fold<double>(0, (a, s) => a + s.value);
    String percent(DonutSlice s) => '${sum == 0 ? 0 : (100 * s.value / sum).round()}%';
    final donut = Semantics(
      label: [for (final s in slices) '${s.label} ${percent(s)}'].join(', '),
      child: SizedBox(
        width: 140,
        height: 140,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: const Size(140, 140),
              painter: _DonutPainter(
                [for (final s in slices) s.value],
                [for (var i = 0; i < slices.length; i++) colour(i)],
                context.tokens.soft,
              ),
            ),
            // Inside the ring (140 - 2 x 20 wide); a long label shrinks instead of crossing it.
            SizedBox(
              width: 92,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(isolateLtr(total), style: theme.textTheme.titleMedium),
                    Text(
                      unit,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(color: context.tokens.muted),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final legend = Column(
      children: [
        for (var i = 0; i < slices.length; i++)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: BoxDecoration(
              border: i == slices.length - 1 ? null : Border(bottom: BorderSide(color: context.tokens.line)),
            ),
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(color: colour(i), borderRadius: BorderRadius.circular(3)),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(slices[i].label)),
                Text(isolateLtr('${slices[i].text}  ·  ${percent(slices[i])}'), style: theme.textTheme.titleSmall),
              ],
            ),
          ),
      ],
    );
    return Row(
      children: [
        donut,
        const SizedBox(width: 28),
        Expanded(child: legend),
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.values, this.colours, this.empty);

  final List<double> values;
  final List<Color> colours;
  final Color empty;

  @override
  void paint(Canvas canvas, Size size) {
    final sum = values.fold<double>(0, (a, b) => a + b);
    final rect = Rect.fromLTWH(10, 10, size.width - 20, size.height - 20);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 20;
    if (sum == 0) {
      canvas.drawArc(rect, 0, math.pi * 2, false, ring..color = empty);
      return;
    }
    var start = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      final sweep = values[i] / sum * math.pi * 2;
      if (sweep <= 0) continue;
      canvas.drawArc(
        rect,
        start,
        math.max(0.001, sweep - (values.length > 1 ? 0.03 : 0)),
        false,
        ring..color = colours[i],
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) => true;
}

/// Hours across (always left to right, 00 to 23), one row per weekday: a stronger cell is a busier hour.
class Heatmap extends StatelessWidget {
  const Heatmap({super.key, required this.cells});

  final List<Map<String, dynamic>> cells;

  @override
  Widget build(BuildContext context) {
    final grid = List.generate(7, (_) => List.filled(24, 0));
    var top = 0;
    for (final c in cells) {
      final d = ((c['weekday'] as num).toInt() - 1).clamp(0, 6);
      final h = (c['hour'] as num).toInt().clamp(0, 23);
      grid[d][h] = (c['trips'] as num).toInt();
      if (grid[d][h] > top) top = grid[d][h];
    }
    final days = [
      tr(context, 'Mon', 'الاثنين'),
      tr(context, 'Tue', 'الثلاثاء'),
      tr(context, 'Wed', 'الأربعاء'),
      tr(context, 'Thu', 'الخميس'),
      tr(context, 'Fri', 'الجمعة'),
      tr(context, 'Sat', 'السبت'),
      tr(context, 'Sun', 'الأحد'),
    ];
    if (top == 0) return Center(child: Text(tr(context, 'Nothing here', 'لا يوجد')));
    final primary = Theme.of(context).colorScheme.primary;
    final small = Theme.of(context).textTheme.labelSmall?.copyWith(color: context.tokens.muted);
    Widget ltr(Widget child) => Directionality(textDirection: TextDirection.ltr, child: child);
    return Column(
      children: [
        for (var d = 0; d < 7; d++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 1),
            child: Row(
              children: [
                SizedBox(width: 64, child: Text(days[d], style: small)),
                Expanded(
                  child: ltr(
                    Row(
                      children: [
                        for (var h = 0; h < 24; h++)
                          Expanded(
                            child: Tooltip(
                              message:
                                  '${days[d]} ${h.toString().padLeft(2, '0')}:00\n${count(grid[d][h])} ${tr(context, 'trips', 'رحلة')}',
                              child: Container(
                                height: 16,
                                margin: const EdgeInsets.symmetric(horizontal: 1),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(2),
                                  color: grid[d][h] == 0
                                      ? context.tokens.soft
                                      : primary.withValues(alpha: 0.15 + 0.85 * grid[d][h] / top),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 4),
        Row(
          children: [
            const SizedBox(width: 64),
            Expanded(
              child: ltr(
                Row(
                  children: [
                    for (var h = 0; h < 24; h++)
                      Expanded(
                        child: h % 3 == 0
                            ? Text(h.toString().padLeft(2, '0'), textAlign: TextAlign.center, style: small)
                            : const SizedBox(),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// A label and a figure per line: the "performance" list.
class FigureList extends StatelessWidget {
  const FigureList({super.key, required this.rows});

  /// Label, value, and an optional colour for the value.
  final List<(String, String, Color?)> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        for (final (label, value, colour) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Expanded(
                  child: Text(label, style: theme.textTheme.bodyMedium?.copyWith(color: context.tokens.muted)),
                ),
                Text(isolateLtr(value), style: theme.textTheme.titleSmall?.copyWith(color: colour)),
              ],
            ),
          ),
      ],
    );
  }
}
