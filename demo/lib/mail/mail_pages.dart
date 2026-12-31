import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:fdr/fdr.dart';
import 'package:material_ui/material_ui.dart';

import '../adaptive.dart';
import '../not_found_page.dart';
import 'mail_routes.dart';
import 'mail_store.dart';

/// Two or three panes next to each other.
class MailColumns extends StatelessWidget {
  const MailColumns({
    super.key,
    this.mailboxes,
    required this.messages,
    required this.message,
  });

  final Widget? mailboxes;
  final Widget messages;
  final Widget message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sideBar = theme.copyWith(
      colorScheme: theme.colorScheme.copyWith(
        surface: theme.colorScheme.surfaceContainerLow,
      ),
    );
    // only the last column is next to what covers the right side of a
    // screen, and only the first one next to the left side
    Widget inner(Widget column, {bool first = false, bool last = false}) =>
        MediaQuery.removePadding(
          context: context,
          removeLeft: !first,
          removeRight: !last,
          child: column,
        );
    final columns = Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (mailboxes case final mailboxes?) ...[
          SizedBox(
            width: 220,
            child: Theme(data: sideBar, child: inner(mailboxes, first: true)),
          ),
          const VerticalDivider(width: 1),
        ],
        SizedBox(width: 340, child: inner(messages, first: mailboxes == null)),
        const VerticalDivider(width: 1),
        Expanded(child: inner(message, last: true)),
      ],
    );
    // while the page leaves a screen that just got too narrow for it, it
    // keeps its width
    final minWidth = mailboxes == null ? 600.0 : 900.0;
    return LayoutBuilder(
      builder: (context, constraints) => Material(
        color: theme.colorScheme.surface,
        clipBehavior: Clip.hardEdge,
        child: OverflowBox(
          alignment: Alignment.centerLeft,
          minWidth: 0,
          maxWidth: math.max(minWidth, constraints.maxWidth),
          child: columns,
        ),
      ),
    );
  }
}

class MailboxesPage extends StatelessWidget {
  const MailboxesPage({
    super.key,
    required this.store,
    required this.selected,
    required this.pane,
  });
  final MailStore store;
  final Mailbox? selected;
  final bool pane;

  static IconData _icon(BuildContext context, Mailbox mailbox) =>
      switch (mailbox) {
        Mailbox.inbox => adaptiveIcon(
          context,
          apple: CupertinoIcons.tray,
          material: Icons.inbox_outlined,
        ),
        Mailbox.archive => adaptiveIcon(
          context,
          apple: CupertinoIcons.archivebox,
          material: Icons.archive_outlined,
        ),
        Mailbox.sent => adaptiveIcon(
          context,
          apple: CupertinoIcons.paperplane,
          material: Icons.send_outlined,
        ),
        Mailbox.trash => adaptiveIcon(
          context,
          apple: CupertinoIcons.trash,
          material: Icons.delete_outline,
        ),
      };

  @override
  Widget build(BuildContext context) => AdaptivePage(
    title: 'Mailboxes',
    pane: pane,
    slivers: [
      const SliverPadding(padding: EdgeInsets.only(top: 8)),
      SliverList.list(
        children: [
          for (final mailbox in Mailbox.values)
            RouteLink(
              route: MessageList(mailbox),
              builder: (context, open) => AdaptiveTile(
                icon: _icon(context, mailbox),
                title: mailbox.label,
                detail: switch (store.unread(mailbox)) {
                  0 => null,
                  final count => '$count',
                },
                selected: mailbox == selected,
                onTap: open,
              ),
            ),
        ],
      ),
    ],
  );
}

class MessagesPage extends StatelessWidget {
  const MessagesPage({
    super.key,
    required this.mailbox,
    required this.messages,
    required this.selected,
    required this.unreadOnly,
    required this.onUnreadOnly,
    required this.pane,
  });
  final Mailbox mailbox;
  final List<Message> messages;
  final int? selected;
  final bool unreadOnly;
  final ValueChanged<bool> onUnreadOnly;
  final bool pane;

  @override
  Widget build(BuildContext context) => AdaptivePage(
    title: mailbox.label,
    backTitle: 'Mailboxes',
    pane: pane,
    actions: [
      BarButton(
        label: unreadOnly ? 'Show all messages' : 'Show unread only',
        icon: unreadOnly
            ? adaptiveIcon(
                context,
                apple: CupertinoIcons.line_horizontal_3_decrease_circle_fill,
                material: Icons.filter_alt,
              )
            : adaptiveIcon(
                context,
                apple: CupertinoIcons.line_horizontal_3_decrease_circle,
                material: Icons.filter_alt_outlined,
              ),
        onPressed: () => onUnreadOnly(!unreadOnly),
      ),
    ],
    slivers: [
      if (messages.isEmpty)
        const SliverFillRemaining(
          hasScrollBody: false,
          child: EmptyPane(icon: CupertinoIcons.tray, text: 'No messages here'),
        ),
      SliverList.separated(
        itemCount: messages.length,
        separatorBuilder: (_, _) => const Divider(indent: 32),
        itemBuilder: (context, i) => RouteLink(
          route: MessageAt(mailbox, messages[i].id, unreadOnly),
          builder: (context, open) => _MessageTile(
            message: messages[i],
            selected: pane && messages[i].id == selected,
            onTap: open,
          ),
        ),
      ),
    ],
  );
}

class _MessageTile extends StatelessWidget {
  const _MessageTile({
    required this.message,
    required this.selected,
    required this.onTap,
  });
  final Message message;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final sent = message.from == 'me';
    return Material(
      color: selected
          ? scheme.primary.withValues(alpha: 0.12)
          : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 16, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 9,
                height: 9,
                margin: const EdgeInsets.only(top: 6, right: 11),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: message.unread ? scheme.primary : Colors.transparent,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            sent ? 'To: ${message.to}' : message.from,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(message.time, style: secondary),
                      ],
                    ),
                    Text(
                      message.subject,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium,
                    ),
                    Text(
                      message.preview,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: secondary,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MessagePage extends StatelessWidget {
  const MessagePage({
    super.key,
    required this.mailbox,
    required this.message,
    required this.onUnread,
    required this.onArchive,
    required this.onTrash,
    required this.pane,
  });

  /// Where the message was opened from: the page below on a phone.
  final Mailbox mailbox;

  /// Null for an id that does not exist, e.g. from a typed URL.
  final Message? message;
  final void Function(Message message, bool unread) onUnread;
  final VoidCallback onArchive;
  final VoidCallback onTrash;
  final bool pane;

  @override
  Widget build(BuildContext context) {
    final message = this.message;
    final here = message != null && message.mailbox == mailbox;
    return AdaptivePage(
      title: pane && here ? message.subject : '',
      backTitle: mailbox.label,
      largeTitle: false,
      pane: pane,
      actions: [
        if (here) ...[
          BarButton(
            label: message.unread ? 'Mark as read' : 'Mark as unread',
            icon: message.unread
                ? adaptiveIcon(
                    context,
                    apple: CupertinoIcons.envelope_open,
                    material: Icons.drafts_outlined,
                  )
                : adaptiveIcon(
                    context,
                    apple: CupertinoIcons.envelope_badge,
                    material: Icons.mark_email_unread_outlined,
                  ),
            onPressed: () => onUnread(message, !message.unread),
          ),
          if (mailbox != Mailbox.archive)
            BarButton(
              label: 'Archive',
              icon: adaptiveIcon(
                context,
                apple: CupertinoIcons.archivebox,
                material: Icons.archive_outlined,
              ),
              onPressed: onArchive,
            ),
          if (mailbox != Mailbox.trash)
            BarButton(
              label: 'Move to trash',
              icon: adaptiveIcon(
                context,
                apple: CupertinoIcons.trash,
                material: Icons.delete_outline,
              ),
              onPressed: onTrash,
            ),
        ],
      ],
      slivers: [
        if (here)
          SliverToBoxAdapter(child: _MessageBody(message: message))
        else
          SliverFillRemaining(
            hasScrollBody: false,
            child: _Elsewhere(message: message),
          ),
      ],
    );
  }
}

class _MessageBody extends StatelessWidget {
  const _MessageBody({required this.message});
  final Message message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 16,
            children: [
              Text(
                message.subject,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Row(
                spacing: 12,
                children: [
                  CircleAvatar(
                    backgroundColor: scheme.primaryContainer,
                    foregroundColor: scheme.onPrimaryContainer,
                    child: Text(message.from[0].toUpperCase()),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          message.from,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          'To: ${message.to}',
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    message.time,
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
              const Divider(),
              SelectableText(
                message.body,
                style: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A URL can name a message that was moved or never existed. That is no
/// unknown URL, but missing data: it is shown where the message would be.
class _Elsewhere extends StatelessWidget {
  const _Elsewhere({required this.message});
  final Message? message;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    spacing: 8,
    children: switch (message) {
      null => [const Text('There is no such message.')],
      final message => [
        Text('This message is now in ${message.mailbox.label}.'),
        RouteLink(
          route: MessageAt(message.mailbox, message.id),
          builder: (context, open) =>
              TextButton(onPressed: open, child: const Text('Open it there')),
        ),
      ],
    },
  );
}

/// `AlertDialog.adaptive` follows the platform by the same rule as the
/// [DialogPage] around it; only the buttons are picked here.
class ConfirmTrashDialog extends StatelessWidget {
  const ConfirmTrashDialog({super.key, required this.onConfirm});
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    void cancel() => Navigator.pop(context);
    const no = Text('Cancel');
    const yes = Text('Move');
    return AlertDialog.adaptive(
      title: const Text('Move to trash?'),
      content: const Text('You find the message in Trash afterwards.'),
      actions: isApple(context)
          ? [
              CupertinoDialogAction(onPressed: cancel, child: no),
              CupertinoDialogAction(
                isDestructiveAction: true,
                onPressed: onConfirm,
                child: yes,
              ),
            ]
          : [
              TextButton(onPressed: cancel, child: no),
              TextButton(onPressed: onConfirm, child: yes),
            ],
    );
  }
}
