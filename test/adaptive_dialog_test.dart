// DialogPage(): the route follows the platform like AlertDialog.adaptive.
// What both routes share with 0.2.0 is in regressions/dialog_update_test.dart.
// ignore_for_file: deprecated_member_use

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:fdr/fdr.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' as legacy;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'modal_harness.dart';

const _box = SizedBox(key: content, width: 100, height: 100);

class _GermanCupertino extends LocalizationsDelegate<CupertinoLocalizations> {
  const _GermanCupertino();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<CupertinoLocalizations> load(Locale locale) =>
      SynchronousFuture(const _GermanCupertinoLocalizations());

  @override
  bool shouldReload(_GermanCupertino old) => false;
}

class _GermanCupertinoLocalizations extends DefaultCupertinoLocalizations {
  const _GermanCupertinoLocalizations();

  @override
  String get modalBarrierDismissLabel => 'Schließen';
}

void main() {
  for (final platform in TargetPlatform.values) {
    testWidgets('route and AlertDialog.adaptive agree on ${platform.name}', (
      tester,
    ) async {
      await show(
        tester,
        (_) => [
          home(),
          const DialogPage(
            child: AlertDialog.adaptive(content: Text('hi', key: content)),
          ),
        ],
        platform: platform,
      );
      final cupertino = switch (platform) {
        TargetPlatform.iOS || TargetPlatform.macOS => true,
        _ => false,
      };
      expect(routeOf(tester) is CupertinoDialogRoute, cupertino);
      expect(routeOf(tester) is DialogRoute, !cupertino);
      expect(
        find.byType(CupertinoAlertDialog),
        cupertino ? findsOneWidget : findsNothing,
      );
    });

    testWidgets('the named constructors choose on ${platform.name}', (
      tester,
    ) async {
      await show(
        tester,
        (_) => [home(), const DialogPage.material(child: _box)],
        platform: platform,
      );
      expect(routeOf(tester), isA<DialogRoute<Object?>>());
      await show(
        tester,
        (_) => [home(), const DialogPage.cupertino(child: _box)],
        platform: platform,
      );
      expect(routeOf(tester), isA<CupertinoDialogRoute<Object?>>());
    });
  }

  const dialogs = {
    'material': DialogPage.material,
    'cupertino': DialogPage.cupertino,
  };
  for (final MapEntry(key: name, value: dialog) in dialogs.entries) {
    group('a $name dialog', () {
      Future<void> escape(WidgetTester tester) =>
          tester.sendKeyEvent(LogicalKeyboardKey.escape);
      final ways = <String, Future<void> Function(WidgetTester tester)>{
        'the barrier': (tester) => tester.tapAt(const Offset(700, 500)),
        'Escape': escape,
        'back': (tester) => tester.binding.handlePopRoute(),
      };

      for (final MapEntry(key: way, value: close) in ways.entries) {
        testWidgets('closes by $way with onPop only', (tester) async {
          await show(tester, (state) {
            return [
              home(),
              if (state.shown) dialog(onPop: state.onPop, child: _box),
            ];
          });
          final state = ModalNavState.latest;
          state.setState(() => state.canPop = false);
          await tester.pumpAndSettle();
          final route = routeOf(tester);
          await close(tester);
          await tester.pumpAndSettle();
          expect(routeOf(tester), same(route));
          await expectSettled(tester);

          state.setState(() => state.canPop = true);
          await tester.pumpAndSettle();
          await close(tester);
          await tester.pumpAndSettle();
          expect(state.pops, 1);
          await expectSettled(tester, closed: true);
        });
      }

      testWidgets('throws at Navigator.pop without onPop', (tester) async {
        await show(tester, (_) => [home(), dialog(child: _box)]);
        final context = tester.element(find.byKey(content));
        expect(() => Navigator.pop(context), throwsFlutterError);
        await tester.pumpAndSettle();
        expect(place(tester), isNotNull);
      });

      testWidgets('stays in the safe area', (tester) async {
        tester.view.padding = FakeViewPadding(
          top: 50 * tester.view.devicePixelRatio,
        );
        addTearDown(tester.view.reset);
        await show(
          tester,
          (_) => [home(), dialog(child: const SizedBox.expand(key: content))],
        );
        expect(place(tester), const Rect.fromLTRB(0, 50, 800, 600));
      });

      testWidgets('works without the app of its library', (tester) async {
        final apps = <Widget Function(Widget)>[
          (home) => legacy.MaterialApp(home: home),
          (home) => CupertinoApp(home: home),
          (home) => WidgetsApp(
            color: const Color(0xff000000),
            builder: (_, _) => home,
          ),
        ];
        for (final app in apps) {
          await show(tester, (_) => [home(), dialog(child: _box)], app: app);
          expect(place(tester), isNotNull);
          await expectSettled(tester);
        }
      });
    });
  }

  testWidgets('the barrier of a Cupertino dialog is labelled in the locale', (
    tester,
  ) async {
    Future<String?> label(
      List<LocalizationsDelegate<Object?>> delegates,
    ) async {
      await show(
        tester,
        (_) => [home(), const DialogPage.cupertino(child: _box)],
        app: (home) => WidgetsApp(
          color: const Color(0xff000000),
          localizationsDelegates: delegates,
          builder: (_, _) => home,
        ),
      );
      return routeOf(tester).barrierLabel;
    }

    expect(await label(const [_GermanCupertino()]), 'Schließen');
    expect(await label(const []), 'Dismiss');
  });

  testWidgets('the barrier of a Cupertino dialog follows a dark switch', (
    tester,
  ) async {
    Future<void> pump(Brightness brightness) async {
      await tester.pumpWidget(
        MaterialApp(
          themeAnimationDuration: Duration.zero,
          theme: ThemeData(brightness: brightness),
          home: DeclarativeNavigator(
            navigator: ModalNav(
              (_) => [home(), const DialogPage.cupertino(child: _box)],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    int barrier() => tester
        .widget<ModalBarrier>(find.byType(ModalBarrier).last)
        .color!
        .toARGB32();

    await pump(Brightness.light);
    final route = routeOf(tester);
    expect(barrier(), 0x33000000);
    await pump(Brightness.dark);
    expect(routeOf(tester), same(route));
    expect(barrier(), 0x7a000000);
  });

  testWidgets('another variant is another page', (tester) async {
    await show(
      tester,
      (state) => [
        home(),
        state.flag
            ? const DialogPage.material(child: _box)
            : const DialogPage.cupertino(child: _box),
      ],
    );
    expect(routeOf(tester), isA<CupertinoDialogRoute<Object?>>());
    final state = ModalNavState.latest;
    state.setState(() => state.flag = true);
    await tester.pumpAndSettle();
    expect(routeOf(tester), isA<DialogRoute<Object?>>());
    await expectSettled(tester);
  });

  testWidgets('a legacy app that forces a platform needs a named constructor', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    Widget app(Widget home) => legacy.MaterialApp(
      theme: legacy.ThemeData(platform: TargetPlatform.android),
      home: home,
    );
    await show(
      tester,
      (_) => [home(), const DialogPage(child: _box)],
      app: app,
    );
    expect(routeOf(tester), isA<CupertinoDialogRoute<Object?>>());
    await show(
      tester,
      (_) => [home(), const DialogPage.material(child: _box)],
      app: app,
    );
    expect(routeOf(tester), isA<DialogRoute<Object?>>());
    debugDefaultTargetPlatformOverride = null;
  });
}
