// The test that covers applyRoute and build of a whole app: every route the
// app can link to is opened, and the app has to show it.
import 'package:fdr/fdr.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../routing/example_app.dart';

void main() {
  testWidgets('each route leads to itself through the navigators', (
    tester,
  ) async {
    final router = FdrRouter<AppRoute>(
      root: const AppNavigator(loggedIn: true),
      fromUrl: AppRoute.fromUrl,
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router.config));
    for (final route in const <AppRoute>[
      HomeAt(OrdersAt(OrderList())),
      HomeAt(OrdersAt(OrderItem(42, 3))),
      HomeAt(SettingsAt(SettingsProfile())),
      HomeAt(OrdersAt(OrderDetail(42))),
      HomeAt(SettingsAt(SettingsRoot())),
    ]) {
      router.open(route);
      await tester.pumpAndSettle();
      expect(router.currentUrl, '${route.toUrl()}');
    }
  });
}
