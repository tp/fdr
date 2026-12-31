import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:fdr/fdr.dart';
import 'package:material_ui/material_ui.dart';

import '../adaptive.dart';
import '../not_found_page.dart';
import 'feed_routes.dart';
import 'posts.dart';

class TimelinePage extends StatefulWidget {
  const TimelinePage({
    super.key,
    required this.initialScroll,
    required this.onScroll,
  });
  final double initialScroll;
  final ValueChanged<double> onScroll;

  @override
  State<TimelinePage> createState() => _TimelinePageState();
}

class _TimelinePageState extends State<TimelinePage> {
  late final ScrollController _controller = ScrollController(
    initialScrollOffset: widget.initialScroll,
  )..addListener(() => widget.onScroll(_controller.offset));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AdaptivePage(
    title: 'Feed',
    controller: _controller,
    slivers: [
      SliverList.builder(
        itemCount: posts.length,
        itemBuilder: (context, i) => _Centered(
          child: RouteLink(
            route: PostAt(posts[i].id),
            builder: (context, open) => InkWell(
              onTap: open,
              child: PostCard(post: posts[i]),
            ),
          ),
        ),
      ),
    ],
  );
}

/// Keeps text and pictures readable on wide screens.
class _Centered extends StatelessWidget {
  const _Centered({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: child,
    ),
  );
}

class PostCard extends StatelessWidget {
  const PostCard({super.key, required this.post});
  final Post post;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = TextStyle(color: theme.colorScheme.onSurfaceVariant);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Row(
            spacing: 10,
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: post.sky,
                foregroundColor: Colors.black87,
                child: Text(post.author[0]),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      post.author,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(post.place, style: muted),
                  ],
                ),
              ),
              Text(post.time, style: muted),
            ],
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(isApple(context) ? 10 : 16),
            child: AspectRatio(
              aspectRatio: 1.6,
              child: PostPicture(post: post),
            ),
          ),
          Text(post.text, style: theme.textTheme.bodyLarge),
          Row(
            spacing: 6,
            children: [
              Icon(
                adaptiveIcon(
                  context,
                  apple: CupertinoIcons.heart,
                  material: Icons.favorite_border,
                ),
                size: 20,
              ),
              Text('${post.likes}', style: muted),
            ],
          ),
        ],
      ),
    );
  }
}

class PostPage extends StatelessWidget {
  const PostPage({super.key, required this.id});
  final int id;

  @override
  Widget build(BuildContext context) {
    final post = postAt(id);
    return AdaptivePage(
      title: 'Post',
      backTitle: 'Feed',
      largeTitle: false,
      slivers: [
        if (post == null)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyPane(
              icon: adaptiveIcon(
                context,
                apple: CupertinoIcons.photo,
                material: Icons.photo_outlined,
              ),
              text: 'There is no post $id.',
            ),
          )
        else ...[
          SliverToBoxAdapter(
            child: _Centered(child: PostCard(post: post)),
          ),
          SliverToBoxAdapter(
            child: _Centered(
              child: Column(
                children: [
                  for (final (author, text) in const [
                    ('Mara Lind', 'Where exactly is this?'),
                    ('Tomas Berg', 'Now I want to go outside.'),
                    ('Priya Raman', 'Those colours!'),
                  ])
                    ListTile(title: Text(author), subtitle: Text(text)),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final mine = [
      for (final post in posts)
        if (post.author == me) post,
    ];
    return AdaptivePage(
      title: 'Profile',
      actions: [
        RouteLink(
          route: const Settings(),
          builder: (context, open) => BarButton(
            label: 'Settings',
            icon: adaptiveIcon(
              context,
              apple: CupertinoIcons.gear,
              material: Icons.settings_outlined,
            ),
            onPressed: open,
          ),
        ),
      ],
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              spacing: 8,
              children: [
                const CircleAvatar(radius: 36, child: Text('N')),
                Text(me, style: Theme.of(context).textTheme.titleLarge),
                Text('${mine.length} posts'),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverGrid.extent(
            maxCrossAxisExtent: 200,
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
            children: [
              for (final post in mine)
                // a post is on the other tab: its route leads there
                RouteLink(
                  route: TimelineTab(PostAt(post.id)),
                  builder: (context, open) => GestureDetector(
                    onTap: open,
                    child: PostPicture(post: post),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.dark, required this.onDark});
  final bool dark;
  final ValueChanged<bool> onDark;

  @override
  Widget build(BuildContext context) => AdaptivePage(
    title: 'Settings',
    backTitle: 'Profile',
    largeTitle: false,
    slivers: [
      SliverToBoxAdapter(
        child: _Centered(
          child: SwitchListTile.adaptive(
            title: const Text('Dark appearance'),
            subtitle: const Text('For this device'),
            value: dark,
            onChanged: onDark,
          ),
        ),
      ),
    ],
  );
}
