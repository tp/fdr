part of 'core.dart';

/// An item of a navigator's [StatefulNavigatorState.build] list: a page, a
/// dialog, a sheet, tabs, or a child navigator.
///
/// [R] is the route type of the navigator whose list the item belongs to.
/// Items without a URL ([DialogPage], navigators with route type `Never`)
/// fit into every list.
sealed class NavEntry<R> {}

enum _PageStyle { adaptive, material, cupertino }

/// A full-screen page.
///
/// [route] is the page's address in its navigator's route type: the URL while
/// it is the top page, and its identity (page key, history). A page without a
/// route has no URL of its own; the URL stays at the page below.
///
/// [onPop] changes the state so that the page is gone on the next build; it
/// runs for the back button, system back, swipe back and `Navigator.pop`.
/// Without it the page cannot be popped: back does nothing, and
/// `Navigator.pop` throws.
///
/// `NavPage()` uses a Cupertino route (swipe back) on iOS and macOS and a
/// Material route elsewhere, picked from the platform of the surrounding
/// [Theme] (material_ui's, `defaultTargetPlatform` without one); on the web
/// it is always the Material route, so the app's `pageTransitionsTheme`
/// decides. [NavPage.material] and [NavPage.cupertino] pick one explicitly.
final class NavPage<R> implements NavEntry<R> {
  const NavPage({
    this.key,
    this.route,
    this.onPop,
    this.title,
    this.fullscreenDialog = false,
    this.maintainState = true,
    required this.child,
  }) : _style = _PageStyle.adaptive;

  const NavPage.material({
    this.key,
    this.route,
    this.onPop,
    this.fullscreenDialog = false,
    this.maintainState = true,
    required this.child,
  }) : title = null,
       _style = _PageStyle.material;

  const NavPage.cupertino({
    this.key,
    this.route,
    this.onPop,
    this.title,
    this.fullscreenDialog = false,
    this.maintainState = true,
    required this.child,
  }) : _style = _PageStyle.cupertino;

  /// Explicit page key; by default the key is derived from [route].
  final LocalKey? key;

  final R? route;
  final VoidCallback? onPop;

  /// For Cupertino routes: the navigation bar title and the next page's back
  /// label.
  final String? title;

  final bool fullscreenDialog;
  final bool maintainState;
  final Widget child;
  final _PageStyle _style;
}

/// A modal dialog. It has no URL: the URL stays at the page below, so a
/// reload or a shared link does not show it.
///
/// Barrier taps, Escape, the back button and `Navigator.pop(context)` (e.g. an
/// OK button in the dialog) all go through [onPop]. Without it the first three
/// do nothing and `Navigator.pop` throws.
///
/// `DialogPage()` uses cupertino_ui's dialog route on iOS and macOS and
/// material_ui's elsewhere, picked from the platform of the surrounding
/// [Theme] (material_ui's, `defaultTargetPlatform` without one) when the
/// dialog opens. Unlike [NavPage] it does so on the web too. That is the
/// choice `AlertDialog.adaptive` makes, so use that as the [child]: the page
/// chooses the barrier and the transition, never the look of the child.
/// [DialogPage.material] and [DialogPage.cupertino] pick one explicitly, for
/// an `AlertDialog` or a `CupertinoAlertDialog`.
///
/// In a plain `CupertinoApp`, `AlertDialog.adaptive` throws outside iOS and
/// macOS, as it needs `MaterialLocalizations`; use [DialogPage.cupertino] with
/// a `CupertinoAlertDialog` there.
final class DialogPage implements NavEntry<Never> {
  const DialogPage({
    this.key,
    this.onPop,
    this.barrierDismissible = true,
    required this.child,
  }) : _style = _PageStyle.adaptive;

  const DialogPage.material({
    this.key,
    this.onPop,
    this.barrierDismissible = true,
    required this.child,
  }) : _style = _PageStyle.material;

  const DialogPage.cupertino({
    this.key,
    this.onPop,
    this.barrierDismissible = true,
    required this.child,
  }) : _style = _PageStyle.cupertino;

  final LocalKey? key;
  final VoidCallback? onPop;

  /// Whether a tap on the barrier and the Escape key run [onPop]. True on
  /// every platform, unlike `showCupertinoDialog` and, on iOS and macOS,
  /// `showAdaptiveDialog`.
  final bool barrierDismissible;

  final Widget child;
  final _PageStyle _style;
}

/// A modal sheet that comes up from the bottom.
///
/// Like [NavPage], [route] gives it a URL; without one the URL stays at the
/// page below. [onPop] runs when the sheet is dragged down, for system back and
/// `Navigator.pop(context)`, and in a bottom sheet for a barrier tap and
/// Escape. Without it, or while a `PopScope` in the sheet forbids it, a sheet
/// that is dragged down comes back up.
///
/// `SheetPage()` uses cupertino_ui's sheet on iOS, which covers nearly the
/// whole screen whatever its [child] is, and material_ui's modal bottom sheet
/// elsewhere, which is as high as its [child], up to the safe area. So the
/// child has to look right in both sizes; for a short menu use
/// [SheetPage.material]. On macOS it is the bottom sheet too: the Cupertino
/// one is as wide as the window there and does not close by Escape or a click
/// outside. The platform is that of the surrounding [Theme] when the sheet
/// opens, also on the web. [SheetPage.material] and [SheetPage.cupertino] pick
/// one explicitly.
///
/// The [child] is placed on a `Material`. The bottom sheet's look comes from
/// `ThemeData.bottomSheetTheme`, including its drag handle; a Cupertino sheet
/// has the background color of a page. In a Cupertino sheet, a list that uses
/// the primary scroll controller drags the sheet down from its top. In a
/// bottom sheet a list only scrolls; use a
/// `DraggableScrollableSheet(expand: false)` there, which stays at its minimum
/// size when it is dragged down and there is no [onPop].
///
/// As in Flutter, the child keeps itself above the keyboard. A `Scaffold`
/// does; around anything else put
/// `Padding(padding: MediaQuery.viewInsetsOf(context))`.
///
/// Close the sheet by changing the state or with `Navigator.pop(context)`, not
/// with `CupertinoSheetRoute.popSheet`, which pops the root navigator. The
/// sheet covers the navigator whose list it is in; to cover a tab bar, list it
/// next to the [TabsPage].
///
/// For other options of the two routes, use a [CustomPage].
final class SheetPage<R> implements NavEntry<R> {
  const SheetPage({this.key, this.route, this.onPop, required this.child})
    : _style = _PageStyle.adaptive;

  const SheetPage.material({
    this.key,
    this.route,
    this.onPop,
    required this.child,
  }) : _style = _PageStyle.material;

  const SheetPage.cupertino({
    this.key,
    this.route,
    this.onPop,
    required this.child,
  }) : _style = _PageStyle.cupertino;

  final LocalKey? key;
  final R? route;
  final VoidCallback? onPop;
  final Widget child;
  final _PageStyle _style;
}

/// A child navigator with its own route type [C], shown inside a navigator
/// with route type [P].
///
/// [at] places a child route in the parent's route type: the parent route
/// that contains it as its [NavRoute.child]. It is the only declaration of
/// where the child is: it prints the child's URLs, resolves links from
/// inside the child, and finds the child's part in an incoming route (a URL,
/// a link, `open`), which the parent therefore neither stores nor passes on.
/// Without [at], the child has the parent's route type (or none, `Never`)
/// and receives the parent's routes.
///
/// The child receives its part when an incoming route addresses it, and when
/// it is created while the current URL does: also long after that URL
/// arrived, e.g. behind a login page. See
/// [StatefulNavigatorState.currentRoute]. Otherwise it starts at its first
/// page, or at [route]. Between those, the child owns its state: rebuilding
/// the parent does not reset it.
///
/// [route] is rarely needed: where a child starts that the state creates,
/// not a URL, e.g. to give the loading page of a `FutureNavigator` opened by
/// a plain `setState` its URL.
///
/// [onPop] decides what popping the child's first page does, typically
/// removing the child.
final class NestedNavigator<P, C> implements NavEntry<P> {
  const NestedNavigator({this.at, this.route, this.onPop, required this.child});

  final P Function(C route)? at;
  final C? route;
  final VoidCallback? onPop;
  final StatefulNavigator<C> child;

  // The mapper only sees `NestedNavigator<Object?, Object?>`; reading [at]
  // through that view fails Dart's covariance check, so it is called here,
  // where P and C are known.
  Object? _lift(Object? route) {
    final at = this.at;
    return at == null ? route as P : at(route as C);
  }

  bool get _hasParentsType => at == null;

  bool get _liftsWithoutAt => at != null || <C>[] is List<P>;

  /// The child's part of [address], a route of the parent's type, if that
  /// addresses the child: [at] gives the same case at the same path for it.
  /// `exact` if the parent's query is the same too.
  ({Object part, bool exact})? _partOf(Object address) {
    if (at == null) {
      return address is C && child._takes(address)
          ? (part: address, exact: true)
          : null;
    }
    if (address is! NavRoute) return null;
    // usually the first; further down if `at` skips a level
    for (var part = address.child; part != null; part = part.child) {
      if (part is! C || !child._takes(part)) continue;
      final lifted = _lift(part);
      if (lifted is! NavRoute || lifted.runtimeType != address.runtimeType) {
        continue;
      }
      final (mine, incoming) = (lifted.toUrl(), address.toUrl());
      if (mine.path != incoming.path) continue;
      return (part: part, exact: mine == incoming);
    }
    return null;
  }

  // `at` and NavRoute.child are the two directions of one mapping: what one
  // puts in, the other has to give back
  bool _debugCheckAt(Object? route, Object? lifted) {
    if (at == null || this.route != null) return true;
    if (route is! NavRoute || lifted is! NavRoute) return true;
    for (var part = lifted.child; part != null; part = part.child) {
      if (identical(part, route)) return true;
    }
    throw FlutterError.fromParts([
      ErrorSummary(
        '`at` of the NestedNavigator around ${child.runtimeType} returned a '
        '${lifted.runtimeType} whose `child` is ${lifted.child}, not the '
        '${route.runtimeType} it was given.',
      ),
      ErrorHint(
        'Pass the route on in `at`, and declare it in ${lifted.runtimeType} '
        'as `@override final ... child`. Otherwise URLs and links do not '
        'reach the child navigator.',
      ),
    ]);
  }
}

/// Builds the persistent chrome around the tabs, e.g. a `Scaffold` with a
/// `NavigationBar`. Put [tabs] into an `IndexedStack` (or anything else that
/// keeps them mounted) so inactive tabs keep their pages and widget state.
typedef TabsBuilder = Widget Function(BuildContext context, List<Widget> tabs);

/// A page with one nested navigator per tab, e.g. behind a bottom navigation
/// bar.
///
/// Each tab keeps its own page stack; the chrome does not animate when pages
/// are pushed inside a tab. The URL is the active tab's. An incoming route is
/// offered to every tab; a tab's [NestedNavigator] takes it if it addresses
/// that tab.
///
/// The page keeps its identity while the tab or the route inside a tab
/// changes; an explicit [key] has to do the same.
final class TabsPage<R> implements NavEntry<R> {
  const TabsPage({
    this.key,
    required this.index,
    required this.tabs,
    required this.builder,
    this.onPop,
  });

  final LocalKey? key;
  final int index;
  final List<NavEntry<R>> tabs;
  final TabsBuilder builder;
  final VoidCallback? onPop;
}

/// Builds the Flutter [Page] of a [CustomPage]. It has to pass [key] and
/// [canPop] on to the page (`Page.key`, `Page.canPop`), and show [child].
///
/// Each build of the navigator hands the route a new page with the same key.
/// A route the app writes itself therefore reads the child from its current
/// `settings` when it builds (e.g. `ModalRoute.settingsOf(context)`), instead
/// of capturing [child] in `createRoute`.
typedef CustomPageBuilder = Page<Object?> Function(
  LocalKey key,
  bool canPop,
  Widget child,
);

/// A page whose Flutter [Page] the app builds, e.g. an action sheet or a
/// custom transition. Otherwise like [NavPage]: [route] gives it a URL, and
/// [onPop] runs for back, swipe, barrier taps and `Navigator.pop`.
///
/// Built on `MaterialPage` or `CupertinoPage`, a page without [onPop] still
/// shows an `AppBar` back button, which does nothing: Flutter's page routes
/// ignore `Page.canPop` for it. [NavPage] does not have this problem.
///
/// A route that pops itself, like a `CupertinoSheetRoute` of the app's own that
/// is dragged down, has to offer that only when `canPop` is true
/// (`enableDrag: canPop`). Without [onPop] the sheet comes back up and an error
/// is reported. material_ui's modal bottom sheet asks before it closes, so it
/// comes back up without an error. [SheetPage] takes care of both.
///
/// ```dart
/// class ActionSheetPage extends Page<Object?> {
///   const ActionSheetPage({super.key, super.canPop, required this.child});
///   final Widget child;
///
///   @override
///   Route<Object?> createRoute(BuildContext context) => CupertinoModalPopupRoute(
///     settings: this,
///     builder: (context) =>
///         (ModalRoute.settingsOf(context)! as ActionSheetPage).child,
///   );
/// }
///
/// CustomPage(
///   onPop: () => setState(() => choosing = false),
///   builder: (key, canPop, child) =>
///       ActionSheetPage(key: key, canPop: canPop, child: child),
///   child: CupertinoActionSheet(...),
/// )
/// ```
final class CustomPage<R> implements NavEntry<R> {
  const CustomPage({
    this.key,
    this.route,
    this.onPop,
    required this.builder,
    required this.child,
  });

  final LocalKey? key;
  final R? route;
  final VoidCallback? onPop;
  final CustomPageBuilder builder;
  final Widget child;
}
