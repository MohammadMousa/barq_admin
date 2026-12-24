import 'dart:math';

import 'package:barq_shared/barq_shared.dart';
import 'package:flutter/material.dart';

import '../common.dart';

class PaymentsPage extends StatelessWidget {
  const PaymentsPage({super.key, required this.api});

  final Api api;

  String _status(BuildContext context, Map<String, dynamic> p) {
    if ((p['needsRefund'] == true || p['needsRefund'] == 1) && p['status'] == 'PAID') {
      return tr(context, 'MUST BE REFUNDED', 'يجب رد المبلغ');
    }
    return switch (p['status']) {
      'PAID' => tr(context, 'Paid', 'مدفوع'),
      'PROCESSING' || 'INITIATED' => tr(context, 'Not paid yet', 'لم يُدفع بعد'),
      'FAILED' => tr(context, 'Not completed', 'لم يكتمل'),
      'REFUNDED' => tr(context, 'Refunded', 'مسترد'),
      'PARTIALLY_REFUNDED' => tr(context, 'Partly refunded', 'مسترد جزئيًا'),
      _ => '${p['status']}',
    };
  }

  /// A card or wallet brand as the provider names it, written for the language.
  String _brand(BuildContext context, Object? brand) {
    final text = '${brand ?? ''}'.trim();
    return switch (text.toLowerCase().replaceAll(RegExp(r'[\s_-]+'), '')) {
      '' => '',
      'visa' => 'Visa',
      'mastercard' || 'master' => 'Mastercard',
      'visa/master' => 'Visa / Mastercard',
      'mada' => tr(context, 'mada', 'مدى'),
      'applepay' => 'Apple Pay',
      'amex' || 'americanexpress' => 'American Express',
      _ => text,
    };
  }

  String _kind(Map<String, dynamic> p) {
    if ((p['needsRefund'] == true || p['needsRefund'] == 1) && p['status'] == 'PAID') return 'bad';
    return switch (p['status']) {
      'PAID' => 'ok',
      'PROCESSING' || 'INITIATED' => 'warn',
      'FAILED' => 'bad',
      _ => 'neutral',
    };
  }

  /// The end of a long provider reference; the whole one is in the tooltip.
  Widget _reference(Object? reference) {
    final full = '${reference ?? ''}';
    if (full.length <= 12) return Text(isolateLtr(full));
    return Tooltip(message: full, child: Text(isolateLtr('…${full.substring(full.length - 10)}')));
  }

  Future<void> _open(BuildContext context, Map<String, dynamic> p, Future<void> Function() reload) async {
    final pending = (p['refunds'] as List).cast<Map<String, dynamic>>().where((f) => f['status'] == 'PENDING');
    if (pending.isNotEmpty) {
      await _resolve(context, pending.first, '${p['currency']}', reload);
      return;
    }
    if (p['status'] != 'PAID' && p['status'] != 'PARTIALLY_REFUNDED') return;
    final left = (p['amount'] as num) - (p['refunded'] as num);
    final answer = await askForm(context, tr(context, 'Refund payment ${p['id']}', 'رد الدفعة ${p['id']}'), [
      Field('amount', tr(context, 'Amount (${p['currency']})', 'المبلغ (${p['currency']})'), left),
      Field('chargeDriver', tr(context, 'Take it back from the driver', 'خصمه من السائق'), false),
      Field('reason', tr(context, 'Reason', 'السبب'), ''),
    ], action: tr(context, 'Refund', 'رد المبلغ'));
    if (answer == null || !context.mounted) return;
    final amount = num.tryParse(westernDigits(answer['amount'] as String));
    if (amount == null) return;
    final sure = await confirm(
      context,
      tr(
        context,
        'Send ${money(amount, '${p['currency']}')} back to ${p['customerName'] ?? 'the customer'}? This cannot be undone.',
        'رد ${isolateLtr(money(amount, '${p['currency']}'))} إلى ${p['customerName'] ?? 'العميل'}؟ لا يمكن التراجع.',
      ),
    );
    if (!sure || !context.mounted) return;
    await run(
      context,
      () => api.post('/api/admin/payments/${p['id']}/refunds', {
        'amount': amount,
        'chargeDriver': answer['chargeDriver'],
        'reason': answer['reason'],
        'idempotencyKey': List.generate(32, (_) => Random.secure().nextInt(16).toRadixString(16)).join(),
      }),
    );
    await reload();
  }

  Future<void> _resolve(
    BuildContext context,
    Map<String, dynamic> refund,
    String currency,
    Future<void> Function() reload,
  ) async {
    final answer = await askForm(
      context,
      tr(
        context,
        'The provider did not confirm the refund of ${money(refund['amount'], currency)}. Check its dashboard first.',
        'لم تؤكد شركة الدفع رد ${isolateLtr(money(refund['amount'], currency))}. تحقق من لوحتها أولًا.',
      ),
      [Field('succeeded', tr(context, 'The money was sent back', 'تم رد المبلغ'), false)],
      action: tr(context, 'Resolve', 'حسم'),
    );
    if (answer == null || !context.mounted) return;
    await run(
      context,
      () => api.post('/api/admin/refunds/${refund['id']}/resolve', {'succeeded': answer['succeeded']}),
    );
    await reload();
  }

  Widget _action(BuildContext context, Map<String, dynamic> p, Future<void> Function() reload) {
    final pending = (p['refunds'] as List).any((f) => f['status'] == 'PENDING');
    if (pending) {
      return TextButton(onPressed: () => _open(context, p, reload), child: Text(tr(context, 'Resolve', 'حسم')));
    }
    if (p['status'] == 'PAID' || p['status'] == 'PARTIALLY_REFUNDED') {
      return TextButton(onPressed: () => _open(context, p, reload), child: Text(tr(context, 'Refund', 'رد المبلغ')));
    }
    return const SizedBox();
  }

  @override
  Widget build(BuildContext context) {
    return Loader<List<dynamic>>(
      every: const Duration(seconds: 15),
      load: () async => await api.get('/api/admin/payments') as List<dynamic>,
      builder: (context, data, reload) {
        final payments = data.cast<Map<String, dynamic>>();
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            DataList(
              columns: [
                tr(context, 'Date', 'التاريخ'),
                tr(context, 'Trip', 'الرحلة'),
                tr(context, 'Customer', 'العميل'),
                tr(context, 'Driver', 'السائق'),
                tr(context, 'Method', 'الطريقة'),
                tr(context, 'Amount', 'المبلغ'),
                tr(context, 'Refunded', 'المسترد'),
                tr(context, 'Status', 'الحالة'),
                tr(context, 'Provider reference', 'مرجع شركة الدفع'),
                '',
              ],
              rows: [
                for (final p in payments)
                  [
                    dateTime(p['createdAt']),
                    p['tripId'],
                    p['customerName'],
                    p['driverName'],
                    [
                      paymentName(context, p['provider']),
                      _brand(context, p['brand']),
                    ].where((t) => t.isNotEmpty).map(isolate).join(' · '),
                    money(p['amount'], '${p['currency']}'),
                    money(p['refunded'], '${p['currency']}'),
                    StatusChip(_status(context, p), kind: _kind(p)),
                    _reference(p['providerRef']),
                    _action(context, p, reload),
                  ],
              ],
              onTap: (i) => _open(context, payments[i], reload),
            ),
          ],
        );
      },
    );
  }
}
