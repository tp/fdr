import 'package:fdr/fdr.dart';
import 'package:fdr_demo/demo_router.dart';
import 'package:fdr_demo/device.dart';
import 'package:fdr_demo/feed/feed_routes.dart';
import 'package:fdr_demo/mail/mail_routes.dart';
import 'package:fdr_demo/mail/mail_store.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every route and its URL. Shared links depend on these: a URL that
/// changes here needs its old spelling in a `fromUrl`.
const table = <(DemoRoute, String)>[
  (MailOn(Device.mac, MailboxList()), '/mail?device=mac'),
  (MailOn(Device.mac, MessageList(.inbox)), '/mail/inbox?device=mac'),
  (
    MailOn(Device.ipad, MessageList(.inbox, true)),
    '/mail/inbox?device=ipad&show=unread',
  ),
  (MailOn(Device.iphone, MessageAt(.sent, 13)), '/mail/sent/13?device=iphone'),
  (
    MailOn(Device.iphone, MessageAt(Mailbox.inbox, 1, true)),
    '/mail/inbox/1?device=iphone&show=unread',
  ),
  (MailOn(null, MessageAt(Mailbox.inbox, 1)), '/mail/inbox/1'),
  (FeedOn(Device.android, TimelineTab()), '/feed?device=android'),
  (
    FeedOn(Device.android, TimelineTab(PostAt(12))),
    '/feed/posts/12?device=android',
  ),
  (FeedOn(Device.mac, ProfileTab()), '/feed/profile?device=mac'),
  (
    FeedOn(Device.mac, ProfileTab(Settings())),
    '/feed/profile/settings?device=mac',
  ),
];

void main() {
  for (final (route, url) in table) {
    test('$url, both ways', () {
      expect('${route.toUrl()}', url);
      expect('${DemoRoute.fromUrl(Url.parse(Uri.parse(url))).toUrl()}', url);
    });
  }

  for (final url in ['/nope', '/mail/nope', '/mail/inbox/x', '/feed/12']) {
    test('$url is unknown', () {
      expect(
        () => DemoRoute.fromUrl(Url.parse(Uri.parse(url))),
        throwsA(isA<NotFound>()),
      );
    });
  }
}
