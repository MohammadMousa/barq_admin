import 'package:barq_shared/barq_shared.dart';
import 'package:flutter/material.dart';

import '../common.dart';
import '../charts.dart';

class OverviewPage extends StatefulWidget {
  const OverviewPage({super.key, required this.api});

  final Api api;

  @override
  State<OverviewPage> createState() => _OverviewPageState();
}

class _OverviewPageState extends State<OverviewPage> {
  DateTimeRange? _range;

  @override
  Widget build(BuildContext context) {
    return Loader<Map<String, dynamic>>(
      key: ValueKey(_range),
      every: const Duration(seconds: 30),
      load: () async => await widget.api.get('/api/admin/overview${DateFilter.query(_range)}') as Map<String, dynamic>,
      builder: (context, data, reload) {
        final currency = '${data['currency']}';
        return LayoutBuilder(
          builder: (context, constraints) {
            const gap = 12.0;
            final inner = constraints.maxWidth - 32;
            final columns = inner >= 1000 ? 4 : (inner >= 560 ? 2 : 1);
            final cardWidth = (inner - gap * (columns - 1)) / columns;
            final chartWidth = columns == 1 ? inner : (inner - gap) / 2;
            Widget card(String label, String value) => SizedBox(
              width: cardWidth,
              child: Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 8),
                      Text(isolateLtr(value), style: Theme.of(context).textTheme.headlineSmall),
                    ],
                  ),
                ),
              ),
            );
            Widget group(String title, List<Widget> cards, {Widget? trailing}) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 24, bottom: 8),
                  child: Row(
                    children: [
                      Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
                      ?trailing,
                    ],
                  ),
                ),
                Wrap(spacing: gap, runSpacing: gap, children: cards),
              ],
            );
            final last = _range == null ? ' · last 30 days' : '';
            final lastAr = _range == null ? ' · آخر 30 يومًا' : '';
            String percent(Object? v) => v == null ? '–' : '${count(v)}%';
            final daily = data['daily'] is List
                ? (data['daily'] as List).cast<Map<String, dynamic>>()
                : const <Map<String, dynamic>>[];
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                group(tr(context, 'Now', 'الآن'), [
                  card(tr(context, 'Active trips', 'رحلات جارية'), count(data['activeTrips'])),
                  card(tr(context, 'Open requests', 'طلبات مفتوحة'), count(data['openRequests'])),
                  card(tr(context, 'Drivers online', 'سائقون متصلون'), count(data['onlineDrivers'])),
                  card(tr(context, 'Waiting for review', 'بانتظار المراجعة'), count(data['pendingDrivers'])),
                ]),
                group(
                  tr(context, 'Business', 'الأعمال'),
                  [
                    card(tr(context, 'Gross volume', 'إجمالي المعاملات'), money(data['grossVolume'], currency)),
                    card(
                      tr(context, 'Commission revenue', 'إيراد العمولة'),
                      money(data['commissionRevenue'], currency),
                    ),
                    card(
                      tr(context, 'Average fare', 'متوسط الأجرة'),
                      data['averageFare'] == null ? '–' : money(data['averageFare'], currency),
                    ),
                    card(tr(context, 'Requests', 'الطلبات'), count(data['requests'])),
                    card(tr(context, 'Completed trips', 'رحلات مكتملة'), count(data['completedTrips'])),
                    card(tr(context, 'Cancelled trips', 'رحلات ملغاة'), count(data['cancelledTrips'])),
                    card(tr(context, 'Acceptance rate', 'نسبة القبول'), percent(data['acceptanceRate'])),
                    card(tr(context, 'Cancellation rate', 'نسبة الإلغاء'), percent(data['cancellationRate'])),
                  ],
                  trailing: DateFilter(range: _range, onChanged: (v) => setState(() => _range = v)),
                ),
                if (daily.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      DayChart(
                        width: chartWidth,
                        title: tr(context, 'Completed trips per day$last', 'الرحلات المكتملة يوميًا$lastAr'),
                        days: daily,
                        field: 'completed',
                        format: count,
                      ),
                      DayChart(
                        width: chartWidth,
                        title: tr(
                          context,
                          'Gross volume per day ($currency)$last',
                          'إجمالي المعاملات يوميًا ($currency)$lastAr',
                        ),
                        days: daily,
                        field: 'gross',
                        format: (v) => money(v),
                      ),
                    ],
                  ),
                ],
                group(tr(context, 'People', 'المستخدمون'), [
                  card(tr(context, 'Customers', 'العملاء'), count(data['customers'])),
                  card(tr(context, 'Drivers', 'السائقون'), count(data['drivers'])),
                  card(tr(context, 'Approved drivers', 'سائقون معتمدون'), count(data['verifiedDrivers'])),
                ]),
              ],
            );
          },
        );
      },
    );
  }
}
