import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Size;

import 'device.dart';

enum DemoApp {
  mail('Mail'),
  feed('Feed');

  const DemoApp(this.title);
  final String title;
}

/// What the site around the apps controls: the device, its size, and which
/// app is open. The controls change it here and the root navigator watches
/// it, so the URL follows; an incoming URL sets it the other way round.
class DemoState extends ChangeNotifier {
  DemoState({this.device = Device.mac}) {
    var wasClosed = isClosed;
    hinge.addListener(() {
      // half open is open: the apps only need to know when the screen changes
      if (isClosed == wasClosed) return;
      wasClosed = isClosed;
      notifyListeners();
    });
  }

  Device device;
  DemoApp app = DemoApp.mail;
  bool dark = false;

  bool ipadPortrait = false;
  double macWidth = Device.mac.screen.width;

  /// How far the iPhone Duo is open, from 0 to 1.
  final hinge = ValueNotifier<double>(0);
  bool get isClosed => hinge.value == 0;

  static const minMacWidth = 420.0;

  Size get screen => switch (device) {
    Device.ipad when ipadPortrait => device.screen.flipped,
    Device.duo when isClosed => Device.outerScreen,
    Device.mac => Size(macWidth, device.screen.height),
    _ => device.screen,
  };

  /// How many panes fit next to each other.
  int get panes => switch (screen.width) {
    >= 1200 => 3,
    >= 600 => 2,
    _ => 1,
  };

  @override
  void dispose() {
    hinge.dispose();
    super.dispose();
  }

  void change(VoidCallback change) {
    change();
    notifyListeners();
  }
}
