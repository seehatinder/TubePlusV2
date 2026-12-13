import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tube_plus_v2/models/tubepulse_models.dart';
import 'package:tube_plus_v2/providers/tubepulse_providers.dart';
import 'package:tube_plus_v2/screens/discover/widgets/add_to_playlist_dialog.dart';

class OfflineScreen extends ConsumerStatefulWidget {
  const OfflineScreen({super.key});

  @override
  ConsumerState<OfflineScreen> createState() => _OfflineScreenState();
}

class _OfflineScreenState extends ConsumerState<OfflineScreen> {
  Future<void> _importAudioFiles() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const [
          'mp3',
          'm4a',
          'wav',
          'ogg',
          'aac',
          'flac',
          'opus',
        ],
      );
      if (files.isEmpty) return;

      final imported = <YouTubeItem>[];
      for (final file in files) {
        final pathOrName = kIsWeb ? file.name : (file.path ?? file.name);
        final fileSize = file.lengthSync() ?? (await file.length()) ?? 0;
        imported.add(
          YouTubeItem(
            id: 'local-${file.name}-${DateTime.now().microsecondsSinceEpoch}',
            title: file.name,
            channel: 'Local File',
            thumbnailUrl: '',
            publishedAt: DateTime.now(),
            isOffline: true,
            isDirectUrl: true,
            streamUrl: pathOrName,
            fileSizeBytes: fileSize,
          ),
        );
      }
      ref.read(offlineProvider.notifier).importSongs(imported);
    } catch (e) {
      ref
          .read(snackBarNoticeProvider.notifier)
          .show('Could not import audio files: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final offline = ref.watch(offlineProvider);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Offline Library', style: textTheme.headlineMedium),
                const SizedBox(height: 2),
                Text(
                  '${offline.songs.length} tracks · ${formatBytes(offline.totalBytes)} · 0 mobile data',
                  style: textTheme.labelSmall?.copyWith(
                    color: colorScheme.secondary,
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _importAudioFiles,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.audio_file_rounded, size: 18),
                  label: const Text(
                    'Import Audio Files',
                    maxLines: 1,
                    softWrap: false,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (offline.activeDownload != null)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
              child: Container(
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
                            offline.activeDownload!.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleSmall,
                          ),
                        ),
                        Text(
                          '${offline.activeDownload!.mbDownloaded.toStringAsFixed(1)} MB',
                          style: textTheme.labelSmall?.copyWith(
                            color: colorScheme.secondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: offline.activeDownload!.progress,
                      minHeight: 4,
                    ),
                  ],
                ),
              ),
            ),
          ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 100),
          sliver: offline.songs.isEmpty
              ? SliverToBoxAdapter(
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: colorScheme.outlineVariant),
                    ),
                    child: Text(
                      'Import local audio files or play direct audio/RSS/M3U links via Play URL to build your zero-data library.',
                      style: textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              : SliverList.separated(
                  itemCount: offline.songs.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final song = offline.songs[index];
                    return _OfflineSongCard(
                      song: song,
                      onPlay: () {
                        ref.read(playerProvider.notifier).playQueue(
                              offline.songs,
                              startIndex: index,
                              playlistTitle: 'Offline Library',
                            );
                        context.go('/player');
                      },
                      onAddToPlaylist: () =>
                          showAddToPlaylistDialog(context, track: song),
                      onDelete: () => _confirmDeleteSong(song),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _confirmDeleteSong(YouTubeItem song) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Offline Audio?'),
        content: Text('Remove "${song.title}" from your Offline Library?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      ref.read(offlineProvider.notifier).deleteSong(song.id);
    }
  }
}

class _OfflineSongCard extends StatelessWidget {
  const _OfflineSongCard({
    required this.song,
    required this.onPlay,
    required this.onAddToPlaylist,
    required this.onDelete,
  });

  final YouTubeItem song;
  final VoidCallback onPlay;
  final VoidCallback onAddToPlaylist;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '0 DATA',
              style: textTheme.labelSmall?.copyWith(
                color: colorScheme.secondary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  song.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  '${song.channel} · ${formatBytes(song.fileSizeBytes)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onPlay,
            tooltip: 'Play',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: Icon(Icons.play_arrow_rounded, color: colorScheme.primary),
          ),
          IconButton(
            onPressed: onAddToPlaylist,
            tooltip: 'Add to Playlist',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: const Icon(Icons.playlist_add_rounded),
          ),
          IconButton(
            onPressed: onDelete,
            tooltip: 'Delete',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: Icon(Icons.delete_outline_rounded, color: colorScheme.error),
          ),
        ],
      ),
    );
  }
}
