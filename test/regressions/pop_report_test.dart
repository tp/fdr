import 'dart:async';

import 'package:fdr/fdr.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// An onPop that did not remove its page is reported, also in release builds.
// State above the navigator tree rebuilds it only in the next frame, and a
// correct onPop on such state used to be reported as well. What Flutter
// reports of the other imperative removals is pinned at the end (doc
// sections 11 and 14).

class Pages extends StatelessNavigator<Never> {
  const Pages(this.pages);
  final List<NavEntry<Never>> pages;
  @override
  List<NavEntry<Never>> build() => pages;
}

class Local extends StatefulNavigator<Never> {
  const Local(this.pages);
  final List<NavEntry<Never>> Function(LocalState state) pages;
  @override
  StatefulNavigatorState<Local, Never> createState() => LocalState();
}

class LocalState extends StatefulNavigatorState<Local, Never> {
  bool shown = true;
  void close() => setState(() => shown = false);
  @override
  List<NavEntry<Never>> build() => navigator.pages(this);
}

Widget screen(String label) => Scaffold(appBar: AppBar(), body: Text(label));

// keyed: pages of one kind are told apart by their order otherwise
NavEntry<Never> page(String label, {VoidCallback? onPop}) =>
    NavPage(key: ValueKey(label), onPop: onPop, child: screen(label));

NavigatorState navigatorOf(WidgetTester tester, String label) =>
    Navigator.of(tester.element(find.text(label, skipOffstage: false)));

Route<Object?> routeOf(WidgetTester tester, String label) =>
    ModalRoute.of(tester.element(find.text(label, skipOffstage: false)))!;

final stillBuilt = isA<FlutterError>().having(
  (e) => e.message,
  'message',
  contains('ran but the state still builds the page'),
);

Future<void> tapBack(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(
      of: find
          .ancestor(of: find.text(label), matching: find.byType(Scaffold))
          .first,
      matching: find.byType(BackButton),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('state above the DeclarativeNavigator', () {
    late ValueNotifier<bool> open;
    setUp(() => open = ValueNotifier(true));
    tearDown(() => open.dispose());

    Widget app(VoidCallback onPop) => MaterialApp(
      home: ValueListenableBuilder(
        valueListenable: open,
        builder: (context, isOpen, _) => DeclarativeNavigator(
          navigator: Pages([
            page('list'),
            if (isOpen) page('detail', onPop: onPop),
          ]),
        ),
      ),
    );

    testWidgets('a correct onPop is not reported', (tester) async {
      await tester.pumpWidget(app(() => open.value = false));
      await tapBack(tester, 'detail');
      expect(find.text('list'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a state that follows in a microtask is not reported', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(() => scheduleMicrotask(() => open.value = false)),
      );
      await tapBack(tester, 'detail');
      expect(tester.takeException(), isNull);
    });

    testWidgets('an onPop that changes nothing is reported once', (
      tester,
    ) async {
      await tester.pumpWidget(app(() {}));
      await tapBack(tester, 'detail');
      expect(tester.takeException(), stillBuilt);
    });

    testWidgets('removing the whole DeclarativeNavigator is not reported', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ValueListenableBuilder(
            valueListenable: open,
            builder: (context, isOpen, _) => isOpen
                ? DeclarativeNavigator(
                    navigator: Pages([
                      page('list'),
                      page('detail', onPop: () => open.value = false),
                    ]),
                  )
                : const Text('closed'),
          ),
        ),
      );
      await tapBack(tester, 'detail');
      expect(find.text('closed'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('a misuse is reported without a frame from the app', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: DeclarativeNavigator(
          navigator: Pages([
            page('list'),
            CustomPage(
              onPop: () {},
              // no transition, so nothing keeps the frames coming
              builder: (key, canPop, child) =>
                  _InstantPage(key: key, canPop: canPop, child: child),
              child: screen('detail'),
            ),
          ]),
        ),
      ),
    );
    navigatorOf(tester, 'detail').pop();
    // without a duration no timer runs, so these are the frames of the pop
    while (tester.binding.hasScheduledFrame) {
      await tester.pump();
    }
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    expect(tester.takeException(), stillBuilt);
  });

  group('an onPop that closes the page its navigator is in', () {
    testWidgets('of an embedded DeclarativeNavigator', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: DeclarativeNavigator(
            navigator: Local(
              (state) => [
                page('home'),
                if (state.shown)
                  NavPage(
                    child: DeclarativeNavigator(
                      navigator: Pages([
                        page('step 1'),
                        page('step 2', onPop: state.close),
                      ]),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      await tapBack(tester, 'step 2');
      expect(find.text('home'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('of a tab', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: DeclarativeNavigator(
            navigator: Local(
              (state) => [
                page('home'),
                if (state.shown)
                  TabsPage(
                    index: 0,
                    tabs: [
                      Pages([page('tab'), page('tab top', onPop: state.close)]),
                    ],
                    builder: (context, tabs) => tabs.single,
                  ),
              ],
            ),
          ),
        ),
      );
      await tapBack(tester, 'tab top');
      expect(find.text('home'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('an onPop that closes a flow two navigators up', (tester) async {
    TabsPage<Never> tabs(StatelessNavigator<Never> tab) =>
        TabsPage(index: 0, tabs: [tab], builder: (_, tabs) => tabs.single);
    await tester.pumpWidget(
      MaterialApp(
        home: DeclarativeNavigator(
          navigator: Local(
            (state) => [
              page('home'),
              if (state.shown)
                tabs(
                  Pages([
                    tabs(
                      Pages([page('tab'), page('deep', onPop: state.close)]),
                    ),
                  ]),
                ),
            ],
          ),
        ),
      ),
    );
    await tapBack(tester, 'deep');
    expect(find.text('home'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('imperative removals besides a pop', () {
    late int pops;

    Future<NavigatorState> show(WidgetTester tester) async {
      pops = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: DeclarativeNavigator(
            navigator: Local(
              (state) => [
                page('home'),
                if (state.shown)
                  page(
                    'middle',
                    onPop: () {
                      pops++;
                      state.close();
                    },
                  ),
                page('top', onPop: () {}),
              ],
            ),
          ),
        ),
      );
      return navigatorOf(tester, 'top');
    }

    Route<void> other() => PageRouteBuilder<void>(
      pageBuilder: (context, _, _) => const Text('other'),
    );

    testWidgets('replace runs onPop', (tester) async {
      final navigator = await show(tester);
      navigator.replace(oldRoute: routeOf(tester, 'middle'), newRoute: other());
      await tester.pumpAndSettle();
      expect(pops, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('replaceRouteBelow runs onPop', (tester) async {
      final navigator = await show(tester);
      navigator.replaceRouteBelow(
        anchorRoute: routeOf(tester, 'top'),
        newRoute: other(),
      );
      await tester.pumpAndSettle();
      expect(pops, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('removeRoute does not run onPop', (tester) async {
      final navigator = await show(tester);
      navigator.removeRoute(routeOf(tester, 'middle'));
      await tester.pumpAndSettle();
      expect(pops, 0);
      expect(find.text('middle', skipOffstage: false), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('removeRouteBelow does not run onPop', (tester) async {
      final navigator = await show(tester);
      navigator.removeRouteBelow(routeOf(tester, 'top'));
      await tester.pumpAndSettle();
      expect(pops, 0);
      expect(find.text('middle', skipOffstage: false), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}

class _InstantPage extends Page<void> {
  const _InstantPage({super.key, super.canPop, required this.child});
  final Widget child;
  @override
  Route<void> createRoute(BuildContext context) => PageRouteBuilder<void>(
    settings: this,
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    pageBuilder: (context, _, _) => child,
  );
}
