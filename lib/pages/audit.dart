import 'package:barq_shared/barq_shared.dart';
import 'package:flutter/material.dart';

import '../common.dart';
import 'settings.dart';

class AuditPage extends StatelessWidget {
  const AuditPage({super.key, required this.api});

  final Api api;

  @override
  Widget build(BuildContext context) {
    return Loader<List<dynamic>>(
      load: () async {
        await _loadDocumentNames(api);
        return await api.get('/api/admin/audit') as List<dynamic>;
      },
      builder: (context, rows, reload) => SingleChildScrollView(
        child: DataList(
          columns: [
            tr(context, 'Date', 'التاريخ'),
            tr(context, 'By', 'بواسطة'),
            tr(context, 'Action', 'الإجراء'),
            tr(context, 'Details', 'التفاصيل'),
          ],
          rows: [
            for (final a in _newestFirst(rows))
              [
                dateTime(a['createdAt']),
                a['actor'] ?? tr(context, 'System', 'النظام'),
                auditAction(context, a['action']),
                auditDetails(context, a),
              ],
          ],
        ),
      ),
    );
  }
}

/// An audit code in words; unknown codes are shown readable rather than raw.
String auditAction(BuildContext context, Object? action) {
  const names = {
    'ADMIN_LOGIN': ('Administrator signed in', 'دخول المسؤول'),
    'ADMIN_BOOTSTRAPPED': ('Administrator created', 'إنشاء المسؤول'),
    'SETTINGS_CHANGED': ('Setting changed', 'تغيير إعداد'),
    'REFUND_CREATED': ('Refund made', 'رد مبلغ'),
    'SETTING_CHANGED': ('Setting changed', 'تغيير إعداد'),
    'FARE_RULE_CHANGED': ('Fare rule changed', 'تغيير قاعدة الأجرة'),
    'PAYMENT_METHOD_CHANGED': ('Payment method changed', 'تغيير طريقة الدفع'),
    'CONFIG_CHANGED': ('Configuration changed', 'تغيير التهيئة'),
    'PASSWORD_CHANGED': ('Password changed', 'تغيير كلمة المرور'),
    'RATING_HIDDEN': ('Rating hidden', 'إخفاء تقييم'),
    'RATING_RESTORED': ('Rating restored', 'استعادة تقييم'),
    'PAYMENT_NEEDS_REFUND': ('Payment must be refunded', 'دفعة يجب ردها'),
    'PAYMENT_RECONCILED': ('Late payment found', 'تم العثور على دفعة متأخرة'),
    'PAID_CASH_INSTEAD': ('Customer paid cash instead', 'دفع العميل نقدًا بدلًا من ذلك'),
    'REFUND_REQUESTED': ('Refund requested', 'طلب رد مبلغ'),
    'REFUND_RESOLVED': ('Refund resolved', 'حسم رد مبلغ'),
    'PAYOUT_RECORDED': ('Payout recorded', 'تسجيل دفعة للسائق'),
    'BALANCE_ADJUSTED': ('Balance corrected', 'تسوية الرصيد'),
    'COMMISSION_SETTLED': ('Commission payment recorded', 'تسجيل دفعة عمولة'),
    'ROLE_REGISTERED': ('Role registered', 'تسجيل دور'),
    'USER_ACTIVE': ('Account reactivated', 'إعادة تفعيل حساب'),
    'USER_SUSPENDED': ('Account suspended', 'إيقاف حساب'),
    'DRIVER_APPROVED': ('Driver approved', 'اعتماد سائق'),
    'DRIVER_REJECTED': ('Driver rejected', 'رفض سائق'),
    'DRIVER_SUSPENDED': ('Driver suspended', 'إيقاف سائق'),
    'DRIVER_NEEDS_INFO': ('Information requested from driver', 'طلب معلومات من سائق'),
    'DRIVER_PENDING': ('Driver sent back to review', 'إعادة سائق للمراجعة'),
    'DOCUMENT_APPROVED': ('Document approved', 'اعتماد مستند'),
    'DOCUMENT_REJECTED': ('Document rejected', 'رفض مستند'),
    'DOCUMENT_EXPIRED': ('Document expired', 'انتهاء صلاحية مستند'),
    'SOS_RAISED': ('SOS raised', 'إطلاق نداء استغاثة'),
    'SOS_RESOLVED': ('SOS resolved', 'إنهاء نداء استغاثة'),
    'PAGE_PUBLISHED': ('Page published', 'نشر صفحة'),
    'PAGE_RESTORED': ('Page version restored', 'استعادة إصدار صفحة'),
  };
  final name = names['$action'];
  if (name != null) return tr(context, name.$1, name.$2);
  final words = '$action'.toLowerCase().replaceAll('_', ' ');
  return words.isEmpty ? words : words[0].toUpperCase() + words.substring(1);
}

/// The details in words: ids replaced by names (the server sends them), setting keys by their labels.
String auditDetails(BuildContext context, Map<String, dynamic> entry) {
  if (entry.containsKey('subjectType')) return _structuredDetails(context, entry);
  final details = '${entry['details'] ?? ''}';
  if (entry['stars'] != null) {
    return tr(
      context,
      '${entry['stars']}★ from ${_name(context, entry['rater'])} to ${_name(context, entry['ratee'])}',
      '${entry['stars']}★ من ${_name(context, entry['rater'])} إلى ${_name(context, entry['ratee'])}',
    );
  }
  if (entry['subject'] != null) {
    final rest = details.replaceFirst(RegExp(r'^(driver|user) \d+,?\s*'), '');
    final colon = rest.indexOf(': ');
    final amount = colon < 0 ? rest : rest.substring(0, colon);
    final note = colon < 0 ? '' : rest.substring(colon + 2);
    return [
      _name(context, entry['subject']),
      if (amount.isNotEmpty) RegExp(r'^[-+]?[\d,.]+ [A-Z]{3}$').hasMatch(amount) ? isolateLtr(amount) : amount,
      if (note.isNotEmpty) note,
    ].join(' · ');
  }
  final setting = RegExp(r'^([a-z_]+)(?:=|: .*? -> )(.*)$').firstMatch(details);
  if (setting != null) return '${settingName(context, setting.group(1)!)}: ${isolateLtr(setting.group(2)!)}';
  return details;
}

List<Map<String, dynamic>> _newestFirst(List<dynamic> rows) =>
    rows.cast<Map<String, dynamic>>().toList()..sort((x, y) => '${y['createdAt']}'.compareTo('${x['createdAt']}'));

/// A person's name as its own run in the page direction, so a Latin name inside Arabic text (or the reverse)
/// does not scramble the sentence.
String _name(BuildContext context, Object? name) =>
    '${Localizations.localeOf(context).languageCode == 'ar' ? '\u2067' : '\u2066'}$name\u2069';

/// Rows with their own fields: who or what it was about, an amount, and a note a person wrote.
String _structuredDetails(BuildContext context, Map<String, dynamic> entry) {
  final type = '${entry['subjectType'] ?? ''}';
  final note = '${entry['note'] ?? ''}';
  final parts = <String>[];
  if (type == 'PAGE' && note.isNotEmpty) {
    // The note is the page and its language: "privacy ar".
    final words = note.split(' ');
    parts.add(pageTitle(words.first, Localizations.localeOf(context).languageCode));
    if (words.length > 1) parts.add(words[1] == 'ar' ? 'العربية' : 'English');
  } else if (type == 'SETTING' && note.isNotEmpty) {
    parts.add(settingName(context, note));
  } else {
    if (entry['subject'] != null) {
      parts.add(_name(context, entry['subject']));
    } else if (type == 'PAYMENT' || type == 'TRIP' || type == 'RATING') {
      final label = switch (type) {
        'PAYMENT' => tr(context, 'Payment', 'دفعة'),
        'TRIP' => tr(context, 'Trip', 'رحلة'),
        _ => tr(context, 'Rating', 'تقييم'),
      };
      parts.add('$label ${isolateLtr('#${entry['subjectId']}')}');
    }
    if (type == 'DRIVER' && '${entry['action']}'.startsWith('DOCUMENT_') && note.isNotEmpty) {
      parts.add(documentName(context, note));
    } else if (note.isNotEmpty) {
      parts.add(note);
    }
  }
  if (entry['amount'] != null) parts.add(isolateLtr(money(entry['amount'], '${entry['currency'] ?? ''}')));
  return parts.join(' · ');
}

/// The document types' names as this deployment words them, for the shared [documentName].
Future<void> _loadDocumentNames(Api api) async {
  final config = await api.get('/api/public/config') as Map<String, dynamic>;
  for (final d in (config['documentTypes'] as List? ?? []).cast<Map<String, dynamic>>()) {
    serverDocumentNames['${d['key']}'] = {'en': '${d['nameEn']}', 'ar': '${d['nameAr']}'};
  }
}
