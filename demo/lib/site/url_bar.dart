import 'package:fdr/fdr.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../device.dart';
import 'browser_tab.dart';

/// Back, forward, and the URL of what the device shows. The device itself is
/// in the URL too, greyed out behind the field, as it is the same path on
/// every device.
class UrlBar extends StatefulWidget {
  const UrlBar({
    super.key,
    required this.url,
    required this.device,
    required this.tab,
  });
  final Url url;
  final Device device;
  final BrowserTab tab;

  @override
  State<UrlBar> createState() => _UrlBarState();
}

class _UrlBarState extends State<UrlBar> {
  late final _text = TextEditingController(text: _shown);
  final _focus = FocusNode();

  /// The URL without the device.
  String get _shown => '${_without(widget.url, 'device')}';

  static Url _without(Url url, String name) => Url(
    url.segments,
    query: {
      for (final MapEntry(:key, :value) in url.query.entries)
        if (key != name) key: value,
    },
  );

  @override
  void initState() {
    super.initState();
    // whatever was typed and not entered gives way to the real URL
    _focus.addListener(() {
      if (!_focus.hasFocus) _text.text = _shown;
    });
  }

  @override
  void didUpdateWidget(UrlBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.url != oldWidget.url) _text.text = _shown;
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _enter(String typed) {
    final uri = Uri.tryParse(typed.trim());
    if (uri == null) return;
    // a whole link to this site carries its route after the '#'
    final url = Url.parse(
      uri.fragment.startsWith('/') ? Uri.parse(uri.fragment) : uri,
    );
    final entered = Url(
      url.segments,
      query: {
        ...url.query,
        if (url['device'] == null) 'device': [widget.device.name],
      },
    );
    _focus.unfocus();
    widget.tab.enter('$entered');
  }

  Future<void> _copy() async {
    final messenger = ScaffoldMessenger.of(context);
    final link = widget.tab.linkTo('${widget.url}');
    await Clipboard.setData(ClipboardData(text: link));
    messenger.showSnackBar(
      SnackBar(
        content: Text('Copied $link'),
        behavior: SnackBarBehavior.floating,
        width: 560,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tab = widget.tab;
    final shown = _shown;
    return Material(
      color: scheme.surface,
      elevation: 1,
      shadowColor: Colors.black38,
      shape: const StadiumBorder(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          children: [
            ListenableBuilder(
              listenable: tab,
              builder: (context, _) => Row(
                children: [
                  IconButton(
                    tooltip: 'Browser back',
                    icon: const Icon(Icons.arrow_back),
                    onPressed: tab.canGoBack ? () => tab.history.go(-1) : null,
                  ),
                  IconButton(
                    tooltip: 'Browser forward',
                    icon: const Icon(Icons.arrow_forward),
                    onPressed: tab.canGoForward
                        ? () => tab.history.go(1)
                        : null,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: TextField(
                key: const Key('url'),
                controller: _text,
                focusNode: _focus,
                onSubmitted: _enter,
                autocorrect: false,
                textInputAction: TextInputAction.go,
                keyboardType: TextInputType.url,
                style: const TextStyle(fontWeight: FontWeight.w600),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  isDense: true,
                  hintText: '/mail/inbox/3',
                  suffixText:
                      '${shown.contains('?') ? '&' : '?'}'
                      'device=${widget.device.name}',
                  suffixStyle: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Copy a link to exactly this',
              icon: const Icon(Icons.link),
              onPressed: _copy,
            ),
          ],
        ),
      ),
    );
  }
}
