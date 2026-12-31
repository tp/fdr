import 'package:fdr/fdr.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../demo_router.dart';
import '../demo_state.dart';
import '../device.dart';
import 'browser_tab.dart';
import 'code_panel.dart';
import 'device_frame.dart';
import 'hinge_control.dart';
import 'route_text.dart';
import 'url_bar.dart';

/// The whole page: an ordinary app with one router, whose pages are shown
/// inside a drawn device, with controls around it.
class DemoSite extends StatefulWidget {
  const DemoSite({super.key, required this.demo, required this.tab});
  final DemoState demo;
  final BrowserTab tab;

  @override
  State<DemoSite> createState() => _DemoSiteState();
}

class _DemoSiteState extends State<DemoSite> {
  late final _router = createDemoRouter(
    widget.demo,
    browserHistory: widget.tab.history,
  );
  late final _config = _router.config;

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'fdr live demo',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorSchemeSeed: const Color(0xFF2563EB),
      fontFamily: 'Inter',
    ),
    routerConfig: _config,
    // around the Router, so whatever fdr shows is on the device: also
    // dialogs and the not-found page
    builder: (context, app) => _Page(
      demo: widget.demo,
      tab: widget.tab,
      router: _router,
      changes: Listenable.merge([widget.demo, _config.routerDelegate]),
      onSystemBack: () => _config.routerDelegate.popRoute(),
      app: app!,
    ),
  );
}

class _Page extends StatefulWidget {
  const _Page({
    required this.demo,
    required this.tab,
    required this.router,
    required this.changes,
    required this.onSystemBack,
    required this.app,
  });
  final DemoState demo;
  final BrowserTab tab;
  final FdrRouter<DemoRoute> router;
  final Listenable changes;
  final VoidCallback onSystemBack;
  final Widget app;

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  // how this visitor looks at the page: neither in the URL nor in the history
  bool _showCode = false;

  void _toggleCode() => setState(() => _showCode = !_showCode);

  /// Escape closes the code, unless there is something to dismiss where the
  /// focus is, such as a dialog on the device.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (!_showCode ||
        event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    const dismiss = DismissIntent();
    final focused = FocusManager.instance.primaryFocus!.context!;
    final action = Actions.maybeFind<DismissIntent>(focused, intent: dismiss);
    if (action?.isEnabled(dismiss) ?? false) return KeyEventResult.ignored;
    _toggleCode();
    return KeyEventResult.handled;
  }

  @override
  void initState() {
    super.initState();
    widget.changes.addListener(_changed);
  }

  @override
  void dispose() {
    widget.changes.removeListener(_changed);
    super.dispose();
  }

  // the Router applies its first route while the tree is being built
  void _changed() {
    final building =
        SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks;
    if (!building) return setState(() {});
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final demo = widget.demo;
    final url = Url.parse(Uri.parse(widget.router.currentUrl ?? '/'));
    // the site's own fields and tooltips need an Overlay: the app's is
    // inside the device
    return Overlay.wrap(
      child: ScaffoldMessenger(
        child: Scaffold(
          backgroundColor: const Color(0xFFEEF1F6),
          // Also the first node that can have the focus: Flutter gives it to
          // that one when the browser enters the page, and a button there
          // would be highlighted for no reason.
          body: Focus(
            onKeyEvent: _onKey,
            includeSemantics: false,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  spacing: 12,
                  // as wide as the page, whatever the device
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Header(
                      demo: demo,
                      tab: widget.tab,
                      showCode: _showCode,
                      onToggleCode: _toggleCode,
                    ),
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 720),
                        child: UrlBar(
                          url: url,
                          device: demo.device,
                          tab: widget.tab,
                        ),
                      ),
                    ),
                    // little room on a phone: the device needs it more
                    if (MediaQuery.sizeOf(context).width >= 600)
                      _Details(demo: demo, url: url)
                    else if (demo.device == Device.duo)
                      Center(child: HingeControl(hinge: demo.hinge)),
                    Expanded(
                      child: _WithCode(
                        open: _showCode,
                        device: DeviceFrame(
                          demo: demo,
                          onSystemBack: widget.onSystemBack,
                          child: widget.app,
                        ),
                        code: (covers) => CodePanel(
                          demo: demo,
                          navigator: widget.router.navigatorKey,
                          tab: widget.tab,
                          covers: covers,
                          onClose: _toggleCode,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The device, and the code beside it or, without room for both, over it. The
/// device keeps its place in the tree, so the app does not notice.
class _WithCode extends StatelessWidget {
  const _WithCode({
    required this.open,
    required this.device,
    required this.code,
  });
  final bool open;
  final Widget device;
  final Widget Function(bool covers) code;

  // the longest line of the excerpts fits
  static const _codeWidth = 560.0;
  static const _gap = 20.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final beside = constraints.maxWidth >= 1000;
      final width = beside ? _codeWidth : constraints.maxWidth;
      final covered = open && !beside;
      return TweenAnimationBuilder(
        tween: Tween(end: open ? 1.0 : 0.0),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 280),
        curve: Curves.easeInOutCubic,
        builder: (context, shown, device) => Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              right: beside ? (width + _gap) * shown : 0,
              child: ExcludeFocus(
                excluding: covered,
                child: ExcludeSemantics(
                  excluding: covered,
                  child: Opacity(
                    opacity: beside ? 1 : 1 - shown,
                    child: device,
                  ),
                ),
              ),
            ),
            if (shown > 0)
              Positioned(
                top: 0,
                bottom: 0,
                right: -(width + _gap) * (1 - shown),
                width: width,
                child: code(!beside),
              ),
          ],
        ),
        child: device,
      );
    },
  );
}

/// What to look at: app and device. Both only change the [DemoState]; the
/// navigators and the URL follow.
class _Header extends StatelessWidget {
  const _Header({
    required this.demo,
    required this.tab,
    required this.showCode,
    required this.onToggleCode,
  });
  final DemoState demo;
  final BrowserTab tab;
  final bool showCode;
  final VoidCallback onToggleCode;

  static IconData _icon(Device device) => switch (device) {
    Device.iphone => Icons.phone_iphone,
    Device.android => Icons.phone_android,
    Device.duo => Icons.devices_fold,
    Device.ipad => Icons.tablet_mac,
    Device.mac => Icons.laptop_mac,
  };

  @override
  Widget build(BuildContext context) {
    final labels = MediaQuery.sizeOf(context).width >= 820;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 16,
      runSpacing: 10,
      children: [
        TextButton.icon(
          onPressed: () => tab.openExternal('https://github.com/tp/fdr'),
          icon: const Icon(Icons.open_in_new, size: 16),
          label: const Text('fdr on GitHub'),
        ),
        SegmentedButton<DemoApp>(
          showSelectedIcon: false,
          segments: [
            for (final app in DemoApp.values)
              ButtonSegment(
                value: app,
                label: Text(app.title),
                icon: Icon(switch (app) {
                  DemoApp.mail => Icons.mail_outline,
                  DemoApp.feed => Icons.photo_library_outlined,
                }),
              ),
          ],
          selected: {demo.app},
          onSelectionChanged: (app) => demo.change(() => demo.app = app.single),
        ),
        FilterChip(
          avatar: const Icon(Icons.code, size: 18),
          label: const Text('Code'),
          tooltip: showCode ? 'Hide the code' : 'Show the code of this app',
          showCheckmark: false,
          shape: const StadiumBorder(),
          selected: showCode,
          onSelected: (_) => onToggleCode(),
        ),
        SegmentedButton<Device>(
          showSelectedIcon: false,
          style: labels
              ? null
              : const ButtonStyle(
                  padding: WidgetStatePropertyAll(
                    EdgeInsets.symmetric(horizontal: 8),
                  ),
                ),
          segments: [
            for (final device in Device.values)
              ButtonSegment(
                value: device,
                icon: Icon(_icon(device)),
                label: labels ? Text(device.label) : null,
                tooltip: labels ? null : device.label,
              ),
          ],
          selected: {demo.device},
          onSelectionChanged: (device) =>
              demo.change(() => demo.device = device.single),
        ),
      ],
    );
  }
}

/// The typed route behind the URL, and how much room it is shown in.
class _Details extends StatelessWidget {
  const _Details({required this.demo, required this.url});
  final DemoState demo;
  final Url url;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final width = demo.screen.width.round();
    String route;
    try {
      route = describe(DemoRoute.fromUrl(url));
    } on NotFound {
      route = 'no route for this URL: the longest part that has one is below';
    }
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 14,
      children: [
        const SizedBox(height: 32),
        Text(
          route,
          key: const Key('route'),
          style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w500),
        ),
        Text(
          '$width px wide',
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
        if (demo.device == Device.ipad)
          TextButton.icon(
            onPressed: () =>
                demo.change(() => demo.ipadPortrait = !demo.ipadPortrait),
            icon: const Icon(Icons.screen_rotation, size: 16),
            label: const Text('Rotate'),
          ),
        if (demo.device == Device.duo) HingeControl(hinge: demo.hinge),
        if (demo.device == Device.mac)
          SizedBox(
            width: 220,
            height: 32,
            child: Slider(
              min: DemoState.minMacWidth,
              max: Device.mac.screen.width,
              value: demo.macWidth,
              label: 'Window width',
              onChanged: (width) => demo.change(() => demo.macWidth = width),
            ),
          ),
      ],
    );
  }
}
