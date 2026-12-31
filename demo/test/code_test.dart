import 'dart:io';

import 'package:fdr_demo/demo_state.dart';
import 'package:fdr_demo/device.dart';
import 'package:fdr_demo/feed/feed_pages.dart';
import 'package:fdr_demo/feed/feed_tabs.dart';
import 'package:fdr_demo/mail/mail_pages.dart';
import 'package:fdr_demo/site/code_excerpts.dart';
import 'package:fdr_demo/site/code_panel.dart';
import 'package:fdr_demo/site/open_pages.dart';
import 'package:fdr_demo/site/source_excerpt.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'site_tester.dart';

final panel = find.byType(CodePanel);
final timeline = find.byType(TimelinePage);

void main() {
  Future<void> toggle(SiteTester site) => site.tap(find.byType(FilterChip));

  List<Excerpt> excerpts(WidgetTester tester) => [
    for (final block in tester.widgetList<CodeBlock>(
      find.byType(CodeBlock, skipOffstage: false),
    ))
      block.excerpt,
  ];
  String code(WidgetTester tester) =>
      excerpts(tester).expand((excerpt) => excerpt.lines).join('\n');

  /// The first line of each run of highlighted lines.
  List<String> open(WidgetTester tester) => [
    for (final Excerpt(:lines, :open) in excerpts(tester))
      for (final i in open)
        if (!open.contains(i - 1)) lines[i].trim(),
  ];
  String state(WidgetTester tester) => tester
      .widget<Text>(find.byKey(const Key('state')))
      .textSpan!
      .toPlainText();

  group('the excerpts', () {
    final views = {
      for (final device in Device.values)
        'mail on ${device.label}': codeFor(
          DemoState(device: device),
          const OpenPages(),
        ),
      for (final index in [0, 1])
        'feed, tab $index': codeFor(
          DemoState()..app = DemoApp.feed,
          OpenPages([
            FeedTabs(
              index: index,
              onSelect: (_) {},
              items: const [],
              wide: false,
              child: const SizedBox(),
            ),
          ]),
        ),
    };
    for (final MapEntry(key: name, value: view) in views.entries) {
      test('of $name are in the source', () {
        final parts = [
          ...view.pages.values,
          ...view.url.values,
        ].expand((cuts) => cuts);
        expect(parts, isNotEmpty);
        for (final part in parts) {
          final file = part.file ?? view.file;
          expect(sourceFiles, contains(file));
          final source = File(file).readAsStringSync();
          final lines = cut(source, part).lines;
          expect(lines.join().trim(), isNotEmpty);
          final start = part.entry?.start ?? part.from;
          expect(lines.any((line) => line.startsWith(start)), isTrue);
          final indent = RegExp(
            '^ *(?=${RegExp.escape(lines.first)})',
            multiLine: true,
          ).firstMatch(source)![0];
          expect(
            source,
            contains(
              lines
                  .map((line) => line.isEmpty ? line : '$indent$line')
                  .join('\n'),
            ),
          );
        }
      });
    }
  });

  for (final (device, hinge, function, width) in [
    (Device.iphone, 0.0, '_onePane', '_ => 1,'),
    (Device.android, 0.0, '_onePane', '_ => 1,'),
    (Device.duo, 0.0, '_onePane', '_ => 1,'),
    (Device.duo, 0.5, '_twoPanes', '>= 600 => 2,'),
    (Device.ipad, 0.0, '_twoPanes', '>= 600 => 2,'),
    (Device.mac, 0.0, '_threePanes', '>= 1200 => 3,'),
  ]) {
    testWidgets('mail on ${device.label}, open $hinge: $function', (
      tester,
    ) async {
      final site = await SiteTester.open(
        tester,
        '/mail/inbox/3?device=${device.name}',
      );
      expect(panel, findsNothing);
      site.demo.hinge.value = hinge;
      await toggle(site);
      final functions = RegExp(
        r'^List<NavEntry<MailRoute>> (\w+)\(\)',
        multiLine: true,
      ).allMatches(code(tester)).map((match) => match[1]);
      expect(functions, ['build', function]);
      expect(code(tester), contains('Mailbox? mailbox;'));
      expect(open(tester), contains(contains('$function()')));
      expect(
        code(tester),
        contains(
          'child: MailNavigator(store: navigator.mail, panes: demo.panes),',
        ),
      );
      expect(open(tester), contains(width));

      await site.tap(find.text('URL → state'));
      expect(code(tester), startsWith('void applyRoute(MailRoute route) {'));
      expect(excerpts(tester), hasLength(1));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('another device swaps the code, not the state', (tester) async {
    final site = await SiteTester.open(tester, '/mail/inbox/3?device=iphone');
    await toggle(site);
    final before = state(tester);
    expect(
      before,
      'mailbox: inbox  unreadOnly: false  message: 3  confirmTrash: false',
    );
    for (final device in [Device.ipad, Device.mac, Device.android]) {
      await site.choose(device);
      expect(state(tester), before);
    }
  });

  testWidgets('the open pages of the mail app are highlighted', (tester) async {
    final site = await SiteTester.open(tester, '/mail?device=iphone');
    await toggle(site);
    const mailboxes =
        'NavPage(route: const MailboxList(), child: _mailboxes()),';
    const messages = 'if (mailbox case final mailbox?)';
    const message = 'if ((mailbox, message) case (final mailbox?, final id?))';
    expect(open(tester), ['1 => _onePane(),', '_ => 1,', mailboxes]);

    // the entries are next to each other, so they are one run of lines
    Matcher lines(List<String> starts) => predicate<List<Excerpt>>((excerpts) {
      final Excerpt(:lines, :open) = excerpts.last;
      final lit = [for (final i in open) lines[i].trim()];
      return [
        mailboxes,
        messages,
        message,
      ].every((start) => lit.contains(start) == starts.contains(start));
    }, 'highlights $starts');
    await site.tap(find.text('Inbox'));
    expect(excerpts(tester), lines([mailboxes, messages]));
    await site.type('/mail/inbox/3');
    expect(excerpts(tester), lines([mailboxes, messages, message]));
    await site.browserBack();
    expect(excerpts(tester), lines([mailboxes, messages]));
    expect(state(tester), contains('message: null'));

    await site.type('/mail/inbox/3');
    tester.widget<MessagePage>(find.byType(MessagePage)).onTrash();
    await tester.pumpAndSettle();
    expect(open(tester), contains('if (confirmTrash)'));
    expect(state(tester), contains('confirmTrash: true'));
    await site.tap(find.text('Cancel'));
    expect(open(tester), isNot(contains('if (confirmTrash)')));

    await site.choose(Device.mac);
    expect(open(tester), [
      '_ => _threePanes(),',
      '>= 1200 => 3,',
      'mailboxes: _mailboxes(),',
    ]);
    expect(excerpts(tester).last.open, hasLength(9));
  });

  testWidgets('the open tab of the feed and its pages are highlighted', (
    tester,
  ) async {
    final site = await SiteTester.open(tester, '/feed?device=android');
    await toggle(site);
    expect(find.text('TimelineNavigator'), findsOneWidget);
    expect(state(tester), 'tab: 0  post: null');
    expect(open(tester), ['NavPage(', 'NestedNavigator(']);
    int timelinePages() => excerpts(tester)[1].open.length;
    final one = timelinePages();
    await site.type('/feed/posts/2');
    expect(state(tester), 'tab: 0  post: 2');
    expect(timelinePages(), greaterThan(one));

    await site.tap(find.text('Profile').last);
    expect(find.text('ProfileNavigator'), findsOneWidget);
    expect(find.text('TimelineNavigator'), findsNothing);
    expect(state(tester), 'tab: 1  settings: false');
    await site.type('/feed/profile/settings');
    expect(state(tester), 'tab: 1  settings: true');
    expect(code(tester), contains('if (settings)'));

    await site.tap(find.text('URL → state'));
    expect('void applyRoute('.allMatches(code(tester)), hasLength(2));
  });

  for (final (name, size) in [
    ('beside the device', const Size(1440, 1000)),
    ('over the device', const Size(390, 844)),
  ]) {
    testWidgets('$name, the code leaves the app and the URL alone', (
      tester,
    ) async {
      final site = await SiteTester.open(tester, '/feed?device=iphone');
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      double offset() => tester
          .widget<CustomScrollView>(
            find.descendant(
              of: timeline,
              matching: find.byType(CustomScrollView),
              skipOffstage: false,
            ),
          )
          .controller!
          .offset;
      await tester.drag(timeline, const Offset(0, -900));
      await tester.pumpAndSettle();
      final scrolled = offset();
      expect(scrolled, greaterThan(300));
      final page = tester.state(timeline);
      final entries = [...site.tab.entries];
      final device = tester.getRect(timeline);

      await toggle(site);
      expect(panel, findsOneWidget);
      expect(tester.takeException(), isNull);
      final shown = tester.getRect(panel);
      if (size.width > 1000) {
        expect(tester.getRect(timeline).right, lessThan(shown.left));
        await toggle(site);
      } else {
        expect(shown.width, greaterThan(350));
        expect(timeline.hitTestable(), findsNothing);
        await site.tap(find.text('Back to the app'));
      }
      expect(panel, findsNothing);
      expect(tester.state(timeline), same(page));
      expect(offset(), scrolled);
      expect(tester.getRect(timeline), device);
      expect(site.tab.entries, entries);
    });
  }

  testWidgets('Escape closes a dialog on the device first, then the code', (
    tester,
  ) async {
    final site = await SiteTester.open(tester, '/mail/inbox/3?device=mac');
    await toggle(site);
    await site.tap(find.byTooltip('Move to trash'));
    expect(find.byType(ConfirmTrashDialog), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(ConfirmTrashDialog), findsNothing);
    expect(panel, findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    expect(site.url, '/mail/inbox/3?device=mac');
  });

  testWidgets('the toggle says what it is and whether it is on', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final site = await SiteTester.open(tester, '/mail/inbox?device=mac');
    for (final on in [false, true]) {
      expect(
        tester.getSemantics(find.text('Code')),
        isSemantics(
          label: 'Code',
          isButton: true,
          hasSelectedState: true,
          isSelected: on,
          isFocusable: true,
          hasTapAction: true,
        ),
      );
      if (!on) await toggle(site);
    }
    semantics.dispose();
  });

  testWidgets('the copy button copies the excerpts', (tester) async {
    final site = await SiteTester.open(tester, '/feed?device=iphone');
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    await toggle(site);
    await site.tap(find.byTooltip('Copy this code'));
    expect(copied, contains('List<NavEntry<FeedRoute>> build() => ['));
    expect(copied, contains('List<NavEntry<TimelineRoute>> build() => ['));
  });
}
