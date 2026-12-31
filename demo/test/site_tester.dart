import 'package:fdr/fdr.dart';
import 'package:fdr_demo/demo_state.dart';
import 'package:fdr_demo/device.dart';
import 'package:fdr_demo/site/browser_tab.dart';
import 'package:fdr_demo/site/site.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A model of a browser tab: it applies what the app reports the way the
/// engine does (pushState and replaceState), and delivers an entry when the
/// history moves.
class ModelTab extends BrowserTab implements BrowserHistory {
  ModelTab(this.tester, String url) : entries = [(url, null)];

  final WidgetTester tester;
  final List<(String url, Object? state)> entries;
  int index = 0;

  String get bar => entries[index].$1;
  List<String> get urls => [for (final (url, _) in entries) url];

  void report(String url, Object? state, {required bool replace}) {
    if (replace) {
      entries[index] = (url, state);
    } else {
      entries
        ..removeRange(index + 1, entries.length)
        ..add((url, state));
      index++;
    }
    notifyListeners();
  }

  Future<void> _deliver() async {
    final (url, state) = entries[index];
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'flutter/navigation',
      const JSONMethodCodec().encodeMethodCall(
        MethodCall('pushRouteInformation', {'location': url, 'state': state}),
      ),
      (_) {},
    );
  }

  @override
  BrowserHistory get history => this;
  @override
  bool get supportsTraversal => true;
  @override
  Object? get currentState => entries[index].$2;
  @override
  bool get canGoBack => index > 0;
  @override
  bool get canGoForward => index < entries.length - 1;

  @override
  void go(int delta) {
    index += delta;
    notifyListeners();
    _deliver();
  }

  @override
  void enter(String url) {
    report(url, null, replace: false);
    _deliver();
  }

  @override
  String linkTo(String url) => 'https://example.com/fdr/#$url';
  @override
  void openExternal(String url) {}
}

/// The whole site, opened at a URL.
class SiteTester {
  SiteTester._(this.tester, this.tab, this.demo);

  final WidgetTester tester;
  final ModelTab tab;
  final DemoState demo;

  static Future<SiteTester> open(WidgetTester tester, String url) async {
    tester.view
      ..physicalSize = const Size(1440, 1100)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // a future it keeps from an earlier test never completes in this one
    rootBundle.clear();

    final tab = ModelTab(tester, url);
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.navigation, (call) async {
      if (call.method == 'routeInformationUpdated') {
        final arguments = call.arguments as Map<Object?, Object?>;
        tab.report(
          arguments['uri']! as String,
          arguments['state'],
          replace: arguments['replace']! as bool,
        );
      }
      return null;
    });
    tester.binding.platformDispatcher.defaultRouteNameTestValue = url;
    addTearDown(() {
      messenger.setMockMethodCallHandler(SystemChannels.navigation, null);
      tester.binding.platformDispatcher.clearDefaultRouteNameTestValue();
    });

    final demo = DemoState();
    await tester.pumpWidget(DemoSite(demo: demo, tab: tab));
    await tester.pumpAndSettle();
    return SiteTester._(tester, tab, demo);
  }

  /// The address bar, and with it what the app reported.
  String get url => tab.bar;

  Future<void> tap(Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> choose(Device device) => tap(find.text(device.label));

  Future<void> type(String url) async {
    await tester.enterText(find.byKey(const Key('url')), url);
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pumpAndSettle();
  }

  Future<void> browserBack() => tap(find.byTooltip('Browser back'));
  Future<void> browserForward() => tap(find.byTooltip('Browser forward'));
}
