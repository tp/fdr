//   /mail                       the mailboxes
//   /mail/inbox?show=unread     a mailbox, filtered
//   /mail/inbox/3               message 3, opened from the inbox
import 'package:fdr/fdr.dart';

import 'mail_store.dart';

sealed class MailRoute extends NavRoute {
  const MailRoute();

  static MailRoute fromUrl(Url url) {
    final unreadOnly = url['show'] == 'unread';
    return switch (url.segments) {
      [] => const MailboxList(),
      [final String name, ...final rest]
          when Mailbox.values.asNameMap()[name] != null =>
        switch (rest) {
          [] => MessageList(Mailbox.values.byName(name), unreadOnly),
          [final int id] => MessageAt(
            Mailbox.values.byName(name),
            id,
            unreadOnly,
          ),
          _ => throw NotFound(url),
        },
      _ => throw NotFound(url),
    };
  }

  static Map<String, List<String>> _filter(bool unreadOnly) => {
    if (unreadOnly) 'show': ['unread'],
  };

  @override
  Url toUrl() => switch (this) {
    MailboxList() => const Url([]),
    MessageList(:final mailbox, :final unreadOnly) => Url([
      mailbox.name,
    ], query: _filter(unreadOnly)),
    MessageAt(:final mailbox, :final id, :final unreadOnly) => Url([
      mailbox.name,
      id,
    ], query: _filter(unreadOnly)),
  };
}

final class const MailboxList() extends MailRoute;

final class const MessageList(
  final Mailbox mailbox, [
  final bool unreadOnly = false,
]) extends MailRoute;

final class const MessageAt(
  final Mailbox mailbox,
  final int id, [
  final bool unreadOnly = false,
]) extends MailRoute;
