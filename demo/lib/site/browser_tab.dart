import 'package:fdr/fdr.dart';
import 'package:flutter/foundation.dart';

import 'browser_tab_stub.dart'
    if (dart.library.js_interop) 'browser_tab_web.dart'
    as impl;

/// The real browser tab around the site, for the back and forward buttons
/// and the URL field of the demo. Notifies when the history position
/// changes. The routing itself needs none of this.
abstract class BrowserTab extends ChangeNotifier {
  static BrowserTab current() => impl.currentTab();

  BrowserHistory get history;
  bool get canGoBack;
  bool get canGoForward;

  /// Goes to [url] the way typing it into the address bar does: a new
  /// history entry, which the browser hands to the app.
  void enter(String url);

  /// The link that opens [url] on this site.
  String linkTo(String url);

  void openExternal(String url);
}
