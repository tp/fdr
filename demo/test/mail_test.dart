import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:fdr_demo/device.dart';
import 'package:fdr_demo/mail/mail_pages.dart';
import 'package:fdr_demo/not_found_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'site_tester.dart';

final mailboxes = find.byType(MailboxesPage);
final messages = find.byType(MessagesPage);
final message = find.byType(MessagePage);

/// The message whose text is on screen, not only its line in the list.
Finder body(String text) =>
    find.descendant(of: message, matching: find.textContaining(text));

void main() {
  for (final (device, panes) in [
    (Device.iphone, 1),
    (Device.android, 1),
    (Device.ipad, 2),
    (Device.mac, 3),
  ]) {
    testWidgets('/mail/inbox/3 on ${device.label}: $panes panes', (
      tester,
    ) async {
      final url = '/mail/inbox/3?device=${device.name}';
      final site = await SiteTester.open(tester, url);
      expect(site.url, url);
      expect(body('Nothing special happens here'), findsOneWidget);
      // finders skip pages that are covered by the one on top
      expect(messages, panes >= 2 ? findsOneWidget : findsNothing);
      expect(mailboxes, panes >= 3 ? findsOneWidget : findsNothing);
      expect(site.demo.panes, panes);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('switching the device keeps the message, and is one step in the '
      'browser history', (tester) async {
    final site = await SiteTester.open(tester, '/mail/inbox/3?device=mac');
    for (final device in [Device.ipad, Device.iphone, Device.android]) {
      await site.choose(device);
      expect(site.url, '/mail/inbox/3?device=${device.name}');
      expect(body('Nothing special happens here'), findsOneWidget);
    }
    expect(site.tab.entries, hasLength(4));
    await site.browserBack();
    expect(site.demo.device, Device.iphone);
    expect(site.url, '/mail/inbox/3?device=iphone');
  });

  testWidgets('narrowing the Mac window turns the panes into a stack at the '
      'same URL', (tester) async {
    final site = await SiteTester.open(tester, '/mail/inbox/3?device=mac');
    site.demo.change(() => site.demo.macWidth = 900);
    await tester.pumpAndSettle();
    expect((mailboxes.evaluate().length, messages.evaluate().length), (0, 1));

    site.demo.change(() => site.demo.macWidth = 500);
    await tester.pumpAndSettle();
    expect(messages, findsNothing);
    expect(body('Nothing special happens here'), findsOneWidget);
    expect(site.tab.urls, ['/mail/inbox/3?device=mac']);

    // the pages below the message are there, although nobody opened them
    await site.tap(find.byTooltip('Back'));
    expect(messages, findsOneWidget);
    expect(site.url, '/mail/inbox?device=mac');
  });

  testWidgets('a phone goes through the pages, and back is a browser back', (
    tester,
  ) async {
    final site = await SiteTester.open(tester, '/mail?device=iphone');
    await site.tap(find.text('Inbox'));
    await site.tap(find.text('Jonas Okafor'));
    expect(site.url, '/mail/inbox/2?device=iphone');
    expect(site.tab.entries, hasLength(3));

    await site.tap(find.byType(CupertinoNavigationBarBackButton));
    expect(site.url, '/mail/inbox?device=iphone');
    expect((site.tab.index, site.tab.entries.length), (1, 3));

    await site.browserForward();
    expect(body('The three points we agreed'), findsOneWidget);
    await site.browserBack();
    await site.browserBack();
    expect(mailboxes, findsOneWidget);
    expect(site.url, '/mail?device=iphone');
  });

  testWidgets('swiping back works on the simulated iPhone, not on Android', (
    tester,
  ) async {
    final site = await SiteTester.open(tester, '/mail/inbox/3?device=iphone');
    Future<void> swipe() async {
      final app = tester.getRect(message);
      await tester.dragFrom(
        app.centerLeft + const Offset(4, 0),
        Offset(app.width * 0.8, 0),
      );
      await tester.pumpAndSettle();
    }

    await swipe();
    expect(site.url, '/mail/inbox?device=iphone');

    await site.type('/mail/inbox/3?device=android');
    await swipe();
    expect(site.url, '/mail/inbox/3?device=android');
  });

  testWidgets('the Android back button pops, also a dialog', (tester) async {
    final site = await SiteTester.open(tester, '/mail/inbox/3?device=android');
    await site.tap(find.byTooltip('Move to trash'));
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(site.url, '/mail/inbox/3?device=android');

    final back = find.byKey(const Key('system-back'));
    await site.tap(back);
    expect(find.byType(AlertDialog), findsNothing);
    expect(message, findsOneWidget);
    await site.tap(back);
    expect(messages, findsOneWidget);
    expect(site.url, '/mail/inbox?device=android');
  });

  testWidgets('the first of two panes is a stack of its own', (tester) async {
    final site = await SiteTester.open(tester, '/mail?device=ipad');
    expect(mailboxes, findsOneWidget);
    expect(find.text('No message selected'), findsOneWidget);
    await site.tap(find.text('Inbox'));
    expect((mailboxes.evaluate().length, messages.evaluate().length), (0, 1));

    await site.tap(find.byType(CupertinoNavigationBarBackButton));
    expect(mailboxes, findsOneWidget);
    expect(site.url, '/mail?device=ipad');
    expect((site.tab.index, site.tab.entries.length), (0, 2));
  });

  testWidgets('moving a message to the trash closes it', (tester) async {
    final site = await SiteTester.open(tester, '/mail/inbox/3?device=mac');
    await site.tap(find.byTooltip('Move to trash'));
    await site.tap(find.text('Move'));
    expect(find.text('No message selected'), findsOneWidget);
    expect(site.url, '/mail/inbox?device=mac');

    // its old URL says where it went
    await site.type('/mail/inbox/3');
    await site.tap(find.text('Open it there'));
    expect(site.url, '/mail/trash/3?device=mac');
    expect(body('Nothing special happens here'), findsOneWidget);
  });

  testWidgets('the unread filter is in the URL, without history entries', (
    tester,
  ) async {
    final site = await SiteTester.open(tester, '/mail/inbox?device=mac');
    await site.tap(find.byTooltip('Show unread only'));
    expect(site.tab.urls, ['/mail/inbox?device=mac&show=unread']);
    expect(find.text('Tomas Berg'), findsNothing);
    expect(find.text('Garden Club'), findsOneWidget);
  });

  group('a typed URL', () {
    testWidgets('opens the page, on the device on screen or the one it names', (
      tester,
    ) async {
      final site = await SiteTester.open(tester, '/mail/inbox?device=iphone');
      await site.type('/mail/sent/13');
      expect(site.url, '/mail/sent/13?device=iphone');
      expect(body('rear light is dead'), findsOneWidget);

      await site.type('https://example.com/fdr/#/mail/inbox/2?device=ipad');
      expect(site.url, '/mail/inbox/2?device=ipad');
      expect(site.demo.device, Device.ipad);
    });

    testWidgets('that is unknown shows a page over its longest known part, on '
        'the same device', (tester) async {
      final site = await SiteTester.open(tester, '/mail/inbox?device=android');
      await site.type('/mail/sent/13/nope');
      expect(find.byType(NotFoundPage), findsOneWidget);
      expect(site.demo.device, Device.android);

      await site.tap(find.byKey(const Key('system-back')));
      expect(body('rear light is dead'), findsOneWidget);
      expect(site.url, '/mail/sent/13?device=android');
    });

    testWidgets('of a message that does not exist says so', (tester) async {
      final site = await SiteTester.open(tester, '/mail/inbox/99?device=mac');
      expect(find.text('There is no such message.'), findsOneWidget);
      expect(site.url, '/mail/inbox/99?device=mac');
    });
  });
}
