import 'package:barq_shared/barq_shared.dart';
import 'package:flutter/material.dart';

import '../common.dart';
import 'drivers.dart';

class FinancePage extends StatefulWidget {
  const FinancePage({super.key, required this.api});

  final Api api;

  @override
  State<FinancePage> createState() => _FinancePageState();
}

class _FinancePageState extends State<FinancePage> {
  DateTimeRange? _range;

  @override
  Widget build(BuildContext context) {
    return Loader<Map<String, dynamic>>(
      key: ValueKey(_range),
      load: () async => await widget.api.get('/api/admin/finance${DateFilter.query(_range)}') as Map<String, dynamic>,
      builder: (context, data, reload) {
        final currency = '${data['currency']}';
        Widget total(String label, Object? value) => Chip(label: Text('$label: ${isolateLtr(money(value, currency))}'));
        Widget title(String text) => Padding(
          padding: const EdgeInsets.only(top: 24, bottom: 8),
          child: Text(text, style: Theme.of(context).textTheme.titleLarge),
        );
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: DateFilter(range: _range, onChanged: (v) => setState(() => _range = v)),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                total(S.of(context).cashCollected, data['cashCollected']),
                total(S.of(context).commission, data['commission']),
                total(S.of(context).onlinePayments, data['onlinePayments']),
                total(
                  tr(context, 'Refunds charged to drivers', 'استرداد محمّل على السائقين'),
                  data['refundedFromDrivers'],
                ),
                total(S.of(context).settled, data['settled']),
                total(tr(context, 'Paid to drivers', 'المدفوع للسائقين'), data['paidOut']),
                total(tr(context, 'Corrections', 'التسويات'), data['adjustments']),
                total(tr(context, 'Debt now', 'الدين الحالي'), data['outstandingDebt']),
              ],
            ),
            title(tr(context, 'Driver balances (negative = owes the platform)', 'أرصدة السائقين (السالب دين للمنصة)')),
            DataList(
              columns: [
                tr(context, 'Driver', 'السائق'),
                tr(context, 'Phone', 'الهاتف'),
                tr(context, 'Balance', 'الرصيد'),
              ],
              rows: [
                for (final b in data['balances'] as List)
                  [b['fullName'], phoneText(b['phone']), money(b['balance'], currency)],
              ],
            ),
            title(tr(context, 'Transactions', 'الحركات')),
            DataList(
              columns: [
                tr(context, 'Date', 'التاريخ'),
                tr(context, 'Driver', 'السائق'),
                tr(context, 'Type', 'النوع'),
                tr(context, 'Amount', 'المبلغ'),
                tr(context, 'Trip', 'الرحلة'),
                tr(context, 'Note', 'ملاحظة'),
              ],
              rows: [
                for (final e in data['entries'] as List)
                  [
                    dateTime(e['createdAt']),
                    e['driverName'],
                    entryType(context, e['type']),
                    money(e['amount'], '${e['currency']}'),
                    e['tripId'],
                    e['note'],
                  ],
              ],
            ),
          ],
        );
      },
    );
  }
}
