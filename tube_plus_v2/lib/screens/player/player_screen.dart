import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tube_plus_v2/models/tubepulse_models.dart';
import 'package:tube_plus_v2/providers/tubepulse_providers.dart';
import 'package:tube_plus_v2/utils/app_logger.dart';
import 'package:tube_plus_v2/widgets/category_picker.dart';
import 'package:tube_plus_v2/widgets/youtube_iframe_player.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

class PlayerScreen extends ConsumerWidget {
  const PlayerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final player = ref.watch(playerProvider);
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

    final isAudioStage = track.isOffline || player.dataSaverPreset.isAudioOnly;
    final sessionBytesLabel = formatBytes(usage.liveTotalBytes);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 40),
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
                          track.isOffline
                              ? 'OFFLINE PLAYBACK · 0 DATA USED'
                              : player.dataSaverPreset.isAudioOnly
                                  ? 'SESSION $sessionBytesLabel · NO VIDEO RENDERED'
                                  : 'SESSION $sessionBytesLabel · VIDEO ACTIVE',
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
                  const SizedBox(height: 6),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: const Text('Skip Thumbnails'),
                    subtitle: const Text(
                      'Hide artwork across Discover, Player, Playlists & MiniPlayer',
                    ),
                    value: player.skipThumbnails,
                    onChanged: (v) =>
                        ref.read(playerProvider.notifier).setSkipThumbnails(v),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Stage Area
        if (isAudioStage)
          _AudioStudioStageCard(
            track: track,
            isPlaying: player.isPlaying,
            isBuffering: player.isBuffering,
            skipThumbnails: player.skipThumbnails,
            sessionBytesLabel: sessionBytesLabel,
            preset: player.dataSaverPreset,
          )
        else if ((player.useYouTubeIframe || player.activeVideoUrl == null) &&
            !track.isDirectUrl)
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: TubePulseYouTubeIframe(
                videoId: player.iframeVideoId ?? track.id,
                visibleVideo: true,
              ),
            ),
          )
        else
          _VideoViewportCard(
            track: track,
            videoUrl: player.activeVideoUrl,
            videoHeaders: player.activeVideoHeaders,
            isPlaying: player.isPlaying,
            position: player.position,
            isBuffering: player.isBuffering,
            skipThumbnails: player.skipThumbnails,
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
              Text(
                track.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleMedium,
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
        Text(
          'QUEUE (${player.queue.length} TRACKS)',
          style: textTheme.labelSmall,
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < player.queue.length; i++) ...[
          _QueueTrackCard(
            index: i,
            item: player.queue[i],
            isActive: i == player.currentIndex,
            skipThumbnails: player.skipThumbnails,
            onTap: () => ref.read(playerProvider.notifier).jumpToIndex(i),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  Future<void> _showSaveQueueDialog(
    BuildContext context,
    WidgetRef ref,
    List<YouTubeItem> queue,
  ) async {
    final nameCtrl = TextEditingController();
    final customCtrl = TextEditingController();
    var selectedCategory = kPresetPlaylistCategories.first;
    var isCustom = false;

    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Save Queue as Playlist'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(hintText: 'Playlist name'),
                ),
                const SizedBox(height: 14),
                CategoryPicker(
                  selectedCategory: selectedCategory,
                  isCustom: isCustom,
                  customController: customCtrl,
                  onSelectPreset: (c) => setState(() {
                    isCustom = false;
                    selectedCategory = c;
                  }),
                  onSelectCustom: () => setState(() => isCustom = true),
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
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                final cat =
                    isCustom ? customCtrl.text.trim() : selectedCategory;
                ref.read(playlistsProvider.notifier).createPlaylist(
                      name: name,
                      category: cat,
                      initialTracks: queue,
                    );
                Navigator.of(context).pop();
              },
              style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    customCtrl.dispose();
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
  });

  final YouTubeItem track;
  final bool isPlaying;
  final bool isBuffering;
  final bool skipThumbnails;
  final String sessionBytesLabel;
  final DataSaverPreset preset;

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

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final showArt = !widget.track.isOffline &&
        !widget.skipThumbnails &&
        widget.track.thumbnailUrl.isNotEmpty;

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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  widget.track.isOffline
                      ? 'Offline Audio · 0 Data'
                      : widget.preset.title,
                  style: textTheme.labelSmall?.copyWith(
                    color: colorScheme.secondary,
                  ),
                ),
              ),
              Text(
                widget.isBuffering
                    ? 'Buffering…'
                    : (widget.track.isOffline
                        ? '0 B'
                        : widget.sessionBytesLabel),
                style: textTheme.labelSmall,
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (showArt)
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: CachedNetworkImage(
                imageUrl: widget.track.thumbnailUrl,
                width: 140,
                height: 140,
                fit: BoxFit.cover,
              ),
            )
          else
            AnimatedBuilder(
              animation: _pulseController,
              builder: (context, _) {
                final scale = widget.isPlaying
                    ? 0.94 + (_pulseController.value * 0.12)
                    : 1.0;
                return Transform.scale(
                  scale: scale,
                  child: Container(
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
                      border: Border.all(color: colorScheme.secondary),
                    ),
                    child: Icon(
                      Icons.graphic_eq_rounded,
                      size: 48,
                      color: colorScheme.secondary,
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
            widget.track.channel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _VideoViewportCard extends StatefulWidget {
  const _VideoViewportCard({
    required this.track,
    required this.videoUrl,
    required this.videoHeaders,
    required this.isPlaying,
    required this.position,
    required this.isBuffering,
    required this.skipThumbnails,
  });

  final YouTubeItem track;
  final Uri? videoUrl;
  final Map<String, String> videoHeaders;
  final bool isPlaying;
  final Duration position;
  final bool isBuffering;
  final bool skipThumbnails;

  @override
  State<_VideoViewportCard> createState() => _VideoViewportCardState();
}

class _VideoViewportCardState extends State<_VideoViewportCard> {
  VideoPlayerController? _controller;
  bool _initialized = false;
  bool _initializing = false;

  @override
  void initState() {
    super.initState();
    _initController();
  }

  @override
  void didUpdateWidget(covariant _VideoViewportCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoUrl != widget.videoUrl) {
      _disposeController();
      _initController();
    } else if (_initialized && _controller != null) {
      if (widget.isPlaying && !_controller!.value.isPlaying) {
        _controller!.play();
      } else if (!widget.isPlaying && _controller!.value.isPlaying) {
        _controller!.pause();
      }
      final drift =
          (_controller!.value.position - widget.position).inMilliseconds.abs();
      if (drift > 1800 && widget.position > Duration.zero) {
        _controller!.seekTo(widget.position);
      }
    }
  }

  Future<void> _initController() async {
    final url = widget.videoUrl;
    if (url == null) return;
    setState(() {
      _initializing = true;
      _initialized = false;
    });

    final ctrl = VideoPlayerController.networkUrl(
      url,
      httpHeaders: widget.videoHeaders,
    );
    _controller = ctrl;
    ctrl.addListener(() {
      if (ctrl.value.hasError) {
        AppLogger.error(
          'VideoPlayer',
          'Playback error for videoId=${widget.track.id}: ${ctrl.value.errorDescription}',
        );
      }
    });
    try {
      await ctrl.initialize();
      await ctrl.setVolume(0); // Audio is driven by just_audio for seamless background sync.
      if (widget.position > Duration.zero) {
        await ctrl.seekTo(widget.position);
      }
      if (widget.isPlaying) {
        await ctrl.play();
      }
      if (mounted && _controller == ctrl) {
        setState(() {
          _initialized = true;
          _initializing = false;
        });
      }
    } catch (e, s) {
      AppLogger.error(
        'VideoPlayer',
        'Failed to initialize video viewport for videoId=${widget.track.id}',
        e,
        s,
      );
      if (mounted && _controller == ctrl) {
        setState(() => _initializing = false);
      }
    }
  }

  void _disposeController() {
    _controller?.dispose();
    _controller = null;
    _initialized = false;
    _initializing = false;
  }

  @override
  void dispose() {
    _disposeController();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final showBuffering = widget.isBuffering || _initializing;

    return AspectRatio(
      aspectRatio: 16 / 9,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Container(color: colorScheme.surfaceContainerHigh),
            if (_initialized && _controller != null)
              FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: _controller!.value.size.width,
                  height: _controller!.value.size.height,
                  child: VideoPlayer(_controller!),
                ),
              )
            else if (!widget.skipThumbnails &&
                widget.track.thumbnailUrl.isNotEmpty)
              CachedNetworkImage(
                imageUrl: widget.track.thumbnailUrl,
                fit: BoxFit.cover,
              )
            else
              Center(
                child: Icon(
                  Icons.ondemand_video_rounded,
                  size: 48,
                  color: colorScheme.primary,
                ),
              ),
            if (showBuffering)
              Positioned(
                top: 12,
                right: 12,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Buffering…',
                    style: textTheme.labelSmall?.copyWith(color: Colors.white),
                  ),
                ),
              ),
          ],
        ),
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
  });

  final int index;
  final YouTubeItem item;
  final bool isActive;
  final bool skipThumbnails;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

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
              if (!skipThumbnails) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: 72,
                    height: 46,
                    color: colorScheme.surfaceContainerHigh,
                    child: item.thumbnailUrl.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: item.thumbnailUrl,
                            fit: BoxFit.cover,
                          )
                        : Icon(
                            Icons.headphones_rounded,
                            size: 20,
                            color: colorScheme.secondary,
                          ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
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
                const SizedBox(width: 8),
                Icon(Icons.graphic_eq_rounded, color: colorScheme.primary),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
