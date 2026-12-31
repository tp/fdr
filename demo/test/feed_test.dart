import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:fdr_demo/device.dart';
import 'package:fdr_demo/feed/feed_pages.dart';
import 'package:fdr_demo/feed/posts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'site_tester.dart';

final timeline = find.byType(TimelinePage);
final post = find.byType(PostPage);
final profile = find.byType(ProfilePage);
final settings = find.byType(SettingsPage);

double scrollOffset(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(of: timeline, matching: find.byType(Scrollable)).first,
    )
    .position
    .pixels;

void main() {
  Future<void> scrollDown(WidgetTester tester) async {
    await tester.drag(timeline, const Offset(0, -1500));
    await tester.pumpAndSettle();
  }

  for (final device in Device.values) {
    testWidgets('the tabs keep their pages and scroll position on '
        '${device.label}', (tester) async {
      final site = await SiteTester.open(tester, '/feed?device=${device.name}');
      // the Mac scrolls with the wheel, not by dragging
      if (device == Device.mac) {
        tester
            .widget<CustomScrollView>(
              find.descendant(
                of: timeline,
                matching: find.byType(CustomScrollView),
              ),
            )
            .controller!
            .jumpTo(1500);
        await tester.pumpAndSettle();
      } else {
        await scrollDown(tester);
      }
      final offset = scrollOffset(tester);
      expect(offset, greaterThan(500));

      await site.tap(find.text('Profile').last);
      expect(site.url, '/feed/profile?device=${device.name}');
      await site.tap(
        device == Device.iphone || device == Device.ipad
            ? find.byIcon(CupertinoIcons.gear)
            : find.byTooltip('Settings'),
      );
      expect(settings, findsOneWidget);
      expect(site.url, '/feed/profile/settings?device=${device.name}');

      final feedTab = find.text('Feed').last;
      await site.tap(feedTab);
      expect(site.url, '/feed?device=${device.name}');
      expect(scrollOffset(tester), offset);

      await site.tap(find.text('Profile').last);
      expect(settings, findsOneWidget);
      expect(site.url, '/feed/profile/settings?device=${device.name}');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the other app and back: both are where they were', (
    tester,
  ) async {
    final site = await SiteTester.open(
      tester,
      '/feed/profile/settings?device=iphone',
    );
    await site.tap(find.text('Mail'));
    expect(site.url, '/mail/inbox?device=iphone');
    await site.tap(find.text('Feed'));
    expect(site.url, '/feed/profile/settings?device=iphone');
  });

  testWidgets('a picture on the profile leads to the other tab, and back', (
    tester,
  ) async {
    final site = await SiteTester.open(tester, '/feed/profile?device=android');
    await site.tap(
      find.descendant(of: profile, matching: find.byType(PostPicture)).first,
    );
    expect(post, findsOneWidget);
    expect(site.url, matches(r'^/feed/posts/\d+\?device=android$'));
    await site.browserBack();
    expect(profile, findsOneWidget);
  });

  testWidgets('a deep link to a post has the feed below it', (tester) async {
    final site = await SiteTester.open(tester, '/feed/posts/12?device=iphone');
    expect(post, findsOneWidget);
    await site.tap(find.byType(CupertinoNavigationBarBackButton));
    expect(timeline, findsOneWidget);
    expect(site.url, '/feed?device=iphone');
  });

  testWidgets('the open tab again leads to its first page', (tester) async {
    final site = await SiteTester.open(
      tester,
      '/feed/profile/settings?device=android',
    );
    await site.tap(find.byType(NavigationDestination).last);
    expect(profile, findsOneWidget);
    expect(site.url, '/feed/profile?device=android');
  });

  testWidgets('the scroll position survives a reload of the entry', (
    tester,
  ) async {
    final site = await SiteTester.open(tester, '/feed?device=iphone');
    await scrollDown(tester);
    final offset = scrollOffset(tester);
    await site.tap(find.byType(PostCard).hitTestable().first);
    await site.browserBack();
    expect(scrollOffset(tester), offset);
  });

  testWidgets('dark appearance is a setting of the device', (tester) async {
    final site = await SiteTester.open(
      tester,
      '/feed/profile/settings?device=mac',
    );
    await site.tap(find.byType(Switch));
    expect(Theme.of(tester.element(settings)).brightness, Brightness.dark);
  });
}
