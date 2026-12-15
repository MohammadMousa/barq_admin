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
              driver: trip['driverLat'] == null ? null : point(trip, 'driver'),
            ),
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
      length: 2,
      child: Column(
        children: [
          TabBar(
            tabs: [
              Tab(text: tr(context, 'Trips', 'الرحلات')),
              Tab(text: tr(context, 'Open requests', 'طلبات مفتوحة')),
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
                        key: ValueKey(_path),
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
              ],
            ),
          ),
        ],
      ),
    );
  }
}
