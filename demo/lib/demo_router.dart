// The root of the demo's URLs, for both apps:
//
//   /mail/inbox/3?device=ipad   message 3 on the iPad
//   /feed/profile?device=mac    the profile tab on the Mac
//   /mail/inbox/3               the same, on the device that is on screen
//
// The device is a query parameter, so an app's path is the same on every
// device, and with it the identity of its pages.
import 'package:fdr/fdr.dart';
import 'package:material_ui/material_ui.dart';

import 'demo_state.dart';
import 'device.dart';
import 'feed/feed_navigator.dart';
import 'feed/feed_routes.dart';
import 'mail/mail_navigator.dart';
import 'mail/mail_routes.dart';
import 'mail/mail_store.dart';
import 'not_found_page.dart';

sealed class DemoRoute extends NavRoute {
  const DemoRoute();

  /// Null for a URL that does not name one.
  Device? get device;

  static DemoRoute fromUrl(Url url) {
    final device = Device.named(url['device']);
    return switch (url.segments) {
      [] => MailOn(device, const MessageList(Mailbox.inbox)),
      ['mail', ...] => MailOn(device, MailRoute.fromUrl(url.rest(1))),
      ['feed', ...] => FeedOn(device, FeedRoute.fromUrl(url.rest(1))),
      _ => throw NotFound(url),
    };
  }

  @override
  Url toUrl() {
    final query = {
      if (device case final device?) 'device': [device.name],
    };
    return switch (this) {
      MailOn(:final route) => Url(['mail'], query: query) + route.toUrl(),
      FeedOn(:final route) => Url(['feed'], query: query) + route.toUrl(),
    };
  }
}

final class const MailOn(@override final Device? device, final MailRoute route)
    extends DemoRoute;

final class const FeedOn(@override final Device? device, final FeedRoute route)
    extends DemoRoute;

FdrRouter<DemoRoute> createDemoRouter(
  DemoState demo, {
  BrowserHistory? browserHistory,
}) {
  return FdrRouter(
    root: DemoNavigator(demo: demo, mail: MailStore()),
    fromUrl: DemoRoute.fromUrl,
    notFound: (url) => NotFoundPage(url: url),
    browserHistory: browserHistory,
  );
}

/// Both apps, as tabs without a tab bar: each keeps its state while the
/// other one is open. The site's controls switch between them.
class DemoNavigator extends StatefulNavigator<DemoRoute> {
  const DemoNavigator({required this.demo, required this.mail});
  final DemoState demo;
  final MailStore mail;

  @override
  StatefulNavigatorState<DemoNavigator, DemoRoute> createState() =>
      _DemoNavigatorState();
}

class _DemoNavigatorState
    extends StatefulNavigatorState<DemoNavigator, DemoRoute> {
  MailRoute mail = const MessageList(Mailbox.inbox);
  FeedRoute feed = const TimelineTab();

  DemoState get demo => navigator.demo;

  @override
  void initState() {
    super.initState();
    watch(demo);
  }

  @override
  void applyRoute(DemoRoute route) {
    final device = route.device;
    if (device == null) {
      // stay on the device that is on screen
      return open(switch (route) {
        MailOn(:final route) => MailOn(demo.device, route),
        FeedOn(:final route) => FeedOn(demo.device, route),
      }, history: HistoryAction.replace);
    }
    switch (route) {
      case MailOn(:final route):
        mail = route;
      case FeedOn(:final route):
        feed = route;
    }
    demo.change(() {
      demo.device = device;
      demo.app = route is MailOn ? DemoApp.mail : DemoApp.feed;
    });
  }

  @override
  List<NavEntry<DemoRoute>> build() {
    final device = demo.device;
    return [
      TabsPage(
        index: demo.app.index,
        tabs: [
          NestedNavigator(
            at: (route) => MailOn(device, route),
            route: mail,
            child: MailNavigator(store: navigator.mail, panes: demo.panes),
          ),
          NestedNavigator(
            at: (route) => FeedOn(device, route),
            route: feed,
            child: FeedNavigator(
              wide: demo.panes > 1,
              dark: demo.dark,
              onDark: (dark) => demo.change(() => demo.dark = dark),
            ),
          ),
        ],
        builder: (context, apps) =>
            IndexedStack(index: demo.app.index, children: apps),
      ),
    ];
  }
}
