// Attempts to break the composition through `at` and NavRoute.child.
import 'dart:async';

import 'package:fdr/fdr.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// Parent: /, /ship/..., /bill/..., /o/<id>/..., /q/...?f=, /deep/...,
// /tab?t=a|b (children told apart by the query only)
sealed class P extends NavRoute {
  const P();
  static P fromUrl(Url url) => switch (url.segments) {
    [] => const PHome(),
    ['ship', ...] => ShipAt(C.fromUrl(url.rest(1))),
    ['bill', ...] => BillAt(C.fromUrl(url.rest(1))),
    ['o', final int id, ...] => OAt(id, C.fromUrl(url.rest(2))),
    ['q', ...] => QAt(C.fromUrl(url.rest(1)), f: url['f']),
    ['deep', ...] => DeepAt(MidAt(C.fromUrl(url.rest(1)))),
    ['tab', ...] => TabAt(url['t'] ?? 'a', C.fromUrl(url.rest(1))),
    ['lost', ...] => LostAt(C.fromUrl(url.rest(1))),
    ['mute', ...] => MuteAt(C.fromUrl(url.rest(1))),
    _ => throw NotFound(url),
  };
  @override
  Url toUrl() => switch (this) {
    PHome() => const Url([]),
    ShipAt(:final child) => const Url(['ship']) + child.toUrl(),
    BillAt(:final child) => const Url(['bill']) + child.toUrl(),
    OAt(:final id, :final child) => Url(['o', id]) + child.toUrl(),
    QAt(:final child, :final f) =>
      Url(
            ['q'],
            query: {
              if (f != null) 'f': [f],
            },
          ) +
          child.toUrl(),
    DeepAt(:final child) => const Url(['deep']) + child.toUrl(),
    TabAt(:final t, :final child) =>
      Url(
            ['tab'],
            query: {
              't': [t],
            },
          ) +
          child.toUrl(),
    LostAt(:final route) => const Url(['lost']) + route.toUrl(),
    // forgets to print its child
    MuteAt() => const Url(['mute']),
  };
}

final class const PHome() extends P;
final class const ShipAt([@override final C child = const C0()]) extends P;
final class const BillAt([@override final C child = const C0()]) extends P;
final class const OAt(final int id, [@override final C child = const C0()])
    extends P;
final class const QAt(@override final C child, {final String? f}) extends P;
final class const DeepAt(@override final MidAt child) extends P;
final class const TabAt(final String t, [@override final C child = const C0()])
    extends P;
// does not declare its child as `child`
final class const LostAt(final C route) extends P;
final class const MuteAt([@override final C child = const C0()]) extends P;

final class const MidAt(@override final C child) extends NavRoute {
  @override
  Url toUrl() => child.toUrl();
}

sealed class C extends NavRoute {
  const C();
  static C fromUrl(Url url) => switch (url.segments) {
    [] => const C0(),
    ['x'] => const CX(),
    _ => throw NotFound(url),
  };
  @override
  Url toUrl() => switch (this) {
    C0() => const Url([]),
    CX() => const Url(['x']),
  };
}

final class const C0() extends C;
final class const CX() extends C;

class Child extends StatefulNavigator<C> {
  const Child(this.name, {super.key});
  final String name;
  @override
  ChildState createState() => ChildState();
}

class ChildState extends StatefulNavigatorState<Child, C> {
  static final of = <String, ChildState>{};
  static final log = <String>[];
  bool x = false;

  @override
  void initState() {
    super.initState();
    of[navigator.name] = this;
    log.add('new ${navigator.name}');
  }

  @override
  void applyRoute(C route) {
    log.add('${navigator.name} ${route.runtimeType}');
    x = route is CX;
  }

  @override
  List<NavEntry<C>> build() => [
    NavPage(route: const C0(), child: Text('${navigator.name} 0')),
    if (x)
      NavPage(
        route: const CX(),
        onPop: () => setState(() => x = false),
        child: Text('${navigator.name} x'),
      ),
  ];
}

typedef Build = Iterable<NavEntry<P>> Function(RootState state);

class Root extends StatefulNavigator<P> {
  const Root(this.builder, this.apply);
  final Build builder;
  final void Function(RootState state, P route) apply;
  @override
  RootState createState() => RootState();
}

class RootState extends StatefulNavigatorState<Root, P> {
  static late RootState latest;
  P route = const PHome();
  bool flag = false;
  int n = 0;
  final ids = <int>[];
  @override
  void initState() {
    super.initState();
    latest = this;
  }

  @override
  void applyRoute(P route) => navigator.apply(this, route);
  @override
  Iterable<NavEntry<P>> build() => navigator.builder(this);
}

RootState get root => RootState.latest;
void keep(RootState s, P route) => s.route = route;

Future<FdrRouter<P>> start(
  WidgetTester tester,
  String url,
  Build build, {
  void Function(RootState s, P route) apply = keep,
}) async {
  final router = FdrRouter<P>(
    root: Root(build, apply),
    fromUrl: P.fromUrl,
    initialRouteInformation: RouteInformation(uri: Uri.parse(url)),
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(MaterialApp.router(routerConfig: router.config));
  await tester.pumpAndSettle();
  return router;
}

Future<void> browserGoesTo(WidgetTester tester, String url) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/navigation',
    const JSONMethodCodec().encodeMethodCall(
      MethodCall('pushRouteInformation', {'location': url, 'state': null}),
    ),
    (_) {},
  );
  await tester.pumpAndSettle();
}

const home = NavPage<P>(route: PHome(), child: Text('home'));

void main() {
  setUp(() {
    ChildState.of.clear();
    ChildState.log.clear();
  });

  testWidgets('two children of one route type on the stack at once', (
    tester,
  ) async {
    Iterable<NavEntry<P>> build(RootState s) => [
      home,
      const NestedNavigator(at: ShipAt.new, child: Child('ship')),
      const NestedNavigator(at: BillAt.new, child: Child('bill')),
    ];
    final router = await start(tester, '/bill/x', build);
    expect(ChildState.log, ['new ship', 'new bill', 'bill CX']);
    expect(router.currentUrl, '/bill/x');
    await browserGoesTo(tester, '/ship/x');
    // only the one addressed hears of it, and the one above keeps its page
    expect(ChildState.log.skip(3), ['ship CX']);
    expect(ChildState.of['bill']!.x, isTrue);
    ChildState.of['bill']!.open(const C0());
    await tester.pumpAndSettle();
    expect(router.currentUrl, '/bill');
    expect(ChildState.of['ship']!.x, isTrue);
  });

  testWidgets('several children at the same case, told apart by its id', (
    tester,
  ) async {
    final router = await start(
      tester,
      '/o/1/x',
      (s) => [
        home,
        for (final id in s.ids)
          NestedNavigator(
            at: (child) => OAt(id, child),
            onPop: () => s.setState(() => s.ids.remove(id)),
            child: Child('$id', key: ValueKey(id)),
          ),
      ],
      apply: (s, route) {
        if (route case OAt(:final id) when !s.ids.contains(id)) s.ids.add(id);
      },
    );
    expect(ChildState.log, ['new 1', '1 CX']);
    router.open(const OAt(2, CX()));
    await tester.pumpAndSettle();
    expect(ChildState.log.skip(2), ['new 2', '2 CX']);
    expect(router.currentUrl, '/o/2/x');
    router.open(const OAt(1));
    await tester.pumpAndSettle();
    expect(ChildState.log.skip(4), ['1 C0']);
    expect(ChildState.of['2']!.x, isTrue);
  });

  testWidgets('children told apart by the query only', (tester) async {
    await start(
      tester,
      '/tab/x?t=b',
      (s) => [
        for (final t in ['a', 'b'])
          NestedNavigator(at: (child) => TabAt(t, child), child: Child(t)),
      ],
    );
    expect(ChildState.log, ['new a', 'new b', 'b CX']);
  });

  testWidgets('`at` that drops a query parameter of the parent: the child '
      'still hears of the route', (tester) async {
    final router = await start(
      tester,
      '/q/x?f=1',
      (s) => [
        NestedNavigator(at: (child) => QAt(child), child: const Child('q')),
      ],
    );
    expect(ChildState.log, ['new q', 'q CX']);
    expect(router.currentUrl, '/q/x'); // the parameter visibly goes
    await browserGoesTo(tester, '/q?f=2');
    expect(ChildState.log.last, 'q C0');
  });

  testWidgets('`at` that skips a level', (tester) async {
    final router = await start(
      tester,
      '/deep/x',
      (s) => [
        NestedNavigator(
          at: (C child) => DeepAt(MidAt(child)),
          child: const Child('d'),
        ),
      ],
    );
    expect(ChildState.log, ['new d', 'd CX']);
    expect(router.currentUrl, '/deep/x');
  });

  testWidgets('a store that builds the child an update later', (tester) async {
    await start(
      tester,
      '/',
      (s) => [
        home,
        if (s.route is ShipAt)
          const NestedNavigator(at: ShipAt.new, child: Child('ship')),
      ],
      // a bloc: the event is handled in a microtask
      apply: (s, route) => scheduleMicrotask(
        () => scheduleMicrotask(() => s.setState(() => s.route = route)),
      ),
    );
    await browserGoesTo(tester, '/ship/x');
    expect(ChildState.log, ['new ship', 'ship CX']);
    // and it is not kept for one opened by the state later
    root.setState(() => root.route = const PHome());
    await tester.pumpAndSettle();
    root.setState(() => root.route = const ShipAt());
    await tester.pumpAndSettle();
    expect(ChildState.log.skip(2), ['new ship']);
  });

  testWidgets('a store that builds the child seconds later while a page with '
      'its own URL is shown: the rest of the URL is gone', (tester) async {
    final router = await start(
      tester,
      '/',
      (s) => [
        home,
        if (s.route is ShipAt)
          const NestedNavigator(at: ShipAt.new, child: Child('ship')),
      ],
      apply: (s, route) => Timer(
        const Duration(seconds: 2),
        () => s.setState(() => s.route = route),
      ),
    );
    await browserGoesTo(tester, '/ship/x');
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(ChildState.log, ['new ship']); // starts at its first page
    expect(router.currentUrl, '/ship');
  });

  testWidgets('opened, left and opened again by the state', (tester) async {
    await start(
      tester,
      '/ship/x',
      (s) => [
        home,
        if (s.route is ShipAt)
          const NestedNavigator(at: ShipAt.new, child: Child('ship')),
      ],
    );
    expect(ChildState.log, ['new ship', 'ship CX']);
    root.setState(() => root.route = const PHome());
    await tester.pumpAndSettle();
    root.setState(() => root.route = const ShipAt());
    await tester.pumpAndSettle();
    expect(ChildState.log.skip(2), ['new ship']);
  });

  testWidgets('left and opened again in one frame', (tester) async {
    await start(
      tester,
      '/ship/x',
      (s) => [
        home,
        if (s.route is ShipAt)
          const NestedNavigator(at: ShipAt.new, child: Child('ship')),
      ],
    );
    root
      ..setState(() => root.route = const PHome())
      ..setState(() => root.route = const ShipAt());
    await tester.pumpAndSettle();
    expect(ChildState.log.skip(2), ['new ship']);
  });

  testWidgets('another navigator at the same place (a layout change) stays '
      'at the URL; so does one with a new key', (tester) async {
    final router = await start(
      tester,
      '/ship/x',
      (s) => [
        NestedNavigator(
          at: ShipAt.new,
          child: Child('v${s.n}', key: ValueKey(s.n)),
        ),
      ],
    );
    root.setState(() => root.n++);
    await tester.pumpAndSettle();
    expect(ChildState.log.skip(2), ['new v1', 'v1 CX']);
    expect(router.currentUrl, '/ship/x');
  });

  testWidgets('a child above a page at the same path', (tester) async {
    final router = await start(
      tester,
      '/ship/x',
      (s) => [
        const NavPage(route: ShipAt(), child: Text('below')),
        const NestedNavigator(at: ShipAt.new, child: Child('ship')),
      ],
    );
    expect(ChildState.log, ['new ship', 'ship CX']);
    expect(router.currentUrl, '/ship/x');
  });

  testWidgets('tabs that are built after a login', (tester) async {
    final router = await start(
      tester,
      '/bill/x',
      (s) => [
        if (!s.flag)
          const NavPage(child: Text('login'))
        else
          TabsPage(
            index: s.route is BillAt ? 1 : 0,
            tabs: const [
              NestedNavigator(at: ShipAt.new, child: Child('ship')),
              NestedNavigator(at: BillAt.new, child: Child('bill')),
            ],
            builder: (context, tabs) =>
                IndexedStack(index: s.route is BillAt ? 1 : 0, children: tabs),
          ),
      ],
    );
    expect(find.text('login'), findsOneWidget);
    root.setState(() => root.flag = true);
    await tester.pumpAndSettle();
    expect(ChildState.log, ['new ship', 'new bill', 'bill CX']);
    expect(router.currentUrl, '/bill/x');
  });

  testWidgets('hot reload while it waits, and a build that throws at the end '
      'of the login', (tester) async {
    var broken = false;
    await start(tester, '/ship/x', (s) {
      if (s.flag && broken) throw StateError('broken');
      return [
        if (!s.flag)
          const NavPage(child: Text('login'))
        else
          const NestedNavigator(at: ShipAt.new, child: Child('ship')),
      ];
    });
    unawaited(tester.binding.reassembleApplication());
    await tester.pumpAndSettle();
    broken = true;
    expect(() => root.setState(() => root.flag = true), throwsStateError);
    await tester.pumpAndSettle();
    expect(find.text('login'), findsOneWidget);
    broken = false;
    root.setState(() {});
    await tester.pumpAndSettle();
    expect(ChildState.log, ['new ship', 'ship CX']);
  });

  testWidgets('a URL that exists only in part, behind a login', (tester) async {
    final router = await start(
      tester,
      '/ship/nope',
      (s) => [
        if (!s.flag)
          const NavPage(child: Text('login'))
        else
          const NestedNavigator(at: ShipAt.new, child: Child('ship')),
      ],
    );
    expect(router.currentUrl, '/ship/nope');
    root.setState(() => root.flag = true);
    await tester.pumpAndSettle();
    expect(ChildState.log, ['new ship', 'ship C0']);
    expect(router.currentUrl, '/ship/nope');
  });

  group('mistakes are reported the first time the child shows:', () {
    testWidgets('a route that does not declare its child', (tester) async {
      await start(
        tester,
        '/',
        (s) => [
          home,
          if (s.flag)
            const NestedNavigator(at: LostAt.new, child: Child('lost')),
        ],
      );
      expect(
        () => root.setState(() => root.flag = true),
        throwsA(
          isA<FlutterError>().having(
            (e) => e.message,
            'message',
            contains('returned a LostAt whose `child` is null'),
          ),
        ),
      );
    });

    testWidgets('an `at` that drops the child\'s route', (tester) async {
      await start(
        tester,
        '/',
        (s) => [
          home,
          if (s.flag)
            NestedNavigator(
              at: (C child) => const ShipAt(CX()),
              child: const Child('ship'),
            ),
        ],
      );
      expect(() => root.setState(() => root.flag = true), throwsFlutterError);
    });

    testWidgets('a toUrl that does not print its child', (tester) async {
      await start(
        tester,
        '/',
        (s) => [
          home,
          if (s.flag)
            const NestedNavigator(at: MuteAt.new, child: Child('mute')),
        ],
      );
      root.setState(() => root.flag = true);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull); // /mute is right for its C0
      ChildState.of['mute']!.setState(() => ChildState.of['mute']!.x = true);
      await tester.pumpAndSettle();
      expect(
        '${tester.takeException()}',
        contains('parses to a route without its CX (/x)'),
      );
    });
  });
}
