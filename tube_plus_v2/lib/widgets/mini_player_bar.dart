import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tube_plus_v2/providers/tubepulse_providers.dart';

class MiniPlayerBar extends ConsumerWidget {
  const MiniPlayerBar({
    super.key,
    required this.onOpenPlayer,
  });

  final VoidCallback onOpenPlayer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final player = ref.watch(playerProvider);
    final offline = ref.watch(offlineProvider);
    final track = player.currentTrack;
    if (track == null) return const SizedBox.shrink();

    final isDownloading = offline.activeDownload?.trackId == track.id;
    final isSavedOffline =
        track.isOffline || offline.songs.any((s) => s.id == track.id);
    final downloadProgress =
        isDownloading ? (offline.activeDownload?.progress ?? 0.0) : 0.0;

    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final trackNumber = player.currentIndex + 1;
    final totalTracks = player.queue.length;

    final isOffline = track.isOffline;

    final statusPrefix = isOffline ? 'OFFLINE · 0 DATA · ' : 'AUDIO SAVER · ';
    final statusText =
        '${statusPrefix}Track $trackNumber/$totalTracks · ${track.channel}';

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onOpenPlayer,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                  child: Row(
                    children: [
                      if (!player.skipThumbnails) ...[
                        _MiniThumbnail(thumbnailUrl: track.thumbnailUrl),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    track.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.titleSmall,
                                  ),
                                ),
                                if (isDownloading) ...[
                                  const SizedBox(width: 6),
                                  SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      value: downloadProgress > 0
                                          ? downloadProgress
                                          : null,
                                      strokeWidth: 2,
                                      color: colorScheme.secondary,
                                    ),
                                  ),
                                ] else if (isSavedOffline) ...[
                                  const SizedBox(width: 6),
                                  Icon(
                                    Icons.offline_pin_rounded,
                                    size: 16,
                                    color: colorScheme.secondary,
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                if (isOffline) ...[
                                  Icon(
                                    Icons.offline_pin_rounded,
                                    size: 13,
                                    color: colorScheme.secondary,
                                  ),
                                  const SizedBox(width: 4),
                                ] else ...[
                                  Icon(
                                    Icons.headphones_rounded,
                                    size: 13,
                                    color: colorScheme.secondary,
                                  ),
                                  const SizedBox(width: 4),
                                ],
                                Expanded(
                                  child: Text(
                                    statusText,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.labelSmall?.copyWith(
                                      color: colorScheme.secondary,
                                      letterSpacing: 0.2,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        onPressed: () =>
                            ref.read(playerProvider.notifier).togglePlayPause(),
                        tooltip: player.isPlaying ? 'Pause' : 'Play',
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        style: IconButton.styleFrom(
                          foregroundColor: colorScheme.primary,
                        ),
                        icon: Icon(
                          player.isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                        ),
                      ),
                      IconButton(
                        onPressed: () =>
                            ref.read(playerProvider.notifier).skipNext(),
                        tooltip: 'Skip Next',
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        style: IconButton.styleFrom(
                          foregroundColor: colorScheme.onSurface,
                        ),
                        icon: const Icon(Icons.skip_next_rounded),
                      ),
                    ],
                  ),
                ),
                LinearProgressIndicator(
                  value: player.progress.clamp(0.0, 1.0),
                  minHeight: 3,
                  color: colorScheme.primary,
                  backgroundColor: colorScheme.outlineVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniThumbnail extends StatelessWidget {
  const _MiniThumbnail({required this.thumbnailUrl});

  final String thumbnailUrl;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 56,
        height: 40,
        color: colorScheme.surfaceContainer,
        child: thumbnailUrl.isNotEmpty
            ? CachedNetworkImage(
                imageUrl: thumbnailUrl,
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
    );
  }
}
