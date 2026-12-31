import 'dart:ui' show PointerDeviceKind;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../adaptive.dart';
import '../demo_state.dart';
import '../device.dart';
import 'fold.dart';
import 'swipe_hint.dart';

/// Draws a simple device around [child] and gives it the device's screen
/// size, safe area, theme and scrolling. Scaled down where it does not fit.
class DeviceFrame extends StatelessWidget {
  const DeviceFrame({
    super.key,
    required this.demo,
    required this.onSystemBack,
    required this.child,
  });

  final DemoState demo;

  /// The back button of Android's navigation bar.
  final VoidCallback onSystemBack;
  final Widget child;

  static const _macTitleBar = 34.0;
  static const _bezelColor = Color(0xFF1B1C1F);
  static const _titanium = Color(0xFFA3A6AD);
  static final _flat = ValueNotifier<double>(1);

  @override
  Widget build(BuildContext context) {
    final device = demo.device;
    final screen = demo.screen;
    final (bezel, radius) = switch (device) {
      Device.iphone => (11.0, 54.0),
      Device.android => (9.0, 38.0),
      // closed and open, the Duo is 700 high
      Device.duo => (demo.isClosed ? 11.0 : 15.5, 42.0),
      Device.ipad => (22.0, 20.0),
      Device.mac => (0.5, 11.0),
    };
    final mac = device == Device.mac;
    final duo = device == Device.duo;
    final closed = duo && demo.isClosed;
    // the closed Duo has its hinge on the left
    final left = closed ? 23.0 : bezel;
    BorderRadius corners(double radius) => BorderRadius.horizontal(
      left: Radius.circular(closed ? 14 : radius),
      right: Radius.circular(radius),
    );
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: corners(radius + bezel),
          boxShadow: const [
            BoxShadow(
              color: Colors.black26,
              blurRadius: 40,
              offset: Offset(0, 16),
            ),
          ],
        ),
        child: Fold(
          // a device that does not fold is always flat
          hinge: duo ? demo.hinge : _flat,
          outerScreen: RRect.fromRectAndCorners(
            const Offset(23, 11) & Device.outerScreen,
            topLeft: const Radius.circular(14),
            bottomLeft: const Radius.circular(14),
            topRight: const Radius.circular(42),
            bottomRight: const Radius.circular(42),
          ),
          child: Container(
            padding: EdgeInsets.all(bezel).copyWith(left: left),
            decoration: BoxDecoration(
              color: mac ? Colors.black26 : _bezelColor,
              borderRadius: corners(radius + bezel),
              border: duo ? Border.all(color: _titanium, width: 2.5) : null,
            ),
            child: ClipRRect(
              borderRadius: corners(radius),
              child: SizedBox.fromSize(
                size: screen,
                child: _Themes(
                  data: deviceTheme(device.platform, dark: demo.dark),
                  child: Column(
                    children: [
                      if (mac)
                        _MacTitleBar(
                          height: _macTitleBar,
                          title: demo.app.title,
                        ),
                      Expanded(
                        key: const ValueKey('screen'),
                        child: _Screen(
                          demo: demo,
                          onSystemBack: onSystemBack,
                          child: child,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class const _Themes({
  required final ThemeData data,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => CupertinoTheme(
    data: deviceCupertinoTheme(data),
    child: Theme(data: data, child: child),
  );
}

/// What a real device's OS would tell the app, and what it draws over it.
class _Screen extends StatelessWidget {
  const _Screen({
    required this.demo,
    required this.onSystemBack,
    required this.child,
  });
  final DemoState demo;
  final VoidCallback onSystemBack;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final device = demo.device;
    return LayoutBuilder(
      builder: (context, constraints) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          size: constraints.biggest,
          padding: device.safeArea,
          viewPadding: device.safeArea,
          viewInsets: EdgeInsets.zero,
          platformBrightness: demo.dark ? Brightness.dark : Brightness.light,
        ),
        child: ScrollConfiguration(
          // physics and scrollbars follow Theme.platform; a phone can be
          // flicked with the mouse too
          behavior: device == Device.mac
              ? const MaterialScrollBehavior()
              : const MaterialScrollBehavior().copyWith(
                  dragDevices: PointerDeviceKind.values.toSet(),
                ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // A page hides what is painted before it from screen readers.
              // As a container that ends here, and not at the site's controls.
              Semantics(
                key: const ValueKey('app'),
                container: true,
                child: SwipeHint(
                  enabled: device.platform == TargetPlatform.iOS,
                  child: child,
                ),
              ),
              if (device == Device.duo)
                _DuoOverlay(closed: demo.isClosed)
              else if (device != Device.mac)
                _SystemOverlay(device: device, onBack: onSystemBack),
            ],
          ),
        ),
      ),
    );
  }
}

/// Status bar, camera, and home indicator or navigation buttons.
class _SystemOverlay extends StatelessWidget {
  const _SystemOverlay({required this.device, required this.onBack});
  final Device device;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurface;
    final phone = device != Device.ipad;
    return DefaultTextStyle(
      style: Theme.of(context).textTheme.labelLarge!
          .copyWith(color: color, fontWeight: FontWeight.w600),
      child: Stack(
        children: [
          Positioned(
            top: 0,
            left: device == Device.iphone ? 44 : 22,
            right: device == Device.iphone ? 36 : 22,
            height: device.safeArea.top,
            child: IgnorePointer(
              child: Row(
                spacing: 5,
                children: [
                  const Text('9:41'),
                  const Spacer(),
                  if (device == Device.android) ...[
                    Icon(Icons.wifi, size: 16, color: color),
                    Icon(Icons.signal_cellular_alt, size: 16, color: color),
                    Icon(Icons.battery_full, size: 16, color: color),
                  ] else ...[
                    if (phone) _SignalBars(color: color),
                    Icon(CupertinoIcons.wifi, size: 17, color: color),
                    Icon(CupertinoIcons.battery_100, size: 24, color: color),
                  ],
                ],
              ),
            ),
          ),
          if (phone)
            Align(
              alignment: Alignment.topCenter,
              child: Container(
                margin: EdgeInsets.only(top: device == Device.iphone ? 11 : 12),
                width: device == Device.iphone ? 116 : 16,
                height: device == Device.iphone ? 34 : 16,
                decoration: const ShapeDecoration(
                  color: Colors.black,
                  shape: StadiumBorder(),
                ),
              ),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: device.safeArea.bottom,
            child: device == Device.android
                ? _NavigationButtons(onBack: onBack)
                : IgnorePointer(
                    child: Center(
                      child: Container(
                        width: phone ? 134 : 220,
                        height: 5,
                        decoration: ShapeDecoration(
                          color: color,
                          shape: const StadiumBorder(),
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// The iPhone Duo has its status bar in a column at the side of the camera.
class _DuoOverlay extends StatelessWidget {
  const _DuoOverlay({required this.closed});
  final bool closed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurface;
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned(
            top: 30,
            right: 0,
            width: Device.duo.safeArea.right,
            child: Column(
              spacing: 9,
              children: [
                Text(
                  '9:41',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                // the camera of the inner screen is below the display
                if (closed)
                  Container(
                    width: 34,
                    height: 100,
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    decoration: const ShapeDecoration(
                      color: Colors.black,
                      shape: StadiumBorder(),
                    ),
                  ),
                _SignalBars(color: color),
                Icon(CupertinoIcons.wifi, size: 17, color: color),
                Icon(CupertinoIcons.battery_100, size: 24, color: color),
              ],
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: closed ? 134 : 220,
              height: 5,
              margin: const EdgeInsets.only(bottom: 8),
              decoration: ShapeDecoration(
                color: color,
                shape: const StadiumBorder(),
              ),
            ),
          ),
          // the outer screen turns on when the device is closed
          if (closed)
            TweenAnimationBuilder(
              tween: Tween(begin: 1.0, end: 0.0),
              duration: const Duration(milliseconds: 350),
              builder: (context, dark, _) => ColoredBox(
                color: Color.fromRGBO(6, 7, 9, dark),
                child: const SizedBox.expand(),
              ),
            ),
        ],
      ),
    );
  }
}

/// The iPhone's signal strength, for which there is no Cupertino icon.
class _SignalBars extends StatelessWidget {
  const _SignalBars({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.end,
    spacing: 1.5,
    children: [
      for (final height in const [4.0, 6.0, 8.5, 11.0])
        Container(
          width: 3,
          height: height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(1),
          ),
        ),
    ],
  );
}

class _NavigationButtons extends StatelessWidget {
  const _NavigationButtons({required this.onBack});
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = scheme.onSurfaceVariant;
    return Material(
      color: scheme.surface.withValues(alpha: 0.85),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          IconButton(
            key: const Key('system-back'),
            tooltip: 'Android back',
            onPressed: onBack,
            icon: RotatedBox(
              quarterTurns: 3,
              child: Icon(Icons.change_history, size: 18, color: color),
            ),
          ),
          Icon(Icons.circle_outlined, size: 17, color: color),
          Icon(Icons.crop_square, size: 19, color: color),
        ],
      ),
    );
  }
}

class _MacTitleBar extends StatelessWidget {
  const _MacTitleBar({required this.height, required this.title});
  final double height;
  final String title;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: height,
      color: scheme.surfaceContainerHigh,
      padding: const EdgeInsets.symmetric(horizontal: 13),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Row(
            spacing: 8,
            children: [
              for (var i = 0; i < 3; i++)
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: scheme.outlineVariant,
                  ),
                ),
            ],
          ),
          Text(
            title,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
