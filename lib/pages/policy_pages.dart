import 'dart:convert';

import 'package:barq_shared/barq_shared.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../common.dart';
import '../preview.dart';

/// The server refuses a larger page.
const _maxBytes = 200000;

const _languages = {'ar': 'العربية', 'en': 'English'};

String _language(BuildContext context) => Localizations.localeOf(context).languageCode;

/// The policy pages: one row per page and language, opening the editor.
class PolicyPages extends StatefulWidget {
  const PolicyPages({super.key, required this.api});

  final Api api;

  @override
  State<PolicyPages> createState() => _PolicyPagesState();
}

class _PolicyPagesState extends State<PolicyPages> {
  Map<String, dynamic>? _open;

  @override
  Widget build(BuildContext context) {
    final open = _open;
    if (open != null) {
      return _Editor(
        api: widget.api,
        page: '${open['page']}',
        lang: '${open['lang']}',
        onClose: () => setState(() => _open = null),
      );
    }
    return Loader<List<dynamic>>(
      load: () async => await widget.api.get('/api/admin/pages') as List<dynamic>,
      builder: (context, data, reload) {
        final rows = data.cast<Map<String, dynamic>>();
        return SingleChildScrollView(
          child: DataList(
            columns: [
              tr(context, 'Page', 'الصفحة'),
              tr(context, 'Language', 'اللغة'),
              tr(context, 'Published', 'تاريخ النشر'),
              tr(context, 'Draft', 'المسودة'),
            ],
            onTap: (i) => setState(() => _open = rows[i]),
            rows: [
              for (final r in rows)
                [
                  pageTitle('${r['page']}', _language(context)),
                  _languages[r['lang']] ?? '${r['lang']}',
                  r['publishedAt'] == null ? tr(context, 'Not published', 'غير منشورة') : dateTime(r['publishedAt']),
                  r['hasDraft'] == true ? StatusChip(tr(context, 'Draft', 'مسودة'), kind: 'warn') : '—',
                ],
            ],
          ),
        );
      },
    );
  }
}

class _Editor extends StatefulWidget {
  const _Editor({required this.api, required this.page, required this.lang, required this.onClose});

  final Api api;
  final String page, lang;
  final VoidCallback onClose;

  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  final _text = TextEditingController();
  Map<String, dynamic>? _data;
  Object? _failure;

  /// The text as the server has it, to tell whether anything was changed.
  String _saved = '';
  bool _phone = true;

  /// The preview is a browser frame that would take the clicks meant for a dialog above it, so it steps aside.
  bool _covered = false;
  bool _busy = false;

  String get _path => '/api/admin/pages/${widget.page}/${widget.lang}';
  bool get _changed => _text.text != _saved;

  @override
  void initState() {
    super.initState();
    leaveGuard = _mayLeave;
    _load();
  }

  @override
  void dispose() {
    if (leaveGuard == _mayLeave) leaveGuard = null;
    _text.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _failure = null);
    try {
      final next = await widget.api.get(_path);
      if (mounted) _show(next);
    } on ApiException catch (e) {
      if (mounted) setState(() => _failure = e);
    }
  }

  /// Takes the server's answer as the new state of the page.
  void _show(dynamic next) {
    if (!mounted) return;
    setState(() {
      _data = next as Map<String, dynamic>;
      _saved = '${next['draft']?['html'] ?? next['published']?['html'] ?? ''}';
      _text.text = _saved;
    });
  }

  Future<T?> _above<T>(Future<T?> Function() dialog) async {
    setState(() => _covered = true);
    final result = await dialog();
    if (mounted) setState(() => _covered = false);
    return result;
  }

  Future<void> _tell(String message) => _above(() => showMessage(context, message));

  Future<bool> _ask(String question) async =>
      await _above(
        () => showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            content: Text(question),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(S.of(dialog).cancel)),
              FilledButton(onPressed: () => Navigator.pop(dialog, true), child: Text(S.of(dialog).ok)),
            ],
          ),
        ),
      ) ==
      true;

  String get _replaceQuestion => tr(
    context,
    'Replace the text in the editor? Unsaved changes are lost.',
    'استبدال النص في المحرر؟ ستفقد التغييرات غير المحفوظة.',
  );

  /// Runs one change on the server; [done] is told when it worked.
  Future<void> _run(Future<void> Function() action, {String? done}) async {
    setState(() {
      _busy = true;
      _covered = true;
    });
    final worked = await run(context, action);
    if (worked && done != null && mounted) await showMessage(context, done);
    if (mounted) {
      setState(() {
        _busy = false;
        _covered = false;
      });
    }
  }

  /// False, after saying why, when the text is empty or too large to be saved.
  Future<bool> _fits() async {
    final String? problem = _text.text.trim().isEmpty
        ? tr(context, 'The page is empty.', 'الصفحة فارغة.')
        : utf8.encode(_text.text).length > _maxBytes
        ? tr(context, 'A page may be 200 KB at most.', 'الحد الأقصى للصفحة 200 كيلوبايت.')
        : null;
    if (problem != null) await _tell(problem);
    return problem == null;
  }

  Future<void> _put() async => _show(await widget.api.put('$_path/draft', {'html': _text.text}));

  Future<void> _saveDraft() async {
    if (await _fits() && mounted) await _run(_put);
  }

  Future<void> _publish() async {
    if (!await _fits() || !mounted) return;
    if (!await _ask(tr(context, 'Publish this page? Everyone will see it.', 'نشر هذه الصفحة؟ ستظهر للجميع.'))) return;
    if (!mounted) return;
    final done = tr(context, 'Published.', 'تم النشر.');
    await _run(() async {
      if (_changed || _data!['draft'] == null) await _put();
      _show(await widget.api.post('$_path/publish'));
    }, done: done);
  }

  Future<void> _discard() async {
    if (!await _ask(tr(context, 'Discard the draft?', 'تجاهل المسودة؟')) || !mounted) return;
    await _run(() async => _show(await widget.api.delete('$_path/draft')));
  }

  Future<void> _upload() async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(label: 'HTML', extensions: ['html', 'htm'], mimeTypes: ['text/html']),
      ],
    );
    if (file == null || !mounted) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    if (_changed && !await _ask(_replaceQuestion)) return;
    if (!mounted) return;
    try {
      final html = utf8.decode(bytes);
      setState(() => _text.text = html);
    } on FormatException {
      await _tell(tr(context, 'The file is not UTF-8 text.', 'الملف ليس نصًا بترميز UTF-8.'));
    }
  }

  Future<void> _template() async {
    if (_text.text.trim().isNotEmpty && !await _ask(_replaceQuestion)) return;
    if (!mounted) return;
    await _run(() async {
      final next = await widget.api.get('$_path/template') as Map<String, dynamic>;
      if (mounted) setState(() => _text.text = '${next['html']}');
    });
  }

  Future<void> _versions() async {
    final versions = (_data!['versions'] as List).cast<Map<String, dynamic>>();
    final id = await _above(
      () => showDialog<Object>(
        context: context,
        builder: (dialog) => SimpleDialog(
          title: Text(tr(dialog, 'Versions', 'الإصدارات')),
          children: [
            for (final (i, v) in versions.indexed)
              ListTile(
                title: Text('${dateTime(v['publishedAt'])} · ${isolate('${v['publishedBy'] ?? '—'}')}'),
                subtitle: i == 0 ? Text(tr(dialog, 'Published now', 'المنشور حاليًا')) : null,
                trailing: TextButton(
                  onPressed: () => Navigator.pop(dialog, v['id'] as Object),
                  child: Text(tr(dialog, 'Restore', 'استعادة')),
                ),
              ),
          ],
        ),
      ),
    );
    if (id == null || !mounted) return;
    // Restoring writes into the draft, so a saved draft is replaced too.
    if ((_changed || _data!['draft'] != null) && !await _ask(_replaceQuestion)) return;
    if (!mounted) return;
    final done = tr(context, 'Restored into the draft. Publish it to show it.', 'استعيد إلى المسودة. انشرها لتظهر.');
    await _run(() async => _show(await widget.api.post('$_path/versions/$id/restore')), done: done);
  }

  Future<bool> _mayLeave() async => !_changed || await _ask(tr(context, 'Leave without saving?', 'المغادرة دون حفظ؟'));

  Future<void> _close() async {
    if (await _mayLeave()) widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    final failure = _failure;
    if (failure != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(errorText(context, failure)),
            TextButton(onPressed: _load, child: Text(S.of(context).retry)),
            TextButton(onPressed: widget.onClose, child: const BackButtonIcon()),
          ],
        ),
      );
    }
    final data = _data;
    if (data == null) return const Center(child: CircularProgressIndicator());
    final hasDraft = data['draft'] != null;

    final editor = TextField(
      controller: _text,
      expands: true,
      maxLines: null,
      textAlignVertical: TextAlignVertical.top,
      textDirection: TextDirection.ltr,
      style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
      decoration: InputDecoration(
        border: const OutlineInputBorder(),
        hintText: tr(context, 'The page as HTML', 'الصفحة بصيغة HTML'),
      ),
      onChanged: (_) => setState(() {}),
    );
    final preview = Column(
      children: [
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(value: true, icon: const Icon(Icons.smartphone), label: Text(tr(context, 'Phone', 'الهاتف'))),
            ButtonSegment(
              value: false,
              icon: const Icon(Icons.desktop_windows_outlined),
              label: Text(tr(context, 'Desktop', 'الحاسوب')),
            ),
          ],
          selected: {_phone},
          onSelectionChanged: (v) => setState(() => _phone = v.first),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Center(
            child: Container(
              width: _phone ? 390 : double.infinity,
              decoration: BoxDecoration(border: Border.all(color: Theme.of(context).colorScheme.outlineVariant)),
              child: _covered ? const SizedBox.expand() : HtmlPreview(_text.text),
            ),
          ),
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(onPressed: _close, icon: const BackButtonIcon()),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${pageTitle(widget.page, _language(context))} · ${_languages[widget.lang]}',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              if (_changed)
                StatusChip(tr(context, 'Unsaved', 'غير محفوظة'), kind: 'bad')
              else if (hasDraft)
                StatusChip(tr(context, 'Draft', 'مسودة'), kind: 'warn'),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _busy ? null : _upload,
                icon: const Icon(Icons.upload_file),
                label: Text(tr(context, 'Upload HTML file', 'رفع ملف HTML')),
              ),
              OutlinedButton.icon(
                onPressed: _busy ? null : _template,
                icon: const Icon(Icons.article_outlined),
                label: Text(tr(context, 'Use template', 'استخدام القالب')),
              ),
              if (data['published'] != null)
                OutlinedButton.icon(
                  onPressed: _busy ? null : _versions,
                  icon: const Icon(Icons.history),
                  label: Text(tr(context, 'Versions', 'الإصدارات')),
                ),
              if (hasDraft)
                TextButton.icon(
                  onPressed: _busy ? null : _discard,
                  icon: const Icon(Icons.delete_outline),
                  label: Text(tr(context, 'Discard draft', 'تجاهل المسودة')),
                ),
              FilledButton.tonalIcon(
                onPressed: _busy || !_changed ? null : _saveDraft,
                icon: const Icon(Icons.save_outlined),
                label: Text(tr(context, 'Save draft', 'حفظ المسودة')),
              ),
              FilledButton.icon(
                onPressed: _busy || !(_changed || hasDraft) ? null : _publish,
                icon: const Icon(Icons.publish),
                label: Text(tr(context, 'Publish', 'نشر')),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => box.maxWidth >= 900
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: editor),
                        const SizedBox(width: 12),
                        Expanded(child: preview),
                      ],
                    )
                  : Column(
                      children: [
                        Expanded(child: editor),
                        const SizedBox(height: 12),
                        Expanded(child: preview),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
