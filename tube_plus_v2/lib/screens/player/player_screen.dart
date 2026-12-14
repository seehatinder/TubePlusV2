import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tube_plus_v2/models/tubepulse_models.dart';
import 'package:tube_plus_v2/providers/tubepulse_providers.dart';
import 'package:tube_plus_v2/screens/discover/widgets/add_to_playlist_dialog.dart';
import 'package:tube_plus_v2/widgets/category_picker.dart';
import 'package:tube_plus_v2/widgets/official_youtube_player_panel.dart';
import 'package:tube_plus_v2/widgets/reorder_proxy.dart';
import 'package:url_launcher/url_launcher.dart';

class PlayerScreen extends ConsumerWidget {
  const PlayerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final player = ref.watch(playerProvider);
    final offline = ref.watch(offlineProvider);
    final usage = ref.watch(usageProvider);
    final track = player.currentTrack;
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    if (track == null) {
      return _PlayerEmptyState(
        preset: player.dataSaverPreset,
        onPresetChanged: (p) =>
            ref.read(playerProvider.notifier).setDataSaverPreset(p),
        onFindAudio: () => context.go('/discover'),
      );
    }

    final sessionBytesLabel = formatBytes(usage.liveTotalBytes);
    final activeServer = StreamServerPreset.fromUrl(player.streamProxyUrl);

    final isTrackDownloading = !player.onlineOnlyMode &&
        offline.activeDownload?.trackId == track.id;
    final isTrackSavedOffline =
        track.isOffline || offline.songs.any((s) => s.id == track.id);
    final trackDownloadProgress =
        isTrackDownloading ? (offline.activeDownload?.progress ?? 0.0) : 0.0;

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header Row
                Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    player.activePlaylistTitle ?? track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleLarge,
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Icon(
                        track.isOffline
                            ? Icons.offline_pin_rounded
                            : Icons.data_saver_on_rounded,
                        size: 14,
                        color: colorScheme.secondary,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          player.onlineOnlyMode
                              ? 'ONLINE ONLY · OFFICIAL YOUTUBE PLAYER'
                              : track.isOffline
                                  ? 'OFFLINE PLAYBACK · 0 DATA USED'
                                  : track.isDirectUrl
                                      ? 'SESSION $sessionBytesLabel · DIRECT AUDIO'
                                      : 'SESSION $sessionBytesLabel · ${activeServer.label.toUpperCase()} · NO VIDEO RENDERED',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelSmall?.copyWith(
                            color: colorScheme.secondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (!track.isOffline && !player.onlineOnlyMode)
              IconButton(
                onPressed: isTrackDownloading
                    ? () => ref
                        .read(offlineProvider.notifier)
                        .cancelDownload(track.id)
                    : () =>
                        ref.read(offlineProvider.notifier).downloadTrack(track),
                tooltip: isTrackDownloading
                    ? 'Cancel Download'
                    : isTrackSavedOffline
                        ? 'Saved Offline'
                        : 'Save Offline',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: isTrackDownloading
                    ? SizedBox(
                        width: 24,
                        height: 24,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            CircularProgressIndicator(
                              value: trackDownloadProgress > 0
                                  ? trackDownloadProgress
                                  : null,
                              strokeWidth: 2.2,
                              color: colorScheme.secondary,
                            ),
                            Icon(
                              Icons.stop_rounded,
                              size: 13,
                              color: colorScheme.error,
                            ),
                          ],
                        ),
                      )
                    : Icon(
                        isTrackSavedOffline
                            ? Icons.offline_pin_rounded
                            : Icons.download_for_offline_outlined,
                        color: isTrackSavedOffline
                            ? colorScheme.secondary
                            : null,
                      ),
              ),
            if (!track.isOffline)
              IconButton(
                onPressed: () => _showSaveQueueDialog(
                  context,
                  ref,
                  player.queue,
                ),
                tooltip: 'Save Queue as Playlist',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: const Icon(Icons.playlist_add_rounded),
              ),
            if (!player.notificationPermissionGranted) ...[
              const SizedBox(width: 4),
              FilledButton.tonal(
                onPressed: () => ref
                    .read(playerProvider.notifier)
                    .requestNotificationPermission(),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Enable Controls',
                  maxLines: 1,
                  softWrap: false,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 14),

        // Playback Mode & Data Saver Card (for online tracks)
        if (!track.isOffline) ...[
          Material(
            color: colorScheme.surfaceContainer,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: colorScheme.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'PLAYBACK MODE & DATA SAVER',
                    style: textTheme.labelSmall,
                  ),
                  const SizedBox(height: 10),
                  _PlaybackModeSelector(
                    selected: player.dataSaverPreset,
                    onChanged: (p) =>
                        ref.read(playerProvider.notifier).setDataSaverPreset(p),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Audio Studio Stage Card
        if (player.onlineOnlyMode)
          OfficialYouTubePlayerPanel(
            videoId: track.id,
            autoPlay: player.isPlaying,
          )
        else
          _AudioStudioStageCard(
            track: track,
            isPlaying: player.isPlaying,
            isBuffering: player.isBuffering,
            skipThumbnails: player.skipThumbnails,
            sessionBytesLabel: sessionBytesLabel,
            preset: player.dataSaverPreset,
            serverLabel: (track.isOffline || track.isDirectUrl)
                ? null
                : activeServer.label,
            isDownloading: isTrackDownloading,
            downloadProgress: trackDownloadProgress,
            isSavedOffline: isTrackSavedOffline,
          ),
        const SizedBox(height: 14),

        // Track Info & Transport Controls Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colorScheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      track.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleMedium,
                    ),
                  ),
                  if (isTrackDownloading) ...[
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        value: trackDownloadProgress > 0
                            ? trackDownloadProgress
                            : null,
                        strokeWidth: 2.2,
                        color: colorScheme.secondary,
                      ),
                    ),
                  ] else if (isTrackSavedOffline) ...[
                    const SizedBox(width: 8),
                    Icon(
                      Icons.offline_pin_rounded,
                      size: 20,
                      color: colorScheme.secondary,
                    ),
                  ],
                  IconButton(
                    onPressed: () => showAddToPlaylistDialog(
                      context,
                      track: track,
                    ),
                    tooltip: 'Add to Playlist',
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    icon: const Icon(Icons.playlist_add_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${track.channel} · Track ${player.currentIndex + 1} of ${player.queue.length}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall,
              ),
              if (player.errorMessage != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        size: 18,
                        color: colorScheme.onErrorContainer,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          player.errorMessage!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onErrorContainer,
                          ),
                        ),
                      ),
                      if (!track.isOffline) ...[
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () => launchUrl(
                            Uri.parse(
                              track.streamUrl ??
                                  'https://www.youtube.com/watch?v=${track.id}',
                            ),
                            mode: LaunchMode.externalApplication,
                          ),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 48),
                          ),
                          child: const Text('YouTube'),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: colorScheme.primary,
                  thumbColor: colorScheme.primary,
                  inactiveTrackColor: colorScheme.outlineVariant,
                ),
                child: Slider(
                  value: player.progress.clamp(0.0, 1.0),
                  onChanged: (v) =>
                      ref.read(playerProvider.notifier).seekRatio(v),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      formatDurationMmSs(player.position),
                      style: textTheme.labelSmall,
                    ),
                    Text(
                      player.duration > Duration.zero
                          ? formatDurationMmSs(player.duration)
                          : (track.durationLabel.isNotEmpty
                              ? track.durationLabel
                              : '--:--'),
                      style: textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton(
                    onPressed: () =>
                        ref.read(playerProvider.notifier).toggleShuffle(),
                    tooltip: 'Shuffle',
                    constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                    icon: Icon(
                      Icons.shuffle_rounded,
                      color: player.shuffleEnabled
                          ? colorScheme.secondary
                          : colorScheme.onSurfaceVariant,
                    ),
                  ),
                  IconButton(
                    onPressed: () =>
                        ref.read(playerProvider.notifier).skipPrevious(),
                    tooltip: 'Previous',
                    constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                    icon: const Icon(Icons.skip_previous_rounded, size: 30),
                  ),
                  SizedBox(
                    width: 60,
                    height: 60,
                    child: FilledButton(
                      onPressed: () =>
                          ref.read(playerProvider.notifier).togglePlayPause(),
                      style: FilledButton.styleFrom(
                        shape: const CircleBorder(),
                        padding: EdgeInsets.zero,
                        backgroundColor: colorScheme.primary,
                        foregroundColor: colorScheme.onPrimary,
                      ),
                      child: Icon(
                        player.isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 32,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () =>
                        ref.read(playerProvider.notifier).skipNext(),
                    tooltip: 'Next',
                    constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                    icon: const Icon(Icons.skip_next_rounded, size: 30),
                  ),
                  IconButton(
                    onPressed: () =>
                        ref.read(playerProvider.notifier).cycleRepeatMode(),
                    tooltip: 'Repeat (${player.repeatMode.label})',
                    constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                    icon: Icon(
                      player.repeatMode == QueueRepeatMode.one
                          ? Icons.repeat_one_rounded
                          : Icons.repeat_rounded,
                      color: player.repeatMode == QueueRepeatMode.off
                          ? colorScheme.onSurfaceVariant
                          : colorScheme.secondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Interactive Queue List
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'QUEUE (${player.queue.length} TRACKS)',
                    style: textTheme.labelSmall,
                  ),
                  if (player.queue.length > 1)
                    Text(
                      'Hold & drag any track to reorder',
                      style: textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontSize: 10,
                      ),
                    ),
                ],
              ),
            ),
            TextButton(
              onPressed: () =>
                  ref.read(playerProvider.notifier).clearQueue(),
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 36),
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              child: const Text('Clear'),
            ),
          ],
        ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
          sliver: SliverReorderableList(
            proxyDecorator: buildReorderProxyDecorator,
            onReorderStart: onReorderDragStart,
            itemCount: player.queue.length,
            onReorderItem: (oldIndex, newIndex) => ref
                .read(playerProvider.notifier)
                .reorderQueue(oldIndex, newIndex),
            itemBuilder: (context, i) => ReorderableDelayedDragStartListener(
              key: ObjectKey(player.queue[i]),
              index: i,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _QueueTrackCard(
                  index: i,
                  item: player.queue[i],
                  isActive: i == player.currentIndex,
                  skipThumbnails: player.skipThumbnails,
                  onTap: () => ref.read(playerProvider.notifier).jumpToIndex(i),
                  onRemove: () =>
                      ref.read(playerProvider.notifier).removeFromQueue(i),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _showSaveQueueDialog(
    BuildContext context,
    WidgetRef ref,
    List<YouTubeItem> queue,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _SaveQueueDialog(queue: queue),
    );
  }
}

class _PlayerEmptyState extends StatelessWidget {
  const _PlayerEmptyState({
    required this.preset,
    required this.onPresetChanged,
    required this.onFindAudio,
  });

  final DataSaverPreset preset;
  final ValueChanged<DataSaverPreset> onPresetChanged;
  final VoidCallback onFindAudio;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 108,
              height: 108,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colorScheme.secondaryContainer,
                border: Border.all(
                  color: colorScheme.secondary.withValues(alpha: 0.4),
                ),
              ),
              child: Icon(
                Icons.headphones_rounded,
                size: 48,
                color: colorScheme.secondary,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Zero-Video Audio Player',
              textAlign: TextAlign.center,
              style: textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Audio continues in the background without rendering video, '
              'saving battery and mobile data.',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            _PlaybackModeSelector(
              selected: preset,
              onChanged: onPresetChanged,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onFindAudio,
              style: FilledButton.styleFrom(
                minimumSize: const Size(48, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.search_rounded),
              label: const Text('Find Audio & Playlists'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlaybackModeSelector extends StatelessWidget {
  const _PlaybackModeSelector({
    required this.selected,
    required this.onChanged,
  });

  final DataSaverPreset selected;
  final ValueChanged<DataSaverPreset> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: [
        for (final preset in DataSaverPreset.values)
          ChoiceChip(
            label: Text(preset.shortLabel, maxLines: 1, softWrap: false),
            selected: selected == preset,
            onSelected: (_) => onChanged(preset),
          ),
      ],
    );
  }
}

class _AudioStudioStageCard extends StatefulWidget {
  const _AudioStudioStageCard({
    required this.track,
    required this.isPlaying,
    required this.isBuffering,
    required this.skipThumbnails,
    required this.sessionBytesLabel,
    required this.preset,
    this.serverLabel,
    this.isDownloading = false,
    this.downloadProgress = 0.0,
    this.isSavedOffline = false,
  });

  final YouTubeItem track;
  final bool isPlaying;
  final bool isBuffering;
  final bool skipThumbnails;
  final String sessionBytesLabel;
  final DataSaverPreset preset;
  final String? serverLabel;
  final bool isDownloading;
  final double downloadProgress;
  final bool isSavedOffline;

  @override
  State<_AudioStudioStageCard> createState() => _AudioStudioStageCardState();
}

class _AudioStudioStageCardState extends State<_AudioStudioStageCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  String _effectiveThumbnailUrl() {
    final raw = widget.track.thumbnailUrl.trim();
    if (raw.startsWith('//')) return 'https:$raw';
    if (raw.isNotEmpty) return raw;
    if (!widget.track.isPlaylist &&
        !widget.track.isDirectUrl &&
        widget.track.id.isNotEmpty) {
      return 'https://i.ytimg.com/vi/${widget.track.id}/hqdefault.jpg';
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final thumbUrl = _effectiveThumbnailUrl();
    final showArt = thumbUrl.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  widget.isDownloading
                      ? 'Saving Offline · ${(widget.downloadProgress * 100).round()}%'
                      : widget.isSavedOffline
                          ? 'Offline Audio · 0 Data'
                          : widget.preset.title,
                  maxLines: 1,
                  softWrap: false,
                  style: textTheme.labelSmall?.copyWith(
                    color: colorScheme.secondary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.isBuffering
                      ? (widget.serverLabel != null
                          ? 'Buffering from\n${widget.serverLabel}…'
                          : 'Buffering…')
                      : (widget.track.isOffline
                          ? '0 B'
                          : widget.sessionBytesLabel),
                  maxLines: 2,
                  textAlign: TextAlign.end,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (showArt)
            SizedBox(
              width: 156,
              height: 156,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: CachedNetworkImage(
                      imageUrl: thumbUrl,
                      width: 156,
                      height: 156,
                      fit: BoxFit.cover,
                      errorWidget: (_, _, _) => Container(
                        width: 156,
                        height: 156,
                        color: colorScheme.surfaceContainer,
                        child: Icon(
                          widget.isSavedOffline
                              ? Icons.offline_pin_rounded
                              : Icons.graphic_eq_rounded,
                          size: 48,
                          color: colorScheme.secondary,
                        ),
                      ),
                    ),
                  ),
                  if (widget.isDownloading)
                    Container(
                      width: 156,
                      height: 156,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Center(
                        child: SizedBox(
                          width: 56,
                          height: 56,
                          child: CircularProgressIndicator(
                            value: widget.downloadProgress > 0
                                ? widget.downloadProgress
                                : null,
                            strokeWidth: 4,
                            color: colorScheme.secondary,
                            backgroundColor: colorScheme.outlineVariant,
                          ),
                        ),
                      ),
                    )
                  else if (widget.isSavedOffline)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: colorScheme.secondary,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.offline_pin_rounded,
                          size: 16,
                          color: colorScheme.onSecondary,
                        ),
                      ),
                    ),
                ],
              ),
            )
          else
            AnimatedBuilder(
              animation: _pulseController,
              builder: (context, _) {
                final scale = (widget.isPlaying || widget.isDownloading)
                    ? 0.94 + (_pulseController.value * 0.12)
                    : 1.0;
                return Transform.scale(
                  scale: scale,
                  child: SizedBox(
                    width: 118,
                    height: 118,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          width: 112,
                          height: 112,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: [
                                colorScheme.primary.withValues(alpha: 0.25),
                                colorScheme.secondary.withValues(alpha: 0.25),
                              ],
                            ),
                            border: Border.all(
                              color: widget.isDownloading
                                  ? Colors.transparent
                                  : colorScheme.secondary,
                              width: widget.isSavedOffline ? 2.5 : 1.0,
                            ),
                          ),
                          child: Icon(
                            widget.isSavedOffline && !widget.isPlaying
                                ? Icons.offline_pin_rounded
                                : Icons.graphic_eq_rounded,
                            size: 48,
                            color: colorScheme.secondary,
                          ),
                        ),
                        if (widget.isDownloading)
                          SizedBox(
                            width: 116,
                            height: 116,
                            child: CircularProgressIndicator(
                              value: widget.downloadProgress > 0
                                  ? widget.downloadProgress
                                  : null,
                              strokeWidth: 4,
                              color: colorScheme.secondary,
                              backgroundColor: colorScheme.outlineVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          const SizedBox(height: 16),
          Text(
            widget.track.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.titleMedium,
          ),
          const SizedBox(height: 2),
          Text(
            widget.serverLabel != null
                ? '${widget.track.channel} · Server: ${widget.serverLabel}'
                : widget.track.channel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _QueueTrackCard extends StatelessWidget {
  const _QueueTrackCard({
    required this.index,
    required this.item,
    required this.isActive,
    required this.skipThumbnails,
    required this.onTap,
    required this.onRemove,
  });

  final int index;
  final YouTubeItem item;
  final bool isActive;
  final bool skipThumbnails;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  String _effectiveThumb(YouTubeItem track) {
    final raw = track.thumbnailUrl.trim();
    if (raw.startsWith('//')) return 'https:$raw';
    if (raw.isNotEmpty) return raw;
    if (!track.isPlaylist &&
        !track.id.startsWith('local-') &&
        !track.id.startsWith('url-') &&
        track.id.isNotEmpty) {
      return 'https://i.ytimg.com/vi/${track.id}/hqdefault.jpg';
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final thumbUrl = _effectiveThumb(item);

    return Container(
      decoration: BoxDecoration(
        color: isActive
            ? colorScheme.primaryContainer.withValues(alpha: 0.35)
            : colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isActive ? colorScheme.primary : colorScheme.outlineVariant,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              SizedBox(
                width: 24,
                child: Text(
                  '${index + 1}',
                  style: textTheme.labelMedium?.copyWith(
                    color: isActive
                        ? colorScheme.primary
                        : colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 60,
                  height: 44,
                  color: colorScheme.surfaceContainerHigh,
                  child: thumbUrl.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: thumbUrl,
                          fit: BoxFit.cover,
                          errorWidget: (_, _, _) => Icon(
                            Icons.headphones_rounded,
                            size: 20,
                            color: colorScheme.secondary,
                          ),
                        )
                      : Icon(
                          Icons.headphones_rounded,
                          size: 20,
                          color: colorScheme.secondary,
                        ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.durationLabel.isNotEmpty
                          ? '${item.channel} · ${item.durationLabel}'
                          : item.channel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (isActive) ...[
                const SizedBox(width: 6),
                Icon(Icons.graphic_eq_rounded, color: colorScheme.primary),
              ],
              IconButton(
                onPressed: onRemove,
                tooltip: 'Remove from queue',
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(
                  minWidth: 40,
                  minHeight: 40,
                ),
                icon: const Icon(Icons.close_rounded, size: 18),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SaveQueueDialog extends ConsumerStatefulWidget {
  const _SaveQueueDialog({required this.queue});

  final List<YouTubeItem> queue;

  @override
  ConsumerState<_SaveQueueDialog> createState() => _SaveQueueDialogState();
}

class _SaveQueueDialogState extends ConsumerState<_SaveQueueDialog> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _customCtrl = TextEditingController();
  String _selectedCategory = kPresetPlaylistCategories.first;
  bool _isCustom = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _customCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Save Queue as Playlist'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'Playlist name'),
            ),
            const SizedBox(height: 14),
            CategoryPicker(
              selectedCategory: _selectedCategory,
              isCustom: _isCustom,
              customController: _customCtrl,
              onSelectPreset: (c) => setState(() {
                _isCustom = false;
                _selectedCategory = c;
              }),
              onSelectCustom: () => setState(() => _isCustom = true),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final name = _nameCtrl.text.trim();
            if (name.isEmpty) return;
            final cat =
                _isCustom ? _customCtrl.text.trim() : _selectedCategory;
            ref.read(playlistsProvider.notifier).createPlaylist(
                  name: name,
                  category: cat,
                  initialTracks: widget.queue,
                );
            Navigator.of(context).pop();
          },
          style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
