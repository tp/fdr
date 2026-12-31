import 'package:flutter/foundation.dart';

enum Mailbox {
  inbox('Inbox'),
  archive('Archive'),
  sent('Sent'),
  trash('Trash');

  const Mailbox(this.label);
  final String label;
}

class Message {
  Message(
    this.id, {
    this.mailbox = Mailbox.inbox,
    this.unread = false,
    required this.from,
    this.to = 'me',
    required this.time,
    required this.subject,
    required this.body,
  });

  final int id;
  Mailbox mailbox;
  bool unread;
  final String from;
  final String to;
  final String time;
  final String subject;
  final String body;

  String get preview => body.replaceAll('\n\n', ' ');
}

/// The mail, in memory: a reload brings everything back.
class MailStore extends ChangeNotifier {
  final List<Message> _messages = _sampleMessages();

  List<Message> messages(Mailbox mailbox, {bool unreadOnly = false}) => [
    for (final message in _messages)
      if (message.mailbox == mailbox && (message.unread || !unreadOnly))
        message,
  ];

  Message? message(int id) {
    for (final message in _messages) {
      if (message.id == id) return message;
    }
    return null;
  }

  int unread(Mailbox mailbox) => messages(mailbox, unreadOnly: true).length;

  void setUnread(Message message, bool unread) {
    message.unread = unread;
    notifyListeners();
  }

  void move(Message message, Mailbox mailbox) {
    message.mailbox = mailbox;
    notifyListeners();
  }
}

List<Message> _sampleMessages() => [
  Message(
    1,
    unread: true,
    from: 'Mara Lind',
    time: '9:32',
    subject: 'Cabin weekend: who brings what',
    body:
        'Hi all,\n\nthe cabin is ours from Friday at four. There is a stove, a '
        'big table and exactly one sharp knife, so please bring your own if '
        'you plan to cook.\n\nI have started a list: Jonas takes the maps, '
        'Priya the coffee, and I bring the lamps. Reply with what you can '
        'carry and I will add it.\n\nThe last bit of the road is gravel. Drive '
        'slowly, and call me if you end up at the lake: that is one turn too '
        'far.\n\nMara',
  ),
  Message(
    2,
    unread: true,
    from: 'Jonas Okafor',
    time: '8:57',
    subject: 'Notes from the workshop',
    body:
        'Hello,\n\nthank you for coming yesterday. The three points we agreed '
        'on:\n\n1. The first screen shows one thing, not five.\n\n2. Every '
        'screen has an address, so a colleague can be sent straight to it.\n\n'
        '3. Going back always means the same thing.\n\nI will bring a first '
        'sketch on Thursday.\n\nJonas',
  ),
  Message(
    3,
    from: 'Priya Raman',
    time: '8:15',
    subject: 'The same message, three layouts',
    body:
        'Hi,\n\nyou asked how one message can look right on a phone, a tablet '
        'and a desktop. Nothing special happens here: the app keeps which '
        'mailbox and which message are open, and nothing else.\n\nWith room '
        'for one pane, that state becomes a stack of three pages. With room '
        'for two or three, it becomes one page with columns.\n\nTry it: keep '
        'this message open and switch the device above, or make the desktop '
        'window narrower. The address stays the same too.\n\nPriya',
  ),
  Message(
    4,
    unread: true,
    from: 'Garden Club',
    time: 'Yesterday',
    subject: 'Seed swap on Saturday',
    body:
        'Dear members,\n\nthe seed swap starts at ten in the greenhouse. Bring '
        'labelled bags, please; last year\'s mystery beans turned out to be '
        'pumpkins.\n\nThere will be soup.\n\nYour Garden Club',
  ),
  Message(
    5,
    from: 'Tomas Berg',
    time: 'Yesterday',
    subject: 'Re: Bike repair',
    body:
        'The chain is on again and the brakes are adjusted. The rear light '
        'only needed a new battery.\n\nYou can pick it up any day after five. '
        'It is the green one next to the door.\n\nTomas',
  ),
  Message(
    6,
    from: 'City Library',
    time: 'Monday',
    subject: 'Your reservation is ready',
    body:
        'The book you reserved, "A Short History of Maps", is ready at the '
        'front desk. We keep it for seven days.\n\nOpening hours are ten to '
        'seven, on Saturdays until two.',
  ),
  Message(
    7,
    from: 'Elif Arslan',
    time: 'Monday',
    subject: 'Photos from the coast',
    body:
        'I finally sorted the photos. The one with the lighthouse is the best, '
        'even though somebody\'s thumb is in it.\n\nShall we print a few for '
        'the hallway?\n\nElif',
  ),
  Message(
    8,
    unread: true,
    from: 'Choir Office',
    time: 'Sunday',
    subject: 'Rehearsal moves to room 204',
    body:
        'Room 101 is being painted, so we sing in 204 for the next two weeks. '
        'It has a better piano anyway.\n\nPlease bring the blue folder.',
  ),
  Message(
    9,
    from: 'Noor Haddad',
    time: 'Sunday',
    subject: 'Recipe: lentil soup',
    body:
        'Two onions, a carrot, red lentils, cumin, and a lemon at the very '
        'end. Do not skip the lemon.\n\nIt takes half an hour, or a whole '
        'evening with company.\n\nNoor',
  ),
  Message(
    10,
    from: 'Mara Lind',
    time: 'Saturday',
    subject: 'Train times',
    body:
        'The 7:42 is direct. The 8:10 is cheaper but changes twice, and the '
        'second change is four minutes.\n\nI vote for the direct one.\n\nMara',
  ),
  Message(
    11,
    mailbox: Mailbox.archive,
    from: 'Jonas Okafor',
    time: '12 May',
    subject: 'Agenda for Thursday',
    body: 'One hour, two topics, no slides.\n\nJonas',
  ),
  Message(
    12,
    mailbox: Mailbox.archive,
    from: 'Garden Club',
    time: '3 May',
    subject: 'Welcome',
    body: 'Welcome to the Garden Club. Your bed is number 14, by the wall.',
  ),
  Message(
    13,
    mailbox: Mailbox.sent,
    from: 'me',
    to: 'Tomas Berg',
    time: 'Tuesday',
    subject: 'Bike repair',
    body:
        'Hi Tomas,\n\nthe chain came off again and the rear light is dead. '
        'Could you have a look this week?\n\nThanks!',
  ),
  Message(
    14,
    mailbox: Mailbox.sent,
    from: 'me',
    to: 'Mara Lind',
    time: 'Monday',
    subject: 'Re: Cabin weekend',
    body: 'I am in. I can bring bread, a pan and a sharp knife.',
  ),
];
