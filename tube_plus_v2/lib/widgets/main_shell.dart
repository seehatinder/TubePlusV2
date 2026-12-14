import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tube_plus_v2/models/tubepulse_models.dart';
import 'package:tube_plus_v2/providers/backend_playlist_download_provider.dart';
import 'package:tube_plus_v2/providers/tubepulse_providers.dart';
import 'package:tube_plus_v2/widgets/backend_playlist_download_card.dart';
import 'package:tube_plus_v2/widgets/local_lan_server_dialog.dart';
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

class MainShell extends ConsumerStatefulWidget {
  const MainShell({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  static const int _playerBranchIndex = 1;
  static const int _offlineBranchIndex = 3;

  final List<int> _tabHistory = [];
  late int _lastBranchIndex;
  bool _showingPlaylistCountDialog = false;
  bool _isGoingBack = false;

  @override
  void initState() {
    super.initState();
    _lastBranchIndex = widget.navigationShell.currentIndex;
  }

  @override
  void didUpdateWidget(covariant MainShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    final current = widget.navigationShell.currentIndex;
    if (!_isGoingBack && current != _lastBranchIndex) {
      if (_tabHistory.isEmpty || _tabHistory.last != _lastBranchIndex) {
        _tabHistory.add(_lastBranchIndex);
      }
      _lastBranchIndex = current;
    }
  }

  void _onSelectBranch(int index) {
    final current = widget.navigationShell.currentIndex;
    if (index != current) {
      setState(() {
        if (_tabHistory.isEmpty || _tabHistory.last != current) {
          _tabHistory.add(current);
        }
        _lastBranchIndex = index;
      });
    }
    widget.navigationShell.goBranch(
      index,
      initialLocation: index == current,
    );
  }

  void _handleBackPress() {
    if (_tabHistory.isNotEmpty) {
      final previous = _tabHistory.removeLast();
      setState(() {
        _isGoingBack = true;
        _lastBranchIndex = previous;
      });
      widget.navigationShell.goBranch(previous);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _isGoingBack = false;
      });
      return;
    }
    if (widget.navigationShell.currentIndex != 0) {
      setState(() {
        _isGoingBack = true;
        _lastBranchIndex = 0;
      });
      widget.navigationShell.goBranch(0);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _isGoingBack = false;
      });
    }
  }

  Future<void> _promptPlaylistDownloadSelection() async {
    if (_showingPlaylistCountDialog || !mounted) return;
    final dl = ref.read(backendPlaylistDownloadProvider);
    if (!dl.awaitingConfirmation || dl.tracks.isEmpty) return;

    _showingPlaylistCountDialog = true;
    try {
      final selectedIds = await showPlaylistDownloadCountDialog(
        context,
        playlistTitle: dl.playlistTitle.isNotEmpty
            ? dl.playlistTitle
            : 'YouTube Playlist',
        tracks: [
          for (final ts in dl.tracks)
            YouTubeItem(
              id: ts.track.videoId,
              title: ts.track.title,
              channel: ts.track.artist,
              thumbnailUrl:
                  'https://i.ytimg.com/vi/${ts.track.videoId}/hqdefault.jpg',
              publishedAt: DateTime.now(),
              durationLabel: ts.track.formattedDuration,
            ),
        ],
      );
      if (!mounted) return;
      final notifier = ref.read(backendPlaylistDownloadProvider.notifier);
      if (selectedIds == null || selectedIds.isEmpty) {
        notifier.dismiss();
      } else {
        notifier.confirmSelectedTracks(selectedIds);
      }
    } finally {
      _showingPlaylistCountDialog = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(
      backendPlaylistDownloadProvider.select((s) => s.awaitingConfirmation),
      (previous, next) {
        if (next && previous != true && !_showingPlaylistCountDialog) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) unawaited(_promptPlaylistDownloadSelection());
          });
        }
      },
    );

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
    final currentIndex = widget.navigationShell.currentIndex;
    final showMiniPlayer = player.queue.isNotEmpty &&
        currentIndex != _playerBranchIndex;

    final navLabelStyle = (textTheme.labelSmall ?? const TextStyle()).copyWith(
      fontSize: 11,
      letterSpacing: 0,
    );

    return PopScope(
      canPop: _tabHistory.isEmpty && currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleBackPress();
      },
      child: LayoutBuilder(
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
                        Expanded(child: widget.navigationShell),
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
                    selectedIndex: currentIndex,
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
                  selectedIndex: currentIndex,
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
                            child: widget.navigationShell,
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
      ),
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

    final selectedServer = StreamServerPreset.fromUrl(player.streamProxyUrl);

    final track = player.currentTrack;
    final isOfflineOrDirect =
        track != null && (track.isOffline || track.isDirectUrl);

    final String statusText;
    if (player.onlineOnlyMode) {
      statusText = player.isBuffering
          ? 'Buffering via Official YouTube Player…'
          : player.isPlaying
              ? 'Playing via Official YouTube Player'
              : 'Online Only · Official YouTube';
    } else if (player.isBuffering && !isOfflineOrDirect) {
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
          IgnorePointer(
            ignoring: player.onlineOnlyMode,
            child: Opacity(
              opacity: player.onlineOnlyMode ? 0.45 : 1.0,
              child: DropdownButtonHideUnderline(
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
                  onChanged: player.onlineOnlyMode
                      ? null
                      : (server) {
                          if (server == null) return;
                          unawaited(
                            selectStreamServerWithPrompt(context, ref, server),
                          );
                        },
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Tooltip(
            message: player.onlineOnlyMode
                ? 'Online Only ON (Official YouTube, server list disabled)'
                : 'Online Only OFF (Using selected server)',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Online',
                  style: textTheme.labelSmall?.copyWith(
                    color: player.onlineOnlyMode
                        ? colorScheme.secondary
                        : colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 4),
                SizedBox(
                  height: 28,
                  child: FittedBox(
                    fit: BoxFit.contain,
                    child: Switch(
                      value: player.onlineOnlyMode,
                      onChanged: (enabled) => unawaited(
                        ref
                            .read(playerProvider.notifier)
                            .setOnlineOnlyMode(enabled),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
