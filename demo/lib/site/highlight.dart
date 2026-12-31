import 'package:flutter/widgets.dart';

/// The colours of the code panel, dark enough for small text on
/// [background] and on [open].
abstract final class CodeColors {
  static const background = Color(0xFFFFFFFF);
  static const open = Color(0xFFE1EBFF);
  static const plain = Color(0xFF1F2430);
  static const comment = Color(0xFF55606F);
  static const string = Color(0xFF166534);
  static const keyword = Color(0xFF8B1D7C);
  static const type = Color(0xFF1D4ED8);
  static const literal = Color(0xFF8A4B00);

  static const text = [plain, comment, string, keyword, type, literal];
}

/// Colours enough of Dart to read it; not a parser.
List<TextSpan> highlightDart(String source) {
  final spans = <TextSpan>[];
  var end = 0;
  for (final match in _token.allMatches(source)) {
    final color = switch (match) {
      _ when match.namedGroup('comment') != null => CodeColors.comment,
      _ when match.namedGroup('string') != null => CodeColors.string,
      _ when match.namedGroup('literal') != null => CodeColors.literal,
      _ when match.namedGroup('type') != null => CodeColors.type,
      _ when _keywords.contains(match[0]) => CodeColors.keyword,
      _ => null,
    };
    if (color == null) continue;
    spans
      ..add(TextSpan(text: source.substring(end, match.start)))
      ..add(
        TextSpan(
          text: match[0],
          style: TextStyle(color: color),
        ),
      );
    end = match.end;
  }
  return spans..add(TextSpan(text: source.substring(end)));
}

final _token = RegExp(
  r'(?<comment>//.*)'
  r"|(?<string>'(?:\\.|[^'\\\n])*')"
  r'|(?<literal>@\w+|\b(?:\d+(?:\.\d+)?|true|false|null)\b)'
  r'|(?<type>\b_?[A-Z]\w*|\b(?:int|bool|double|num|void)\b)'
  r'|\b[a-z]\w*\b',
);

const _keywords = {
  'case', 'class', 'const', 'else', 'extends', 'final', 'for', 'get', 'if', //
  'is', 'late', 'required', 'return', 'super', 'switch', 'this', 'var', 'when',
};
