/// A part of a class body in a source file: the member that starts with
/// [from], everything from there to the member that starts with [to], or
/// only the [entry] inside the member.
///
/// Nothing is copied or marked in the source: a member ends where its
/// brackets close. A cut that no longer matches throws, and a test makes
/// every cut.
class const Cut({
  required final String inClass,
  required final String from,
  final String? to,
  final LiveEntry? entry,
  final List<LiveEntry> live = const [],

  /// Where the class is, unless it is in the file of the view.
  final String? file,
});

/// A list entry or argument inside a [Cut], highlighted while it is [open]:
/// the first one that starts with [start] and contains [containing].
class const LiveEntry(
  final String start, {
  final String containing = '',
  final bool open = false,
});

/// The lines of a cut, without the indentation they share, and the indexes
/// of those that belong to an open entry.
class const Excerpt(final List<String> lines, final Set<int> open);

Excerpt cut(String source, Cut cut) {
  final all = source.split('\n');
  final top = all.indexWhere((line) => line.startsWith('class ${cut.inClass}'));
  if (top < 0) throw StateError('No class ${cut.inClass}');
  final body = all.sublist(top, all.indexOf('}', top) + 1);

  int member(String text) {
    final index = body.indexWhere((line) => line.startsWith('  $text'));
    if (index < 0) throw StateError('No "$text" in ${cut.inClass}');
    return index;
  }

  var start = member(cut.from);
  final end = _endOf(body, member(cut.to ?? cut.from));
  while (body[start - 1].startsWith('  ///')) {
    start--;
  }
  var lines = _dedent(body.sublist(start, end + 1), 2);
  if (cut.entry case final entry?) {
    final (first, last) = _entry(lines, entry);
    final indent = lines[first].length - lines[first].trimLeft().length;
    lines = _dedent(lines.sublist(first, last + 1), indent);
  }

  final open = <int>{};
  for (final entry in cut.live) {
    final (first, last) = _entry(lines, entry);
    if (entry.open) open.addAll([for (var i = first; i <= last; i++) i]);
  }
  return Excerpt(lines, open);
}

List<String> _dedent(List<String> lines, int indent) => [
  for (final line in lines) line.isEmpty ? line : line.substring(indent),
];

(int, int) _entry(List<String> lines, LiveEntry entry) {
  for (final (first, line) in lines.indexed) {
    if (!line.trimLeft().startsWith(entry.start)) continue;
    final last = _endOf(lines, first);
    final text = lines.sublist(first, last + 1).join('\n');
    if (text.contains(entry.containing)) return (first, last);
  }
  throw StateError('No entry "${entry.start}" with "${entry.containing}"');
}

/// The line on which what starts on line [start] ends: all brackets are
/// closed, and it ends like a statement, a body or a list entry.
int _endOf(List<String> lines, int start) {
  var depth = 0;
  for (var i = start; i < lines.length; i++) {
    final code = lines[i].split('//').first.trimRight();
    depth += _opening.allMatches(code).length;
    depth -= _closing.allMatches(code).length;
    if (depth <= 0 && _ending.hasMatch(code)) return i;
  }
  throw StateError('No end of "${lines[start]}"');
}

final _opening = RegExp(r'[(\[{]');
final _closing = RegExp(r'[)\]}]');
final _ending = RegExp(r'[;,}]$');
