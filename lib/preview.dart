import 'dart:js_interop';

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

/// A page shown in a frame with every permission off, so its scripts never run. Keep `sandbox` empty.
class HtmlPreview extends StatefulWidget {
  const HtmlPreview(this.html, {super.key});

  final String html;

  @override
  State<HtmlPreview> createState() => _HtmlPreviewState();
}

class _HtmlPreviewState extends State<HtmlPreview> {
  web.HTMLIFrameElement? _frame;

  @override
  void didUpdateWidget(HtmlPreview old) {
    super.didUpdateWidget(old);
    if (old.html != widget.html) _frame?.srcdoc = widget.html.toJS;
  }

  @override
  Widget build(BuildContext context) => HtmlElementView.fromTagName(
    tagName: 'iframe',
    onElementCreated: (element) {
      _frame = element as web.HTMLIFrameElement
        ..setAttribute('sandbox', '')
        ..style.border = 'none'
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.background = 'white'
        ..srcdoc = widget.html.toJS;
    },
  );
}
