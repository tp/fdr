// The light platform adaptations both apps share. Everything follows
// Theme.platform, which the site sets for the simulated device, and not
// defaultTargetPlatform, which on the web is the visitor's computer.
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

bool isApple(BuildContext context) => switch (Theme.of(context).platform) {
  TargetPlatform.iOS || TargetPlatform.macOS => true,
  _ => false,
};

bool isMac(BuildContext context) =>
    Theme.of(context).platform == TargetPlatform.macOS;

/// A Cupertino icon on Apple platforms, a Material one elsewhere.
IconData adaptiveIcon(
  BuildContext context, {
  required IconData apple,
  required IconData material,
}) => isApple(context) ? apple : material;

/// The theme of a simulated device. It is also what makes `NavPage()` slide
/// with a swipe back on the iPhone and iPad and use the Android transition
/// on the Android phone: on the web fdr leaves that to the theme's
/// `pageTransitionsTheme`, whose defaults follow the theme's platform.
ThemeData deviceTheme(TargetPlatform platform, {required bool dark}) {
  final brightness = dark ? Brightness.dark : Brightness.light;
  final apple =
      platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
  const accent = Color(0xFF2563EB);
  final scheme = ColorScheme.fromSeed(
    seedColor: accent,
    brightness: brightness,
    // Apple's look: neutral surfaces, and the accent as it is
    primary: apple ? (dark ? const Color(0xFF6EA0FF) : accent) : null,
    surface: apple ? (dark ? const Color(0xFF1C1C1E) : Colors.white) : null,
  );
  return ThemeData(
    platform: platform,
    colorScheme: scheme,
    fontFamily: apple ? 'Inter' : 'Roboto',
    // Material's letter spacing is made for Roboto. Only the geometry changes
    // here; a whole `textTheme` would replace the colours, which follow the
    // brightness.
    typography: apple
        ? Typography.material2021(
            platform: platform,
            colorScheme: scheme,
            englishLike: Typography.englishLike2021.apply(
              letterSpacingFactor: 0,
            ),
          )
        : null,
    splashFactory: apple ? NoSplash.splashFactory : null,
    dividerTheme: DividerThemeData(
      space: 0,
      thickness: 0.5,
      color: scheme.outlineVariant,
    ),
    // a Mac window does not slide its content like a phone
    pageTransitionsTheme: PageTransitionsTheme(
      builders: {
        ...const PageTransitionsTheme().builders,
        TargetPlatform.macOS: const FadeUpwardsPageTransitionsBuilder(),
      },
    ),
  );
}

/// [deviceTheme] for the Cupertino widgets: below another `CupertinoTheme`,
/// such as the site's, a Material `Theme` does not change theirs.
CupertinoThemeData deviceCupertinoTheme(ThemeData theme) => CupertinoThemeData(
  brightness: theme.brightness,
  primaryColor: theme.colorScheme.primary,
);

/// A page with the platform's bar: a (large) Cupertino navigation bar, a
/// Material app bar, or a slim Mac toolbar. The back button comes from
/// Flutter's bars and follows the page's `onPop`.
class AdaptivePage extends StatelessWidget {
  const AdaptivePage({
    super.key,
    required this.title,
    this.backTitle,
    this.largeTitle = true,
    this.pane = false,
    this.actions = const [],
    this.controller,
    required this.slivers,
  });

  final String title;

  /// The title of the page below, next to the Cupertino back chevron.
  final String? backTitle;
  final bool largeTitle;

  /// Next to other panes: two bars on one screen must not fly into each
  /// other during a page transition.
  final bool pane;
  final List<Widget> actions;
  final ScrollController? controller;
  final List<Widget> slivers;

  @override
  Widget build(BuildContext context) {
    if (isMac(context)) return _mac(context);
    if (isApple(context)) return _cupertino(context);
    return Scaffold(
      appBar: AppBar(title: Text(title), actions: actions),
      body: CustomScrollView(
        controller: controller,
        slivers: [
          SliverSafeArea(
            top: false,
            sliver: SliverMainAxisGroup(slivers: slivers),
          ),
        ],
      ),
    );
  }

  Widget _cupertino(BuildContext context) {
    // While two pages change, their bars fly above both of them. The captured
    // themes include fdr's scope, so a RouteLink in a bar still finds the
    // navigator of its page there.
    final themes = InheritedTheme.capture(
      from: context,
      to: Navigator.of(context).context,
    );
    final trailing = actions.isEmpty
        ? null
        : themes.wrap(Row(mainAxisSize: MainAxisSize.min, children: actions));
    final large = largeTitle && !pane;
    return CupertinoPageScaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      navigationBar: large
          ? null
          : CupertinoNavigationBar(
              middle: Text(title),
              previousPageTitle: backTitle,
              trailing: trailing,
              transitionBetweenRoutes: !pane,
            ),
      child: Material(
        type: MaterialType.transparency,
        child: CustomScrollView(
          controller: controller,
          slivers: [
            if (large)
              CupertinoSliverNavigationBar(
                largeTitle: Text(title),
                previousPageTitle: backTitle,
                trailing: trailing,
              ),
            SliverSafeArea(
              top: !large,
              sliver: SliverMainAxisGroup(slivers: slivers),
            ),
          ],
        ),
      ),
    );
  }

  Widget _mac(BuildContext context) {
    final theme = Theme.of(context);
    final canPop = ModalRoute.of(context)?.impliesAppBarDismissal ?? false;
    return Material(
      color: theme.colorScheme.surface,
      child: Column(
        children: [
          Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              border: Border(bottom: Divider.createBorderSide(context)),
            ),
            child: Row(
              children: [
                if (canPop)
                  IconButton(
                    tooltip: 'Back',
                    iconSize: 18,
                    icon: const Icon(CupertinoIcons.chevron_back),
                    onPressed: () => Navigator.maybePop(context),
                  ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                ...actions,
              ],
            ),
          ),
          Expanded(
            child: CustomScrollView(controller: controller, slivers: slivers),
          ),
        ],
      ),
    );
  }
}

/// A button in the bar of an [AdaptivePage].
class BarButton extends StatelessWidget {
  const BarButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    if (!isApple(context) || isMac(context)) {
      return IconButton(
        tooltip: label,
        iconSize: isMac(context) ? 18 : null,
        icon: Icon(icon),
        onPressed: onPressed,
      );
    }
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      minimumSize: const Size.square(40),
      onPressed: onPressed,
      child: Icon(icon, size: 22, semanticLabel: label),
    );
  }
}

/// A row that leads somewhere: a rounded group on iPhone and iPad, full
/// width on Android, a side bar item on the Mac.
class AdaptiveTile extends StatelessWidget {
  const AdaptiveTile({
    super.key,
    required this.icon,
    required this.title,
    this.detail,
    this.trailing,
    this.selected = false,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? detail;
  final Widget? trailing;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final detail = this.detail == null ? null : Text(this.detail!);
    if (!isApple(context)) {
      return ListTile(
        leading: Icon(icon),
        title: Text(title),
        trailing: trailing ?? detail,
        selected: selected,
        onTap: onTap,
      );
    }
    final mac = isMac(context);
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: mac ? 8 : 16,
        vertical: mac ? 1 : 0,
      ),
      child: ListTile(
        dense: mac,
        visualDensity: mac ? const VisualDensity(vertical: -3) : null,
        minLeadingWidth: 20,
        horizontalTitleGap: 12,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(mac ? 6 : 10),
        ),
        selectedTileColor: scheme.primary.withValues(alpha: 0.12),
        leading: Icon(icon, size: mac ? 17 : 22, color: scheme.primary),
        title: Text(title),
        trailing:
            trailing ??
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                if (detail != null)
                  DefaultTextStyle.merge(
                    style: TextStyle(color: scheme.onSurfaceVariant),
                    child: detail,
                  ),
                if (!mac)
                  Icon(
                    CupertinoIcons.chevron_forward,
                    size: 16,
                    color: scheme.outline,
                  ),
              ],
            ),
        selected: selected,
        onTap: onTap,
      ),
    );
  }
}
