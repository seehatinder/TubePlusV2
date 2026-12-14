import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tube_plus_v2/models/tubepulse_models.dart';
import 'package:tube_plus_v2/providers/backend_playlist_download_provider.dart';
import 'package:tube_plus_v2/providers/download_queue_provider.dart';
import 'package:tube_plus_v2/providers/tubepulse_providers.dart';
import 'package:tube_plus_v2/screens/discover/widgets/add_to_playlist_dialog.dart';
import 'package:tube_plus_v2/screens/discover/widgets/play_url_dialog.dart';
import 'package:tube_plus_v2/screens/discover/widgets/youtube_result_card.dart';
import 'package:tube_plus_v2/widgets/backend_playlist_download_card.dart';
import 'package:tube_plus_v2/widgets/download_queue_card.dart';

class DiscoverScreen extends ConsumerStatefulWidget {
  const DiscoverScreen({super.key});

  @override
  ConsumerState<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends ConsumerState<DiscoverScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _runSearch([String? overrideQuery]) {
    final query = (overrideQuery ?? _searchController.text).trim();
    if (overrideQuery != null) {
      _searchController.text = overrideQuery;
      _searchController.selection = TextSelection.collapsed(
        offset: overrideQuery.length,
      );
    }
    if (query.isEmpty) return;
    FocusScope.of(context).unfocus();
    ref.read(discoverProvider.notifier).search(query);
  }

  @override
  Widget build(BuildContext context) {
    final discover = ref.watch(discoverProvider);
    final offline = ref.watch(offlineProvider);
    final dlQueue = ref.watch(downloadQueueProvider);
    final backendPlaylistDl = ref.watch(backendPlaylistDownloadProvider);
    final player = ref.watch(playerProvider);
    final preset = player.dataSaverPreset;
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'TubePulse',
                        style: textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        preset.headerSubtitle,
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
                FilledButton.tonalIcon(
                  onPressed: () => showPlayUrlDialog(
                    context,
                    onPlayUrl: (url) {
                      ref.read(discoverProvider.notifier).playUrl(url);
                      context.go('/player');
                    },
                    onDownloadPlaylist: player.onlineOnlyMode
                        ? null
                        : (url) {
                            ref
                                .read(backendPlaylistDownloadProvider.notifier)
                                .startPlaylistDownload(url);
                          },
                  ),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.add_link_rounded, size: 18),
                  label: const Text(
                    'Play URL',
                    maxLines: 1,
                    softWrap: false,
                  ),
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _searchController,
                    builder: (context, value, _) {
                      return TextField(
                        controller: _searchController,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _runSearch(),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: colorScheme.surfaceContainer,
                          hintText: 'Search songs, podcasts, playlists...',
                          hintStyle: textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          suffixIcon: value.text.isEmpty
                              ? null
                              : IconButton(
                                  onPressed: () {
                                    _searchController.clear();
                                    ref
                                        .read(discoverProvider.notifier)
                                        .clearSearch();
                                  },
                                  tooltip: 'Clear search',
                                  constraints: const BoxConstraints(
                                    minWidth: 48,
                                    minHeight: 48,
                                  ),
                                  icon: const Icon(Icons.close_rounded),
                                ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 15,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(
                              color: colorScheme.outlineVariant,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(
                              color: colorScheme.outlineVariant,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(
                              color: colorScheme.primary,
                              width: 1.5,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 54,
                  height: 54,
                  child: FilledButton(
                    onPressed: () => _runSearch(),
                    style: FilledButton.styleFrom(
                      backgroundColor: colorScheme.primary,
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Icon(
                      Icons.search_rounded,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Row(
              children: [
                for (final filter in DiscoverContentFilter.values) ...[
                  FilterChip(
                    label: Text(
                      filter.label,
                      maxLines: 1,
                      softWrap: false,
                    ),
                    selected: discover.filter == filter,
                    selectedColor: colorScheme.primaryContainer,
                    checkmarkColor: colorScheme.primary,
                    onSelected: (_) =>
                        ref.read(discoverProvider.notifier).setFilter(filter),
                  ),
                  const SizedBox(width: 8),
                ],
                PopupMenuButton<DiscoverSortOrder>(
                  tooltip: 'Sort results',
                  initialValue: discover.sortOrder,
                  onSelected: (order) =>
                      ref.read(discoverProvider.notifier).setSortOrder(order),
                  itemBuilder: (context) => [
                    for (final order in DiscoverSortOrder.values)
                      PopupMenuItem<DiscoverSortOrder>(
                        value: order,
                        child: Text(order.label),
                      ),
                  ],
                  child: IgnorePointer(
                    child: FilterChip(
                      avatar: const Icon(Icons.sort_rounded, size: 18),
                      label: Text(
                        discover.sortOrder.label,
                        maxLines: 1,
                        softWrap: false,
                      ),
                      selected: false,
                      onSelected: (_) {},
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                PopupMenuButton<DataSaverPreset>(
                  tooltip: 'Data saver preset',
                  initialValue: preset,
                  onSelected: (selected) => ref
                      .read(playerProvider.notifier)
                      .setDataSaverPreset(selected),
                  itemBuilder: (context) => [
                    for (final option in DataSaverPreset.values)
                      PopupMenuItem<DataSaverPreset>(
                        value: option,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              option.title,
                              style: textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              option.description,
                              style: textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                  ],
                  child: IgnorePointer(
                    child: FilterChip(
                      avatar: Icon(
                        Icons.data_saver_on_rounded,
                        size: 18,
                        color: colorScheme.secondary,
                      ),
                      label: Text(
                        preset.shortLabel,
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(color: colorScheme.secondary),
                      ),
                      selected: true,
                      showCheckmark: false,
                      selectedColor: colorScheme.secondaryContainer,
                      side: BorderSide(
                        color: colorScheme.secondary.withValues(alpha: 0.5),
                      ),
                      onSelected: (_) {},
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (discover.recentQueries.isNotEmpty)
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 2, 20, 6),
                  child: Text(
                    'RECENT SEARCHES',
                    style: textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                  child: Row(
                    children: [
                      for (final recent in discover.recentQueries) ...[
                        InputChip(
                          avatar: Icon(
                            Icons.history_rounded,
                            size: 16,
                            color: colorScheme.secondary,
                          ),
                          label: Text(
                            recent,
                            maxLines: 1,
                            softWrap: false,
                          ),
                          onPressed: () => _runSearch(recent),
                          onDeleted: () => ref
                              .read(discoverProvider.notifier)
                              .removeRecentQuery(recent),
                          deleteButtonTooltipMessage: 'Remove "$recent"',
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        if (discover.autoSaveProgress != null)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: _AutoSaveProgressCard(
                progress: discover.autoSaveProgress!,
              ),
            ),
          ),
        if (backendPlaylistDl.isVisible)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: BackendPlaylistDownloadCard(),
            ),
          ),
        if (dlQueue.isDownloading || dlQueue.queuedSongs.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: DownloadQueueCard(
                showActiveDownload: discover.autoSaveProgress == null,
              ),
            ),
          ),
        if (discover.isLoading)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: colorScheme.primary),
                  const SizedBox(height: 14),
                  Text(
                    'Searching YouTube…',
                    style: textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          )
        else if (discover.errorMessage != null)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
              child: _ErrorStateCard(
                message: discover.errorMessage!,
                onRetry: () => _runSearch(),
              ),
            ),
          )
        else if (!discover.hasSearched || discover.results.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 100),
              child: _EmptyDiscoverState(
                isNoResults: discover.hasSearched && discover.results.isEmpty,
                recentQueries: discover.recentQueries,
                onTapTopic: (topic) => _runSearch(topic),
              ),
            ),
          )
        else ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
              child: Text(
                '${discover.results.length} RESULTS · TAP TO PLAY OR SAVE TO PLAYLIST',
                style: textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
            sliver: SliverList.separated(
              itemCount: discover.results.length,
              separatorBuilder: (_, _) => const SizedBox(height: 14),
              itemBuilder: (context, index) {
                final item = discover.results[index];
                final isDownloading = dlQueue.isTrackActive(item.id);
                final isQueued = dlQueue.isTrackQueued(item.id);
                return YouTubeResultCard(
                  item: item,
                  skipThumbnails: player.skipThumbnails,
                  isAudioOnly: true,
                  isSavedOffline: offline.songs.any((s) => s.id == item.id),
                  isDownloading: isDownloading,
                  isQueued: isQueued,
                  downloadProgress: isDownloading
                      ? (dlQueue.currentDownload?.progress ?? 0.0)
                      : 0.0,
                  onSaveOffline: player.onlineOnlyMode
                      ? null
                      : item.isPlaylist
                          ? () => ref
                              .read(backendPlaylistDownloadProvider.notifier)
                              .startPlaylistDownload(
                                'https://www.youtube.com/playlist?list=${item.id}',
                              )
                          : () => ref
                              .read(downloadQueueProvider.notifier)
                              .enqueueSong(item),
                  onCancelDownload: (player.onlineOnlyMode || item.isPlaylist)
                      ? null
                      : () => ref
                          .read(downloadQueueProvider.notifier)
                          .cancelOrRemove(item.id),
                  onDeleteOffline: (player.onlineOnlyMode || item.isPlaylist)
                      ? null
                      : () => ref
                          .read(offlineProvider.notifier)
                          .deleteSong(item.id),
                  onPlay: () {
                    ref.read(playerProvider.notifier).playItem(item);
                    context.go('/player');
                  },
                  onSecondaryAction: () {
                    if (item.isPlaylist) {
                      ref
                          .read(playlistsProvider.notifier)
                          .saveYouTubePlaylist(item);
                    } else {
                      showAddToPlaylistDialog(context, track: item);
                    }
                  },
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}

class _AutoSaveProgressCard extends StatelessWidget {
  const _AutoSaveProgressCard({required this.progress});

  final AutoSaveProgress progress;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.primary),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Saving "${progress.title}" to Offline',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${progress.mbDownloaded.toStringAsFixed(1)} MB',
                style: textTheme.labelSmall?.copyWith(
                  color: colorScheme.secondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress.progress,
              minHeight: 4,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorStateCard extends StatelessWidget {
  const _ErrorStateCard({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: colorScheme.error.withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Search Unavailable',
            style: textTheme.titleMedium?.copyWith(
              color: colorScheme.onErrorContainer,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            style: textTheme.bodySmall?.copyWith(
              color: colorScheme.onErrorContainer,
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: onRetry,
            style: FilledButton.styleFrom(
              minimumSize: const Size(48, 48),
              backgroundColor: colorScheme.error,
              foregroundColor: colorScheme.onError,
            ),
            child: const Text('Retry Search'),
          ),
        ],
      ),
    );
  }
}

class _EmptyDiscoverState extends StatelessWidget {
  const _EmptyDiscoverState({
    required this.isNoResults,
    required this.recentQueries,
    required this.onTapTopic,
  });

  final bool isNoResults;
  final List<String> recentQueries;
  final ValueChanged<String> onTapTopic;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      children: [
        Container(
          width: 136,
          height: 136,
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: colorScheme.outlineVariant),
          ),
          child: CustomPaint(
            painter: _RadarWavePainter(
              primary: colorScheme.primary,
              secondary: colorScheme.secondary,
            ),
            child: Center(
              child: Icon(
                Icons.graphic_eq_rounded,
                size: 46,
                color: colorScheme.secondary,
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          isNoResults
              ? 'No Matching Tracks or Playlists'
              : 'Stream Audio · Save Data',
          textAlign: TextAlign.center,
          style: textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Text(
          isNoResults
              ? 'Try another search query, clear filters, or paste a direct link with Play URL.'
              : 'Search YouTube tracks and playlists, or pick a quick topic below to start listening.',
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 20),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final topic in recentQueries) ...[
                FilledButton.tonal(
                  onPressed: () => onTapTopic(topic),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    topic,
                    maxLines: 1,
                    softWrap: false,
                  ),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _RadarWavePainter extends CustomPainter {
  const _RadarWavePainter({
    required this.primary,
    required this.secondary,
  });

  final Color primary;
  final Color secondary;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = primary.withValues(alpha: 0.35);
    final innerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = secondary.withValues(alpha: 0.45);

    canvas.drawCircle(center, size.width * 0.36, outerPaint);
    canvas.drawCircle(center, size.width * 0.25, innerPaint);
  }

  @override
  bool shouldRepaint(covariant _RadarWavePainter oldDelegate) =>
      oldDelegate.primary != primary || oldDelegate.secondary != secondary;
}
