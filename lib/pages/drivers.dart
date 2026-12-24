import 'dart:js_interop';
import 'dart:math';
import 'dart:typed_data';

import 'package:barq_shared/barq_shared.dart';
import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

import '../common.dart';
import 'ratings.dart';
import 'trips.dart';

class DriversPage extends StatefulWidget {
  const DriversPage({super.key, required this.api});

  final Api api;

  @override
  State<DriversPage> createState() => _DriversPageState();
}

class _DriversPageState extends State<DriversPage> {
  String? _status;
  String _search = '';

  String get _path => Uri(
    path: '/api/admin/drivers',
    queryParameters: {'status': ?_status, if (_search.isNotEmpty) 'search': _search},
  ).toString();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 280,
                child: TextField(
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    labelText: tr(context, 'Name, phone or plate', 'الاسم أو الهاتف أو اللوحة'),
                  ),
                  onSubmitted: (v) => setState(() => _search = v.trim()),
                ),
              ),
              for (final status in [null, 'PENDING', 'APPROVED', 'NEEDS_INFO', 'REJECTED', 'SUSPENDED'])
                ChoiceChip(
                  label: Text(status == null ? tr(context, 'All', 'الكل') : driverStatus(context, status)),
                  selected: _status == status,
                  onSelected: (_) => setState(() => _status = status),
                ),
            ],
          ),
        ),
        Expanded(
          child: Loader<List<dynamic>>(
            reloadKey: _path,
            load: () async => await widget.api.get(_path) as List<dynamic>,
            builder: (context, rows, reload) => SingleChildScrollView(
              child: DataList(
                columns: [
                  tr(context, 'Name', 'الاسم'),
                  tr(context, 'Phone', 'الهاتف'),
                  tr(context, 'Vehicle', 'المركبة'),
                  tr(context, 'Plate', 'اللوحة'),
                  tr(context, 'Status', 'الحالة'),
                  tr(context, 'Online', 'متصل'),
                  tr(context, 'Trips', 'الرحلات'),
                ],
                rows: [
                  for (final d in rows)
                    [
                      d['fullName'],
                      phoneText(d['phone']),
                      '${d['make']} ${d['model']}',
                      d['plate'],
                      driverStatus(context, d['status']),
                      d['online'] == 1 || d['online'] == true
                          ? Icon(Icons.circle, size: 12, color: context.tokens.go)
                          : '',
                      count(d['completedTrips']),
                    ],
                ],
                onTap: (i) async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => DriverPage(api: widget.api, driver: rows[i]),
                    ),
                  );
                  await reload();
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class DriverPage extends StatelessWidget {
  const DriverPage({super.key, required this.api, required this.driver});

  final Api api;
  final Map<String, dynamic> driver;

  int get _id => driver['id'] as int;

  Future<(Map<String, dynamic>, List<dynamic>)> _load() async {
    final detail = await api.get('/api/admin/drivers/$_id') as Map<String, dynamic>;
    final config = await api.get('/api/public/config') as Map<String, dynamic>;
    return (detail, config['documentTypes'] as List<dynamic>);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('${driver['fullName']}')),
      body: Loader<(Map<String, dynamic>, List<dynamic>)>(
        load: _load,
        builder: (context, data, reload) => _body(context, data.$1, data.$2, reload),
      ),
    );
  }

  Future<void> _setStatus(BuildContext context, String status, Future<void> Function() reload) async {
    String? note;
    if (status == 'NEEDS_INFO' || status == 'REJECTED' || status == 'SUSPENDED') {
      final answer = await askForm(context, driverStatus(context, status), [
        Field('note', tr(context, 'Reason shown to the driver', 'السبب الظاهر للسائق'), ''),
      ]);
      if (answer == null) return;
      note = answer['note'] as String;
    }
    if (!context.mounted) return;
    await run(context, () => api.post('/api/admin/drivers/$_id/status', {'status': status, 'note': note}));
    await reload();
  }

  Widget _body(BuildContext context, Map<String, dynamic> detail, List<dynamic> types, Future<void> Function() reload) {
    final profile = detail['profile'] as Map<String, dynamic>;
    final documents = (detail['documents'] as List).cast<Map<String, dynamic>>();
    final wallet = detail['wallet'] as Map<String, dynamic>;
    final status = profile['status'];
    final currency = '${wallet['currency']}';
    Widget title(String text) => Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 8),
      child: Text(text, style: Theme.of(context).textTheme.titleLarge),
    );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(child: phoneText(driver['phone'])),
            Chip(label: Text(driverStatus(context, status))),
          ],
        ),
        Text('${profile['color']} ${profile['make']} ${profile['model']} · ${profile['plate']}'),
        if (profile['reviewNote'] != null) Text('${profile['reviewNote']}'),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (status != 'APPROVED')
              FilledButton(
                onPressed: () => _setStatus(context, 'APPROVED', reload),
                child: Text(tr(context, 'Approve', 'اعتماد')),
              ),
            OutlinedButton(
              onPressed: () => _setStatus(context, 'NEEDS_INFO', reload),
              child: Text(tr(context, 'Request information', 'طلب معلومات')),
            ),
            if (status != 'REJECTED' && status != 'APPROVED')
              OutlinedButton(
                onPressed: () => _setStatus(context, 'REJECTED', reload),
                child: Text(tr(context, 'Reject', 'رفض')),
              ),
            if (status != 'SUSPENDED')
              OutlinedButton(
                onPressed: () => _setStatus(context, 'SUSPENDED', reload),
                child: Text(tr(context, 'Suspend driver', 'إيقاف السائق')),
              ),
            AccountButton(api: api, userId: _id, status: '${driver['accountStatus']}'),
          ],
        ),
        title(tr(context, 'Documents', 'المستندات')),
        DataList(
          columns: [
            tr(context, 'Document', 'المستند'),
            tr(context, 'Status', 'الحالة'),
            tr(context, 'Uploaded', 'تاريخ الرفع'),
            '',
          ],
          rows: [
            for (final type in types.cast<Map<String, dynamic>>())
              _documentRow(context, type, documents.where((d) => d['type'] == type['key']).firstOrNull, reload),
          ],
        ),
        title(tr(context, 'Money', 'الحساب المالي')),
        Wrap(
          spacing: 24,
          runSpacing: 8,
          children: [
            Text(
              '${tr(context, 'Commission owed', 'العمولة المستحقة')}: ${isolateLtr(money(wallet['debt'], currency))}',
            ),
            Text('${S.of(context).debtLimit}: ${isolateLtr(money(wallet['debtLimit'], currency))}'),
            Text('${tr(context, 'Balance', 'الرصيد')}: ${isolateLtr(money(wallet['balance'], currency))}'),
            Text('${tr(context, 'Owed to driver', 'مستحق للسائق')}: ${isolateLtr(money(wallet['payable'], currency))}'),
            Text('${S.of(context).cashCollected}: ${isolateLtr(money(wallet['cashCollected'], currency))}'),
            Text('${S.of(context).commission}: ${isolateLtr(money(wallet['commission'], currency))}'),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            FilledButton.tonal(
              onPressed: () => _money(context, 'settlements', tr(context, 'Record a payment', 'تسجيل دفعة'), reload),
              child: Text(tr(context, 'Record a payment', 'تسجيل دفعة')),
            ),
            OutlinedButton(
              onPressed: () => _money(
                context,
                'adjustments',
                tr(context, 'Correction (negative = driver owes more)', 'تسوية (السالب يزيد دين السائق)'),
                reload,
              ),
              child: Text(tr(context, 'Correction', 'تسوية')),
            ),
            if ((wallet['payable'] as num) > 0)
              OutlinedButton(
                onPressed: () => _money(
                  context,
                  'payouts',
                  tr(context, 'Record a payout to the driver', 'تسجيل دفعة للسائق'),
                  reload,
                ),
                child: Text(tr(context, 'Record payout', 'تسجيل دفعة للسائق')),
              ),
          ],
        ),
        DataList(
          columns: [
            tr(context, 'Date', 'التاريخ'),
            tr(context, 'Type', 'النوع'),
            tr(context, 'Amount', 'المبلغ'),
            tr(context, 'Note', 'ملاحظة'),
          ],
          rows: [
            for (final e in wallet['entries'] as List)
              [
                dateTime(e['createdAt']),
                entryType(context, e['type']),
                money(e['amount'], '${e['currency']}'),
                e['note'],
              ],
          ],
        ),
        title(tr(context, 'Trips', 'الرحلات')),
        TripTable(trips: detail['trips'] as List),
        RatingTable(
          api: api,
          summary: detail['rating'] as Map<String, dynamic>,
          ratings: detail['ratings'] as List,
          reload: reload,
        ),
      ],
    );
  }

  Future<void> _money(BuildContext context, String kind, String label, Future<void> Function() reload) async {
    // One key per intended entry: pressing again after a lost answer does not record it twice.
    final key = List.generate(32, (_) => Random.secure().nextInt(16).toRadixString(16)).join();
    final answer = await askForm(context, label, [
      Field('amount', tr(context, 'Amount', 'المبلغ'), ''),
      Field('note', tr(context, 'Note', 'ملاحظة'), ''),
    ]);
    if (answer == null || !context.mounted) return;
    final amount = num.tryParse(westernDigits(answer['amount'] as String));
    if (amount == null) {
      await showMessage(context, tr(context, 'Enter a number', 'أدخل رقمًا'));
      return;
    }
    await run(
      context,
      () =>
          api.post('/api/admin/drivers/$_id/$kind', {'amount': amount, 'note': answer['note'], 'idempotencyKey': key}),
    );
    await reload();
  }

  List<Object?> _documentRow(
    BuildContext context,
    Map<String, dynamic> type,
    Map<String, dynamic>? sent,
    Future<void> Function() reload,
  ) {
    final s = S.of(context);
    final required = type['required'] == true || type['required'] == 1;
    final name = localName(context, type) + (required ? '' : ' (${s.optional})');
    if (sent == null) return [name, s.docMissing, '', ''];
    final status = StatusChip(
      switch (sent['status']) {
        'APPROVED' => s.docApproved,
        'REJECTED' => '${s.docRejected}${sent['note'] == null ? '' : ': ${sent['note']}'}',
        _ => s.docPending,
      },
      kind: switch (sent['status']) {
        'APPROVED' => 'ok',
        'REJECTED' => 'bad',
        _ => 'warn',
      },
    );
    Future<void> review(String verdict) async {
      String? note;
      if (verdict == 'REJECTED') {
        final answer = await askForm(context, name, [Field('note', tr(context, 'Reason', 'السبب'), '')]);
        if (answer == null) return;
        note = answer['note'] as String;
      }
      if (!context.mounted) return;
      final done = await run(
        context,
        () => api.post('/api/admin/documents/${sent['id']}/review', {'status': verdict, 'note': note}),
      );
      if (done && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              verdict == 'APPROVED'
                  ? tr(context, 'Document approved. The driver was notified.', 'تم اعتماد المستند وتم إشعار السائق.')
                  : tr(context, 'Document rejected. The driver was notified.', 'تم رفض المستند وتم إشعار السائق.'),
            ),
          ),
        );
      }
      await reload();
    }

    return [
      name,
      status,
      dateTime(sent['uploadedAt']),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: tr(context, 'View', 'عرض'),
            icon: const Icon(Icons.visibility),
            onPressed: () => showDocument(context, api, sent),
          ),
          if (sent['status'] != 'APPROVED')
            IconButton(
              tooltip: tr(context, 'Approve', 'اعتماد'),
              icon: Icon(Icons.check_circle, color: context.tokens.ok),
              onPressed: () => review('APPROVED'),
            ),
          if (sent['status'] != 'REJECTED')
            IconButton(
              tooltip: tr(context, 'Reject', 'رفض'),
              icon: Icon(Icons.cancel, color: context.tokens.danger),
              onPressed: () => review('REJECTED'),
            ),
        ],
      ),
    ];
  }
}

String entryType(BuildContext context, Object? type) {
  final s = S.of(context);
  return switch (type) {
    'CASH_COLLECTED' => s.entryCASH,
    'COMMISSION' => s.entryCOMMISSION,
    'SETTLEMENT' => s.entrySETTLEMENT,
    'ADJUSTMENT' => s.entryADJUSTMENT,
    'PAYOUT' => s.entryPAYOUT,
    'ONLINE_PAYMENT' => s.entryONLINE,
    'REFUND' => s.entryREFUND,
    'COMMISSION_REVERSAL' => s.entryREVERSAL,
    _ => '$type',
  };
}

/// Documents are private: fetched with the administrator's token, never by a public address.
Future<void> showDocument(BuildContext context, Api api, Map<String, dynamic> document) async {
  late final List<int> bytes;
  final fetched = await run(
    context,
    () async => bytes = await api.bytes('/api/admin/documents/${document['id']}/content'),
  );
  if (!fetched) return;
  if (!context.mounted) return;
  final data = Uint8List.fromList(bytes);
  if (document['mimeType'] == 'application/pdf') {
    final blob = web.Blob([data.toJS].toJS, web.BlobPropertyBag(type: 'application/pdf'));
    final link = web.HTMLAnchorElement()
      ..href = web.URL.createObjectURL(blob)
      ..download = '${document['type']}.pdf';
    link.click();
    web.URL.revokeObjectURL(link.href);
    return;
  }
  await showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      child: Stack(
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 900, maxHeight: MediaQuery.sizeOf(context).height * 0.85),
            child: InteractiveViewer(maxScale: 5, child: Image.memory(data, fit: BoxFit.contain)),
          ),
          PositionedDirectional(
            top: 4,
            end: 4,
            child: IconButton.filled(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
          ),
        ],
      ),
    ),
  );
}

/// Suspends or reactivates the whole account (sign-in in both apps).
class AccountButton extends StatefulWidget {
  const AccountButton({super.key, required this.api, required this.userId, required this.status});

  final Api api;
  final int userId;
  final String status;

  @override
  State<AccountButton> createState() => _AccountButtonState();
}

class _AccountButtonState extends State<AccountButton> {
  late String _status = widget.status;

  @override
  Widget build(BuildContext context) {
    final active = _status == 'ACTIVE';
    final label = active
        ? tr(context, 'Suspend account', 'إيقاف الحساب')
        : tr(context, 'Reactivate account', 'إعادة تفعيل الحساب');
    return OutlinedButton(
      onPressed: () async {
        if (!await confirm(context, '$label?') || !context.mounted) return;
        final next = active ? 'SUSPENDED' : 'ACTIVE';
        if (await run(context, () => widget.api.post('/api/admin/users/${widget.userId}/status', {'status': next}))) {
          if (mounted) setState(() => _status = next);
        }
      },
      child: Text(label),
    );
  }
}
