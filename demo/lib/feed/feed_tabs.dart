import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../adaptive.dart';

class const FeedTab(
  final String label,
  final IconData apple,
  final IconData material,
);

/// The chrome around the tabs: a Cupertino or Material bar at the bottom,
/// or, with room for it, a side bar or rail.
class FeedTabs extends StatelessWidget {
  const FeedTabs({
    super.key,
    required this.index,
    required this.onSelect,
    required this.items,
    required this.wide,
    required this.child,
  });

  final int index;
  final ValueChanged<int> onSelect;
  final List<FeedTab> items;
  final bool wide;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final side = MediaQuery.removePadding(
      context: context,
      removeBottom: !wide,
      removeLeft: wide,
      child: child,
    );
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: Column(
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (wide) ...[
                  // not next to what covers the right side of a screen
                  MediaQuery.removePadding(
                    context: context,
                    removeRight: true,
                    child: isApple(context)
                        ? _sideBar(context)
                        : _rail(context),
                  ),
                  const VerticalDivider(width: 1),
                ],
                // keyed, so that the tabs stay mounted when the bar moves
                Expanded(key: const ValueKey('tabs'), child: side),
              ],
            ),
          ),
          if (!wide) isApple(context) ? _tabBar(context) : _bar(context),
        ],
      ),
    );
  }

  Widget _tabBar(BuildContext context) => CupertinoTabBar(
    currentIndex: index,
    onTap: onSelect,
    items: [
      for (final item in items)
        BottomNavigationBarItem(icon: Icon(item.apple), label: item.label),
    ],
  );

  Widget _bar(BuildContext context) => MediaQuery.removePadding(
    context: context,
    removeTop: true,
    child: NavigationBar(
      selectedIndex: index,
      onDestinationSelected: onSelect,
      destinations: [
        for (final item in items)
          NavigationDestination(icon: Icon(item.material), label: item.label),
      ],
    ),
  );

  Widget _rail(BuildContext context) => NavigationRail(
    selectedIndex: index,
    onDestinationSelected: onSelect,
    labelType: NavigationRailLabelType.all,
    destinations: [
      for (final item in items)
        NavigationRailDestination(
          icon: Icon(item.material),
          label: Text(item.label),
        ),
    ],
  );

  Widget _sideBar(BuildContext context) => Container(
    width: 220,
    color: Theme.of(context).colorScheme.surfaceContainerLow,
    child: Material(
      type: MaterialType.transparency,
      child: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 12),
            for (final (i, item) in items.indexed)
              AdaptiveTile(
                icon: item.apple,
                title: item.label,
                trailing: const SizedBox.shrink(),
                selected: i == index,
                onTap: () => onSelect(i),
              ),
          ],
        ),
      ),
    ),
  );
}
