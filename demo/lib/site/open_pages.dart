import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';

import '../feed/feed_pages.dart';
import '../feed/feed_tabs.dart';
import '../mail/mail_pages.dart';

/// The pages that are on the page stacks right now, read from Flutter's
/// Navigators and not from the apps' state: what the code panel highlights
/// is what is really there, with the arguments its navigator gave it.
class OpenPages {
  const OpenPages([this._pages = const []]);

  /// The pages in the Navigator at [root] and in those nested in it. To be
  /// called after a frame.
  factory OpenPages.below(BuildContext root) {
    final pages = <Widget>[];
    void visit(Element element) {
      final widget = element.widget;
      final isPage = _isPage(widget);
      if (isPage && _isOnStack(element)) pages.add(widget);
      // only the tabs have other pages inside
      if (!isPage || widget is FeedTabs) element.visitChildren(visit);
    }

    root.visitChildElements(visit);
    return OpenPages(pages);
  }

  final List<Widget> _pages;

  @override
  bool operator ==(Object other) =>
      other is OpenPages && listEquals(other._pages, _pages);
  @override
  int get hashCode => Object.hashAll(_pages);

  bool has<T extends Widget>() => find<T>() != null;
  T? find<T extends Widget>() => _pages.whereType<T>().firstOrNull;

  static bool _isPage(Widget widget) =>
      widget is MailboxesPage ||
      widget is MessagesPage ||
      widget is MessagePage ||
      widget is ConfirmTrashDialog ||
      widget is FeedTabs ||
      widget is TimelinePage ||
      widget is PostPage ||
      widget is ProfilePage ||
      widget is SettingsPage;

  /// Whether its route, and each route around its Navigator, is still on the
  /// stack: a page that is only animating out is not.
  static bool _isOnStack(BuildContext page) {
    var route = ModalRoute.of(page);
    while (route != null) {
      final navigator = route.navigator;
      if (!route.isActive || navigator == null) return false;
      route = ModalRoute.of(navigator.context);
    }
    return true;
  }
}
