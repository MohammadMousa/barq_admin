import 'package:barq_shared/barq_shared.dart';
import 'package:flutter/material.dart';

import '../common.dart';

bool _on(Object? value) => value == true || value == 1;

String settingName(BuildContext context, String key) => switch (key) {
  'active_country' => tr(context, 'Country', 'الدولة'),
  'commission_rate' => tr(context, 'Commission (0.05 = 5%)', 'العمولة (0.05 = 5%)'),
  'request_ttl_seconds' => tr(context, 'Request lasts (seconds)', 'مدة الطلب (ثانية)'),
  'offer_ttl_seconds' => tr(context, 'Offer lasts (seconds)', 'مدة العرض (ثانية)'),
  'search_radius_m' => tr(context, 'Search radius (metres)', 'نطاق البحث (متر)'),
  'location_stale_seconds' => tr(context, 'Location is old after (seconds)', 'يصبح الموقع قديمًا بعد (ثانية)'),
  'max_trip_km' => tr(context, 'Longest trip (km)', 'أطول رحلة (كم)'),
  'session_cap' => tr(context, 'Devices per account (0 = no limit)', 'الأجهزة لكل حساب (0 = بلا حد)'),
  'service_ride_enabled' => tr(context, 'Rides offered', 'خدمة الرحلات'),
  'service_parcel_enabled' => tr(context, 'Parcel delivery offered', 'خدمة توصيل الطرود'),
  'notify_telegram_enabled' => tr(context, 'Telegram alerts', 'تنبيهات تيليجرام'),
  'approaching_radius_m' => tr(context, '"Driver is close" distance (metres)', 'مسافة "السائق قريب" (متر)'),
  'languages' => tr(context, 'App languages', 'لغات التطبيق'),
  'customer_cancel_until' => tr(context, 'Customer may cancel until', 'يمكن للعميل الإلغاء حتى'),
  'driver_cancel_until' => tr(context, 'Driver may cancel until', 'يمكن للسائق الإلغاء حتى'),
  'address_search_enabled' => tr(context, 'Address search', 'البحث عن العناوين'),
  _ => key,
};

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.api});

  final Api api;

  @override
  Widget build(BuildContext context) {
    return Loader<Map<String, dynamic>>(
      load: () async => await api.get('/api/admin/config') as Map<String, dynamic>,
      builder: (context, config, reload) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ..._general(context, config, reload),
          ..._fares(context, config, reload),
          ..._payments(context, config, reload),
          ..._list(
            context,
            reload,
            tr(context, 'Vehicle types', 'أنواع المركبات'),
            'vehicle-types',
            config['vehicleTypes'],
          ),
          ..._list(
            context,
            reload,
            tr(context, 'Parcel categories', 'تصنيفات الطرود'),
            'parcel-categories',
            config['parcelCategories'],
          ),
          ..._list(
            context,
            reload,
            tr(context, 'Driver documents', 'مستندات السائق'),
            'document-types',
            config['documentTypes'],
          ),
          const SizedBox(height: 24),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.lock),
              label: Text(tr(context, 'Change my password', 'تغيير كلمة المرور')),
              onPressed: () => _password(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _title(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 8),
    child: Text(text, style: Theme.of(context).textTheme.titleLarge),
  );

  Future<void> _put(BuildContext context, String path, Object body, Future<void> Function() reload) async {
    await run(context, () => api.put('/api/admin/config/$path', body));
    await reload();
  }

  String _settingName(BuildContext context, String key) => settingName(context, key);

  /// The settings that take one of a few values.
  Map<String, String>? _choices(BuildContext context, String key) => switch (key) {
    'languages' => {'en,ar': 'English + العربية', 'ar,en': 'العربية + English', 'en': 'English', 'ar': 'العربية'},
    'customer_cancel_until' || 'driver_cancel_until' => {
      'DRIVER_ASSIGNED': tr(context, 'Driver assigned', 'تعيين السائق'),
      'DRIVER_EN_ROUTE': tr(context, 'Driver on the way', 'السائق في الطريق'),
      'DRIVER_ARRIVED': tr(context, 'Driver arrived', 'وصول السائق'),
      'NONE': tr(context, 'Never', 'لا يمكن'),
    },
    _ => null,
  };

  /// A stored value as a person reads it: "5%", "60 s", "Saudi Arabia".
  String _settingValue(BuildContext context, String key, Object? value, Map<String, String> countryNames) {
    final text = '$value';
    final number = num.tryParse(text);
    String unit(String en, String ar) => isolateLtr('${count(number)} ${tr(context, en, ar)}');
    return switch (key) {
      'active_country' => countryNames[text] ?? text,
      'commission_rate' when number != null => isolateLtr('${count(number * 100)}%'),
      'request_ttl_seconds' || 'offer_ttl_seconds' || 'location_stale_seconds' when number != null => unit('s', 'ث'),
      'search_radius_m' || 'approaching_radius_m' when number != null => unit('m', 'م'),
      'max_trip_km' when number != null => unit('km', 'كم'),
      'session_cap' when number != null => number == 0 ? tr(context, 'No limit', 'بلا حد') : count(number),
      _ => _choices(context, key)?[text] ?? text,
    };
  }

  List<Widget> _general(BuildContext context, Map<String, dynamic> config, Future<void> Function() reload) {
    final countries = {
      for (final c in config['countries'] as List) '${c['code']}': '${localName(context, c)} (${c['currency']})',
    };
    final countryNames = {for (final c in config['countries'] as List) '${c['code']}': localName(context, c)};
    final groups = <(String, List<String>)>[
      (
        tr(context, 'Marketplace', 'السوق'),
        [
          'active_country',
          'languages',
          'commission_rate',
          'service_ride_enabled',
          'service_parcel_enabled',
          'address_search_enabled',
        ],
      ),
      (
        tr(context, 'Requests and offers', 'الطلبات والعروض'),
        [
          'request_ttl_seconds',
          'offer_ttl_seconds',
          'search_radius_m',
          'approaching_radius_m',
          'max_trip_km',
          'location_stale_seconds',
        ],
      ),
      (tr(context, 'Cancellation', 'الإلغاء'), ['customer_cancel_until', 'driver_cancel_until']),
      (tr(context, 'Accounts and alerts', 'الحسابات والتنبيهات'), ['session_cap', 'notify_telegram_enabled']),
    ];
    final settings = {
      for (final x in (config['settings'] as List).cast<Map<String, dynamic>>().where(
        (x) => !'${x['key']}'.startsWith('demo_'),
      ))
        '${x['key']}': x,
    };
    final known = {for (final g in groups) ...g.$2};
    final other = settings.keys.where((k) => !known.contains(k)).toList();
    // The unit is shown with the value, so the label does not repeat it.
    String label(String key) => _settingName(
      context,
      key,
    ).replaceFirst(RegExp(r'\s*\((seconds|metres|km|0\.05 = 5%|ثانية|متر|كم|0\.05 = 5%)\)$'), '');
    Widget row(Map<String, dynamic> setting) {
      final key = '${setting['key']}';
      if (setting['value'] == 'true' || setting['value'] == 'false') {
        return SwitchListTile(
          title: Text(label(key)),
          value: setting['value'] == 'true',
          onChanged: (v) => _put(context, 'settings', {key: '$v'}, reload),
        );
      }
      return ListTile(
        title: Text(label(key)),
        subtitle: Text(_settingValue(context, key, setting['value'], countryNames), textAlign: TextAlign.start),
        trailing: const Icon(Icons.edit),
        onTap: () async {
          final answer = await askForm(context, _settingName(context, key), [
            Field(
              'value',
              _settingName(context, key),
              setting['value'],
              options: key == 'active_country' ? countries : _choices(context, key),
            ),
          ]);
          if (answer == null || !context.mounted) return;
          await _put(context, 'settings', {key: westernDigits(answer['value'] as String)}, reload);
        },
      );
    }

    return [
      for (final g in [...groups, if (other.isNotEmpty) (tr(context, 'Other', 'أخرى'), other)])
        if (g.$2.any(settings.containsKey)) ...[
          _title(context, g.$1),
          Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final (i, key) in g.$2.where(settings.containsKey).indexed) ...[
                  if (i > 0) const Divider(height: 1),
                  row(settings[key]!),
                ],
              ],
            ),
          ),
        ],
    ];
  }

  List<Widget> _fares(BuildContext context, Map<String, dynamic> config, Future<void> Function() reload) {
    final labels = {
      'baseFare': tr(context, 'Base fare', 'الأجرة الأساسية'),
      'perKm': tr(context, 'Per km', 'لكل كم'),
      'minimumFare': tr(context, 'Minimum fare', 'أقل أجرة'),
      'minRatio': tr(context, 'Lowest price (× suggested)', 'أقل سعر (× المقترح)'),
      'maxRatio': tr(context, 'Highest price (× suggested)', 'أعلى سعر (× المقترح)'),
      'debtLimit': tr(context, 'Debt limit', 'حد الدين'),
    };
    final rules = (config['fareRules'] as List).cast<Map<String, dynamic>>();
    return [
      _title(context, tr(context, 'Fares by country', 'الأجرة حسب الدولة')),
      DataList(
        columns: [tr(context, 'Country', 'الدولة'), ...labels.values],
        rows: [
          for (final r in rules) ['${r['country']}', for (final key in labels.keys) money(r[key])],
        ],
        onTap: (i) async {
          final rule = rules[i];
          final answer = await askForm(context, '${rule['country']}', [
            for (final l in labels.entries) Field(l.key, l.value, rule[l.key]),
          ]);
          if (answer == null || !context.mounted) return;
          await _put(context, 'fare-rules/${rule['country']}', {
            for (final e in answer.entries) e.key: num.tryParse(westernDigits(e.value as String)),
          }, reload);
        },
      ),
    ];
  }

  List<Widget> _payments(BuildContext context, Map<String, dynamic> config, Future<void> Function() reload) {
    final countries = [for (final c in config['countries'] as List) '${c['code']}'];
    return [
      _title(context, tr(context, 'Payment methods', 'طرق الدفع')),
      Text(
        tr(
          context,
          'An online method is offered only when its account keys are set on the server.',
          'لا تُعرض طريقة الدفع الإلكتروني إلا إذا ضُبطت مفاتيح حسابها على الخادم.',
        ),
      ),
      for (final m in config['paymentMethods'] as List)
        ListTile(
          title: Text(localName(context, m)),
          subtitle: Wrap(
            spacing: 8,
            children: [
              for (final code in countries)
                FilterChip(
                  label: Text(code),
                  selected: (m['countries'] as List).contains(code),
                  onSelected: (selected) => _put(context, 'payment-methods/${m['key']}', {
                    'enabled': _on(m['enabled']),
                    'countries': [...(m['countries'] as List).where((c) => c != code), if (selected) code],
                  }, reload),
                ),
            ],
          ),
          trailing: Switch(
            value: _on(m['enabled']),
            onChanged: (v) =>
                _put(context, 'payment-methods/${m['key']}', {'enabled': v, 'countries': m['countries']}, reload),
          ),
        ),
    ];
  }

  Future<void> _item(
    BuildContext context,
    String list,
    Map<String, dynamic>? item,
    Future<void> Function() reload,
  ) async {
    final answer = await askForm(context, item == null ? tr(context, 'Add', 'إضافة') : '${item['key']}', [
      if (item == null) Field('key', tr(context, 'Code (capital letters)', 'الرمز (أحرف كبيرة)'), ''),
      Field('nameEn', tr(context, 'English name', 'الاسم بالإنجليزية'), item?['nameEn']),
      Field('nameAr', tr(context, 'Arabic name', 'الاسم بالعربية'), item?['nameAr']),
      Field('enabled', tr(context, 'Enabled', 'مفعّل'), item == null || _on(item['enabled'])),
      if (list == 'document-types') Field('required', tr(context, 'Required', 'إلزامي'), _on(item?['required'])),
      if (list == 'vehicle-types') ...[
        Field('passengers', tr(context, 'Carries passengers', 'ينقل ركابًا'), _on(item?['passengers'])),
        Field('parcels', tr(context, 'Carries parcels', 'ينقل طرودًا'), _on(item?['parcels'])),
        Field(
          'maxParcelSize',
          tr(context, 'Largest parcel', 'أكبر طرد'),
          item?['maxParcelSize'] ?? 'SMALL',
          options: {
            for (final s in ['SMALL', 'MEDIUM', 'LARGE']) s: parcelSize(context, s),
          },
        ),
      ],
    ]);
    if (answer == null || !context.mounted) return;
    final key = '${item?['key'] ?? (answer['key'] as String).trim().toUpperCase()}';
    await _put(context, '$list/${Uri.encodeComponent(key)}', answer..remove('key'), reload);
  }

  List<Widget> _list(BuildContext context, Future<void> Function() reload, String title, String list, Object? items) {
    return [
      _title(context, title),
      for (final item in (items as List).cast<Map<String, dynamic>>())
        ListTile(
          title: Text(localName(context, item)),
          subtitle: Text(
            [
              '${item['key']}',
              if (!_on(item['enabled'])) tr(context, 'switched off', 'متوقف'),
              if (_on(item['required'])) tr(context, 'required', 'إلزامي'),
              if (item['maxParcelSize'] != null) parcelSize(context, item['maxParcelSize']),
            ].join(' · '),
          ),
          trailing: const Icon(Icons.edit),
          onTap: () => _item(context, list, item, reload),
        ),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          onPressed: () => _item(context, list, null, reload),
          icon: const Icon(Icons.add),
          label: Text(tr(context, 'Add', 'إضافة')),
        ),
      ),
    ];
  }

  Future<void> _password(BuildContext context) async {
    final answer = await askForm(context, tr(context, 'Change my password', 'تغيير كلمة المرور'), [
      Field('currentPassword', tr(context, 'Current password', 'كلمة المرور الحالية'), ''),
      Field('newPassword', tr(context, 'New password (8 or more)', 'كلمة المرور الجديدة (8 أو أكثر)'), ''),
    ]);
    if (answer == null || !context.mounted) return;
    if (await run(context, () => api.put('/api/admin/password', answer)) && context.mounted) {
      await showMessage(context, tr(context, 'Password changed.', 'تم تغيير كلمة المرور.'));
    }
  }
}
