import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tube_plus_v2/models/download_queue_models.dart';
import 'package:tube_plus_v2/providers/download_queue_provider.dart';
import 'package:tube_plus_v2/widgets/reorder_proxy.dart';

/// Displays the active sequential download, reorderable pending queue, and
/// recent completion/failure statuses from [downloadQueueProvider].
class DownloadQueueCard extends ConsumerWidget {
  const DownloadQueueCard({
    super.key,
    this.showActiveDownload = true,
  });

  final bool showActiveDownload;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queueState = ref.watch(downloadQueueProvider);
    final notifier = ref.read(downloadQueueProvider.notifier);
    final active = showActiveDownload ? queueState.currentDownload : null;
    final pending = queueState.queuedSongs;
    final history = queueState.completedOrFailedSongs;

    if (active == null && pending.isEmpty && history.isEmpty) {
      return const SizedBox.shrink();
    }

    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: active != null ? colorScheme.primary : colorScheme.outlineVariant,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (active != null) ...[
            Row(
              children: [
                Icon(
                  Icons.downloading_rounded,
                  size: 18,
                  color: colorScheme.secondary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        active.track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall,
                      ),
                      Text(
                        '${(active.progress * 100).round()}% · ${active.mbDownloaded.toStringAsFixed(1)} MB',
                        style: textTheme.labelSmall?.copyWith(
                          color: colorScheme.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: notifier.cancelCurrentDownload,
                  tooltip: 'Cancel Download',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  icon: Icon(
                    Icons.stop_circle_outlined,
                    color: colorScheme.error,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: active.progress > 0 ? active.progress : null,
              minHeight: 4,
            ),
            if (pending.isNotEmpty) const SizedBox(height: 12),
          ],
          if (pending.isNotEmpty) ...[
            Row(
              children: [
                Icon(
                  Icons.queue_music_rounded,
                  size: 18,
                  color: colorScheme.tertiary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'DOWNLOAD QUEUE (${pending.length})',
                    style: textTheme.labelSmall?.copyWith(
                      color: colorScheme.tertiary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: notifier.clearQueuedSongs,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  child: const Text('Clear'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              proxyDecorator: buildReorderProxyDecorator,
              onReorderStart: onReorderDragStart,
              itemCount: pending.length,
              onReorderItem: notifier.reorderQueuedSongs,
              itemBuilder: (context, index) {
                final item = pending[index];
                final rawThumb = item.track.thumbnailUrl.trim();
                final thumbUrl = rawThumb.startsWith('//')
                    ? 'https:$rawThumb'
                    : rawThumb.isNotEmpty
                        ? rawThumb
                        : (!item.track.isDirectUrl && item.track.id.isNotEmpty
                            ? 'https://i.ytimg.com/vi/${item.track.id}/hqdefault.jpg'
                            : '');
                return ReorderableDelayedDragStartListener(
                  key: ValueKey('dl-queue-${item.track.id}'),
                  index: index,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            width: 48,
                            height: 36,
                            color: colorScheme.surfaceContainer,
                            child: thumbUrl.isNotEmpty
                                ? CachedNetworkImage(
                                    imageUrl: thumbUrl,
                                    fit: BoxFit.cover,
                                    errorWidget: (_, _, _) => Icon(
                                      Icons.headphones_rounded,
                                      size: 18,
                                      color: colorScheme.secondary,
                                    ),
                                  )
                                : Icon(
                                    Icons.headphones_rounded,
                                    size: 18,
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
                                item.track.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                item.track.channel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () =>
                              notifier.removeQueuedSong(item.track.id),
                          tooltip: 'Remove from queue',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          icon: const Icon(Icons.close_rounded, size: 20),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
          if (history.isNotEmpty && active == null && pending.isEmpty) ...[
            Row(
              children: [
                Icon(
                  history.first.status == DownloadItemStatus.failed
                      ? Icons.error_outline_rounded
                      : Icons.check_circle_outline_rounded,
                  size: 16,
                  color: history.first.status == DownloadItemStatus.failed
                      ? colorScheme.error
                      : colorScheme.secondary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Last: ${history.first.track.title} (${history.first.status.name})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: notifier.clearHistory,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: const Text('Dismiss'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
