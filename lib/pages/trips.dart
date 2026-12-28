import 'package:barq_shared/barq_shared.dart';
import 'package:flutter/material.dart';

import '../common.dart';

/// The trips of one person, or of everyone.
class TripTable extends StatelessWidget {
  const TripTable({super.key, required this.trips, this.everyone = false, this.showCommission = true});

  final List<dynamic> trips;
  final bool everyone;

  /// Customers do not pay commission, so their page leaves the column out.
  final bool showCommission;

  @override
  Widget build(BuildContext context) {
    return DataList(
      columns: [
        '#',
        tr(context, 'Date', 'التاريخ'),
        tr(context, 'Service', 'الخدمة'),
        if (everyone) tr(context, 'Customer', 'العميل'),
        if (everyone) tr(context, 'Driver', 'السائق'),
        tr(context, 'Fare', 'الأجرة'),
        if (showCommission) tr(context, 'Commission', 'العمولة'),
        tr(context, 'Payment', 'الدفع'),
        tr(context, 'Status', 'الحالة'),
        tr(context, 'Map', 'الخريطة'),
      ],
      rows: [
        for (final t in trips.cast<Map<String, dynamic>>())
          [
            '${t['id']}',
            dateTime(t['createdAt']),
            t['service'] == 'PARCEL' ? S.of(context).parcel : S.of(context).ride,
            if (everyone) '${t['customerName'] ?? ''}',
            if (everyone) '${t['driverName'] ?? ''}',
            money(t['fare'], '${t['currency']}'),
            if (showCommission) t['commission'] == null ? '' : money(t['commission'], '${t['currency']}'),
            paymentName(context, t['paymentMethod']),
            tripStatus(context, t['status'], parcel: t['service'] == 'PARCEL'),
            IconButton(icon: const Icon(Icons.map), onPressed: () => showRoute(context, t)),
          ],
      ],
    );
  }
}

/// Bookings waiting for their time, soonest first. Times are the country's, whatever the browser's zone is.
class _ScheduledRequests extends StatelessWidget {
  const _ScheduledRequests({required this.api});

  final Api api;

  Future<List<dynamic>> _load() async {
    final config = await api.get('/api/public/config') as Map<String, dynamic>;
    countryTimeZone = '${(config['country'] as Map?)?['timezone'] ?? ''}';
    return await api.get('/api/admin/requests/scheduled') as List<dynamic>;
  }

  @override
  Widget build(BuildContext context) {
    return Loader<List<dynamic>>(
      every: const Duration(seconds: 10),
      load: _load,
      builder: (context, rows, reload) => SingleChildScrollView(
        child: DataList(
          columns: [
            '#',
            tr(context, 'Scheduled for', 'الموعد'),
            tr(context, 'Service', 'الخدمة'),
            tr(context, 'Customer', 'العميل'),
            tr(context, 'Phone', 'الهاتف'),
            tr(context, 'Price', 'السعر'),
            tr(context, 'Distance', 'المسافة'),
            tr(context, 'Stops', 'المحطات'),
            tr(context, 'Map', 'الخريطة'),
          ],
          rows: [
            for (final r in rows.cast<Map<String, dynamic>>())
              [
                '${r['id']}',
                zoneText(r['scheduledAt']),
                r['service'] == 'PARCEL' ? S.of(context).parcel : S.of(context).ride,
                r['customerName'],
                phoneText(r['customerPhone']),
                money(r['proposedPrice'], '${r['currency']}'),
                kmText(r['distanceMetres']),
                count(stopsOf(r).length),
                IconButton(icon: const Icon(Icons.map), onPressed: () => showRoute(context, r)),
              ],
          ],
        ),
      ),
    );
  }
}

/// The stops under the map, numbered in visiting order and ticked once reached.
class _StopList extends StatelessWidget {
  const _StopList({required this.stops});

  final List<Map<String, dynamic>> stops;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 160),
      child: ListView(
        shrinkWrap: true,
        children: [
          for (final (i, stop) in stops.indexed)
            ListTile(
              dense: true,
              leading: CircleAvatar(radius: 12, child: Text('${i + 1}')),
              title: Text(isolate('${stop['address'] ?? S.of(context).stopLabel('${i + 1}')}')),
              trailing: stop['reachedAt'] == null
                  ? null
                  : Icon(Icons.check_circle, color: context.tokens.ok, semanticLabel: S.of(context).stopReached),
            ),
        ],
      ),
    );
  }
}

Future<void> showRoute(BuildContext context, Map<String, dynamic> trip) => showDialog<void>(
  context: context,
  builder: (context) => Dialog(
    child: SizedBox(
      width: 700,
      height: 500,
      child: Column(
        children: [
          Expanded(
            child: MapView(
              appId: 'com.barq.barq_admin',
              pickup: point(trip, 'pickup'),
              dropoff: point(trip, 'dropoff'),
              stopMarks: stopsOf(trip),
              driver: trip['driverLat'] == null ? null : point(trip, 'driver'),
            ),
          ),
          if (stopsOf(trip).isNotEmpty)
            _StopList(
              stops: (trip['stops'] as List).cast<Map<String, dynamic>>().toList()
                ..sort((a, b) => (a['position'] as num).compareTo(b['position'] as num)),
            ),
          OverflowBar(
            children: [TextButton(onPressed: () => Navigator.pop(context), child: Text(S.of(context).ok))],
          ),
        ],
      ),
    ),
  ),
);

class TripsPage extends StatefulWidget {
  const TripsPage({super.key, required this.api});

  final Api api;

  @override
  State<TripsPage> createState() => _TripsPageState();
}

class _TripsPageState extends State<TripsPage> {
  String? _status;
  DateTimeRange? _range;

  String get _path {
    final query = '${_status == null ? '' : '&status=$_status'}${DateFilter.query(_range, '&')}';
    return '/api/admin/trips${query.replaceFirst('&', '?')}';
  }

  @override
  Widget build(BuildContext context) {
    final filters = {
      'ACTIVE': tr(context, 'Active', 'جارية'),
      'COMPLETED': tr(context, 'Completed', 'مكتملة'),
      'CANCELLED': tr(context, 'Cancelled', 'ملغاة'),
      '': tr(context, 'All', 'الكل'),
    };
    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          TabBar(
            tabs: [
              Tab(text: tr(context, 'Trips', 'الرحلات')),
              Tab(text: tr(context, 'Open requests', 'طلبات مفتوحة')),
              Tab(text: tr(context, 'Scheduled', 'المجدولة')),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          for (final f in filters.entries)
                            ChoiceChip(
                              label: Text(f.value),
                              selected: (_status ?? '') == f.key,
                              onSelected: (_) => setState(() => _status = f.key.isEmpty ? null : f.key),
                            ),
                          DateFilter(range: _range, onChanged: (v) => setState(() => _range = v)),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Loader<List<dynamic>>(
                        reloadKey: _path,
                        every: const Duration(seconds: 10),
                        load: () async => await widget.api.get(_path) as List<dynamic>,
                        builder: (context, rows, reload) =>
                            SingleChildScrollView(child: TripTable(trips: rows, everyone: true)),
                      ),
                    ),
                  ],
                ),
                Loader<List<dynamic>>(
                  every: const Duration(seconds: 10),
                  load: () async => await widget.api.get('/api/admin/requests') as List<dynamic>,
                  builder: (context, rows, reload) => SingleChildScrollView(
                    child: DataList(
                      columns: [
                        '#',
                        tr(context, 'Created', 'الوقت'),
                        tr(context, 'Service', 'الخدمة'),
                        tr(context, 'Customer', 'العميل'),
                        tr(context, 'Phone', 'الهاتف'),
                        tr(context, 'Price', 'السعر'),
                        tr(context, 'Offers', 'العروض'),
                        tr(context, 'Map', 'الخريطة'),
                      ],
                      rows: [
                        for (final r in rows.cast<Map<String, dynamic>>())
                          [
                            '${r['id']}',
                            dateTime(r['createdAt']),
                            r['service'] == 'PARCEL' ? S.of(context).parcel : S.of(context).ride,
                            r['customerName'],
                            phoneText(r['customerPhone']),
                            money(r['proposedPrice'], '${r['currency']}'),
                            count(r['pendingOffers']),
                            IconButton(icon: const Icon(Icons.map), onPressed: () => showRoute(context, r)),
                          ],
                      ],
                    ),
                  ),
                ),
                _ScheduledRequests(api: widget.api),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
