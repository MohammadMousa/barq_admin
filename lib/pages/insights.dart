import 'package:barq_shared/barq_shared.dart';
import 'package:flutter/material.dart';

import '../charts.dart';
import '../common.dart';

String _words(String code) =>
    code.toLowerCase().split('_').map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}').join(' ');

/// The configured name of a payment method when the server sends one, else a translation of its key.
String paymentMethodName(BuildContext context, Object? method, [Object? name]) {
  if (name is Map) {
    final text = name[Localizations.localeOf(context).languageCode] ?? name['en'];
    if (text != null && '$text'.isNotEmpty) return '$text';
  }
  return switch ('$method'.toLowerCase()) {
    'cash' => tr(context, 'Cash', 'نقدًا'),
    'stripe' => tr(context, 'Card', 'بطاقة'),
    'myfatoorah' => tr(context, 'MyFatoorah', 'ماي فاتورة'),
    'mada' => tr(context, 'Mada', 'مدى'),
    'apple_pay' => tr(context, 'Apple Pay', 'Apple Pay'),
    _ => _words('$method'),
  };
}

String cancellationReasonName(BuildContext context, Object? reason) => switch ('$reason'.toUpperCase()) {
  'CUSTOMER_ASSIGNED' => tr(context, 'Customer cancelled after a driver was chosen', 'ألغى العميل بعد اختيار السائق'),
  'CUSTOMER_EN_ROUTE' => tr(context, 'Customer cancelled while the driver was coming', 'ألغى العميل أثناء قدوم السائق'),
  'CUSTOMER_ARRIVED' => tr(context, 'Customer cancelled after the driver arrived', 'ألغى العميل بعد وصول السائق'),
  'DRIVER_ASSIGNED' => tr(context, 'Driver cancelled after being chosen', 'ألغى السائق بعد اختياره'),
  'DRIVER_EN_ROUTE' => tr(context, 'Driver cancelled on the way', 'ألغى السائق أثناء الطريق'),
  'DRIVER_ARRIVED' => tr(context, 'Driver cancelled after arriving', 'ألغى السائق بعد الوصول'),
  'NO_DRIVER_FOUND' => tr(context, 'No driver found', 'لم يتوفر سائق'),
  'REQUEST_WITHDRAWN' => tr(context, 'Request withdrawn while waiting', 'سحب العميل الطلب أثناء الانتظار'),
  _ => _words('$reason'),
};

List<Map<String, dynamic>> _list(Object? value) =>
    value is List ? value.cast<Map<String, dynamic>>() : const <Map<String, dynamic>>[];

/// Demand and cancellations: when people ask for trips, how fares move, why trips are cancelled.
class InsightsPage extends StatefulWidget {
  const InsightsPage({super.key, required this.api});

  final Api api;

  @override
  State<InsightsPage> createState() => _InsightsPageState();
}

class _InsightsPageState extends State<InsightsPage> {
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
      every: const Duration(seconds: 60),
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
        final daily = ([..._list(overview['daily'])]..sort((a, b) => '${a['day']}'.compareTo('${b['day']}')))
            .where(
              (d) =>
                  _n(d['completed']) > 0 && '${d['day']}' != DateTime.now().toUtc().toIso8601String().substring(0, 10),
            )
            .toList();
        // Trips by hour and by weekday, from the weekday x hour counts.
        final byHour = List.filled(24, 0.0);
        final byWeekday = List.filled(7, 0.0);
        for (final c in _list(insights['peakHours'])) {
          final trips = _n(c['trips']);
          byHour[(_n(c['hour']).toInt()).clamp(0, 23)] += trips;
          byWeekday[(_n(c['weekday']).toInt() - 1).clamp(0, 6)] += trips;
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
        final fares = [for (final d in daily) _n(d['gross']) / _n(d['completed'])];
        final reasons = _list(insights['cancellationReasons']);
        final slices = [
          for (final r in reasons)
            DonutSlice(cancellationReasonName(context, r['reason']), _n(r['count']), count(r['count'])),
        ];
        final shown = slices.take(3).toList();
        if (slices.length > 3) {
          final rest = slices.skip(3).fold<double>(0, (a, s) => a + s.value);
          shown.add(DonutSlice(tr(context, 'Other', 'أخرى'), rest, count(rest)));
        }
        final cancelled = slices.fold<double>(0, (a, s) => a + s.value);
        String percent(Object? v) => v == null ? '–' : '${count(v)}%';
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
            Widget chart(Widget c, String oldest, String newest, {List<String>? all}) => Column(
              mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
              children: [
                if (wide) Expanded(child: c) else c,
                if (all != null) AxisLabels(labels: all) else AxisEnds(oldest: oldest, newest: newest),
              ],
            );
            Widget empty() => Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(child: Text(tr(context, 'Nothing here', 'لا يوجد'))),
            );
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: DateFilter(range: _range, onChanged: (v) => setState(() => _range = v)),
                ),
                const SizedBox(height: 8),
                pair(
                  Panel(
                    fill: wide,
                    title: tr(context, 'Trips by hour of the day', 'الرحلات حسب ساعة اليوم'),
                    figure: count(byHour.fold<double>(0, (a, b) => a + b)),
                    child: chart(
                      AreaChart(
                        values: byHour,
                        liveLast: false,
                        label: (i) => '${i.toString().padLeft(2, '0')}:00  ·  ${count(byHour[i])}',
                      ),
                      '00:00',
                      '23:00',
                    ),
                  ),
                  Panel(
                    title: tr(context, 'Requests and cancellations', 'الطلبات والإلغاءات'),
                    child: FigureList(
                      rows: [
                        (tr(context, 'Requests', 'الطلبات'), count(overview['requests']), null),
                        (tr(context, 'Completed trips', 'رحلات مكتملة'), count(overview['completedTrips']), null),
                        (tr(context, 'Cancelled trips', 'رحلات ملغاة'), count(overview['cancelledTrips']), null),
                        (tr(context, 'Acceptance rate', 'نسبة القبول'), percent(overview['acceptanceRate']), tokens.ok),
                        (
                          tr(context, 'Cancellation rate', 'نسبة الإلغاء'),
                          percent(overview['cancellationRate']),
                          tokens.danger,
                        ),
                        (
                          tr(context, 'Average fare', 'متوسط الأجرة'),
                          overview['averageFare'] == null ? '–' : money(overview['averageFare'], currency),
                          null,
                        ),
                      ],
                    ),
                  ),
                  flexA: 16,
                  flexB: 10,
                ),
                const SizedBox(height: gap),
                pair(
                  Panel(
                    fill: wide,
                    title: tr(context, 'Trips by weekday', 'الرحلات حسب يوم الأسبوع'),
                    figure: count(byWeekday.fold<double>(0, (a, b) => a + b)),
                    child: chart(
                      WeeksChart(
                        values: byWeekday,
                        hollowLast: false,
                        label: (i) => '${days[i]}  ·  ${count(byWeekday[i])}',
                      ),
                      days.first,
                      days.last,
                      all: days,
                    ),
                  ),
                  Panel(
                    fill: wide,
                    title: '${tr(context, 'Average fare per day', 'متوسط الأجرة يوميًا')} (${currencyName(currency)})',
                    figure: overview['averageFare'] == null ? '–' : money(overview['averageFare']),
                    child: daily.length < 2
                        ? empty()
                        : chart(
                            AreaChart(
                              values: fares,
                              liveLast: false,
                              label: (i) => '${daily[i]['day']}  ·  ${money(fares[i])}',
                            ),
                            '${daily.first['day']}',
                            '${daily.last['day']}',
                          ),
                  ),
                ),
                const SizedBox(height: gap),
                Panel(
                  title: tr(context, 'Why requests ended without a trip', 'لماذا انتهت الطلبات دون رحلة'),
                  child: slices.isEmpty
                      ? empty()
                      : DonutChart(
                          slices: shown,
                          total: count(cancelled),
                          unit: tr(context, 'not completed', 'طلبات غير مكتملة'),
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

double _n(Object? v) => ((v as num?) ?? 0).toDouble();
