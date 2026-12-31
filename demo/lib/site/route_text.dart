import '../demo_router.dart';
import '../feed/feed_routes.dart';
import '../mail/mail_routes.dart';

/// The typed route behind a URL, as one would write it in Dart. The
/// switches are exhaustive: a new route does not compile without its text.
String describe(DemoRoute route) {
  final device = route.device == null ? 'null' : 'Device.${route.device!.name}';
  return switch (route) {
    MailOn(:final route) => 'MailOn($device, ${_mail(route)})',
    FeedOn(:final route) => 'FeedOn($device, ${_feed(route)})',
  };
}

String _mail(MailRoute route) => switch (route) {
  MailboxList() => 'MailboxList()',
  MessageList(:final mailbox, :final unreadOnly) =>
    'MessageList(Mailbox.${mailbox.name}${unreadOnly ? ', true' : ''})',
  MessageAt(:final mailbox, :final id, :final unreadOnly) =>
    'MessageAt(Mailbox.${mailbox.name}, $id${unreadOnly ? ', true' : ''})',
};

String _feed(FeedRoute route) => switch (route) {
  TimelineTab(:final route) => switch (route) {
    Timeline() => 'TimelineTab()',
    PostAt(:final id) => 'TimelineTab(PostAt($id))',
  },
  ProfileTab(:final route) => switch (route) {
    Profile() => 'ProfileTab()',
    Settings() => 'ProfileTab(Settings())',
  },
};
