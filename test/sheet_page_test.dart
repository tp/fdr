// SheetPage in both routes: the pop contract (drag, barrier, Escape, back),
// PopScope, lists, URLs, and apps without material_ui's Theme.
// ignore_for_file: deprecated_member_use

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:fdr/fdr.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' as legacy;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'modal_harness.dart';

/// Drags like a finger that stops before it lifts: no fling.
Future<TestGesture> _dragStart(
  WidgetTester tester,
  Offset from,
  double dy,
) async {
  final gesture = await tester.startGesture(from);
  for (var i = 0; i < 20; i++) {
    await gesture.moveBy(Offset(0, dy / 20));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await tester.pump(const Duration(milliseconds: 200));
  return gesture;
}

Future<void> _drag(WidgetTester tester, [Offset? from]) async {
  final gesture = await _dragStart(
    tester,
    from ?? tester.getCenter(find.byKey(content)),
    420,
  );
  await gesture.up();
  await tester.pumpAndSettle();
}

Widget _list() => ListView(
  key: content,
  children: [
    for (var i = 0; i < 40; i++) SizedBox(height: 50, child: Text('row $i')),
  ],
);

class _AnyCupertino extends LocalizationsDelegate<CupertinoLocalizations> {
  const _AnyCupertino();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<CupertinoLocalizations> load(Locale locale) =>
      SynchronousFuture(const DefaultCupertinoLocalizations());

  @override
  bool shouldReload(_AnyCupertino old) => false;
}

sealed class _Route extends NavRoute {
  const _Route();

  static _Route fromUrl(Url url) => switch (url.segments) {
    [] => const _Home(),
    ['filter'] => const _Filter(),
    _ => throw NotFound(url),
  };

  @override
  Url toUrl() => switch (this) {
    _Home() => const Url([]),
    _Filter() => const Url(['filter']),
  };
}

final class _Home extends _Route {
  const _Home();
}

final class _Filter extends _Route {
  const _Filter();
}

class _FilterNav extends StatefulNavigator<_Route> {
  const _FilterNav();
  @override
  _FilterNavState createState() => _FilterNavState();
}

class _FilterNavState extends StatefulNavigatorState<_FilterNav, _Route> {
  bool filtering = false;

  @override
  void applyRoute(_Route route) => filtering = route is _Filter;

  @override
  List<NavEntry<_Route>> build() => [
    NavPage(
      route: const _Home(),
      child: Align(
        alignment: Alignment.topLeft,
        child: RouteLink(
          route: const _Filter(),
          builder: (context, open) =>
              TextButton(onPressed: open, child: const Text('filter')),
        ),
      ),
    ),
    if (filtering)
      SheetPage(
        route: const _Filter(),
        onPop: () => setState(() => filtering = false),
        child: body(),
      ),
  ];
}

void main() {
  for (final platform in TargetPlatform.values) {
    testWidgets('SheetPage() on ${platform.name}', (tester) async {
      await show(
        tester,
        (_) => [home(), SheetPage(child: body())],
        platform: platform,
      );
      final cupertino = platform == TargetPlatform.iOS;
      expect(routeOf(tester) is CupertinoSheetRoute, cupertino);
      expect(routeOf(tester) is ModalBottomSheetRoute, !cupertino);
    });
  }

  for (final name in ['material', 'cupertino']) {
    final cupertino = name == 'cupertino';
    SheetPage<Never> sheet(ModalNavState state, Widget child) => cupertino
        ? SheetPage.cupertino(onPop: state.onPop, child: child)
        : SheetPage.material(onPop: state.onPop, child: child);

    group('a $name sheet', () {
      Future<void> showSheet(WidgetTester tester, [Widget? child]) => show(
        tester,
        (state) => [home(), if (state.shown) sheet(state, child ?? body())],
      );

      testWidgets('shows the latest build in the same route', (tester) async {
        await show(
          tester,
          (state) => [
            home(),
            sheet(
              state,
              SizedBox(
                key: content,
                height: 300,
                child: Text('count ${state.n}'),
              ),
            ),
          ],
        );
        final route = routeOf(tester);
        final state = ModalNavState.latest;
        state.setState(() => state.n = 1);
        await tester.pumpAndSettle();
        expect(find.text('count 1'), findsOneWidget);
        expect(routeOf(tester), same(route));
      });

      testWidgets('dragged down runs onPop once', (tester) async {
        await showSheet(tester);
        await _drag(tester);
        expect(ModalNavState.latest.pops, 1);
        await expectSettled(tester, closed: true);
      });

      testWidgets('without onPop stays, silently', (tester) async {
        await showSheet(tester);
        final state = ModalNavState.latest;
        state.setState(() => state.canPop = false);
        await tester.pumpAndSettle();
        final before = place(tester);
        final route = routeOf(tester);
        await _drag(tester);
        await tester.fling(find.byKey(content), const Offset(0, 300), 3000);
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(400, 10));
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(place(tester), before);
        expect(routeOf(tester), same(route));
        expect(state.pops, 0);
        await expectSettled(tester);

        final context = tester.element(find.byKey(content));
        expect(() => Navigator.pop(context), throwsFlutterError);
        await tester.pumpAndSettle();
        expect(place(tester), before);
      });

      testWidgets('closes by system back and Navigator.pop', (tester) async {
        await showSheet(tester);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(ModalNavState.latest.pops, 1);
        await expectSettled(tester, closed: true);

        await showSheet(tester);
        Navigator.pop(tester.element(find.byKey(content)));
        await tester.pumpAndSettle();
        expect(ModalNavState.latest.pops, 1);
        await expectSettled(tester, closed: true);
      });

      group('in mid-drag', () {
        testWidgets('loses onPop: comes back', (tester) async {
          await showSheet(tester);
          final before = place(tester);
          final gesture = await _dragStart(
            tester,
            tester.getCenter(find.byKey(content)),
            420,
          );
          final state = ModalNavState.latest;
          state.setState(() => state.canPop = false);
          await tester.pump();
          await gesture.up();
          await tester.pumpAndSettle();
          expect(place(tester), before);
          await expectSettled(tester);
        });

        testWidgets('gains onPop: closes', (tester) async {
          await showSheet(tester);
          final state = ModalNavState.latest;
          state.setState(() => state.canPop = false);
          await tester.pumpAndSettle();
          final gesture = await _dragStart(
            tester,
            tester.getCenter(find.byKey(content)),
            420,
          );
          state.setState(() => state.canPop = true);
          await tester.pump();
          await gesture.up();
          await tester.pumpAndSettle();
          expect(state.pops, 1);
          await expectSettled(tester, closed: true);
        });

        testWidgets('is removed by the state: leaves', (tester) async {
          await showSheet(tester);
          final gesture = await _dragStart(
            tester,
            tester.getCenter(find.byKey(content)),
            200,
          );
          final state = ModalNavState.latest;
          state.setState(() => state.shown = false);
          await tester.pump();
          await gesture.moveBy(const Offset(0, 20));
          await tester.pump();
          await gesture.up();
          await tester.pumpAndSettle();
          expect(state.pops, 0);
          await expectSettled(tester, closed: true);
        });
      });

      testWidgets('asks a PopScope once', (tester) async {
        var told = 0;
        await showSheet(
          tester,
          PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) => told += didPop ? 0 : 1,
            child: body(),
          ),
        );
        final before = place(tester);
        await _drag(tester);
        expect(place(tester), before);
        expect(told, 1);
        expect(ModalNavState.latest.pops, 0);
        await expectSettled(tester);
      });

      testWidgets('may be popped by the PopScope it asks', (tester) async {
        var told = 0;
        await showSheet(
          tester,
          Builder(
            builder: (context) => PopScope(
              canPop: false,
              onPopInvokedWithResult: (didPop, _) {
                if (didPop) return;
                told++;
                Navigator.pop(context);
              },
              child: body(),
            ),
          ),
        );
        await _drag(tester);
        expect(told, 1);
        expect(ModalNavState.latest.pops, 1);
        await expectSettled(tester, closed: true);
      });

      for (final discard in [true, false]) {
        testWidgets('asks "Discard?" with showDialog: $discard', (
          tester,
        ) async {
          await showSheet(
            tester,
            Builder(
              builder: (context) => PopScope(
                canPop: false,
                onPopInvokedWithResult: (didPop, _) async {
                  if (didPop) return;
                  final discard = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      content: const Text('Discard?'),
                      actions: [
                        for (final answer in [true, false])
                          TextButton(
                            onPressed: () => Navigator.pop(context, answer),
                            child: Text('$answer'),
                          ),
                      ],
                    ),
                  );
                  if (discard! && context.mounted) Navigator.pop(context);
                },
                child: body(),
              ),
            ),
          );
          final before = place(tester);
          await _drag(tester);
          expect(find.text('Discard?'), findsOneWidget);
          expect(place(tester), before);
          await tester.tap(find.text('$discard'));
          await tester.pumpAndSettle();
          expect(place(tester), discard ? isNull : before);
          expect(ModalNavState.latest.pops, discard ? 1 : 0);
          await expectSettled(tester, closed: discard);
        });
      }

      testWidgets('closes a local history entry first', (tester) async {
        await showSheet(tester);
        var removed = 0;
        routeOf(tester)
            .addLocalHistoryEntry(LocalHistoryEntry(onRemove: () => removed++));
        final before = place(tester);
        await _drag(tester);
        expect(place(tester), before);
        expect((removed, ModalNavState.latest.pops), (1, 0));
        await _drag(tester);
        expect((removed, ModalNavState.latest.pops), (1, 1));
        await expectSettled(tester, closed: true);
      });

      testWidgets('stays as the only page, with and without onPop', (
        tester,
      ) async {
        for (final canPop in [true, false]) {
          await show(tester, (state) {
            state.canPop = canPop;
            return [sheet(state, body())];
          });
          final before = place(tester);
          await _drag(tester);
          await _drag(tester);
          expect(place(tester), before);
          expect(ModalNavState.latest.pops, 0);
          await expectSettled(tester);
        }
      });

      testWidgets('can be grabbed again while it comes back', (tester) async {
        await showSheet(tester);
        final state = ModalNavState.latest;
        state.setState(() => state.canPop = false);
        await tester.pumpAndSettle();
        final before = place(tester);
        final gesture = await _dragStart(
          tester,
          tester.getCenter(find.byKey(content)),
          300,
        );
        await gesture.up();
        await tester.pump(const Duration(milliseconds: 50));
        await _drag(tester, tester.getTopLeft(find.text('body')));
        expect(place(tester), before);
        await expectSettled(tester);
      });

      testWidgets('is on a surface in every kind of app', (tester) async {
        final apps = <String, Widget Function(Widget)>{
          'material_ui': (home) => MaterialApp(home: home),
          'legacy Material': (home) => legacy.MaterialApp(home: home),
          'WidgetsApp': (home) => WidgetsApp(
            color: const Color(0xff000000),
            builder: (_, _) => home,
          ),
          // English is not a supported locale
          'a German CupertinoApp': (home) => CupertinoApp(
            theme: const CupertinoThemeData(brightness: Brightness.dark),
            locale: const Locale('de'),
            supportedLocales: const [Locale('de')],
            localizationsDelegates: const [_AnyCupertino()],
            home: home,
          ),
        };
        for (final MapEntry(key: name, value: app) in apps.entries) {
          await show(
            tester,
            (state) => [home(), if (state.shown) sheet(state, body())],
            app: app,
          );
          final context = tester.element(find.text('body'));
          // the yellow underline of text without a Material
          expect(
            DefaultTextStyle.of(context).style.decoration,
            isNot(TextDecoration.underline),
            reason: name,
          );
          expect(Material.maybeOf(context), isNotNull, reason: name);
          if (name == 'a German CupertinoApp') {
            expect(Localizations.localeOf(context), const Locale('de'));
          }
          await _drag(tester);
          expect(ModalNavState.latest.pops, 1, reason: name);
          await expectSettled(tester, closed: true);
        }
      });

      testWidgets('keeps a field above the keyboard as documented', (
        tester,
      ) async {
        tester.view
          ..physicalSize = const Size(400, 800)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final forms = <Widget>[
          Builder(
            builder: (context) => Padding(
              padding: MediaQuery.viewInsetsOf(context),
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [TextField(key: content)],
              ),
            ),
          ),
          const Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: TextField(key: content),
            ),
          ),
        ];
        for (final form in forms) {
          tester.view.viewInsets = FakeViewPadding.zero;
          await showSheet(tester, form);
          tester.view.viewInsets = const FakeViewPadding(bottom: 300);
          await tester.pumpAndSettle();
          expect(place(tester)!.bottom, lessThanOrEqualTo(500));
          await expectSettled(tester);
        }
      });

      testWidgets('covers the tab it is in, or the tab bar next to it', (
        tester,
      ) async {
        for (final inTab in [true, false]) {
          List<NavEntry<Never>> pages(ModalNavState state) => [
            home(),
            if (state.shown) sheet(state, body()),
          ];
          await show(
            tester,
            (state) => [
              TabsPage<Never>(
                index: 0,
                tabs: [if (inTab) ModalNav(pages) else home(), home()],
                builder: (context, tabs) => Column(
                  children: [
                    Expanded(child: IndexedStack(index: 0, children: tabs)),
                    const SizedBox(height: 56),
                  ],
                ),
              ),
              if (!inTab && state.shown) sheet(state, body()),
            ],
          );
          final route = tester.getRect(
            find
                .ancestor(
                  of: find.byKey(content),
                  matching: find.bySubtype<Navigator>(),
                )
                .first,
          );
          expect(route.bottom, inTab ? 600 - 56 : 600);
          await _drag(tester);
          expect(ModalNavState.latest.pops, 1);
          expect(place(tester), isNull);
          await expectSettled(tester);
        }
      });

      testWidgets('has a back button only with onPop', (tester) async {
        for (final canPop in [true, false]) {
          await show(tester, (state) {
            state.canPop = canPop;
            return [
              home(),
              sheet(
                state,
                Scaffold(
                  key: content,
                  appBar: AppBar(title: const Text('title')),
                ),
              ),
            ];
          });
          expect(
            find.byWidgetPredicate((w) => w is BackButton || w is CloseButton),
            canPop ? findsOneWidget : findsNothing,
          );
        }
      });
    });
  }

  group('a list in a Cupertino sheet', () {
    Future<void> showList(WidgetTester tester, {Widget? child}) => show(
      tester,
      (state) => [
        home(),
        if (state.shown)
          SheetPage.cupertino(onPop: state.onPop, child: child ?? _list()),
      ],
    );

    testWidgets('drags the sheet down from its top', (tester) async {
      await showList(tester);
      await _drag(tester, const Offset(400, 100));
      expect(ModalNavState.latest.pops, 1);
      await expectSettled(tester, closed: true);
    });

    testWidgets('does not close it without onPop, and still scrolls', (
      tester,
    ) async {
      await showList(tester);
      final state = ModalNavState.latest;
      state.setState(() => state.canPop = false);
      await tester.pumpAndSettle();
      final before = place(tester);
      await _drag(tester, const Offset(400, 100));
      expect(place(tester), before);
      await expectSettled(tester);
      await tester.drag(find.byKey(content), const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(find.text('row 0'), findsNothing);
      expect(place(tester), before);
    });

    testWidgets('asks a PopScope once', (tester) async {
      var told = 0;
      await showList(
        tester,
        child: PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) => told += didPop ? 0 : 1,
          child: _list(),
        ),
      );
      final before = place(tester);
      await _drag(tester, const Offset(400, 100));
      expect((place(tester), told), (before, 1));
      await expectSettled(tester);
    });
  });

  group('a bottom sheet', () {
    testWidgets('is as high as its child, closed by barrier and Escape', (
      tester,
    ) async {
      for (final close in <Future<void> Function()>[
        () => tester.tapAt(const Offset(400, 100)),
        () => tester.sendKeyEvent(LogicalKeyboardKey.escape),
      ]) {
        await show(
          tester,
          (state) => [
            home(),
            if (state.shown)
              SheetPage.material(onPop: state.onPop, child: body(200)),
          ],
        );
        expect(place(tester)!.top, 400);
        await close();
        await tester.pumpAndSettle();
        expect(ModalNavState.latest.pops, 1);
        await expectSettled(tester, closed: true);
      }
    });

    testWidgets('has the barrier of showModalBottomSheet', (tester) async {
      ModalBarrier barrier() =>
          tester.widget<ModalBarrier>(find.byType(ModalBarrier).last);

      await show(
        tester,
        (state) => [
          home(),
          SheetPage.material(onPop: state.onPop, child: body()),
        ],
      );
      final ours = (
        barrier().color!.toARGB32(),
        barrier().semanticsLabel,
        barrier().semanticsOnTapHint,
      );
      await show(tester, (_) => [home()]);
      showModalBottomSheet<void>(
        context: tester.element(find.text('home')),
        builder: (_) => body(),
      ).ignore();
      await tester.pumpAndSettle();
      expect(ours, (
        barrier().color!.toARGB32(),
        barrier().semanticsLabel,
        barrier().semanticsOnTapHint,
      ));
    });
  });

  testWidgets('a sheet with a route has a URL', (tester) async {
    final router = FdrRouter(
      root: const _FilterNav(),
      fromUrl: _Route.fromUrl,
      browserHistory: const NoBrowserHistory(),
      initialRouteInformation: RouteInformation(uri: Uri.parse('/filter')),
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router.config));
    await tester.pumpAndSettle();
    // a cold deep link
    expect(place(tester), isNotNull);
    expect(router.currentUrl, '/filter');

    await _drag(tester);
    expect(place(tester), isNull);
    expect(router.currentUrl, '/');

    await tester.tap(find.text('filter'));
    await tester.pumpAndSettle();
    expect(place(tester), isNotNull);
    expect(router.currentUrl, '/filter');
    await expectSettled(tester);
  });

  testWidgets('the action sheet of the CustomPage docs', (tester) async {
    await show(
      tester,
      (state) => [
        home(),
        if (state.shown)
          CustomPage<Never>(
            onPop: state.onPop,
            builder: (key, canPop, child) =>
                _ActionSheetPage(key: key, canPop: canPop, child: child),
            child: const CupertinoActionSheet(key: content, title: Text('t')),
          ),
      ],
    );
    final state = ModalNavState.latest;
    state.setState(() => state.canPop = false);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(400, 100));
    await tester.pumpAndSettle();
    expect(place(tester), isNotNull);
    state.setState(() => state.canPop = true);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(400, 100));
    await tester.pumpAndSettle();
    expect(state.pops, 1);
    await expectSettled(tester, closed: true);
  });
}

class _ActionSheetPage extends Page<Object?> {
  const _ActionSheetPage({super.key, super.canPop, required this.child});
  final Widget child;

  @override
  Route<Object?> createRoute(BuildContext context) => CupertinoModalPopupRoute(
    settings: this,
    builder: (context) =>
        (ModalRoute.settingsOf(context)! as _ActionSheetPage).child,
  );
}
