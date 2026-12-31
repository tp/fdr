import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../demo_state.dart';
import 'browser_tab.dart';
import 'code_excerpts.dart';
import 'highlight.dart';
import 'open_pages.dart';
import 'source_excerpt.dart';

/// The code behind what the device shows: excerpts of the real source, with
/// the entries of the open pages highlighted.
class CodePanel extends StatefulWidget {
  const CodePanel({
    super.key,
    required this.demo,
    required this.navigator,
    required this.tab,
    required this.covers,
    required this.onClose,
  });

  final DemoState demo;

  /// The Navigator on the device.
  final GlobalKey<NavigatorState> navigator;
  final BrowserTab tab;

  /// Whether the panel is over the device instead of beside it.
  final bool covers;
  final VoidCallback onClose;

  @override
  State<CodePanel> createState() => _CodePanelState();
}

class _CodePanelState extends State<CodePanel> {
  Map<String, String>? _sources;
  var _open = const OpenPages();
  var _showUrl = false;

  @override
  void initState() {
    super.initState();
    _load();
    _readPages();
  }

  Future<void> _load() async {
    final sources = {
      for (final file in sourceFiles) file: await rootBundle.loadString(file),
    };
    if (mounted) setState(() => _sources = sources);
  }

  /// After every frame: pages below a transition are only built when it is
  /// over, which nothing announces. No frame is drawn for this.
  void _readPages() {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final navigator = widget.navigator.currentContext;
      if (navigator != null) {
        final open = OpenPages.below(navigator);
        if (open != _open) setState(() => _open = open);
      }
      _readPages();
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final view = codeFor(widget.demo, _open);
    final sources = _sources;
    final excerpts = {
      if (sources != null)
        for (final MapEntry(key: navigator, value: cuts)
            in (_showUrl ? view.url : view.pages).entries)
          navigator: [
            for (final part in cuts)
              cut(sources[part.file ?? view.file]!, part),
          ],
    };
    return Material(
      color: CodeColors.background,
      elevation: 1,
      shadowColor: Colors.black38,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 6, 0),
            child: Row(
              children: [
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity(horizontal: -2, vertical: -2),
                  ),
                  segments: const [
                    ButtonSegment(value: false, label: Text('State → pages')),
                    ButtonSegment(value: true, label: Text('URL → state')),
                  ],
                  selected: {_showUrl},
                  onSelectionChanged: (url) =>
                      setState(() => _showUrl = url.single),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Copy this code',
                  icon: const Icon(Icons.copy, size: 18),
                  onPressed: () => _copy(excerpts.values),
                ),
                IconButton(
                  tooltip: 'Close the code',
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: widget.onClose,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16).copyWith(top: 10, bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(
                  _showUrl
                      ? 'A link, back or a typed URL sets the state.'
                      : 'State decides pages. Highlighted: open now.',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
                _StateLine(view.state),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: SelectionArea(
              child: ListView(
                key: ValueKey((widget.demo.app, _showUrl)),
                padding: const EdgeInsets.symmetric(vertical: 12),
                children: [
                  for (final MapEntry(key: navigator, value: parts)
                      in excerpts.entries) ...[
                    _NavigatorName(navigator),
                    for (final part in parts) CodeBlock(part),
                  ],
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  onPressed: () => widget.tab.openExternal(
                    'https://github.com/tp/fdr/blob/main/demo/${view.file}',
                  ),
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: const Text('Whole file on GitHub'),
                ),
                if (widget.covers)
                  TextButton(
                    onPressed: widget.onClose,
                    child: const Text('Back to the app'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _copy(Iterable<List<Excerpt>> excerpts) {
    final code = [
      for (final parts in excerpts)
        for (final part in parts) '${part.lines.join('\n')}\n',
    ].join('\n');
    Clipboard.setData(ClipboardData(text: code));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Copied the code'),
        behavior: SnackBarBehavior.floating,
        width: 240,
      ),
    );
  }
}

const _codeStyle = TextStyle(
  fontFamily: 'JetBrainsMono',
  fontSize: 12,
  height: 1.5,
  letterSpacing: 0,
  color: CodeColors.plain,
);

/// The navigators' fields and what they are now, e.g. `message: 3`.
class _StateLine extends StatelessWidget {
  const _StateLine(this.state);
  final Map<String, Object?> state;

  @override
  Widget build(BuildContext context) => Text.rich(
    key: const Key('state'),
    TextSpan(
      children: [
        for (final (i, MapEntry(:key, :value)) in state.entries.indexed) ...[
          TextSpan(text: '${i > 0 ? '  ' : ''}$key: '),
          TextSpan(
            text: '$value',
            style: const TextStyle(color: CodeColors.literal),
          ),
        ],
      ],
    ),
    style: _codeStyle,
  );
}

class _NavigatorName extends StatelessWidget {
  const _NavigatorName(this.name);
  final String name;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
    child: Text(name, style: Theme.of(context).textTheme.titleSmall),
  );
}

/// One excerpt. Its lines are one text, so that a selection keeps the line
/// breaks; the highlight is painted behind it, line by line.
class CodeBlock extends StatelessWidget {
  const CodeBlock(this.excerpt, {super.key});
  final Excerpt excerpt;

  @override
  Widget build(BuildContext context) {
    final fontSize = MediaQuery.textScalerOf(context)
        .scale(_codeStyle.fontSize!);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: CustomPaint(
        painter: _OpenLines(excerpt.open, fontSize * _codeStyle.height!),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text.rich(
            TextSpan(children: highlightDart(excerpt.lines.join('\n'))),
            style: _codeStyle,
            softWrap: false,
            strutStyle: StrutStyle.fromTextStyle(
              _codeStyle,
              forceStrutHeight: true,
            ),
          ),
        ),
      ),
    );
  }
}

class _OpenLines extends CustomPainter {
  const _OpenLines(this.lines, this.height);
  final Set<int> lines;
  final double height;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = CodeColors.open;
    final edge = Paint()..color = CodeColors.type;
    for (final line in lines) {
      canvas
        ..drawRect(Rect.fromLTWH(0, line * height, size.width, height), fill)
        ..drawRect(Rect.fromLTWH(0, line * height, 3, height), edge);
    }
  }

  @override
  bool shouldRepaint(_OpenLines old) =>
      old.height != height || !setEquals(old.lines, lines);
}
