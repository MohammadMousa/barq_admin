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

/// The shared dashboard theme, plus the compact tables only this app has.
ThemeData appTheme(Brightness brightness) {
  final base = barqTheme(BarqKind.portal, brightness);
  final tokens = base.extension<BarqTokens>()!;
  return base.copyWith(
    appBarTheme: base.appBarTheme.copyWith(centerTitle: false),
    dataTableTheme: DataTableThemeData(
      headingRowColor: WidgetStatePropertyAll(tokens.soft),
      headingTextStyle: base.textTheme.labelLarge?.copyWith(color: tokens.muted),
      headingRowHeight: 40,
      dataRowMinHeight: 40,
      dataRowMaxHeight: 48,
    ),
  );
}

/// A small outlined label for a status; [kind] picks the colour: ok, warn, bad or neutral.
class StatusChip extends StatelessWidget {
  const StatusChip(this.text, {super.key, this.kind = 'neutral'});

  final String text;
  final String kind;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final colour = switch (kind) {
      'ok' => tokens.ok,
      'warn' => tokens.warn,
      'bad' => tokens.danger,
      _ => tokens.muted,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        border: Border.all(color: colour),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(text, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: colour)),
    );
  }
}

/// Keeps a number, an amount or a date in its own left-to-right run, so Arabic text around it does not
/// move its minus sign or currency to the wrong side.
String isolateLtr(String text) => '\u2066$text\u2069';

final _figure = RegExp(r'^[-+]?[\d,.]+( [A-Z]{3})?%?$|^\d{4}-\d\d-\d\d( \d\d:\d\d)?$');

/// Loads something, shows it, and reloads on request. [every] keeps a monitoring page fresh.
class Loader<T> extends StatefulWidget {
  const Loader({super.key, required this.load, required this.builder, this.every, this.reloadKey});

  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;
  final Duration? every;

  /// When this changes the data is loaded again; the old data stays on screen meanwhile.
  final Object? reloadKey;

  @override
  State<Loader<T>> createState() => _LoaderState<T>();
}

class _LoaderState<T> extends State<Loader<T>> {
  T? _data;
  Object? _error;
  int _no = 0;
  bool _loading = true;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    if (widget.every != null) _timer = Timer.periodic(widget.every!, (_) => _load());
  }

  @override
  void didUpdateWidget(Loader<T> old) {
    super.didUpdateWidget(old);
    if (old.reloadKey != widget.reloadKey) _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final number = ++_no;
    if (_data != null && mounted) setState(() => _loading = true);
    try {
      final data = await widget.load();
      // An older answer must not overwrite a newer one.
      if (mounted && number == _no) {
        setState(() {
          _data = data;
          _error = null;
          _loading = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted && number == _no) {
        setState(() {
          _error = e;
          _loading = false;
        });
      }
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
        SizedBox(height: 2, child: _loading ? const LinearProgressIndicator() : null),
        // Old data stays on screen when a refresh fails, and says so.
        if (_error != null)
          Container(
            width: double.infinity,
            color: Theme.of(context).colorScheme.errorContainer,
            padding: const EdgeInsets.all(4),
            child: Text(
              errorText(context, _error!),
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer),
            ),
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
  const DataList({
    super.key,
    required this.columns,
    required this.rows,
    this.onTap,
    this.numeric = const {},
    this.stretch = true,
  });

  final List<String> columns;
  final List<List<Object?>> rows;
  final void Function(int index)? onTap;

  /// Columns holding figures: aligned to the end of the row (right in English, left in Arabic).
  final Set<int> numeric;

  /// Spread the columns over the whole width; otherwise the table is as wide as its content.
  final bool stretch;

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
          constraints: BoxConstraints(minWidth: stretch ? constraints.maxWidth : 0),
          child: DataTable(
            showCheckboxColumn: false,
            columns: [
              for (var i = 0; i < columns.length; i++)
                DataColumn(label: Text(columns[i]), numeric: numeric.contains(i)),
            ],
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

/// Set by a screen holding unsaved work; asks whether it may be left. The shell calls it before leaving a screen.
Future<bool> Function()? leaveGuard;

Future<bool> mayLeave() async => await leaveGuard?.call() ?? true;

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
Future<Map<String, Object>?> askForm(BuildContext context, String title, List<Field> fields, {String? action}) =>
    showDialog<Map<String, Object>>(
      context: context,
      builder: (_) => _FormDialog(title: title, fields: fields, action: action),
    );

class _FormDialog extends StatefulWidget {
  const _FormDialog({required this.title, required this.fields, this.action});

  final String title;

  /// The text of the confirming button; "Save" when null.
  final String? action;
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
        FilledButton(onPressed: _done, child: Text(widget.action ?? S.of(context).save)),
      ],
    );
  }
}
