import 'dart:async';

import 'package:barq_shared/barq_shared.dart';
import 'package:flutter/material.dart';

/// The two languages of the dashboard, written side by side where they are used.
String tr(BuildContext context, String en, String ar) => Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

String driverStatus(BuildContext context, Object? status) => switch (status) {
  'PENDING' => tr(context, 'Waiting for review', 'بانتظار المراجعة'),
  'APPROVED' => tr(context, 'Approved', 'معتمد'),
  'REJECTED' => tr(context, 'Rejected', 'مرفوض'),
  'SUSPENDED' => tr(context, 'Suspended', 'موقوف'),
  'NEEDS_INFO' => tr(context, 'Needs information', 'مطلوب معلومات'),
  'ACTIVE' => tr(context, 'Active', 'نشط'),
  _ => '$status',
};

/// Keeps a number, an amount or a date in its own left-to-right run, so Arabic text around it does not
/// move its minus sign or currency to the wrong side.
String isolateLtr(String text) => '\u2066$text\u2069';

final _figure = RegExp(r'^[-+]?[\d,.]+( [A-Z]{3})?%?$|^\d{4}-\d\d-\d\d( \d\d:\d\d)?$');

/// Loads something, shows it, and reloads on request. [every] keeps a monitoring page fresh.
class Loader<T> extends StatefulWidget {
  const Loader({super.key, required this.load, required this.builder, this.every});

  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;
  final Duration? every;

  @override
  State<Loader<T>> createState() => _LoaderState<T>();
}

class _LoaderState<T> extends State<Loader<T>> {
  T? _data;
  Object? _error;
  int _no = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    if (widget.every != null) _timer = Timer.periodic(widget.every!, (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final number = ++_no;
    try {
      final data = await widget.load();
      // An older answer must not overwrite a newer one.
      if (mounted && number == _no) {
        setState(() {
          _data = data;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted && number == _no) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (data == null) {
      if (_error == null) return const Center(child: CircularProgressIndicator());
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(errorText(context, _error!)),
            TextButton(onPressed: _load, child: Text(S.of(context).retry)),
          ],
        ),
      );
    }
    return Column(
      children: [
        // Old data stays on screen when a refresh fails, and says so.
        if (_error != null)
          Container(
            width: double.infinity,
            color: Colors.orange.shade200,
            padding: const EdgeInsets.all(4),
            child: Text(errorText(context, _error!), textAlign: TextAlign.center),
          ),
        Expanded(child: widget.builder(context, data, _load)),
      ],
    );
  }
}

/// Runs a change, reporting a refusal in a dialog.
Future<bool> run(BuildContext context, Future<void> Function() action) async {
  try {
    await action();
    return true;
  } on ApiException catch (e) {
    if (context.mounted) await showMessage(context, errorText(context, e));
    return false;
  }
}

class DataList extends StatelessWidget {
  const DataList({super.key, required this.columns, required this.rows, this.onTap});

  final List<String> columns;
  final List<List<Object?>> rows;
  final void Function(int index)? onTap;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Center(child: Text(tr(context, 'Nothing here', 'لا يوجد'))),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: constraints.maxWidth),
          child: DataTable(
            showCheckboxColumn: false,
            columns: [for (final c in columns) DataColumn(label: Text(c))],
            rows: [
              for (var i = 0; i < rows.length; i++)
                DataRow(
                  onSelectChanged: onTap == null ? null : (_) => onTap!(i),
                  cells: [for (final cell in rows[i]) DataCell(cell is Widget ? cell : Text(_cell(cell)))],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

String _cell(Object? cell) {
  final text = '${cell ?? ''}';
  return _figure.hasMatch(text) ? isolateLtr(text) : text;
}

/// A phone number, kept left to right in Arabic too.
Widget phoneText(Object? phone) => Text('${phone ?? ''}', textDirection: TextDirection.ltr);

class DateFilter extends StatelessWidget {
  const DateFilter({super.key, required this.range, required this.onChanged});

  final DateTimeRange? range;
  final void Function(DateTimeRange?) onChanged;

  static String _day(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// The query string for the chosen days (UTC days on the server).
  static String query(DateTimeRange? range, [String first = '?']) =>
      range == null ? '' : '${first}from=${_day(range.start)}&to=${_day(range.end)}';

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        OutlinedButton.icon(
          icon: const Icon(Icons.date_range),
          label: Text(
            range == null ? tr(context, 'All time', 'كل الوقت') : '${_day(range!.start)}  –  ${_day(range!.end)}',
          ),
          onPressed: () async {
            final picked = await showDateRangePicker(
              context: context,
              firstDate: DateTime(2026),
              lastDate: DateTime.now().add(const Duration(days: 1)),
              initialDateRange: range,
            );
            if (picked != null) onChanged(picked);
          },
        ),
        if (range != null) IconButton(onPressed: () => onChanged(null), icon: const Icon(Icons.clear)),
      ],
    );
  }
}

class Field {
  const Field(this.key, this.label, this.value, {this.options});

  final String key;
  final String label;

  /// A bool is a switch; with [options] a choice; otherwise text.
  final Object? value;
  final Map<String, String>? options;
}

/// Asks for several values at once. Returns null when cancelled.
Future<Map<String, Object>?> askForm(BuildContext context, String title, List<Field> fields) =>
    showDialog<Map<String, Object>>(
      context: context,
      builder: (_) => _FormDialog(title: title, fields: fields),
    );

class _FormDialog extends StatefulWidget {
  const _FormDialog({required this.title, required this.fields});

  final String title;
  final List<Field> fields;

  @override
  State<_FormDialog> createState() => _FormDialogState();
}

class _FormDialogState extends State<_FormDialog> {
  late final Map<String, Object> _values = {
    for (final f in widget.fields) f.key: f.value is bool ? f.value! : '${f.value ?? ''}',
  };

  void _done() => Navigator.pop(context, _values);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final f in widget.fields)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: f.value is bool
                      ? SwitchListTile(
                          title: Text(f.label),
                          value: _values[f.key] as bool,
                          onChanged: (v) => setState(() => _values[f.key] = v),
                        )
                      : f.options != null
                      ? DropdownButtonFormField<String>(
                          initialValue: f.options!.containsKey(_values[f.key]) ? _values[f.key] as String : null,
                          decoration: InputDecoration(labelText: f.label),
                          items: [
                            for (final o in f.options!.entries) DropdownMenuItem(value: o.key, child: Text(o.value)),
                          ],
                          onChanged: (v) => _values[f.key] = v!,
                        )
                      : TextFormField(
                          initialValue: _values[f.key] as String,
                          obscureText: f.key.toLowerCase().contains('password'),
                          decoration: InputDecoration(labelText: f.label),
                          onChanged: (v) => _values[f.key] = v,
                          onFieldSubmitted: (_) => _done(),
                        ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(S.of(context).cancel)),
        FilledButton(onPressed: _done, child: Text(S.of(context).save)),
      ],
    );
  }
}
