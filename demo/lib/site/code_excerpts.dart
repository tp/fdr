import '../demo_state.dart';
import '../feed/feed_pages.dart';
import '../feed/feed_tabs.dart';
import '../mail/mail_pages.dart';
import 'open_pages.dart';
import 'source_excerpt.dart';

const mailSource = 'lib/mail/mail_navigator.dart';
const feedSource = 'lib/feed/feed_navigator.dart';
const _rootSource = 'lib/demo_router.dart';
const _demoSource = 'lib/demo_state.dart';

/// All of them: bundled as assets.
const sourceFiles = [mailSource, feedSource, _rootSource, _demoSource];

/// What the code panel shows for what is on the device.
class const CodeView({
  required final String file,

  /// The fields of the navigators, with their values now.
  required final Map<String, Object?> state,

  /// The code that turns the state into pages, by navigator or step.
  required final Map<String, List<Cut>> pages,

  /// The code that turns a URL into state, by navigator.
  required final Map<String, List<Cut>> url,
});

CodeView codeFor(DemoState demo, OpenPages open) => switch (demo.app) {
  DemoApp.mail => _mail(demo.panes, open),
  DemoApp.feed => _feed(open),
};

const _applyRoute = 'void applyRoute(';

CodeView _mail(int panes, OpenPages open) {
  const state = '_MailNavigatorState';
  final mailboxes = open.has<MailboxesPage>();
  final messages = open.find<MessagesPage>();
  final message = open.has<MessagePage>();
  final dialog = open.has<ConfirmTrashDialog>();
  return CodeView(
    file: mailSource,
    state: {
      'mailbox': open.find<MailboxesPage>()?.selected?.name,
      if (messages != null) 'unreadOnly': messages.unreadOnly,
      'message': messages?.selected,
      'confirmTrash': dialog,
    },
    pages: {
      'MailNavigator': [
        const Cut(
          inClass: state,
          from: 'Mailbox? mailbox;',
          to: 'bool confirmTrash',
        ),
        Cut(
          inClass: state,
          from: 'List<NavEntry<MailRoute>> build()',
          live: [
            LiveEntry('1 => _onePane()', open: panes == 1),
            LiveEntry('2 => _twoPanes()', open: panes == 2),
            LiveEntry('_ => _threePanes()', open: panes == 3),
            LiveEntry('if (confirmTrash)', open: dialog),
          ],
        ),
      ],
      'Where panes comes from: the width of the screen': [
        const Cut(
          file: _rootSource,
          inClass: '_DemoNavigatorState',
          from: 'List<NavEntry<DemoRoute>> build()',
          entry: LiveEntry('child: MailNavigator('),
        ),
        Cut(
          file: _demoSource,
          inClass: 'DemoState',
          from: 'int get panes',
          live: [
            LiveEntry('>= 1200 => 3', open: panes == 3),
            LiveEntry('>= 600 => 2', open: panes == 2),
            LiveEntry('_ => 1', open: panes == 1),
          ],
        ),
      ],
      panes == 1 ? 'With one pane' : 'With $panes panes': [
        switch (panes) {
          1 => Cut(
            inClass: state,
            from: 'List<NavEntry<MailRoute>> _onePane()',
            live: [
              LiveEntry('NavPage(route: const MailboxList()', open: mailboxes),
              LiveEntry('if (mailbox case', open: messages != null),
              LiveEntry('if ((mailbox, message) case', open: message),
            ],
          ),
          2 => Cut(
            inClass: state,
            from: 'List<NavEntry<MailRoute>> _twoPanes()',
            live: [
              LiveEntry('NavPage(route: const MailboxList()', open: mailboxes),
              LiveEntry('if (mailbox case', open: messages != null),
              LiveEntry('MailColumns(', open: message),
            ],
          ),
          _ => Cut(
            inClass: state,
            from: 'List<NavEntry<MailRoute>> _threePanes()',
            live: [
              LiveEntry('mailboxes:', open: mailboxes),
              LiveEntry('messages:', open: messages != null),
              LiveEntry('message:', open: message),
            ],
          ),
        },
      ],
    },
    url: const {
      'MailNavigator': [Cut(inClass: state, from: _applyRoute)],
    },
  );
}

CodeView _feed(OpenPages open) {
  final tab = open.find<FeedTabs>()?.index ?? 0;
  final post = open.find<PostPage>()?.id;
  final settings = open.has<SettingsPage>();
  final (navigator, field, build) = tab == 0
      ? (
          'TimelineNavigator',
          'int? post;',
          Cut(
            inClass: '_TimelineNavigatorState',
            from: 'List<NavEntry<TimelineRoute>> build()',
            live: [
              LiveEntry('NavPage(', open: open.has<TimelinePage>()),
              LiveEntry('if (post case', open: post != null),
            ],
          ),
        )
      : (
          'ProfileNavigator',
          'bool settings',
          Cut(
            inClass: '_ProfileNavigatorState',
            from: 'List<NavEntry<ProfileRoute>> build()',
            live: [
              LiveEntry('const NavPage(', open: open.has<ProfilePage>()),
              LiveEntry('if (settings)', open: settings),
            ],
          ),
        );
  return CodeView(
    file: feedSource,
    state: {'tab': tab, if (tab == 0) 'post': post else 'settings': settings},
    pages: {
      // first, because it is what changes with most taps
      navigator: [Cut(inClass: '_${navigator}State', from: field), build],
      'FeedNavigator': [
        const Cut(inClass: '_FeedNavigatorState', from: 'int tab'),
        Cut(
          inClass: '_FeedNavigatorState',
          from: 'List<NavEntry<FeedRoute>> build()',
          live: [
            LiveEntry(
              'NestedNavigator(',
              containing: 'TimelineTab.new',
              open: tab == 0,
            ),
            LiveEntry(
              'NestedNavigator(',
              containing: 'ProfileTab.new',
              open: tab == 1,
            ),
          ],
        ),
      ],
    },
    url: {
      'FeedNavigator': const [
        Cut(inClass: '_FeedNavigatorState', from: _applyRoute),
      ],
      navigator: [Cut(inClass: '_${navigator}State', from: _applyRoute)],
    },
  );
}
