import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tube_plus_v2/screens/discover/discover_screen.dart';
import 'package:tube_plus_v2/screens/offline/offline_screen.dart';
import 'package:tube_plus_v2/screens/player/player_screen.dart';
import 'package:tube_plus_v2/screens/playlists/playlists_screen.dart';
import 'package:tube_plus_v2/screens/usage/usage_screen.dart';
import 'package:tube_plus_v2/widgets/main_shell.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/discover',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return MainShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/discover',
                builder: (context, state) => const DiscoverScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/player',
                builder: (context, state) => const PlayerScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/playlists',
                builder: (context, state) => const PlaylistsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/offline',
                builder: (context, state) => const OfflineScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/usage',
                builder: (context, state) => const UsageScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
