import 'package:fdr_demo/mail/mail_pages.dart';
import 'package:fdr_demo/site/swipe_hint.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'site_tester.dart';

Future<TestGesture> mouse(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: Offset.zero);
  addTearDown(mouse.removePointer);
  return mouse;
}

/// The cursor, if the edge is highlighted for it.
MouseCursor? hint(WidgetTester tester) {
  final cursor = RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(
    1,
  );
  final edge = find.byKey(const Key('swipe-hint'));
  final shown =
      edge.evaluate().isNotEmpty &&
      tester.widget<AnimatedOpacity>(edge).opacity == 1;
  expect(shown, cursor == SystemMouseCursors.grab);
  return shown || cursor == SystemMouseCursors.grabbing ? cursor : null;
}

void main() {
  for (final (url, hinge, swipes) in [
    ('/mail/inbox/2?device=iphone', 0.0, true),
    ('/mail/inbox?device=iphone', 0.0, true),
    ('/mail?device=iphone', 0.0, false),
    ('/feed/posts/1?device=iphone', 0.0, true),
    ('/feed?device=iphone', 0.0, false),
    ('/mail/inbox/2?device=duo', 0.0, true),
    ('/mail/inbox/2?device=duo', 1.0, true),
    ('/mail?device=duo', 1.0, false),
    ('/mail/inbox/2?device=ipad', 0.0, true),
    ('/mail?device=ipad', 0.0, false),
    ('/mail/inbox/2?device=android', 0.0, false),
    ('/mail/inbox/2?device=mac', 0.0, false),
  ]) {
    testWidgets('$url, open $hinge: ${swipes ? 'a' : 'no'} hint', (
      tester,
    ) async {
      final site = await SiteTester.open(tester, url);
      site.demo.hinge.value = hinge;
      await tester.pumpAndSettle();
      final screen = tester.getRect(find.byKey(const ValueKey('screen')));
      final pointer = await mouse(tester);
      await pointer.moveTo(screen.center);
      await tester.pumpAndSettle();
      expect(hint(tester), isNull);
      await pointer.moveTo(screen.centerLeft + const Offset(4, 0));
      await tester.pumpAndSettle();
      expect(hint(tester), swipes ? SystemMouseCursors.grab : null);

      // Outside of a browser, fdr takes an iOS route for the pages that were
      // created on the Mac, where the site starts: they can be swiped.
      if (url.contains('android')) return;
      // the hint is right: this is what a drag does
      await pointer.down(screen.centerLeft + const Offset(4, 0));
      for (var i = 0; i < 10; i++) {
        await pointer.moveBy(Offset(screen.width * 0.07, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      if (swipes) expect(hint(tester), SystemMouseCursors.grabbing);
      await pointer.up();
      await tester.pumpAndSettle();
      expect(site.tab.index, swipes ? isNot(0) : 0, reason: site.url);
      expect(hint(tester), isNull);
    });
  }

  testWidgets('a dialog covers the edge, and a click there reaches the app', (
    tester,
  ) async {
    final site = await SiteTester.open(tester, '/mail/inbox?device=iphone');
    final edge = tester.getTopLeft(find.byKey(const ValueKey('screen'))).dx + 6;
    final pointer = await mouse(tester);
    final at = Offset(edge, tester.getCenter(find.text('Jonas Okafor')).dy);
    await pointer.moveTo(at);
    await tester.pumpAndSettle();
    expect(hint(tester), SystemMouseCursors.grab);
    await pointer.down(at);
    await pointer.up();
    await tester.pumpAndSettle();
    expect(site.url, '/mail/inbox/2?device=iphone');

    // the mouse has not moved
    expect(hint(tester), SystemMouseCursors.grab);
    tester.widget<MessagePage>(find.byType(MessagePage)).onTrash();
    await tester.pumpAndSettle();
    expect(hint(tester), isNull);
  });

  testWidgets('no hint on a page that cannot be closed', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.iOS),
        navigatorKey: navigator,
        builder: (context, app) => SwipeHint(enabled: true, child: app!),
        home: const Scaffold(),
      ),
    );
    final pointer = await mouse(tester);
    await pointer.moveTo(const Offset(5, 300));
    for (final canPop in [true, false]) {
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => PopScope(canPop: canPop, child: const Scaffold()),
        ),
      );
      await tester.pumpAndSettle();
      expect(hint(tester), canPop ? SystemMouseCursors.grab : null);
    }
  });
}
