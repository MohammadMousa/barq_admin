import 'package:barq_shared/barq_shared.dart';
import 'package:flutter/material.dart';

import '../charts.dart';
import '../common.dart';
import 'insights.dart' show paymentMethodName;

List<Map<String, dynamic>> _list(Object? value) =>
    value is List ? value.cast<Map<String, dynamic>>() : const <Map<String, dynamic>>[];

/// The API lists newest first; the charts read oldest first.
List<Map<String, dynamic>> _oldestFirst(List<Map<String, dynamic>> rows, String key) =>
    [...rows]..sort((a, b) => '${a[key]}'.compareTo('${b[key]}'));

double _num(Object? v) => ((v as num?) ?? 0).toDouble();

/// The whole business on one screen: what is live, money, performance, when trips happen, how people pay, who earns.
class OverviewPage extends StatefulWidget {
  const OverviewPage({super.key, required this.api});

  final Api api;

  @override
  State<OverviewPage> createState() => _OverviewPageState();
}

class _OverviewPageState extends State<OverviewPage> {
  /// One period drives the whole page; it starts as the last 30 days.
  DateTimeRange? _range = _last30();

  static DateTimeRange _last30() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return DateTimeRange(start: today.subtract(const Duration(days: 29)), end: today);
  }

  @override
  Widget build(BuildContext context) {
    return Loader<(Map<String, dynamic>, Map<String, dynamic>)>(
      reloadKey: _range,
      every: const Duration(seconds: 30),
      load: () async {
        final query = DateFilter.query(_range);
        final results = await Future.wait([
          widget.api.get('/api/admin/overview$query'),
          widget.api.get('/api/admin/insights$query'),
        ]);
        return (results[0] as Map<String, dynamic>, results[1] as Map<String, dynamic>);
      },
      builder: (context, data, reload) {
        final (overview, insights) = data;
        final currency = '${overview['currency']}';
        final tokens = context.tokens;
        // Today is not finished: it is left out of the charts and the sums beside them.
        final today = DateTime.now().toUtc().toIso8601String().substring(0, 10);
        final daily = _oldestFirst(_list(overview['daily']), 'day').where((d) => '${d['day']}' != today).toList();
        final weeks = _oldestFirst(_list(insights['commissionByWeek']), 'weekStart');
        final methods = _list(insights['paymentMethods']);
        String percent(Object? v) => v == null ? '–' : '${count(v)}%';
        final grossTotal = daily.fold<double>(0, (a, d) => a + _num(d['gross']));
        final completedTotal = daily.fold<double>(0, (a, d) => a + _num(d['completed']));
        return LayoutBuilder(
          builder: (context, constraints) {
            const gap = 12.0;
            final inner = constraints.maxWidth - 32;
            final wide = inner >= 900;
            Widget pair(Widget a, Widget b, {int flexA = 1, int flexB = 1}) => wide
                ? SizedBox(
                    height: 300,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(flex: flexA * 10, child: a),
                        const SizedBox(width: gap),
                        Expanded(flex: flexB * 10, child: b),
                      ],
                    ),
                  )
                : Column(
                    children: [
                      a,
                      const SizedBox(height: gap),
                      b,
                    ],
                  );
            final live = [
              (tr(context, 'Active trips', 'رحلات جارية'), count(overview['activeTrips']), true),
              (tr(context, 'Open requests', 'طلبات مفتوحة'), count(overview['openRequests']), true),
              (tr(context, 'Drivers online', 'سائقون متصلون'), count(overview['onlineDrivers']), true),
              (tr(context, 'Waiting for review', 'بانتظار المراجعة'), count(overview['pendingDrivers']), false),
            ];
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _LiveStrip(columns: inner >= 1000 ? 4 : (inner >= 560 ? 2 : 1), width: inner, items: live),
                const SizedBox(height: gap),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: DateFilter(range: _range, onChanged: (v) => setState(() => _range = v)),
                ),
                const SizedBox(height: 8),
                pair(
                  Panel(
                    fill: wide,
                    title: tr(context, 'Gross volume per day', 'إجمالي المعاملات يوميًا'),
                    figure: money(grossTotal, currency),
                    child: daily.length < 2
                        ? _Empty()
                        : Column(
                            mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
                            children: [
                              _grow(
                                wide,
                                AreaChart(
                                  values: [for (final d in daily) _num(d['gross'])],
                                  liveLast: false,
                                  label: (i) => '${daily[i]['day']}  ·  ${money(daily[i]['gross'], currency)}',
                                ),
                              ),
                              AxisEnds(oldest: '${daily.first['day']}', newest: '${daily.last['day']}'),
                            ],
                          ),
                  ),
                  Panel(
                    title: tr(context, 'Performance', 'الأداء'),
                    child: FigureList(
                      rows: [
                        (
                          tr(context, 'Commission revenue', 'إيراد العمولة'),
                          money(overview['commissionRevenue'], currency),
                          null,
                        ),
                        (
                          tr(context, 'Average fare', 'متوسط الأجرة'),
                          overview['averageFare'] == null ? '–' : money(overview['averageFare'], currency),
                          null,
                        ),
                        (tr(context, 'Completed trips', 'رحلات مكتملة'), count(overview['completedTrips']), null),
                        (tr(context, 'Cancelled trips', 'رحلات ملغاة'), count(overview['cancelledTrips']), null),
                        (tr(context, 'Acceptance rate', 'نسبة القبول'), percent(overview['acceptanceRate']), tokens.ok),
                        (
                          tr(context, 'Cancellation rate', 'نسبة الإلغاء'),
                          percent(overview['cancellationRate']),
                          tokens.danger,
                        ),
                        (
                          tr(context, 'Drivers', 'السائقون'),
                          '${count(overview['verifiedDrivers'])} / ${count(overview['drivers'])}',
                          null,
                        ),
                      ],
                    ),
                  ),
                  flexA: 16,
                  flexB: 10,
                ),
                const SizedBox(height: gap),
                Panel(
                  title: tr(context, 'Peak hours (00 to 23)', 'ساعات الذروة (00 إلى 23)'),
                  child: Heatmap(cells: _list(insights['peakHours'])),
                ),
                const SizedBox(height: gap),
                pair(
                  Panel(
                    fill: wide,
                    title: tr(
                      context,
                      'Completed trips per day, with a 7-day average',
                      'الرحلات المكتملة يوميًا، مع متوسط 7 أيام',
                    ),
                    figure: count(completedTotal),
                    child: daily.length < 2
                        ? _Empty()
                        : Column(
                            mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
                            children: [
                              _grow(
                                wide,
                                BarsChart(
                                  values: [for (final d in daily) _num(d['completed'])],
                                  liveLast: false,
                                  label: (i) => '${daily[i]['day']}  ·  ${count(daily[i]['completed'])}',
                                ),
                              ),
                              AxisEnds(oldest: '${daily.first['day']}', newest: '${daily.last['day']}'),
                            ],
                          ),
                  ),
                  Panel(
                    fill: wide,
                    title: '${tr(context, 'Commission per week', 'العمولة الأسبوعية')} (${currencyName(currency)})',
                    figure: money(weeks.fold<double>(0, (a, w) => a + _num(w['commission']))),
                    child: weeks.length < 2
                        ? _Empty()
                        : Column(
                            mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
                            children: [
                              _grow(
                                wide,
                                WeeksChart(
                                  values: [for (final w in weeks) _num(w['commission'])],
                                  label: (i) => '${weeks[i]['weekStart']}  ·  ${money(weeks[i]['commission'])}',
                                ),
                              ),
                              AxisEnds(oldest: '${weeks.first['weekStart']}', newest: '${weeks.last['weekStart']}'),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: gap),
                Panel(
                  title: tr(context, 'Payment methods', 'طرق الدفع'),
                  child: methods.isEmpty
                      ? _Empty()
                      : DonutChart(
                          total: money(methods.fold<double>(0, (a, m) => a + _num(m['amount']))),
                          unit: currencyName(currency),
                          slices: [
                            for (final m in methods)
                              DonutSlice(
                                paymentMethodName(context, m['method'], m['name']),
                                _num(m['amount']),
                                money(m['amount']),
                              ),
                          ],
                        ),
                ),
                const SizedBox(height: gap),
                Card(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                        child: Text(
                          tr(context, 'Top drivers, by gross earnings', 'أفضل السائقين حسب إجمالي الأرباح'),
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: tokens.muted),
                        ),
                      ),
                      DataList(
                        numeric: const {1, 2, 3},
                        columns: [
                          tr(context, 'Driver', 'السائق'),
                          tr(context, 'Trips', 'الرحلات'),
                          tr(context, 'Rating', 'التقييم'),
                          '${tr(context, 'Gross', 'الإجمالي')} (${currencyName(currency)})',
                        ],
                        rows: [
                          for (final d in _list(insights['topDrivers']))
                            [
                              d['fullName'],
                              count(d['trips']),
                              d['rating'] == null ? '–' : stars(d['rating']),
                              money(d['gross']),
                            ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

/// A chart takes the height its card has left, when the card has a fixed height.
Widget _grow(bool grow, Widget chart) => grow ? Expanded(child: chart) : chart;

class _Empty extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Center(child: Text(tr(context, 'Nothing here', 'لا يوجد'))),
  );
}

/// What is happening at this moment, in one strip. A spark dot marks a live figure; the one that is not live waits
/// for the office, so it takes the warning colour.
class _LiveStrip extends StatelessWidget {
  const _LiveStrip({required this.items, required this.columns, required this.width});

  final List<(String, String, bool)> items;
  final int columns;
  final double width;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final text = Theme.of(context).textTheme;
    // Inside the card's one-pixel border.
    final cell = (width - 2) / columns;
    return Card(
      margin: EdgeInsets.zero,
      child: Wrap(
        children: [
          for (final (label, value, live) in items)
            SizedBox(
              width: cell,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    if (live) ...[
                      Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(color: tokens.spark, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Text(isolateLtr(value), style: text.headlineSmall?.copyWith(color: live ? null : tokens.warn)),
                    const SizedBox(width: 10),
                    Expanded(child: Text(label)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
