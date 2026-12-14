import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tube_plus_v2/models/tubepulse_models.dart';
import 'package:tube_plus_v2/providers/backend_playlist_download_provider.dart';
import 'package:tube_plus_v2/providers/download_queue_provider.dart';
import 'package:tube_plus_v2/providers/tubepulse_providers.dart';
import 'package:tube_plus_v2/widgets/backend_playlist_download_card.dart';
import 'package:tube_plus_v2/widgets/category_picker.dart';
import 'package:tube_plus_v2/widgets/download_queue_card.dart';
import 'package:tube_plus_v2/widgets/reorder_proxy.dart';
import 'package:tube_plus_v2/widgets/share_playlist_dialog.dart';

Future<void> _downloadPlaylist(
  BuildContext context,
  WidgetRef ref,
  UserPlaylist playlist,
) async {
  if (playlist.tracks.isEmpty) {
    ref.read(snackBarNoticeProvider.notifier).show(
          'Add tracks to "${playlist.name}" before downloading.',
        );
    return;
  }
  final isYouTubePlaylist = playlist.isYouTubeSource ||
      (playlist.tracks.length == 1 && playlist.tracks.first.isPlaylist);
  if (isYouTubePlaylist) {
    unawaited(
      ref.read(backendPlaylistDownloadProvider.notifier).startPlaylistDownload(
            'https://www.youtube.com/playlist?list=${playlist.id}',
          ),
    );
    return;
  }
  var tracksToDownload = playlist.tracks;
  if (tracksToDownload.length > 25) {
    final selectedIds = await showPlaylistDownloadCountDialog(
      context,
      playlistTitle: playlist.name,
      tracks: tracksToDownload,
    );
    if (selectedIds == null || selectedIds.isEmpty) return;
    tracksToDownload =
        tracksToDownload.where((t) => selectedIds.contains(t.id)).toList();
  }
  final queue = ref.read(downloadQueueProvider.notifier);
  final offlineIds = ref.read(offlineProvider).songs.map((s) => s.id).toSet();
  var enqueued = 0;
  for (final track in tracksToDownload) {
    if (track.isPlaylist || offlineIds.contains(track.id)) continue;
    unawaited(queue.enqueueSong(track));
    enqueued++;
  }
  if (enqueued == 0) {
    ref.read(snackBarNoticeProvider.notifier).show(
          'All tracks in "${playlist.name}" are already offline.',
        );
  }
}

class PlaylistsScreen extends ConsumerStatefulWidget {
  const PlaylistsScreen({super.key});

  @override
  ConsumerState<PlaylistsScreen> createState() => _PlaylistsScreenState();
}

class _PlaylistsScreenState extends ConsumerState<PlaylistsScreen> {
  String _selectedCategory = 'All';
  String? _openPlaylistId;

  @override
  Widget build(BuildContext context) {
    final playlists = ref.watch(playlistsProvider);
    final offlineSongs = ref.watch(offlineProvider).songs;
    final offlineIds = offlineSongs.map((s) => s.id).toSet();
    final skipThumbnails = ref.watch(playerProvider).skipThumbnails;
    final onlineOnlyMode = ref.watch(
      playerProvider.select((s) => s.onlineOnlyMode),
    );
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    if (_openPlaylistId != null) {
      final active = playlists.where((p) => p.id == _openPlaylistId).firstOrNull;
      if (active != null) {
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) setState(() => _openPlaylistId = null);
          },
          child: _PlaylistDetailView(
            playlist: active,
            offlineIds: offlineIds,
            skipThumbnails: skipThumbnails,
            onBack: () => setState(() => _openPlaylistId = null),
            onEdit: () => _showPlaylistEditorDialog(existing: active),
            onShare: () => showSharePlaylistDialog(
              context,
              playlist: active,
              onFeedback: (msg) =>
                  ref.read(snackBarNoticeProvider.notifier).show(msg),
            ),
            onDelete: () => _confirmDeletePlaylist(
              active,
              offlineIds: offlineIds,
              closeDetailOnDelete: true,
            ),
          ),
        );
      }
      _openPlaylistId = null;
    }

    final categories = <String>{
      'All',
      ...kPresetPlaylistCategories,
      for (final p in playlists) p.category,
    }.toList();

    final filtered = _selectedCategory == 'All'
        ? playlists
        : playlists.where((p) => p.category == _selectedCategory).toList();
    final backendDownloadVisible = ref.watch(
      backendPlaylistDownloadProvider.select((s) => s.isVisible),
    );
    final queueVisible = ref.watch(
      downloadQueueProvider.select(
        (s) =>
            s.currentDownload != null ||
            s.queuedSongs.isNotEmpty ||
            s.completedOrFailedSongs.isNotEmpty,
      ),
    );

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Playlists', style: textTheme.headlineMedium),
                      const SizedBox(height: 2),
                      Text(
                        'CATEGORIZE · SHARE · STREAM AUDIO',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelSmall?.copyWith(
                          color: colorScheme.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed: () => _showPlaylistEditorDialog(),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text(
                    'New Playlist',
                    maxLines: 1,
                    softWrap: false,
                  ),
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                for (final category in categories) ...[
                  FilterChip(
                    label: Text(category, maxLines: 1, softWrap: false),
                    selected: _selectedCategory == category,
                    onSelected: (_) =>
                        setState(() => _selectedCategory = category),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
        ),
        if (backendDownloadVisible)
          const SliverPadding(
            padding: EdgeInsets.fromLTRB(20, 4, 20, 8),
            sliver: SliverToBoxAdapter(child: BackendPlaylistDownloadCard()),
          ),
        if (queueVisible)
          const SliverPadding(
            padding: EdgeInsets.fromLTRB(20, 4, 20, 8),
            sliver: SliverToBoxAdapter(child: DownloadQueueCard()),
          ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
          sliver: filtered.isEmpty
              ? SliverToBoxAdapter(
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: colorScheme.outlineVariant),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'No playlists in $_selectedCategory',
                          style: textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Create a new playlist or save tracks from Discover.',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                )
              : SliverToBoxAdapter(
                  child: ReorderableListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    buildDefaultDragHandles: false,
                    proxyDecorator: buildReorderProxyDecorator,
                    onReorderStart: onReorderDragStart,
                    itemCount: filtered.length,
                    onReorderItem: (oldIndex, newIndex) => ref
                        .read(playlistsProvider.notifier)
                        .reorderPlaylists(
                          oldIndex,
                          newIndex,
                          visibleList:
                              _selectedCategory == 'All' ? null : filtered,
                        ),
                    itemBuilder: (context, index) {
                      final pl = filtered[index];
                      final offlineCount = pl.tracks
                          .where(
                            (t) => t.isOffline || offlineIds.contains(t.id),
                          )
                          .length;
                      return ReorderableDelayedDragStartListener(
                        key: ValueKey('playlist-${pl.id}'),
                        index: index,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _PlaylistCard(
                            index: index,
                            playlist: pl,
                            offlineCount: offlineCount,
                            skipThumbnails: skipThumbnails,
                            onOpen: () =>
                                setState(() => _openPlaylistId = pl.id),
                            onPlay: () {
                              if (pl.tracks.isEmpty) {
                                ref.read(snackBarNoticeProvider.notifier).show(
                                      'Add tracks to "${pl.name}" before playing.',
                                    );
                                return;
                              }
                              ref.read(playerProvider.notifier).playQueue(
                                    pl.tracks,
                                    playlistTitle: pl.name,
                                  );
                              context.go('/player');
                            },
                            onShare: () => showSharePlaylistDialog(
                              context,
                              playlist: pl,
                              onFeedback: (msg) => ref
                                  .read(snackBarNoticeProvider.notifier)
                                  .show(msg),
                            ),
                            onDelete: () => _confirmDeletePlaylist(
                              pl,
                              offlineIds: offlineIds,
                            ),
                            onDownload: onlineOnlyMode
                                ? null
                                : () => _downloadPlaylist(context, ref, pl),
                          ),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }

  Future<void> _confirmDeletePlaylist(
    UserPlaylist playlist, {
    required Set<String> offlineIds,
    bool closeDetailOnDelete = false,
  }) async {
    final offlineCount = playlist.tracks
        .where((t) => t.isOffline || offlineIds.contains(t.id))
        .length;
    final colorScheme = Theme.of(context).colorScheme;

    final deleteWithSongs = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('Delete "${playlist.name}"?'),
          content: Text(
            offlineCount > 0
                ? 'This playlist has $offlineCount downloaded offline '
                    'song${offlineCount == 1 ? '' : 's'}.'
                : 'Remove "${playlist.name}" from your playlists?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            if (offlineCount > 0) ...[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Playlist Only'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                style: FilledButton.styleFrom(
                  backgroundColor: colorScheme.error,
                  foregroundColor: colorScheme.onError,
                ),
                child: const Text('Playlist & Songs'),
              ),
            ] else
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                style: FilledButton.styleFrom(
                  backgroundColor: colorScheme.error,
                  foregroundColor: colorScheme.onError,
                ),
                child: const Text('Delete'),
              ),
          ],
        );
      },
    );

    if (deleteWithSongs == null || !mounted) return;
    ref.read(playlistsProvider.notifier).deletePlaylist(
          playlist.id,
          deleteOfflineSongs: deleteWithSongs,
        );
    if (closeDetailOnDelete) {
      setState(() => _openPlaylistId = null);
    }
  }

  Future<void> _showPlaylistEditorDialog({UserPlaylist? existing}) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _PlaylistEditorDialog(existing: existing),
    );
  }
}

class _PlaylistCard extends StatelessWidget {
  const _PlaylistCard({
    required this.index,
    required this.playlist,
    required this.offlineCount,
    required this.skipThumbnails,
    required this.onOpen,
    required this.onPlay,
    required this.onShare,
    required this.onDelete,
    required this.onDownload,
  });

  final int index;
  final UserPlaylist playlist;
  final int offlineCount;
  final bool skipThumbnails;
  final VoidCallback onOpen;
  final VoidCallback onPlay;
  final VoidCallback onShare;
  final VoidCallback onDelete;
  final VoidCallback? onDownload;

  String _effectiveThumb(YouTubeItem item) {
    final raw = item.thumbnailUrl.trim();
    if (raw.startsWith('//')) return 'https:$raw';
    if (raw.isNotEmpty) return raw;
    if (!item.isPlaylist && !item.isDirectUrl && item.id.isNotEmpty) {
      return 'https://i.ytimg.com/vi/${item.id}/hqdefault.jpg';
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final coverUrl =
        playlist.tracks.isNotEmpty ? _effectiveThumb(playlist.tracks.first) : '';
    final total = playlist.tracks.length;
    final offlineRatio = total == 0 ? 0.0 : (offlineCount / total).clamp(0.0, 1.0);
    final offlinePercent = (offlineRatio * 100).round();

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onOpen,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: 52,
                        height: 52,
                        color: colorScheme.surfaceContainerHigh,
                        child: coverUrl.isNotEmpty
                            ? CachedNetworkImage(
                                imageUrl: coverUrl,
                                fit: BoxFit.cover,
                                errorWidget: (_, _, _) => Icon(
                                  Icons.queue_music_rounded,
                                  color: colorScheme.primary,
                                ),
                              )
                            : Icon(
                                Icons.queue_music_rounded,
                                color: colorScheme.primary,
                              ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            playlist.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: colorScheme.secondaryContainer,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  playlist.category,
                                  style: textTheme.labelSmall?.copyWith(
                                    color: colorScheme.secondary,
                                  ),
                                ),
                              ),
                              Text(
                                '$total tracks',
                                style: textTheme.labelSmall,
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.offline_pin_rounded,
                                    size: 13,
                                    color: offlinePercent > 0
                                        ? colorScheme.secondary
                                        : colorScheme.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    '$offlinePercent% offline',
                                    style: textTheme.labelSmall?.copyWith(
                                      color: offlinePercent > 0
                                          ? colorScheme.secondary
                                          : colorScheme.onSurfaceVariant,
                                      fontWeight: offlinePercent > 0
                                          ? FontWeight.w700
                                          : null,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              onPressed: onPlay,
                              tooltip: 'Play Playlist',
                              padding: EdgeInsets.zero,
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints(
                                minWidth: 40,
                                minHeight: 40,
                              ),
                              icon: Icon(
                                Icons.play_arrow_rounded,
                                color: colorScheme.primary,
                              ),
                            ),
                            IconButton(
                              onPressed: onShare,
                              tooltip: 'Share Playlist',
                              padding: EdgeInsets.zero,
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints(
                                minWidth: 40,
                                minHeight: 40,
                              ),
                              icon: const Icon(Icons.share_rounded, size: 19),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              onPressed: onDelete,
                              tooltip: 'Delete Playlist',
                              padding: EdgeInsets.zero,
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints(
                                minWidth: 40,
                                minHeight: 40,
                              ),
                              icon: Icon(
                                Icons.delete_outline_rounded,
                                size: 20,
                                color: colorScheme.error,
                              ),
                            ),
                            IconButton(
                              onPressed: onDownload,
                              tooltip: onDownload == null
                                  ? 'Downloads disabled in Online Only mode'
                                  : 'Download Playlist',
                              padding: EdgeInsets.zero,
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints(
                                minWidth: 40,
                                minHeight: 40,
                              ),
                              icon: Icon(
                                Icons.download_for_offline_outlined,
                                size: 20,
                                color: onDownload == null
                                    ? colorScheme.onSurfaceVariant
                                        .withValues(alpha: 0.4)
                                    : colorScheme.secondary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (total > 0)
                LinearProgressIndicator(
                  value: offlineRatio,
                  minHeight: 3,
                  color: colorScheme.secondary,
                  backgroundColor: colorScheme.outlineVariant,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlaylistDetailView extends ConsumerWidget {
  const _PlaylistDetailView({
    required this.playlist,
    required this.offlineIds,
    required this.skipThumbnails,
    required this.onBack,
    required this.onEdit,
    required this.onShare,
    required this.onDelete,
  });

  final UserPlaylist playlist;
  final Set<String> offlineIds;
  final bool skipThumbnails;
  final VoidCallback onBack;
  final VoidCallback onEdit;
  final VoidCallback onShare;
  final VoidCallback onDelete;

  String _effectiveThumb(YouTubeItem item) {
    final raw = item.thumbnailUrl.trim();
    if (raw.startsWith('//')) return 'https:$raw';
    if (raw.isNotEmpty) return raw;
    if (!item.isPlaylist && !item.isDirectUrl && item.id.isNotEmpty) {
      return 'https://i.ytimg.com/vi/${item.id}/hqdefault.jpg';
    }
    return '';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final backendDownloadVisible = ref.watch(
      backendPlaylistDownloadProvider.select((s) => s.isVisible),
    );
    final queueVisible = ref.watch(
      downloadQueueProvider.select(
        (s) =>
            s.currentDownload != null ||
            s.queuedSongs.isNotEmpty ||
            s.completedOrFailedSongs.isNotEmpty,
      ),
    );
    final onlineOnlyMode = ref.watch(
      playerProvider.select((s) => s.onlineOnlyMode),
    );

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
            IconButton(
              onPressed: onBack,
              tooltip: 'Back',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.arrow_back_rounded),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                playlist.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleLarge,
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'Playlist actions',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.more_vert_rounded),
              onSelected: (action) {
                if (action == 'edit') {
                  onEdit();
                } else if (action == 'share') {
                  onShare();
                } else if (action == 'delete') {
                  onDelete();
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem<String>(
                  value: 'edit',
                  child: Row(
                    children: [
                      Icon(Icons.edit_outlined, size: 18),
                      SizedBox(width: 10),
                      Text('Edit'),
                    ],
                  ),
                ),
                const PopupMenuItem<String>(
                  value: 'share',
                  child: Row(
                    children: [
                      Icon(Icons.share_rounded, size: 18),
                      SizedBox(width: 10),
                      Text('Share'),
                    ],
                  ),
                ),
                PopupMenuItem<String>(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: colorScheme.error,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Delete',
                        style: TextStyle(color: colorScheme.error),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (playlist.description.isNotEmpty) ...[
          Text(playlist.description, style: textTheme.bodySmall),
          const SizedBox(height: 10),
        ],
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: playlist.tracks.isEmpty
                    ? null
                    : () {
                        ref.read(playerProvider.notifier).playQueue(
                              playlist.tracks,
                              playlistTitle: playlist.name,
                            );
                        context.go('/player');
                      },
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text(
                  'Play All',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: (playlist.tracks.isEmpty || onlineOnlyMode)
                    ? null
                    : () => _downloadPlaylist(context, ref, playlist),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.download_for_offline_outlined),
                label: const Text(
                  'Download',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
        if (backendDownloadVisible) ...[
          const SizedBox(height: 12),
          const BackendPlaylistDownloadCard(),
        ],
        if (queueVisible) ...[
          const SizedBox(height: 12),
          const DownloadQueueCard(),
        ],
        const SizedBox(height: 16),
        if (playlist.tracks.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            child: Column(
              children: [
                Text('Playlist is empty', style: textTheme.titleMedium),
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: () => context.go('/discover'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                icon: const Icon(Icons.search_rounded),
                  label: const Text('Find Tracks in Discover'),
                ),
              ],
            ),
          ),
              ],
            ),
          ),
        ),
        if (playlist.tracks.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
            sliver: SliverReorderableList(
              proxyDecorator: buildReorderProxyDecorator,
              onReorderStart: onReorderDragStart,
              itemCount: playlist.tracks.length,
              onReorderItem: (oldIndex, newIndex) => ref
                  .read(playlistsProvider.notifier)
                  .reorderTrackInPlaylist(playlist.id, oldIndex, newIndex),
              itemBuilder: (context, i) {
                final track = playlist.tracks[i];
                final thumbUrl = _effectiveThumb(track);
                return ReorderableDelayedDragStartListener(
                  key: ValueKey('pl-track-${playlist.id}-${track.id}'),
                  index: i,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: colorScheme.outlineVariant),
                    ),
                    child: ListTile(
                      onTap: () {
                        ref.read(playerProvider.notifier).playQueue(
                              playlist.tracks,
                              startIndex: i,
                              playlistTitle: playlist.name,
                            );
                        context.go('/player');
                      },
                      leading: thumbUrl.isNotEmpty
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: CachedNetworkImage(
                                imageUrl: thumbUrl,
                                width: 52,
                                height: 40,
                                fit: BoxFit.cover,
                                errorWidget: (_, _, _) => Container(
                                  width: 52,
                                  height: 40,
                                  color: colorScheme.surfaceContainerHigh,
                                  child: Icon(
                                    Icons.headphones_rounded,
                                    size: 20,
                                    color: colorScheme.secondary,
                                  ),
                                ),
                              ),
                            )
                          : Container(
                              width: 52,
                              height: 40,
                              decoration: BoxDecoration(
                                color: colorScheme.surfaceContainerHigh,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                Icons.headphones_rounded,
                                size: 20,
                                color: colorScheme.secondary,
                              ),
                            ),
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (track.isOffline ||
                              offlineIds.contains(track.id)) ...[
                            const SizedBox(width: 6),
                            Icon(
                              Icons.offline_pin_rounded,
                              size: 16,
                              color: colorScheme.secondary,
                            ),
                          ],
                        ],
                      ),
                      subtitle: Text(
                        track.channel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: IconButton(
                        onPressed: () => ref
                            .read(playlistsProvider.notifier)
                            .removeTrackFromPlaylist(
                              playlist.id,
                              track.id,
                            ),
                        tooltip: 'Remove',
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        icon: const Icon(Icons.remove_circle_outline_rounded),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _PlaylistEditorDialog extends ConsumerStatefulWidget {
  const _PlaylistEditorDialog({this.existing});

  final UserPlaylist? existing;

  @override
  ConsumerState<_PlaylistEditorDialog> createState() =>
      _PlaylistEditorDialogState();
}

class _PlaylistEditorDialogState extends ConsumerState<_PlaylistEditorDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _customCtrl;
  late String _selectedCategory;
  late bool _isCustom;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameCtrl = TextEditingController(text: existing?.name ?? '');
    _descCtrl = TextEditingController(text: existing?.description ?? '');
    final initialCat = existing?.category ?? kPresetPlaylistCategories.first;
    final isPreset = kPresetPlaylistCategories.contains(initialCat);
    _customCtrl = TextEditingController(text: isPreset ? '' : initialCat);
    _selectedCategory = isPreset ? initialCat : kPresetPlaylistCategories.first;
    _isCustom = !isPreset;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _customCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return AlertDialog(
      title: Text(existing == null ? 'New Playlist' : 'Edit Playlist'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _nameCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Playlist name (required)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _descCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText: 'Description (optional)',
                ),
              ),
              const SizedBox(height: 14),
              CategoryPicker(
                selectedCategory: _selectedCategory,
                isCustom: _isCustom,
                customController: _customCtrl,
                onSelectPreset: (cat) => setState(() {
                  _isCustom = false;
                  _selectedCategory = cat;
                }),
                onSelectCustom: () => setState(() => _isCustom = true),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          child: const Text('Cancel'),
        ),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _nameCtrl,
          builder: (context, value, _) => FilledButton(
            onPressed: value.text.trim().isEmpty
                ? null
                : () {
                    final cat = _isCustom
                        ? _customCtrl.text.trim()
                        : _selectedCategory;
                    if (existing == null) {
                      ref.read(playlistsProvider.notifier).createPlaylist(
                            name: _nameCtrl.text,
                            description: _descCtrl.text,
                            category: cat,
                          );
                    } else {
                      ref.read(playlistsProvider.notifier).updatePlaylist(
                            playlistId: existing.id,
                            name: _nameCtrl.text,
                            description: _descCtrl.text,
                            category: cat,
                          );
                    }
                    Navigator.of(context).pop();
                  },
            style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
            child: Text(existing == null ? 'Create' : 'Save'),
          ),
        ),
      ],
    );
  }
}
