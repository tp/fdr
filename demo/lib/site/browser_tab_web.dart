import 'dart:js_interop';

import 'package:fdr/fdr.dart';
import 'package:web/web.dart' as web;

import 'browser_tab.dart';

BrowserTab currentTab() => _WebTab();

/// The part of the Navigation API used here; not in package:web yet, and
/// missing in older browsers, where the buttons then are always enabled.
@JS('navigation')
external _Navigation? get _navigation;

extension type _Navigation(web.EventTarget _) implements web.EventTarget {
  external bool get canGoBack;
  external bool get canGoForward;
}

class _WebTab extends BrowserTab {
  _WebTab() {
    _navigation?.addEventListener('currententrychange', _onMoved);
  }

  late final JSFunction _onMoved = ((web.Event _) => notifyListeners()).toJS;

  @override
  void dispose() {
    _navigation?.removeEventListener('currententrychange', _onMoved);
    super.dispose();
  }

  @override
  final BrowserHistory history = BrowserHistory.platform();

  @override
  bool get canGoBack => _navigation?.canGoBack ?? true;

  @override
  bool get canGoForward => _navigation?.canGoForward ?? true;

  // the site uses Flutter's default hash URLs, which GitHub Pages can serve
  // without rewrites
  @override
  void enter(String url) => web.window.location.hash = url;

  @override
  String linkTo(String url) =>
      '${web.window.location.href.split('#').first}#$url';

  @override
  void openExternal(String url) => web.window.open(url, '_blank', 'noopener');
}
