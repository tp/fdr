import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:fdr_demo/feed/feed_pages.dart';
import 'package:fdr_demo/mail/mail_pages.dart';
import 'package:fdr_demo/site/fold.dart';
import 'package:flutter_test/flutter_test.dart';

import 'site_tester.dart';

final list = find.byType(MessagesPage);
final message = find.byType(MessagePage);
final columns = find.byType(MailColumns);
final back = find.byType(CupertinoNavigationBarBackButton);

const duo = '?device=duo';

extension on SiteTester {
  Future<void> fold(double hinge) async {
    demo.hinge.value = hinge;
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  /// Where the hinge puts what is on the left half: nearer to the axis, and
  /// away from the middle, because it comes towards the viewer.
  Offset seen(Finder finder) {
    final fold = find.byElementPredicate((e) => e.renderObject is RenderFold);
    final child = tester.renderObject<RenderFold>(fold.first).child!;
    final frame = tester.getRect(find.byType(Fold));
    final scale = frame.height / child.size.height;
    final axis = Offset(
      frame.right - child.size.width * scale / 2,
      frame.center.dy,
    );
    final flat = tester.getCenter(finder) - axis;
    if (demo.isClosed || flat.dx > 0) return flat + axis;
    final angle = math.pi * (1 - demo.hinge.value);
    final near = flat.dx / scale * math.sin(angle) * 0.00025;
    return axis + flat.scale(math.cos(angle), 1) / (1 + near);
  }

  /// Folding is no navigation: neither the URL nor the history may change.
  Future<void> foldWithoutTrace(double hinge) async {
    final entries = [...tab.entries];
    final index = tab.index;
    await fold(hinge);
    expect(tab.entries, entries);
    expect(tab.index, index);
  }
}

void main() {
  testWidgets('an open message is on top of the list when closed, and next to '
      'it when open', (tester) async {
    final site = await SiteTester.open(tester, '/mail$duo');
    await site.tap(find.text('Inbox'));
    await site.tap(find.text('Jonas Okafor'));
    expect(site.url, '/mail/inbox/2$duo');

    for (var i = 0; i < 2; i++) {
      await site.foldWithoutTrace(1);
      expect(site.demo.panes, 2);
      expect(list, findsOneWidget);
      expect(message, findsOneWidget);
      await site.foldWithoutTrace(0);
      expect(site.demo.panes, 1);
      expect(list, findsNothing);
      expect(message, findsOneWidget);
    }

    await site.tap(back);
    expect(list, findsOneWidget);
    expect(site.url, '/mail/inbox$duo');
    await site.browserForward();
    expect(message, findsOneWidget);
  });

  testWidgets('what is opened on one screen is there on the other', (
    tester,
  ) async {
    final site = await SiteTester.open(tester, '/mail/inbox$duo');
    await site.foldWithoutTrace(1);
    expect(find.text('No message selected'), findsOneWidget);
    await site.tap(find.text('Jonas Okafor'));
    expect(site.url, '/mail/inbox/2$duo');
    await site.foldWithoutTrace(0);
    expect(list, findsNothing);
    expect(message, findsOneWidget);
  });

  testWidgets('filter, dialog and dark mode survive a fold', (tester) async {
    final site = await SiteTester.open(
      tester,
      '/mail/inbox/3?device=duo&show=unread',
    );
    site.demo.change(() => site.demo.dark = true);
    await tester.pumpAndSettle();
    final url = site.url;
    expect(url, contains('show=unread'));
    tester.widget<MessagePage>(message).onTrash();
    await tester.pumpAndSettle();

    for (final hinge in [1.0, 0.5, 0.0]) {
      await site.foldWithoutTrace(hinge);
      expect(find.byType(ConfirmTrashDialog), findsOneWidget);
      expect(site.demo.dark, isTrue);
    }
    await site.tap(find.text('Cancel'));
    await site.fold(1);
    expect(tester.widget<MessagesPage>(list).unreadOnly, isTrue);
    expect(site.url, url);
  });

  testWidgets('the tab of the feed and its page survive a fold', (
    tester,
  ) async {
    final site = await SiteTester.open(tester, '/feed/profile$duo');
    await site.tap(find.byIcon(CupertinoIcons.gear));
    for (final hinge in [1.0, 0.0]) {
      await site.foldWithoutTrace(hinge);
      expect(find.byType(SettingsPage), findsOneWidget);
      // in one line, also next to the status bar's column
      expect(tester.getSize(find.text('Profile').last).height, lessThan(30));
      expect(site.url, '/feed/profile/settings$duo');
    }
    await site.tap(find.text('Feed').last);
    expect(find.byType(TimelinePage), findsOneWidget);
  });

  for (final (from, to) in [(0.0, 1.0), (1.0, 0.0), (0.7, 0.0)]) {
    testWidgets('folding from $from to $to while a message opens', (
      tester,
    ) async {
      final site = await SiteTester.open(tester, '/mail/inbox$duo');
      await site.fold(from);
      await tester.tapAt(site.seen(find.text('Jonas Okafor')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      await site.fold(to);
      expect(site.url, '/mail/inbox/2$duo');
      expect(site.tab.entries, hasLength(2));
      expect(list, to == 0 ? findsNothing : findsOneWidget);
      expect(message, findsOneWidget);
    });

    testWidgets('folding from $from to $to while the list is dragged', (
      tester,
    ) async {
      final site = await SiteTester.open(tester, '/mail/inbox$duo');
      await site.fold(from);
      final finger = await tester.startGesture(site.seen(list));
      await finger.moveBy(const Offset(0, -60));
      await tester.pump();
      site.demo.hinge.value = to;
      await tester.pump(const Duration(milliseconds: 50));
      await finger.moveBy(const Offset(0, -60));
      await tester.pump(const Duration(milliseconds: 50));
      await finger.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(site.tab.urls, ['/mail/inbox$duo']);
      // and it still works
      await site.tap(find.text('Jonas Okafor').hitTestable());
      expect(message, findsOneWidget);
    });
  }

  for (final part in [0.2, 0.8]) {
    testWidgets('opening during a swipe back, at $part of it', (tester) async {
      final site = await SiteTester.open(tester, '/mail/inbox/2$duo');
      final entries = [...site.tab.entries];
      final screen = tester.getRect(message);
      final finger = await tester.startGesture(
        screen.centerLeft + const Offset(5, 0),
      );
      for (var i = 0; i < 10; i++) {
        await finger.moveBy(Offset(screen.width * part / 10, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      site.demo.hinge.value = 1;
      await tester.pump(const Duration(milliseconds: 50));
      await finger.moveBy(const Offset(20, 0));
      await tester.pump(const Duration(milliseconds: 50));
      await finger.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // the page the finger held is gone, and with it the swipe
      expect(site.tab.entries, entries);
      expect(list, findsOneWidget);
      expect(message, findsOneWidget);

      await site.fold(0);
      await site.tap(back);
      expect(site.url, '/mail/inbox$duo');
    });
  }

  testWidgets('half open, both halves take taps where they are seen', (
    tester,
  ) async {
    final site = await SiteTester.open(tester, '/mail/inbox$duo');
    await site.fold(0.75);
    await tester.tapAt(site.seen(find.text('Garden Club')));
    await tester.pumpAndSettle();
    expect(site.url, '/mail/inbox/4$duo');
    expect(
      find.descendant(of: message, matching: find.text('Garden Club')),
      findsOneWidget,
    );

    await site.tap(find.byIcon(CupertinoIcons.trash));
    expect(find.byType(ConfirmTrashDialog), findsOneWidget);
  });

  testWidgets('the button moves the hinge, at once with reduced motion', (
    tester,
  ) async {
    final site = await SiteTester.open(tester, '/mail/inbox$duo');
    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 550));
    expect(site.demo.hinge.value, inExclusiveRange(0.1, 0.9));
    await tester.pumpAndSettle();
    expect(site.demo.hinge.value, 1);

    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pump();
    await tester.tap(find.text('Close'));
    await tester.pump();
    expect(site.demo.hinge.value, 0);
    await tester.pumpAndSettle();
    expect(site.tab.urls, ['/mail/inbox$duo']);
  });
}
