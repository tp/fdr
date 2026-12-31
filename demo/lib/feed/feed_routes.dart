//   /feed                    the feed
//   /feed/posts/12           post 12
//   /feed/profile            the profile tab
//   /feed/profile/settings   the settings, on the profile tab's stack
import 'package:fdr/fdr.dart';

sealed class FeedRoute extends NavRoute {
  const FeedRoute();

  static FeedRoute fromUrl(Url url) => switch (url.segments) {
    ['profile', ...] => ProfileTab(ProfileRoute.fromUrl(url.rest(1))),
    _ => TimelineTab(TimelineRoute.fromUrl(url)),
  };

  @override
  Url toUrl() => switch (this) {
    TimelineTab(:final route) => route.toUrl(),
    ProfileTab(:final route) => const Url(['profile']) + route.toUrl(),
  };
}

final class const TimelineTab([final TimelineRoute route = const Timeline()])
    extends FeedRoute;

final class const ProfileTab([final ProfileRoute route = const Profile()])
    extends FeedRoute;

sealed class TimelineRoute extends NavRoute {
  const TimelineRoute();

  static TimelineRoute fromUrl(Url url) => switch (url.segments) {
    [] => const Timeline(),
    ['posts', final int id] => PostAt(id),
    _ => throw NotFound(url),
  };

  @override
  Url toUrl() => switch (this) {
    Timeline() => const Url([]),
    PostAt(:final id) => Url(['posts', id]),
  };
}

final class const Timeline() extends TimelineRoute;

final class const PostAt(final int id) extends TimelineRoute;

sealed class ProfileRoute extends NavRoute {
  const ProfileRoute();

  static ProfileRoute fromUrl(Url url) => switch (url.segments) {
    [] => const Profile(),
    ['settings'] => const Settings(),
    _ => throw NotFound(url),
  };

  @override
  Url toUrl() => switch (this) {
    Profile() => const Url([]),
    Settings() => const Url(['settings']),
  };
}

final class const Profile() extends ProfileRoute;

final class const Settings() extends ProfileRoute;
