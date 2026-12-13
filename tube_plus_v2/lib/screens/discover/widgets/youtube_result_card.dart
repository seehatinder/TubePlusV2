import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tube_plus_v2/models/tubepulse_models.dart';

class YouTubeResultCard extends StatelessWidget {
  const YouTubeResultCard({
    super.key,
    required this.item,
    required this.skipThumbnails,
    required this.isAudioOnly,
    required this.onPlay,
    required this.onSecondaryAction,
    this.onSaveOffline,
    this.onCancelDownload,
    this.onDeleteOffline,
    this.isSavedOffline = false,
    this.isDownloading = false,
    this.isQueued = false,
    this.downloadProgress = 0.0,
  });

  final YouTubeItem item;
  final bool skipThumbnails;
  final bool isAudioOnly;
  final VoidCallback onPlay;
  final VoidCallback onSecondaryAction;
  final VoidCallback? onSaveOffline;
  final VoidCallback? onCancelDownload;
  final VoidCallback? onDeleteOffline;
  final bool isSavedOffline;
  final bool isDownloading;
  final bool isQueued;
  final double downloadProgress;

  String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  String _effectiveThumbnailUrl() {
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
    final thumbUrl = _effectiveThumbnailUrl();
    const headerHeight = 168.0;

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onPlay,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: double.infinity,
                  height: headerHeight,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Container(color: colorScheme.surfaceContainerHigh),
                      if (thumbUrl.isNotEmpty)
                        CachedNetworkImage(
                          imageUrl: thumbUrl,
                          fit: BoxFit.cover,
                          errorWidget: (_, _, _) => _PlaceholderArt(
                            isPlaylist: item.isPlaylist,
                          ),
                        )
                      else
                        _PlaceholderArt(isPlaylist: item.isPlaylist),
                      Positioned(
                        top: 12,
                        left: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: item.isPlaylist
                                ? colorScheme.secondary
                                : colorScheme.primary,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                item.isPlaylist
                                    ? Icons.playlist_play_rounded
                                    : Icons.headphones_rounded,
                                size: 14,
                                color: item.isPlaylist
                                    ? colorScheme.onSecondary
                                    : colorScheme.onPrimary,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                item.isPlaylist ? 'PLAYLIST' : 'TRACK',
                                style: textTheme.labelSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: item.isPlaylist
                                      ? colorScheme.onSecondary
                                      : colorScheme.onPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        top: 12,
                        right: 12,
                        child: isSavedOffline
                            ? Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: colorScheme.secondary,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.offline_pin_rounded,
                                      size: 14,
                                      color: colorScheme.onSecondary,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      'OFFLINE',
                                      style: textTheme.labelSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: colorScheme.onSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                      Positioned(
                        right: 12,
                        bottom: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.72),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isSavedOffline
                                    ? Icons.offline_pin_rounded
                                    : isAudioOnly
                                        ? Icons.headphones_rounded
                                        : Icons.play_arrow_rounded,
                                size: 14,
                                color: colorScheme.secondary,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                isSavedOffline
                                    ? 'PLAY OFFLINE'
                                    : isAudioOnly
                                        ? 'STREAM AUDIO'
                                        : 'PLAY',
                                style: textTheme.labelSmall?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleMedium,
                            ),
                          ),
                          if (isDownloading) ...[
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                value: downloadProgress > 0
                                    ? downloadProgress
                                    : null,
                                strokeWidth: 2.2,
                                color: colorScheme.secondary,
                              ),
                            ),
                          ] else if (isSavedOffline) ...[
                            const SizedBox(width: 8),
                            Icon(
                              Icons.offline_pin_rounded,
                              size: 20,
                              color: colorScheme.secondary,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.channel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            item.publishedLabel ?? _formatDate(item.publishedAt),
                            style: textTheme.labelSmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Tooltip(
                              message: item.isPlaylist
                                  ? 'Save List'
                                  : 'Add to Playlist',
                              child: OutlinedButton(
                                onPressed: onSecondaryAction,
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 48),
                                  side: BorderSide(color: colorScheme.outline),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: Icon(
                                  item.isPlaylist
                                      ? Icons.bookmark_add_rounded
                                      : Icons.playlist_add_rounded,
                                  size: 22,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Tooltip(
                              message: isSavedOffline
                                  ? 'Play Offline'
                                  : isAudioOnly
                                      ? 'Play Audio'
                                      : 'Play',
                              child: FilledButton(
                                onPressed: onPlay,
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 48),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: const Icon(
                                  Icons.play_arrow_rounded,
                                  size: 24,
                                ),
                              ),
                            ),
                          ),
                          if (onSaveOffline != null ||
                              (isSavedOffline &&
                                  onDeleteOffline != null)) ...[
                            const SizedBox(width: 8),
                            Expanded(
                              child: Tooltip(
                                message: isDownloading
                                    ? 'Cancel Download'
                                    : isQueued
                                        ? 'Queued · Tap to remove'
                                        : isSavedOffline
                                            ? 'Delete Offline Song'
                                            : item.isPlaylist
                                                ? 'Download Playlist'
                                                : 'Save Offline',
                                child: OutlinedButton(
                                  onPressed: (isDownloading || isQueued)
                                      ? onCancelDownload
                                      : isSavedOffline
                                          ? onDeleteOffline
                                          : onSaveOffline,
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 48),
                                    foregroundColor: isSavedOffline
                                        ? colorScheme.error
                                        : isQueued
                                            ? colorScheme.tertiary
                                            : colorScheme.secondary,
                                    side: BorderSide(
                                      color: isDownloading
                                          ? colorScheme.secondary
                                          : isQueued
                                              ? colorScheme.tertiary
                                              : isSavedOffline
                                                  ? colorScheme.error
                                                  : colorScheme.outline,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: isDownloading
                                      ? SizedBox(
                                          width: 24,
                                          height: 24,
                                          child: Stack(
                                            alignment: Alignment.center,
                                            children: [
                                              CircularProgressIndicator(
                                                value: downloadProgress > 0
                                                    ? downloadProgress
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
                                          isQueued
                                              ? Icons.schedule_rounded
                                              : isSavedOffline
                                                  ? Icons.delete_outline_rounded
                                                  : Icons
                                                      .download_for_offline_outlined,
                                          size: 22,
                                          color: isQueued
                                              ? colorScheme.tertiary
                                              : isSavedOffline
                                                  ? colorScheme.error
                                                  : colorScheme.secondary,
                                        ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PlaceholderArt extends StatelessWidget {
  const _PlaceholderArt({required this.isPlaylist});

  final bool isPlaylist;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: Icon(
        isPlaylist ? Icons.playlist_play_rounded : Icons.headphones_rounded,
        size: 34,
        color: colorScheme.secondary.withValues(alpha: 0.55),
      ),
    );
  }
}
