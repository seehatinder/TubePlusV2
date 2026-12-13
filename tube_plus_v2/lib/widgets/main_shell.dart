import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tube_plus_v2/providers/tubepulse_providers.dart';
import 'package:tube_plus_v2/widgets/mini_player_bar.dart';
import 'package:tube_plus_v2/widgets/youtube_iframe_player.dart';

class _NavItem {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

const List<_NavItem> _navItems = [
  _NavItem(
    label: 'Discover',
    icon: Icons.search_outlined,
    selectedIcon: Icons.search_rounded,
  ),
  _NavItem(
    label: 'Player',
    icon: Icons.play_circle_outline,
    selectedIcon: Icons.play_circle_rounded,
  ),
  _NavItem(
    label: 'Playlists',
    icon: Icons.queue_music_outlined,
    selectedIcon: Icons.queue_music_rounded,
  ),
  _NavItem(
    label: 'Offline',
    icon: Icons.download_for_offline_outlined,
    selectedIcon: Icons.download_for_offline_rounded,
  ),
  _NavItem(
    label: 'Usage',
    icon: Icons.data_usage_outlined,
    selectedIcon: Icons.data_usage_rounded,
  ),
];

class MainShell extends ConsumerWidget {
  const MainShell({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  static const int _playerBranchIndex = 1;
  static const int _offlineBranchIndex = 3;

  void _onSelectBranch(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<SnackBarNotice?>(snackBarNoticeProvider, (previous, next) {
      if (next == null || next.id == previous?.id) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      if (messenger == null) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(next.message),
            action: next.showOfflineAction
                ? SnackBarAction(
                    label: 'Offline',
                    onPressed: () => _onSelectBranch(_offlineBranchIndex),
                  )
                : null,
          ),
        );
    });

    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final player = ref.watch(playerProvider);
    final showMiniPlayer = player.queue.isNotEmpty &&
        navigationShell.currentIndex != _playerBranchIndex;
    final showingVisibleVideoOnPlayer =
        navigationShell.currentIndex == _playerBranchIndex &&
        !player.dataSaverPreset.isAudioOnly;
    final mountBackgroundIframe = player.useYouTubeIframe &&
        player.iframeVideoId != null &&
        !showingVisibleVideoOnPlayer;

    final navLabelStyle = (textTheme.labelSmall ?? const TextStyle()).copyWith(
      fontSize: 11,
      letterSpacing: 0,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isExpanded = constraints.maxWidth >= 600;

        if (!isExpanded) {
          return Scaffold(
            body: SafeArea(
              bottom: false,
              child: Stack(
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: navigationShell,
                    ),
                  ),
                  if (mountBackgroundIframe)
                    Positioned(
                      top: 0,
                      left: 0,
                      child: TubePulseYouTubeIframe(
                        videoId: player.iframeVideoId!,
                        visibleVideo: false,
                      ),
                    ),
                ],
              ),
            ),
            bottomNavigationBar: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (showMiniPlayer)
                  MiniPlayerBar(
                    onOpenPlayer: () => _onSelectBranch(_playerBranchIndex),
                  ),
                NavigationBarTheme(
                  data: NavigationBarTheme.of(context).copyWith(
                    labelTextStyle: WidgetStateProperty.resolveWith((states) {
                      final selected = states.contains(WidgetState.selected);
                      return navLabelStyle.copyWith(
                        color: selected
                            ? colorScheme.onSurface
                            : colorScheme.onSurfaceVariant,
                      );
                    }),
                  ),
                  child: NavigationBar(
                    backgroundColor: colorScheme.surfaceContainer,
                    selectedIndex: navigationShell.currentIndex,
                    labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                    onDestinationSelected: _onSelectBranch,
                    destinations: [
                      for (final item in _navItems)
                        NavigationDestination(
                          icon: Icon(item.icon),
                          selectedIcon: Icon(item.selectedIcon),
                          label: item.label,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        return Scaffold(
          body: SafeArea(
            child: Stack(
              children: [
                Row(
                  children: [
                    NavigationRail(
                      backgroundColor: colorScheme.surfaceContainer,
                      selectedIndex: navigationShell.currentIndex,
                      labelType: NavigationRailLabelType.all,
                      onDestinationSelected: _onSelectBranch,
                      destinations: [
                        for (final item in _navItems)
                          NavigationRailDestination(
                            icon: Icon(item.icon),
                            selectedIcon: Icon(item.selectedIcon),
                            label: Text(
                              item.label,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: navLabelStyle,
                            ),
                          ),
                      ],
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Expanded(
                            child: Center(
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 760),
                                child: navigationShell,
                              ),
                            ),
                          ),
                          if (showMiniPlayer)
                            Center(
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 760),
                                child: MiniPlayerBar(
                                  onOpenPlayer: () =>
                                      _onSelectBranch(_playerBranchIndex),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (mountBackgroundIframe)
                  Positioned(
                    top: 0,
                    left: 0,
                    child: TubePulseYouTubeIframe(
                      videoId: player.iframeVideoId!,
                      visibleVideo: false,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
