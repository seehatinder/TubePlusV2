import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tube_plus_v2/models/tubepulse_models.dart';
import 'package:tube_plus_v2/providers/tubepulse_providers.dart';
import 'package:tube_plus_v2/widgets/mini_player_bar.dart';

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
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Column(
                    children: [
                      const _TopServerBar(),
                      Expanded(child: navigationShell),
                    ],
                  ),
                ),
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
            child: Row(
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
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 760),
                          child: const _TopServerBar(),
                        ),
                      ),
                      Expanded(
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 760),
                            child: navigationShell,
                          ),
                        ),
                      ),
                      if (showMiniPlayer)
                        Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 760),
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
          ),
        );
      },
    );
  }
}

class _TopServerBar extends ConsumerWidget {
  const _TopServerBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final player = ref.watch(playerProvider);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final selectedServer = StreamServerPreset.values.firstWhere(
      (s) => s.baseUrl == player.streamProxyUrl.trim(),
      orElse: () => StreamServerPreset.render,
    );

    final track = player.currentTrack;
    final isOfflineOrDirect =
        track != null && (track.isOffline || track.isDirectUrl);

    final String statusText;
    if (player.isBuffering && !isOfflineOrDirect) {
      statusText = 'Buffering from ${selectedServer.label}…';
    } else if (player.isPlaying && !isOfflineOrDirect) {
      statusText = 'Streaming from ${selectedServer.label}';
    } else {
      statusText = 'Server: ${selectedServer.label}';
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: player.isBuffering
              ? colorScheme.secondary.withValues(alpha: 0.6)
              : colorScheme.outlineVariant,
        ),
      ),
      child: Row(
        children: [
          if (player.isBuffering && !isOfflineOrDirect)
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: colorScheme.secondary,
              ),
            )
          else
            Icon(
              Icons.dns_rounded,
              size: 16,
              color: player.isPlaying && !isOfflineOrDirect
                  ? colorScheme.secondary
                  : colorScheme.onSurfaceVariant,
            ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              statusText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelSmall?.copyWith(
                color: player.isBuffering ||
                        (player.isPlaying && !isOfflineOrDirect)
                    ? colorScheme.secondary
                    : colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 8),
          DropdownButtonHideUnderline(
            child: DropdownButton<StreamServerPreset>(
              value: selectedServer,
              isDense: true,
              borderRadius: BorderRadius.circular(12),
              dropdownColor: colorScheme.surfaceContainerHigh,
              style: textTheme.labelMedium?.copyWith(
                color: colorScheme.onSurface,
              ),
              items: [
                for (final server in StreamServerPreset.values)
                  DropdownMenuItem<StreamServerPreset>(
                    value: server,
                    child: Text(server.label),
                  ),
              ],
              onChanged: (server) {
                if (server == null) return;
                ref
                    .read(playerProvider.notifier)
                    .setStreamProxyUrl(server.baseUrl);
              },
            ),
          ),
        ],
      ),
    );
  }
}
