import 'package:barq_shared/barq_shared.dart';
import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

import '../common.dart';

/// Emergency alerts raised during trips: open ones first, then newest first.
class SosPage extends StatelessWidget {
  const SosPage({super.key, required this.api, required this.onChanged});

  final Api api;

  /// Called after an alert is resolved, so the count in the rail follows.
  final VoidCallback onChanged;

  Future<List<Map<String, dynamic>>> _load() async {
    final rows = (await api.get('/api/admin/sos?onlyOpen=false') as List).cast<Map<String, dynamic>>();
    // The server sends newest first; this keeps that order within each group.
    return [...rows.where((r) => r['status'] == 'OPEN'), ...rows.where((r) => r['status'] != 'OPEN')];
  }

  Future<void> _resolve(BuildContext context, Map<String, dynamic> alert, Future<void> Function() reload) async {
    final answer = await askForm(context, tr(context, 'Resolve this alert', 'إنهاء هذا البلاغ'), [
      Field('note', tr(context, 'Note (optional)', 'ملاحظة (اختياري)'), ''),
    ], action: tr(context, 'Resolve', 'إنهاء'));
    if (answer == null || !context.mounted) return;
    await run(context, () => api.post('/api/admin/sos/${alert['id']}/resolve', {'note': answer['note']}));
    await reload();
    onChanged();
  }

  Widget _person(Object? name, Object? phone) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [Text('${name ?? ''}'), phoneText(phone)],
  );

  @override
  Widget build(BuildContext context) {
    return Loader<List<Map<String, dynamic>>>(
      every: const Duration(seconds: 15),
      load: _load,
      builder: (context, rows, reload) => SingleChildScrollView(
        child: DataList(
          columns: [
            tr(context, 'Time', 'الوقت'),
            tr(context, 'Status', 'الحالة'),
            tr(context, 'Raised by', 'المُبلِّغ'),
            tr(context, 'Trip', 'الرحلة'),
            tr(context, 'Customer', 'العميل'),
            tr(context, 'Driver', 'السائق'),
            tr(context, 'Plate', 'اللوحة'),
            tr(context, 'Location', 'الموقع'),
            tr(context, 'Note', 'ملاحظة'),
          ],
          rows: [
            for (final r in rows)
              [
                dateTime(r['createdAt']),
                r['status'] == 'OPEN'
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          StatusChip(tr(context, 'Open', 'مفتوح'), kind: 'bad'),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: () => _resolve(context, r, reload),
                            child: Text(tr(context, 'Resolve', 'إنهاء')),
                          ),
                        ],
                      )
                    : StatusChip(tr(context, 'Resolved', 'منتهٍ'), kind: 'ok'),
                _person(
                  '${r['name']} · ${r['role'] == 'DRIVER' ? tr(context, 'Driver', 'السائق') : tr(context, 'Customer', 'العميل')}',
                  r['phone'],
                ),
                isolateLtr('#${r['tripId']}'),
                _person(r['customerName'], r['customerPhone']),
                _person(r['driverName'], r['driverPhone']),
                isolate('${r['plate'] ?? ''}'),
                r['lat'] == null || r['lng'] == null
                    ? tr(context, 'Not sent', 'لم يُرسل')
                    : TextButton.icon(
                        icon: const Icon(Icons.open_in_new),
                        label: Text(tr(context, 'Map', 'الخريطة')),
                        onPressed: () => web.window.open(
                          'https://www.openstreetmap.org/?mlat=${r['lat']}&mlon=${r['lng']}#map=17/${r['lat']}/${r['lng']}',
                          '_blank',
                          'noopener,noreferrer',
                        ),
                      ),
                '${r['note'] ?? ''}',
              ],
          ],
        ),
      ),
    );
  }
}
