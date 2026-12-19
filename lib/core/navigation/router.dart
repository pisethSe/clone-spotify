import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/search/search_collection.dart';
import '../widgets/feature_page.dart' show choose, notice;
import '../../features/library/playlists.dart';

import '../../features/events/concert_details.dart';
import '../../features/events/live_events.dart';
import '../../features/account/screens.dart';
import '../../features/account/controls.dart';
import '../../features/listening/listening_pages.dart';
import '../../features/studio/capture.dart';
import '../../features/studio/creator_studio.dart';
import '../../features/studio/discovery.dart';
import '../../features/community/social_page.dart';
import '../../features/community/listener_mixes.dart';
import '../../features/community/notifications.dart';
import '../../features/together/friend_activity.dart';
import '../../features/community/people.dart';
import '../../features/community/discussion.dart';
import '../../features/catalog/similar_artists_page.dart';
import '../../features/catalog/artist_page.dart';
import '../../features/artists/artist_pages.dart';
import '../../features/catalog/release_page.dart';
import '../../features/home/following_page.dart';
import '../../features/home/home_page.dart';
import '../../features/home/radio.dart';
import '../../features/home/radio_pages.dart';
import '../../features/library/followed_collection_page.dart';
import '../../features/shared/shared_page.dart';
import '../../features/library/library_page.dart';
import '../../features/library/organizer_page.dart';
import '../../features/library/saved_releases_page.dart';
import '../../features/library/playlist_search_page.dart';
import '../../features/library/playlist_page.dart';
import '../../features/library/recently_played_page.dart';
import '../../features/onboarding/account_setup_page.dart';
import '../../features/onboarding/welcome_page.dart';
import '../../features/profile/profile_pages.dart';
import '../../features/spoken/pages.dart';
import '../../features/player/edit_queue_page.dart';
import '../../features/player/now_playing_page.dart';
import '../../features/player/player_motion.dart';
import '../../features/player/playback_speed_page.dart';
import '../../features/player/preview_queue_page.dart';
import '../../features/player/sleep_timer_page.dart';
import '../../features/player/listening_pages.dart';
import '../../features/podcasts/episode_collection_page.dart';
import '../../features/podcasts/podcast_episode_page.dart';
import '../../features/podcasts/podcast_page.dart';
import '../../features/search/artist_directory_page.dart';
import '../../features/search/recent_searches.dart';
import '../../features/search/search_page.dart';
import '../../features/search/genre_page.dart';
import '../../features/search/podcast_directory_page.dart';

GoRoute _releaseRoute() => GoRoute(
  path: 'release/:releaseId',
  builder: (context, state) => ReleasePage(
    key: ValueKey(state.uri.path),
    id: state.pathParameters['releaseId']!,
  ),
);

GoRoute _artistRoute() => GoRoute(
  path: 'artist/:artistId',
  builder: (context, state) => ArtistPage(
    key: ValueKey(state.uri.path),
    id: state.pathParameters['artistId']!,
  ),
  routes: [
    for (final section in artistSections)
      GoRoute(
        path: section,
        builder: (_, state) => ArtistSection(
          state.pathParameters['artistId']!,
          section,
          key: ValueKey(state.uri.toString()),
        ),
      ),
    GoRoute(
      path: 'similar',
      builder: (context, state) =>
          SimilarArtistsPage(id: state.pathParameters['artistId']!),
    ),
  ],
);

GoRoute _podcastRoute({String? parentPath}) => GoRoute(
  path: 'podcast/:id',
  builder: (context, state) => PodcastPage(
    key: ValueKey(state.pathParameters['id']),
    id: state.pathParameters['id']!,
    parentPath: parentPath,
  ),
  routes: [
    GoRoute(
      path: 'episode/:episodeId',
      builder: (context, state) => PodcastEpisodePage(
        key: ValueKey(state.uri.path),
        showId: state.pathParameters['id']!,
        episodeId: state.pathParameters['episodeId']!,
        parentPath: parentPath,
      ),
    ),
  ],
);

GoRoute _episodeListRoute({
  required String path,
  required String title,
  String? showParent,
}) => GoRoute(
  path: 'show/:showId/:episodeId',
  builder: (context, state) => PodcastEpisodePage(
    key: ValueKey(state.uri.path),
    showId: state.pathParameters['showId']!,
    episodeId: state.pathParameters['episodeId']!,
    episodeList: (path: path, title: title),
    parentPath: showParent,
  ),
);

GoRouter createSidewaveRouter({
  required bool Function() hasCompletedSetup,
  String? initial,
  bool signedIn = false,
}) => GoRouter(
  initialLocation: initial,
  overridePlatformDefaultLocation: initial != null,
  redirect: (context, state) {
    if (!signedIn && state.uri.path.startsWith('/privacy')) return '/login';
    if (signedIn &&
        [
          '/',
          '/welcome',
          '/signup',
          '/register',
          '/login',
          '/recover',
          '/deleted',
        ].contains(state.uri.path)) {
      return hasCompletedSetup() ? '/home' : '/setup';
    }
    return null;
  },
  routes: [
    GoRoute(
      path: '/',
      redirect: (context, state) => hasCompletedSetup() ? '/home' : '/welcome',
    ),
    GoRoute(
      path: '/recover',
      builder: (_, s) =>
          RecoveryPage(email: s.extra is String ? s.extra as String : ''),
    ),
    GoRoute(
      path: '/deleted',
      builder: (_, s) =>
          DeletedPage(cleanup: s.uri.queryParameters['cleanup'] == '1'),
    ),
    for (final page in ['privacy', 'privacy/export', 'privacy/delete'])
      GoRoute(
        path: '/$page',
        builder: (_, s) => PrivacyPage(page, key: s.pageKey),
      ),
    GoRoute(path: '/login', builder: (_, _) => const SignInPage(create: false)),
    GoRoute(
      path: '/register',
      builder: (_, _) => const SignInPage(create: true),
    ),
    GoRoute(path: '/welcome', builder: (context, state) => const WelcomePage()),
    GoRoute(path: '/tour', builder: (context, state) => const TourPage()),
    GoRoute(
      path: '/profile/start',
      builder: (context, state) => const ProfilePage(firstRun: true),
    ),
    GoRoute(path: '/profile', builder: (context, state) => const ProfilePage()),
    GoRoute(
      path: '/settings',
      builder: (context, state) => const SettingsPage(),
    ),
    GoRoute(
      path: '/setup',
      builder: (context, state) => const AccountSetupPage(),
    ),
    GoRoute(
      path: '/notification-settings',
      builder: (_, _) => const NotificationSettingsPage(),
    ),
    GoRoute(
      path: '/community/:view',
      builder: (_, state) => SocialPage(
        state.pathParameters['view']!,
        state.uri.queryParameters,
        key: ValueKey(state.uri.toString()),
      ),
    ),
    GoRoute(
      path: '/chat',
      builder: (_, state) =>
          PeoplePage('chat', state.uri.queryParameters, key: state.pageKey),
    ),
    GoRoute(
      path: '/invite',
      builder: (_, state) =>
          PeoplePage('invite', state.uri.queryParameters, key: state.pageKey),
    ),
    GoRoute(
      path: '/mix',
      builder: (_, state) =>
          PeoplePage('mix', state.uri.queryParameters, key: state.pageKey),
    ),
    GoRoute(
      path: '/comments',
      builder: (_, state) => DiscussionPage(
        'comments',
        state.uri.queryParameters,
        key: state.pageKey,
      ),
    ),
    GoRoute(
      path: '/rating',
      builder: (_, state) => DiscussionPage(
        'rating',
        state.uri.queryParameters,
        key: state.pageKey,
      ),
    ),
    GoRoute(
      path: '/feedback',
      builder: (_, state) => DiscussionPage(
        'feedback',
        state.uri.queryParameters,
        key: state.pageKey,
      ),
    ),
    GoRoute(
      path: '/feedback-received',
      builder: (_, state) => DiscussionPage(
        'feedback-received',
        state.uri.queryParameters,
        key: state.pageKey,
      ),
    ),
    for (final name in ['person', 'listeners'])
      GoRoute(
        path: '/library/$name',
        builder: (context, state) => _withTabs(
          context,
          2,
          PeoplePage(name, state.uri.queryParameters, key: state.pageKey),
        ),
      ),
    GoRoute(
      path: '/splash',
      builder: (context, state) => GestureDetector(
        onTap: () => context.go('/welcome'),
        child: const SplashView(),
      ),
    ),
    for (final name in [
      'signup',
      'plans',
      'plus',
      'membership',
      'confirmed',
      'notifications',
      'downloads',
      'offline',
      'activity',
      'goal',
      'widgets',
    ])
      GoRoute(
        path: '/$name',
        builder: (context, state) {
          final page = ListeningPage(name, key: state.pageKey);
          return switch (name) {
            'downloads' || 'offline' => _withTabs(context, 2, page),
            'activity' => _withTabs(context, 0, page),
            _ => page,
          };
        },
      ),
    GoRoute(
      path: '/studio',
      builder: (_, state) => CreatorStudio(key: state.pageKey),
    ),
    GoRoute(
      path: '/studio/:id',
      builder: (_, state) => CreatorStudio(
        key: state.pageKey,
        id: int.tryParse(state.pathParameters['id'] ?? ''),
        report: int.tryParse(state.uri.queryParameters['report'] ?? ''),
      ),
    ),
    for (final name in [
      'record',
      'video-recorder',
      'trim',
      'style',
      'upload',
      'scan',
    ])
      GoRoute(
        path: '/$name',
        builder: (_, state) => CapturePage(name, key: state.pageKey),
      ),
    for (final name in [
      'story',
      'video',
      'ask',
      'calendar',
      'devices',
      'session',
    ])
      GoRoute(
        path: '/$name',
        builder: (_, state) =>
            DiscoveryPage(name, state.uri.queryParameters, key: state.pageKey),
      ),
    GoRoute(
      path: '/listen/:id',
      builder: (_, s) =>
          VoicePage(s.pathParameters['id']!, key: ValueKey(s.uri.toString())),
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigation) =>
          _MainShell(navigation: navigation),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/home',
              builder: (context, state) => const HomePage(),
              routes: [
                GoRoute(
                  path: 'rotation',
                  builder: (_, _) => const RotationPage(),
                ),
                for (final section in mixSections)
                  GoRoute(
                    path: 'listeners/$section',
                    builder: (_, s) => ListenerMixPage(
                      section,
                      s.uri.queryParameters,
                      key: s.pageKey,
                    ),
                  ),
                GoRoute(
                  path: 'spoken',
                  builder: (_, _) => const SpokenHub(),
                  routes: [
                    GoRoute(
                      path: 'book/:id',
                      builder: (_, s) => BookPage(s.pathParameters['id']!),
                    ),
                    GoRoute(
                      path: 'bookmarks',
                      builder: (_, _) => const BookmarksPage(),
                    ),
                  ],
                ),
                GoRoute(
                  path: 'for-you',
                  builder: (_, _) => const DiscoveryHub(),
                  routes: [
                    GoRoute(path: 'tune', builder: (_, _) => const TastePage()),
                    for (final kind in StationKind.values)
                      GoRoute(
                        path: kind.name,
                        builder: (_, s) => StationPage(
                          kind,
                          s.uri.queryParameters['seed'] ?? '',
                          key: ValueKey(s.uri.toString()),
                        ),
                      ),
                  ],
                ),
                GoRoute(
                  path: 'daily',
                  builder: (_, state) => const ArtistMixPage.daily(),
                ),
                GoRoute(
                  path: 'mix/:track',
                  builder: (_, state) =>
                      ArtistMixPage(state.pathParameters['track']!),
                ),
                GoRoute(
                  path: 'messages',
                  builder: (_, state) => PeoplePage(
                    'messages',
                    state.uri.queryParameters,
                    key: state.pageKey,
                  ),
                ),
                _releaseRoute(),
                _artistRoute(),
                _podcastRoute(),
                GoRoute(
                  path: 'release-alerts',
                  builder: (_, _) => const ReleaseInbox(),
                ),
                GoRoute(
                  path: 'following',
                  builder: (context, state) => const FollowingPage(),
                  routes: [
                    _releaseRoute(),
                    _podcastRoute(parentPath: FollowingPage.path),
                    _episodeListRoute(
                      path: FollowingPage.path,
                      title: 'Following',
                      showParent: FollowingPage.path,
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/search',
              builder: (context, state) => SearchPage(
                initialQuery: state.uri.queryParameters['q'] ?? '',
              ),
              routes: [
                _podcastRoute(),
                GoRoute(
                  path: 'events',
                  builder: (_, _) => const LiveEvents(),
                  routes: [
                    GoRoute(
                      path: 'saved',
                      builder: (_, _) => const SavedEventsPage(),
                    ),
                    GoRoute(
                      path: 'venue/:id',
                      builder: (_, state) =>
                          VenuePage(id: state.pathParameters['id']!),
                    ),
                    GoRoute(
                      path: 'tour/:id',
                      builder: (_, state) =>
                          TourDates(id: state.pathParameters['id']!),
                    ),
                    GoRoute(
                      path: ':id',
                      builder: (_, state) =>
                          ConcertDetails(id: state.pathParameters['id']!),
                    ),
                  ],
                ),
                _episodeListRoute(path: '/search', title: 'Search'),
                GoRoute(
                  path: 'mood/:id',
                  builder: (_, state) => SearchCollection(
                    id: state.pathParameters['id']!,
                    isMood: true,
                  ),
                ),
                GoRoute(
                  path: 'album/:id',
                  builder: (_, state) => SearchCollection(
                    id: state.pathParameters['id']!,
                    isMood: false,
                  ),
                ),
                GoRoute(
                  path: 'recent',
                  builder: (context, state) => const RecentSearchesPage(),
                ),
                _releaseRoute(),
                _artistRoute(),
                GoRoute(
                  path: 'artists',
                  builder: (context, state) => const ArtistDirectoryPage(),
                ),
                GoRoute(
                  path: 'genre/:slug',
                  builder: (context, state) =>
                      GenrePage(slug: state.pathParameters['slug']!),
                  routes: [_releaseRoute()],
                ),
                GoRoute(
                  path: 'podcasts',
                  builder: (context, state) => const PodcastDirectoryPage(),
                  routes: [
                    _podcastRoute(parentPath: PodcastDirectoryPage.path),
                  ],
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/library',
              builder: (context, state) => const LibraryPage(),
              routes: [
                _releaseRoute(),
                _artistRoute(),
                GoRoute(
                  path: 'organize',
                  builder: (_, _) => const OrganizerPage(),
                ),
                GoRoute(
                  path: 'shared',
                  builder: (_, _) => const SharedPage(),
                  routes: [
                    GoRoute(
                      path: ':id',
                      builder: (_, state) =>
                          SharedPage(id: state.pathParameters['id']),
                    ),
                  ],
                ),
                GoRoute(
                  path: 'saved',
                  builder: (context, state) => const SavedReleasesPage(),
                  routes: [_releaseRoute()],
                ),
                GoRoute(
                  path: 'history',
                  builder: (context, state) => const RecentlyPlayedPage(),
                  routes: [_releaseRoute()],
                ),
                GoRoute(
                  path: 'artists',
                  builder: (context, state) => const FollowedCollectionPage(
                    collection: FollowedCollection.artists,
                  ),
                ),
                _podcastRoute(),
                GoRoute(
                  path: 'podcasts',
                  builder: (context, state) => const FollowedCollectionPage(
                    collection: FollowedCollection.podcasts,
                  ),
                  routes: [
                    for (final collection in EpisodeCollection.values)
                      GoRoute(
                        path: collection.segment,
                        builder: (context, state) =>
                            EpisodeCollectionPage(collection: collection),
                        routes: [
                          _episodeListRoute(
                            path: collection.path,
                            title: collection.title,
                          ),
                        ],
                      ),
                  ],
                ),
                GoRoute(
                  path: 'playlist/:id',
                  builder: (context, state) =>
                      PlaylistPage(id: state.pathParameters['id']!),
                  routes: [
                    GoRoute(
                      path: 'find',
                      builder: (context, state) =>
                          PlaylistSearchPage(id: state.pathParameters['id']!),
                      routes: [_releaseRoute()],
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: '/release/:id',
      redirect: (context, state) =>
          '/home/release/${state.pathParameters['id']!}',
    ),
    GoRoute(
      path: '/now-playing/lyrics',
      pageBuilder: (context, state) =>
          playerSheet(context, state, const LyricsPage()),
    ),
    GoRoute(path: '/now-playing/sound', builder: (_, _) => const SoundPage()),
    GoRoute(
      path: '/friend-activity',
      builder: (_, _) => const FriendActivityPage(),
    ),
    GoRoute(path: '/listening-stats', builder: (_, _) => const StatsPage()),
    GoRoute(
      path: '/now-playing',
      pageBuilder: (context, state) => PlayerPage(
        key: state.pageKey,
        reduced: MediaQuery.disableAnimationsOf(context),
        child: const NowPlayingPage(),
      ),
    ),
    GoRoute(
      path: PlaybackSpeedPage.path,
      pageBuilder: (context, state) =>
          playerSheet(context, state, const PlaybackSpeedPage()),
    ),
    GoRoute(
      path: PreviewQueuePage.path,
      pageBuilder: (context, state) {
        final overlay = state.extra == 'overPlayer';
        return playerSheet(
          context,
          state,
          PreviewQueuePage(overlay: overlay),
          overlay: overlay,
        );
      },
    ),
    GoRoute(
      path: SleepTimerPage.path,
      pageBuilder: (context, state) =>
          playerSheet(context, state, const SleepTimerPage()),
    ),
    GoRoute(
      path: EditQueuePage.path,
      builder: (context, state) => const EditQueuePage(),
    ),
  ],
);

// Full-screen flows can open these pages while the original tab shell is still mounted.
Widget _withTabs(BuildContext context, int index, Widget body) => Scaffold(
  body: body,
  bottomNavigationBar: NavigationBar(
    selectedIndex: index,
    destinations: _destinations,
    onDestinationSelected: (i) {
      if (i > 2) {
        _extraAction(context, i);
        return;
      }
      context.go(const ['/home', '/search', '/library'][i]);
    },
  ),
);

class _MainShell extends StatelessWidget {
  const _MainShell({required this.navigation});

  final StatefulNavigationShell navigation;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigation,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SpokenBar(),
          NavigationBar(
            selectedIndex: navigation.currentIndex,
            onDestinationSelected: (index) {
              FocusManager.instance.primaryFocus?.unfocus();
              if (index > 2) {
                _extraAction(context, index);
                return;
              }
              navigation.goBranch(
                index,
                initialLocation: index == navigation.currentIndex,
              );
            },
            destinations: _destinations,
          ),
        ],
      ),
    );
  }
}

Future<void> _extraAction(BuildContext context, int index) async {
  if (index == 3) {
    context.push('/membership');
    return;
  }
  final pick = await choose(
    context,
    'Create something',
    ['Playlist', 'Shared playlist', 'Record a clip'],
    icons: [
      Icons.library_music_outlined,
      Icons.group_add_outlined,
      Icons.mic_none_rounded,
    ],
  );
  if (!context.mounted || pick == null) return;
  if (pick == 1) {
    context.push('/library/shared');
    return;
  }
  if (pick == 2) {
    context.push('/record');
    return;
  }
  final container = ProviderScope.containerOf(context);
  if (container.read(playlistsProvider).length >= maxPlaylists) {
    notice(context, 'Playlist limit reached.');
    return;
  }
  final name = await promptPlaylistName(context);
  if (name == null || !context.mounted) return;
  final id = container.read(playlistsProvider.notifier).create(name);
  if (id != null) {
    context.push('/library/playlist/$id');
  }
}

const _destinations = [
  NavigationDestination(
    icon: Icon(Icons.home_outlined),
    selectedIcon: Icon(Icons.home_rounded),
    label: 'Home',
  ),
  NavigationDestination(icon: Icon(Icons.search_rounded), label: 'Search'),
  NavigationDestination(
    icon: Icon(Icons.bookmarks_outlined),
    selectedIcon: Icon(Icons.bookmarks_rounded),
    label: 'Library',
  ),
  NavigationDestination(
    icon: Icon(Icons.workspace_premium_outlined),
    label: 'Premium',
  ),
  NavigationDestination(icon: Icon(Icons.add_rounded), label: 'Create'),
];
