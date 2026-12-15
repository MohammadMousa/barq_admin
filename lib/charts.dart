import 'package:flutter/material.dart';

import 'common.dart';

/// Bars per day. Time runs in the reading direction (right to left in Arabic).
class DayChart extends StatelessWidget {
  const DayChart({
    super.key,
    required this.width,
    required this.title,
    required this.days,
    required this.field,
    required this.format,
  });

  final double width;
  final String title;
  final List<Map<String, dynamic>> days;
  final String field;
  final String Function(Object? value) format;

  @override
  Widget build(BuildContext context) {
    final colours = Theme.of(context).colorScheme;
    final values = [for (final d in days) ((d[field] as num?) ?? 0).toDouble()];
    final top = values.fold<double>(0, (a, b) => a > b ? a : b);
    final total = values.fold<double>(0, (a, b) => a + b);
    String day(Object? iso) => '$iso';
    return SizedBox(
      width: width,
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(isolateLtr(format(total)), style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(width: 8),
                  Text(
                    tr(context, 'Total', 'الإجمالي'),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colours.outline),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 120,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < days.length; i++)
                      Expanded(
                        child: Tooltip(
                          message: '${day(days[i]['day'])}\n${format(values[i])}',
                          child: Container(
                            alignment: Alignment.bottomCenter,
                            color: Colors.transparent,
                            padding: const EdgeInsets.symmetric(horizontal: 1),
                            child: FractionallySizedBox(
                              widthFactor: 1,
                              heightFactor: top == 0 ? 0.01 : (values[i] / top).clamp(0.01, 1.0),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: values[i] == 0 ? colours.outlineVariant : colours.primary,
                                  borderRadius: const BorderRadius.vertical(top: Radius.circular(2)),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(isolateLtr(day(days.first['day'])), style: Theme.of(context).textTheme.bodySmall),
                  Text(
                    '${tr(context, 'Peak', 'الأعلى')}: ${isolateLtr(format(top))}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  Text(isolateLtr(day(days.last['day'])), style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
