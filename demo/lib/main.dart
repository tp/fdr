// The live demo of fdr: a mail and a feed app on simulated devices.
//   flutter run -d chrome
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'demo_state.dart';
import 'device.dart';
import 'site/browser_tab.dart';
import 'site/site.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    DemoSite(
      demo: DemoState(device: _firstDevice()),
      tab: BrowserTab.current(),
    ),
  );
}

/// The device of the URL the site was opened with. The router reads the URL
/// itself; this only avoids a first frame on another device, and is the
/// device for a URL that names none.
Device _firstDevice() {
  final view = PlatformDispatcher.instance;
  final url = Uri.tryParse(view.defaultRouteName);
  final named = Device.named(url?.queryParameters['device']);
  if (named != null) return named;
  final screen = view.views.first;
  final narrow = screen.physicalSize.width / screen.devicePixelRatio < 700;
  if (!narrow) return Device.mac;
  return defaultTargetPlatform == TargetPlatform.android
      ? Device.android
      : Device.iphone;
}
