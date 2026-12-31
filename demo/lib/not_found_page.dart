import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:fdr/fdr.dart';
import 'package:material_ui/material_ui.dart';

import 'adaptive.dart';

/// Shown on top of the longest part of the URL that does parse, so back
/// leads there.
class NotFoundPage extends StatelessWidget {
  const NotFoundPage({super.key, required this.url});
  final Url url;

  @override
  Widget build(BuildContext context) => AdaptivePage(
    title: 'Not found',
    backTitle: 'Back',
    largeTitle: false,
    slivers: [
      SliverFillRemaining(
        hasScrollBody: false,
        child: EmptyPane(
          icon: adaptiveIcon(
            context,
            apple: CupertinoIcons.question_circle,
            material: Icons.help_outline,
          ),
          text: 'Nothing at ${url.path}',
        ),
      ),
    ],
  );
}

/// A pane or page with nothing to show.
class EmptyPane extends StatelessWidget {
  const EmptyPane({super.key, required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            Icon(icon, size: 40, color: scheme.outline),
            Text(text, style: TextStyle(color: scheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}
