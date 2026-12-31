import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:fdr/fdr.dart';
import 'package:material_ui/material_ui.dart';

import 'feed_pages.dart';
import 'feed_routes.dart';
import 'feed_tabs.dart';

/// The feed app: two tabs that keep their pages and scroll position.
class FeedNavigator extends StatefulNavigator<FeedRoute> {
  const FeedNavigator({
    required this.wide,
    required this.dark,
    required this.onDark,
  });

  /// Whether the tabs are at the side instead of at the bottom.
  final bool wide;
  final bool dark;
  final ValueChanged<bool> onDark;

  @override
  StatefulNavigatorState<FeedNavigator, FeedRoute> createState() =>
      _FeedNavigatorState();
}

class _FeedNavigatorState
    extends StatefulNavigatorState<FeedNavigator, FeedRoute> {
  int tab = 0;

  // the last route each tab received; what it shows since is its own state
  TimelineRoute timeline = const Timeline();
  ProfileRoute profile = const Profile();

  @override
  void applyRoute(FeedRoute route) {
    switch (route) {
      case TimelineTab(:final route):
        tab = 0;
        timeline = route;
      case ProfileTab(:final route):
        tab = 1;
        profile = route;
    }
  }

  void _select(int next) {
    if (next != tab) {
      setState(() => tab = next, history: HistoryAction.push);
    } else {
      // the open tab again: back to its first page
      open(next == 0 ? const TimelineTab() : const ProfileTab());
    }
  }

  @override
  List<NavEntry<FeedRoute>> build() => [
    TabsPage(
      index: tab,
      tabs: [
        NestedNavigator(
          at: TimelineTab.new,
          route: timeline,
          child: const TimelineNavigator(),
        ),
        NestedNavigator(
          at: ProfileTab.new,
          route: profile,
          child: ProfileNavigator(
            dark: navigator.dark,
            onDark: navigator.onDark,
          ),
        ),
      ],
      builder: (context, tabs) => FeedTabs(
        index: tab,
        onSelect: _select,
        wide: navigator.wide,
        items: const [
          FeedTab(
            'Feed',
            CupertinoIcons.photo_on_rectangle,
            Icons.photo_library_outlined,
          ),
          FeedTab('Profile', CupertinoIcons.person, Icons.person_outline),
        ],
        child: IndexedStack(index: tab, children: tabs),
      ),
    ),
  ];
}

class TimelineNavigator extends StatefulNavigator<TimelineRoute> {
  const TimelineNavigator();

  @override
  StatefulNavigatorState<TimelineNavigator, TimelineRoute> createState() =>
      _TimelineNavigatorState();
}

class _TimelineNavigatorState
    extends StatefulNavigatorState<TimelineNavigator, TimelineRoute> {
  int? post;

  // not part of the URL, but kept in the browser history entry
  double scroll = 0;

  @override
  void applyRoute(TimelineRoute route) => post = switch (route) {
    Timeline() => null,
    PostAt(:final id) => id,
  };

  @override
  String get restorationType => 'timeline';

  @override
  Object? get historyState => scroll == 0 ? null : {'scroll': scroll};

  @override
  void restoreHistoryState(Object? state) => scroll = switch (state) {
    {'scroll': final num offset} => offset.toDouble(),
    _ => 0,
  };

  @override
  List<NavEntry<TimelineRoute>> build() => [
    NavPage(
      route: const Timeline(),
      child: TimelinePage(
        initialScroll: scroll,
        onScroll: (offset) => scroll = offset,
      ),
    ),
    if (post case final id?)
      NavPage(
        route: PostAt(id),
        onPop: () => setState(() => post = null),
        child: PostPage(id: id),
      ),
  ];
}

class ProfileNavigator extends StatefulNavigator<ProfileRoute> {
  const ProfileNavigator({required this.dark, required this.onDark});
  final bool dark;
  final ValueChanged<bool> onDark;

  @override
  StatefulNavigatorState<ProfileNavigator, ProfileRoute> createState() =>
      _ProfileNavigatorState();
}

class _ProfileNavigatorState
    extends StatefulNavigatorState<ProfileNavigator, ProfileRoute> {
  bool settings = false;

  @override
  void applyRoute(ProfileRoute route) => settings = route is Settings;

  @override
  List<NavEntry<ProfileRoute>> build() => [
    const NavPage(route: Profile(), child: ProfilePage()),
    if (settings)
      NavPage(
        route: const Settings(),
        onPop: () => setState(() => settings = false),
        child: SettingsPage(dark: navigator.dark, onDark: navigator.onDark),
      ),
  ];
}
