import 'package:fdr/fdr.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../demo_router.dart';
import '../demo_state.dart';
import '../device.dart';
import 'browser_tab.dart';
import 'device_frame.dart';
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
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                spacing: 12,
                // as wide as the page, whatever the device
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Header(demo: demo, tab: widget.tab),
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
                    _Details(demo: demo, url: url),
                  Expanded(
                    child: DeviceFrame(
                      demo: demo,
                      onSystemBack: widget.onSystemBack,
                      child: widget.app,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What to look at: app and device. Both only change the [DemoState]; the
/// navigators and the URL follow.
class _Header extends StatelessWidget {
  const _Header({required this.demo, required this.tab});
  final DemoState demo;
  final BrowserTab tab;

  static IconData _icon(Device device) => switch (device) {
    Device.iphone => Icons.phone_iphone,
    Device.android => Icons.phone_android,
    Device.ipad => Icons.tablet_mac,
    Device.mac => Icons.laptop_mac,
  };

  @override
  Widget build(BuildContext context) {
    final labels = MediaQuery.sizeOf(context).width >= 760;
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
        SegmentedButton<Device>(
          showSelectedIcon: false,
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
