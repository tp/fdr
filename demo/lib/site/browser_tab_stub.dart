import 'package:fdr/fdr.dart';

import 'browser_tab.dart';

/// The demo is a web page; elsewhere it runs without these controls.
BrowserTab currentTab() => _NoTab();

class _NoTab extends BrowserTab {
  @override
  BrowserHistory get history => const NoBrowserHistory();
  @override
  bool get canGoBack => false;
  @override
  bool get canGoForward => false;
  @override
  void enter(String url) {}
  @override
  String linkTo(String url) => url;
  @override
  void openExternal(String url) {}
}
