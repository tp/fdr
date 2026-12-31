import 'package:material_ui/material_ui.dart';

/// The simulated devices. [name] is the `device` of the URL.
enum Device {
  iphone(
    label: 'iPhone',
    platform: TargetPlatform.iOS,
    screen: Size(393, 852),
    safeArea: EdgeInsets.only(top: 59, bottom: 34),
  ),
  android(
    label: 'Android phone',
    platform: TargetPlatform.android,
    screen: Size(412, 880),
    safeArea: EdgeInsets.only(top: 40, bottom: 48),
  ),

  /// A foldable. This is its open, inner screen; see [outerScreen].
  duo(
    label: 'iPhone Duo',
    platform: TargetPlatform.iOS,
    screen: Size(951, 669),
    safeArea: EdgeInsets.fromLTRB(0, 10, 84, 22),
  ),
  ipad(
    label: 'iPad',
    platform: TargetPlatform.iOS,
    screen: Size(1180, 820),
    safeArea: EdgeInsets.only(top: 28, bottom: 20),
  ),
  mac(
    label: 'Mac',
    platform: TargetPlatform.macOS,
    screen: Size(1280, 780),
    safeArea: EdgeInsets.zero,
  );

  const Device({
    required this.label,
    required this.platform,
    required this.screen,
    required this.safeArea,
  });

  final String label;
  final TargetPlatform platform;

  /// The screen, or the window at its default size.
  final Size screen;

  /// The screen of the closed [duo], on the outside.
  static const outerScreen = Size(466, 678);

  /// What the status bar and the home indicator cover. On the [duo], the
  /// status bar is a column on the right.
  final EdgeInsets safeArea;

  static Device? named(String? name) => values.asNameMap()[name];
}
