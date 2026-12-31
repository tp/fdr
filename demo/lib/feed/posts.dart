import 'package:material_ui/material_ui.dart';

class Post {
  const Post(this.id, this.author, this.text, this.place);
  final int id;
  final String author;
  final String text;
  final String place;

  int get likes => 3 + (id * 37) % 90;
  String get time => id == 1 ? 'now' : '${id * 7 ~/ 5 + 1} min';

  /// The colours of the drawn picture; no photos are bundled.
  Color get sky => HSLColor.fromAHSL(1, (id * 47) % 360, 0.55, 0.72).toColor();
  Color get land =>
      HSLColor.fromAHSL(1, (id * 47 + 40) % 360, 0.45, 0.42).toColor();
}

/// Who is signed in; their posts are on the profile tab.
const me = 'Noor Haddad';

const _authors = [
  'Elif Arslan',
  me,
  'Tomas Berg',
  'Mara Lind',
  'Priya Raman',
  'Jonas Okafor',
];

const _posts = [
  ('First light over the ridge. Worth the cold fingers.', 'North Ridge'),
  ('Found the quiet path along the river again.', 'River Walk'),
  ('The bakery has cardamom buns today. You have an hour.', 'Old Town'),
  ('Rain all morning, then this.', 'Harbour'),
  ('New lamp for the reading corner. Everything else is old.', 'Home'),
  ('Halfway up, and the map says it gets steeper.', 'Stone Pass'),
  ('The tomatoes have opinions about the weather.', 'Garden bed 14'),
];

/// 42 posts, the same ones on every load, so a URL to one keeps working.
final posts = [
  for (var id = 1; id <= 42; id++)
    Post(
      id,
      _authors[id % _authors.length],
      _posts[id % _posts.length].$1,
      _posts[id % _posts.length].$2,
    ),
];

Post? postAt(int id) => id >= 1 && id <= posts.length ? posts[id - 1] : null;

/// A landscape in the post's colours.
class PostPicture extends StatelessWidget {
  const PostPicture({super.key, required this.post});
  final Post post;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _Landscape(post), child: const SizedBox.expand());
}

class _Landscape extends CustomPainter {
  const _Landscape(this.post);
  final Post post;

  @override
  void paint(Canvas canvas, Size size) {
    final Size(:width, :height) = size;
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..color = post.sky);
    canvas.drawCircle(
      Offset(width * (0.2 + (post.id * 13 % 60) / 100), height * 0.32),
      height * 0.1,
      Paint()..color = Colors.white.withValues(alpha: 0.8),
    );
    for (var layer = 0; layer < 3; layer++) {
      final base = height * (0.5 + layer * 0.16);
      final shift = (post.id * 29 + layer * 41) % 100 / 100;
      final hills = Path()
        ..moveTo(0, height)
        ..lineTo(0, base + height * 0.12 * shift)
        ..cubicTo(
          width * 0.3,
          base - height * 0.2 * shift,
          width * (0.4 + 0.3 * shift),
          base + height * 0.18,
          width,
          base - height * 0.06 * shift,
        )
        ..lineTo(width, height)
        ..close();
      canvas.drawPath(
        hills,
        Paint()..color = Color.lerp(post.sky, post.land, (layer + 1) / 3)!,
      );
    }
  }

  @override
  bool shouldRepaint(_Landscape oldDelegate) => oldDelegate.post != post;
}
