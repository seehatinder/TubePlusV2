import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tube_plus_v2/models/playlist_download_models.dart';
import 'package:tube_plus_v2/providers/backend_playlist_download_provider.dart';

/// Displays YouTube playlist download metadata (`title`, `track_count`) and
/// per-track progress, retry/skip, and cancel controls.
class BackendPlaylistDownloadCard extends ConsumerWidget {
  const BackendPlaylistDownloadCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dl = ref.watch(backendPlaylistDownloadProvider);
    if (!dl.isVisible) return const SizedBox.shrink();

    final notifier = ref.read(backendPlaylistDownloadProvider.notifier);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: dl.isRunning ? colorScheme.secondary : colorScheme.outlineVariant,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.playlist_play_rounded,
                size: 22,
                color: colorScheme.secondary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dl.playlistTitle.isNotEmpty
                          ? dl.playlistTitle
                          : 'YouTube Playlist Download',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall,
                    ),
                    Text(
                      dl.isFetchingMetadata
                          ? 'Resolving playlist from backend…'
                          : '${dl.completedCount}/${dl.trackCount} downloaded'
                              '${dl.failedCount > 0 ? ' · ${dl.failedCount} failed' : ''}',
                      style: textTheme.labelSmall?.copyWith(
                        color: colorScheme.secondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (dl.isRunning)
                TextButton(
                  onPressed: notifier.cancelAll,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 36),
                    foregroundColor: colorScheme.error,
                  ),
                  child: const Text('Cancel'),
                )
              else
                IconButton(
                  onPressed: notifier.dismiss,
                  tooltip: 'Dismiss',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
            ],
          ),
          if (dl.isFetchingMetadata) ...[
            const SizedBox(height: 10),
            const LinearProgressIndicator(minHeight: 4),
          ] else if (dl.fetchError != null) ...[
            const SizedBox(height: 8),
            Text(
              dl.fetchError!,
              style: textTheme.bodySmall?.copyWith(color: colorScheme.error),
            ),
          ] else if (dl.tracks.isNotEmpty) ...[
            const SizedBox(height: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: dl.tracks.length,
                separatorBuilder: (_, _) => const SizedBox(height: 6),
                itemBuilder: (context, index) {
                  final item = dl.tracks[index];
                  return _TrackDownloadRow(
                    item: item,
                    onRetry: () => notifier.retryTrack(item.track.videoId),
                    onSkip: () => notifier.skipTrack(item.track.videoId),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TrackDownloadRow extends StatelessWidget {
  const _TrackDownloadRow({
    required this.item,
    required this.onRetry,
    required this.onSkip,
  });

  final BackendPlaylistTrackState item;
  final VoidCallback onRetry;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      item.track.formattedDuration.isNotEmpty
                          ? '${item.track.artist} · ${item.track.formattedDuration}'
                          : item.track.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              switch (item.status) {
                BackendTrackDownloadStatus.pending => Text(
                    'Queued',
                    style: textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                BackendTrackDownloadStatus.downloading => Text(
                    '${(item.progress * 100).round()}% · ${item.mbDownloaded.toStringAsFixed(1)} MB',
                    style: textTheme.labelSmall?.copyWith(
                      color: colorScheme.secondary,
                    ),
                  ),
                BackendTrackDownloadStatus.completed => Icon(
                    Icons.offline_pin_rounded,
                    size: 18,
                    color: colorScheme.secondary,
                  ),
                BackendTrackDownloadStatus.failed => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        onPressed: onRetry,
                        tooltip: 'Retry',
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(
                          minWidth: 36,
                          minHeight: 36,
                        ),
                        icon: Icon(
                          Icons.refresh_rounded,
                          size: 18,
                          color: colorScheme.primary,
                        ),
                      ),
                      IconButton(
                        onPressed: onSkip,
                        tooltip: 'Skip',
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(
                          minWidth: 36,
                          minHeight: 36,
                        ),
                        icon: const Icon(Icons.skip_next_rounded, size: 18),
                      ),
                    ],
                  ),
                BackendTrackDownloadStatus.skipped => Text(
                    'Skipped',
                    style: textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                BackendTrackDownloadStatus.cancelled => Text(
                    'Cancelled',
                    style: textTheme.labelSmall?.copyWith(
                      color: colorScheme.error,
                    ),
                  ),
              },
            ],
          ),
          if (item.status == BackendTrackDownloadStatus.downloading) ...[
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: item.progress > 0 ? item.progress : null,
              minHeight: 3,
              color: colorScheme.secondary,
            ),
          ],
          if (item.status == BackendTrackDownloadStatus.failed &&
              item.errorMessage != null) ...[
            const SizedBox(height: 4),
            Text(
              item.errorMessage!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelSmall?.copyWith(color: colorScheme.error),
            ),
          ],
        ],
      ),
    );
  }
}
