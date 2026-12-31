import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:fdr/fdr.dart';

import '../not_found_page.dart';
import 'mail_pages.dart';
import 'mail_routes.dart';
import 'mail_store.dart';

/// The mail app. Its state is which mailbox and which message are open;
/// [panes] decides whether that is a stack of pages or one page with
/// columns. Both have the same URLs.
class MailNavigator extends StatefulNavigator<MailRoute> {
  const MailNavigator({required this.store, required this.panes});
  final MailStore store;
  final int panes;

  @override
  StatefulNavigatorState<MailNavigator, MailRoute> createState() =>
      _MailNavigatorState();
}

class _MailNavigatorState
    extends StatefulNavigatorState<MailNavigator, MailRoute> {
  Mailbox? mailbox;
  bool unreadOnly = false;
  int? message;

  // in memory only: the dialog has no URL
  bool confirmTrash = false;

  MailStore get store => navigator.store;

  @override
  void initState() {
    super.initState();
    watch(store);
  }

  @override
  void applyRoute(MailRoute route) {
    confirmTrash = false;
    switch (route) {
      case MailboxList():
        mailbox = null;
        message = null;
      case MessageList(:final mailbox, :final unreadOnly):
        this.mailbox = mailbox;
        this.unreadOnly = unreadOnly;
        message = null;
      case MessageAt(:final mailbox, :final id, :final unreadOnly):
        this.mailbox = mailbox;
        this.unreadOnly = unreadOnly;
        message = id;
        if (store.message(id) case final opened?) {
          store.setUnread(opened, false);
        }
    }
  }

  /// The address of the state, however many panes show it.
  MailRoute get route => switch ((mailbox, message)) {
    (null, _) => const MailboxList(),
    (final mailbox?, null) => MessageList(mailbox, unreadOnly),
    (final mailbox?, final id?) => MessageAt(mailbox, id, unreadOnly),
  };

  @override
  List<NavEntry<MailRoute>> build() => [
    ...switch (navigator.panes) {
      1 => _onePane(),
      2 => _twoPanes(),
      _ => _threePanes(),
    },
    if (confirmTrash)
      DialogPage(
        onPop: () => setState(() => confirmTrash = false),
        child: ConfirmTrashDialog(onConfirm: () => _move(Mailbox.trash)),
      ),
  ];

  /// A stack: mailboxes, messages, message.
  List<NavEntry<MailRoute>> _onePane() => [
    NavPage(route: const MailboxList(), child: _mailboxes()),
    if (mailbox case final mailbox?)
      NavPage(
        route: MessageList(mailbox, unreadOnly),
        onPop: _closeMailbox,
        child: _messages(mailbox),
      ),
    if ((mailbox, message) case (final mailbox?, final id?))
      NavPage(
        route: MessageAt(mailbox, id, unreadOnly),
        onPop: () => setState(() => message = null),
        child: _message(mailbox, id),
      ),
  ];

  /// A stack of mailboxes and messages, next to the message. `TabsPage`
  /// puts the stack's Navigator into the first column: it is the only tab.
  List<NavEntry<MailRoute>> _twoPanes() => [
    TabsPage(
      index: 0,
      tabs: [
        FirstColumnNavigator([
          NavPage(route: const MailboxList(), child: _mailboxes()),
          if (mailbox case final mailbox?)
            NavPage(
              // the same page whichever message is open next to it
              key: ValueKey(mailbox),
              route: route,
              onPop: _closeMailbox,
              child: _messages(mailbox),
            ),
        ]),
      ],
      builder: (context, columns) =>
          MailColumns(messages: columns.single, message: _openMessage()),
    ),
  ];

  /// One page with everything.
  List<NavEntry<MailRoute>> _threePanes() => [
    NavPage(
      // the same page, whatever is open
      key: const ValueKey('columns'),
      route: route,
      child: MailColumns(
        mailboxes: _mailboxes(),
        messages: switch (mailbox) {
          final mailbox? => _messages(mailbox),
          null => const EmptyPane(
            icon: CupertinoIcons.tray,
            text: 'No mailbox selected',
          ),
        },
        message: _openMessage(),
      ),
    ),
  ];

  void _closeMailbox() => setState(() {
    mailbox = null;
    message = null;
  });

  Widget _openMessage() => switch ((mailbox, message)) {
    (final mailbox?, final id?) => _message(mailbox, id),
    _ => const EmptyPane(
      icon: CupertinoIcons.envelope,
      text: 'No message selected',
    ),
  };

  Widget _mailboxes() =>
      MailboxesPage(store: store, selected: mailbox, pane: navigator.panes > 1);

  Widget _messages(Mailbox mailbox) => MessagesPage(
    key: ValueKey(mailbox),
    mailbox: mailbox,
    messages: store.messages(mailbox, unreadOnly: unreadOnly),
    selected: message,
    unreadOnly: unreadOnly,
    // changes the URL in place, without a history entry for each tap
    onUnreadOnly: (value) =>
        setState(() => unreadOnly = value, history: HistoryAction.replace),
    pane: navigator.panes > 1,
  );

  Widget _message(Mailbox mailbox, int id) => MessagePage(
    key: ValueKey(id),
    mailbox: mailbox,
    message: store.message(id),
    onUnread: store.setUnread,
    onArchive: () => _move(Mailbox.archive),
    onTrash: () => setState(() => confirmTrash = true),
    pane: navigator.panes > 1,
  );

  /// Moves the open message and closes it. Nothing is popped: the page goes
  /// because the state no longer has it, and the URL follows.
  void _move(Mailbox target) {
    final moved = store.message(message!)!;
    setState(
      () {
        message = null;
        confirmTrash = false;
      },
      history: navigator.panes == 1
          ? HistoryAction.auto
          : HistoryAction.replace,
    );
    store.move(moved, target);
  }
}

/// The stack in the first of two columns.
class FirstColumnNavigator extends StatelessNavigator<MailRoute> {
  const FirstColumnNavigator(this.pages);
  final List<NavEntry<MailRoute>> pages;

  @override
  List<NavEntry<MailRoute>> build() => pages;
}
