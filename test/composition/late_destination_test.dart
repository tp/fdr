// A deep link whose destination is reached much later, behind a login. No
// navigator stores it: the login pages have no route, so the URL stays, and
// the home navigator starts there once it is built.
import 'dart:async';

import 'package:fdr/fdr.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// --- routes -------------------------------------------------------------------

sealed class AppRoute extends NavRoute {
  const AppRoute();
  static AppRoute fromUrl(Url url) => switch (url.segments) {
    ['welcome'] => const Welcome(),
    _ => HomeAt(OrdersRoute.fromUrl(url)),
  };
  @override
  Url toUrl() => switch (this) {
    Welcome() => const Url(['welcome']),
    HomeAt(:final child) => child.toUrl(),
  };
}

final class const Welcome() extends AppRoute;
final class const HomeAt([
  @override final OrdersRoute child = const OrderList(),
]) extends AppRoute;

sealed class OrdersRoute extends NavRoute {
  const OrdersRoute();
  static OrdersRoute fromUrl(Url url) => switch (url.segments) {
    [] || ['orders'] => const OrderList(),
    ['orders', final int id, ...] => OrderAt(
      id,
      OrderRoute.fromUrl(url.rest(2)),
    ),
    _ => throw NotFound(url),
  };
  @override
  Url toUrl() => switch (this) {
    OrderList() => const Url(['orders']),
    OrderAt(:final id, :final child) => Url(['orders', id]) + child.toUrl(),
  };
}

final class const OrderList() extends OrdersRoute;
final class const OrderAt(
  final int id, [
  @override final OrderRoute child = const OrderOverview(),
]) extends OrdersRoute;

sealed class OrderRoute extends NavRoute {
  const OrderRoute();
  static OrderRoute fromUrl(Url url) => switch (url.segments) {
    [] => const OrderOverview(),
    ['items', final int item] => ItemAt(item),
    _ => throw NotFound(url),
  };
  @override
  Url toUrl() => switch (this) {
    OrderOverview() => const Url([]),
    ItemAt(:final item) => Url(['items', item]),
  };
}

final class const OrderOverview() extends OrderRoute;
final class const ItemAt(final int item) extends OrderRoute;

// --- navigators ---------------------------------------------------------------

/// How the app asks for the login.
enum Gate { page, twoPages, dialog }

final loads = <int, Completer<String>>{};

class Root extends StatefulNavigator<AppRoute> {
  const Root(this.gate);
  final Gate gate;
  @override
  RootState createState() => RootState();
}

class RootState extends StatefulNavigatorState<Root, AppRoute> {
  static late RootState latest;
  bool loggedIn = false;
  bool welcome = false;
  bool code = false;

  @override
  void initState() {
    super.initState();
    latest = this;
  }

  @override
  void applyRoute(AppRoute route) => welcome = route is Welcome;

  void login() => setState(() => loggedIn = true);

  void loginAsGuest() {
    loggedIn = true;
    // the app decides: a guest may only see the list
    if (currentRoute case HomeAt(child: OrderAt())) {
      open(const HomeAt(), history: HistoryAction.replace);
    } else {
      setState(() {});
    }
  }

  void cancel() => setState(() => welcome = true);

  void askForLogin() => setState(() => welcome = false);

  @override
  List<NavEntry<AppRoute>> build() => [
    if (loggedIn)
      const NestedNavigator(at: HomeAt.new, child: Home())
    else if (welcome)
      const NavPage(route: Welcome(), child: Text('welcome'))
    else ...[
      const NavPage(child: Text('login')),
      if (navigator.gate == Gate.twoPages && code)
        NavPage(
          onPop: () => setState(() => code = false),
          child: const Text('code'),
        ),
      if (navigator.gate == Gate.dialog)
        const DialogPage(child: Text('login dialog')),
    ],
  ];
}

class Home extends StatefulNavigator<OrdersRoute> {
  const Home();
  @override
  HomeState createState() => HomeState();
}

class HomeState extends StatefulNavigatorState<Home, OrdersRoute> {
  static late HomeState latest;
  int? selected;

  @override
  void initState() {
    super.initState();
    latest = this;
  }

  @override
  void applyRoute(OrdersRoute route) => selected = switch (route) {
    OrderList() => null,
    OrderAt(:final id) => id,
  };

  void select(int? id) => setState(() => selected = id);

  @override
  List<NavEntry<OrdersRoute>> build() => [
    const NavPage(route: OrderList(), child: Text('list')),
    if (selected case final id?)
      NestedNavigator(
        at: (child) => OrderAt(id, child),
        onPop: () => select(null),
        child: _order(id),
      ),
  ];
}

FutureNavigator<String, OrderRoute> _order(int id) => FutureNavigator(
  key: ValueKey(id),
  load: () => (loads[id] = Completer()).future,
  loading: Text('loading $id'),
  error: (error, retry) => Text('$error'),
  builder: (order, reload) => OrderNavigator(order),
);

class OrderNavigator extends StatefulNavigator<OrderRoute> {
  const OrderNavigator(this.order);
  final String order;
  @override
  OrderNavigatorState createState() => OrderNavigatorState();
}

class OrderNavigatorState
    extends StatefulNavigatorState<OrderNavigator, OrderRoute> {
  int? item;

  @override
  void applyRoute(OrderRoute route) => item = switch (route) {
    OrderOverview() => null,
    ItemAt(:final item) => item,
  };

  @override
  List<NavEntry<OrderRoute>> build() => [
    NavPage(route: const OrderOverview(), child: Text(navigator.order)),
    if (item case final item?)
      NavPage(
        route: ItemAt(item),
        onPop: () => setState(() => this.item = null),
        child: Text('item $item of ${navigator.order}'),
      ),
  ];
}

// --- scenarios ----------------------------------------------------------------

/// What the address bar shows: the delivered URL, then every report.
late String addressBar;

Future<FdrRouter<AppRoute>> start(
  WidgetTester tester,
  String url, [
  Gate gate = Gate.page,
]) async {
  loads.clear();
  addressBar = url;
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.navigation,
    (call) async {
      if (call.method == 'routeInformationUpdated') {
        addressBar = (call.arguments as Map)['uri'] as String;
      }
      return null;
    },
  );
  final router = FdrRouter<AppRoute>(
    root: Root(gate),
    fromUrl: AppRoute.fromUrl,
    initialRouteInformation: RouteInformation(uri: Uri.parse(url)),
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    MaterialApp.router(key: UniqueKey(), routerConfig: router.config),
  );
  await tester.pumpAndSettle();
  return router;
}

Future<void> browserGoesTo(WidgetTester tester, String url) async {
  addressBar = url;
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/navigation',
    const JSONMethodCodec().encodeMethodCall(
      MethodCall('pushRouteInformation', {'location': url, 'state': null}),
    ),
    (_) {},
  );
  await tester.pumpAndSettle();
}

/// The order loads, and the URL never moves.
Future<void> arrives(WidgetTester tester) async {
  await tester.pumpAndSettle();
  expect(find.text('loading 42'), findsOneWidget);
  expect(addressBar, '/orders/42/items/3');
  loads[42]!.complete('order 42');
  await tester.pumpAndSettle();
  expect(find.text('item 3 of order 42'), findsOneWidget);
  expect(addressBar, '/orders/42/items/3');
  // and back walks the stack the link implied
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
  expect(find.text('order 42'), findsOneWidget);
  expect(addressBar, '/orders/42');
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
  expect(find.text('list'), findsOneWidget);
}

const deepLink = '/orders/42/items/3';
RootState get root => RootState.latest;

void main() {
  testWidgets('1 the whole destination opens after a long login', (
    tester,
  ) async {
    await start(tester, deepLink);
    expect(find.text('login'), findsOneWidget);
    for (var minute = 0; minute < 30; minute++) {
      await tester.pump(const Duration(minutes: 1));
      root.setState(() {}); // anything the login page does
    }
    root.login();
    await arrives(tester);
  });

  testWidgets('2 the address bar keeps the URL, and a reload during the login '
      'still arrives', (tester) async {
    await start(tester, deepLink);
    root.setState(() {});
    await tester.pumpAndSettle();
    expect(addressBar, deepLink);
    await start(tester, addressBar);
    expect(find.text('login'), findsOneWidget);
    root.login();
    await arrives(tester);
  });

  testWidgets('3a cancelled: a later login does not open it', (tester) async {
    await start(tester, deepLink);
    root.cancel();
    await tester.pumpAndSettle();
    expect(addressBar, '/welcome');
    root.askForLogin();
    await tester.pumpAndSettle();
    root.login();
    await tester.pumpAndSettle();
    expect(find.text('list'), findsOneWidget);
    expect(loads, isEmpty);
  });

  testWidgets('3b another link replaces it', (tester) async {
    final router = await start(tester, deepLink);
    router.open(const HomeAt(OrderAt(7)));
    await tester.pumpAndSettle();
    expect(find.text('login'), findsOneWidget);
    root.login();
    await tester.pumpAndSettle();
    expect(loads.keys, [7]);
    expect(addressBar, '/orders/7');
  });

  testWidgets('3c browser back drops it', (tester) async {
    await start(tester, '/welcome');
    await browserGoesTo(tester, deepLink);
    expect(find.text('login'), findsOneWidget);
    await browserGoesTo(tester, '/welcome');
    root.askForLogin();
    await tester.pumpAndSettle();
    root.login();
    await tester.pumpAndSettle();
    expect(find.text('list'), findsOneWidget);
    expect(loads, isEmpty);
  });

  testWidgets('4 a user who may not see it: nothing is left pending', (
    tester,
  ) async {
    await start(tester, deepLink);
    root.loginAsGuest();
    await tester.pumpAndSettle();
    expect(find.text('list'), findsOneWidget);
    expect(addressBar, '/orders');
    expect(loads, isEmpty);
    // opened by the state later: at its first page, not at item 3
    HomeState.latest.select(42);
    await tester.pumpAndSettle();
    loads[42]!.complete('order 42');
    await tester.pumpAndSettle();
    expect(find.text('order 42'), findsOneWidget);
    expect(find.text('item 3 of order 42'), findsNothing);
  });

  testWidgets('5 a login of two pages, and one in a dialog', (tester) async {
    await start(tester, deepLink, Gate.twoPages);
    root.setState(() => root.code = true);
    await tester.pumpAndSettle();
    expect(find.text('code'), findsOneWidget);
    expect(addressBar, deepLink);
    root.login();
    await arrives(tester);

    await start(tester, deepLink, Gate.dialog);
    expect(find.text('login dialog'), findsOneWidget);
    expect(addressBar, deepLink);
    root.login();
    await arrives(tester);
  });

  testWidgets('6 a session that ends and starts again', (tester) async {
    await start(tester, '/orders');
    root.login();
    await tester.pumpAndSettle();
    HomeState.latest.open(const OrderAt(42, ItemAt(3)));
    await tester.pumpAndSettle();
    root.setState(() => root.loggedIn = false); // the session expired
    await tester.pumpAndSettle();
    expect(find.text('login'), findsOneWidget);
    expect(addressBar, deepLink);
    root.login();
    await arrives(tester);
  });

  testWidgets('6b back in after the user moved on: where they were', (
    tester,
  ) async {
    await start(tester, '/orders/42/items/3');
    root.login();
    await arrives(tester); // and popped to the list
    loads.clear();
    root.setState(() => root.loggedIn = false);
    await tester.pumpAndSettle();
    root.login();
    await tester.pumpAndSettle();
    expect(find.text('list'), findsOneWidget);
    expect(loads, isEmpty);
  });

  testWidgets('the pending destination is typed state the app can read', (
    tester,
  ) async {
    final router = await start(tester, deepLink);
    expect(
      root.currentRoute,
      isA<HomeAt>().having(
        (r) => r.child,
        'child',
        isA<OrderAt>().having((r) => r.child, 'child', isA<ItemAt>()),
      ),
    );
    expect(router.currentUrl, deepLink);
  });
}
