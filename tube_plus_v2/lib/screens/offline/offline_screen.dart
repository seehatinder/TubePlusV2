import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tube_plus_v2/models/tubepulse_models.dart';
import 'package:tube_plus_v2/providers/tubepulse_providers.dart';
import 'package:tube_plus_v2/widgets/category_picker.dart';
import 'package:tube_plus_v2/widgets/share_playlist_dialog.dart';

class OfflineScreen extends ConsumerStatefulWidget {
  const OfflineScreen({super.key});

  @override
  ConsumerState<OfflineScreen> createState() => _OfflineScreenState();
}

class _OfflineScreenState extends ConsumerState<OfflineScreen> {
  int _sectionIndex = 0; // 0 = Songs, 1 = Playlists
  String _selectedCategory = 'All';
  String? _openPlaylistId;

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

    if (_openPlaylistId != null) {
      final active =
          offline.playlists.where((p) => p.id == _openPlaylistId).firstOrNull;
      if (active != null) {
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) setState(() => _openPlaylistId = null);
          },
          child: _OfflinePlaylistDetailView(
            playlist: active,
            onBack: () => setState(() => _openPlaylistId = null),
            onEdit: () => _showOfflinePlaylistDialog(existing: active),
            onShare: () => showSharePlaylistDialog(
              context,
              playlist: active,
              onFeedback: (msg) =>
                  ref.read(snackBarNoticeProvider.notifier).show(msg),
            ),
            onDelete: () {
              ref
                  .read(offlineProvider.notifier)
                  .deleteOfflinePlaylist(active.id);
              setState(() => _openPlaylistId = null);
            },
          ),
        );
      }
      _openPlaylistId = null;
    }

    final categories = <String>{
      'All',
      ...kPresetPlaylistCategories,
      for (final p in offline.playlists) p.category,
    }.toList();

    final filteredPlaylists = _selectedCategory == 'All'
        ? offline.playlists
        : offline.playlists
            .where((p) => p.category == _selectedCategory)
            .toList();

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
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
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
                    FilledButton.tonalIcon(
                      onPressed: () => _showOfflinePlaylistDialog(),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.playlist_add_rounded, size: 18),
                      label: const Text(
                        'New Playlist',
                        maxLines: 1,
                        softWrap: false,
                      ),
                    ),
                  ],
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
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(
                  value: 0,
                  icon: Icon(Icons.music_note_rounded),
                  label: Text('Songs'),
                ),
                ButtonSegment(
                  value: 1,
                  icon: Icon(Icons.queue_music_rounded),
                  label: Text('Playlists'),
                ),
              ],
              selected: {_sectionIndex},
              onSelectionChanged: (s) =>
                  setState(() => _sectionIndex = s.first),
            ),
          ),
        ),
        if (_sectionIndex == 0)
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
                            _showAddToOfflinePlaylistDialog(song),
                        onDelete: () => _confirmDeleteSong(song),
                      );
                    },
                  ),
          )
        else ...[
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
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 100),
            sliver: filteredPlaylists.isEmpty
                ? SliverToBoxAdapter(
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainer,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: colorScheme.outlineVariant),
                      ),
                      child: Text(
                        'No offline playlists yet. Tap "New Playlist" above to organize local audio.',
                        style: textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  )
                : SliverList.separated(
                    itemCount: filteredPlaylists.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final pl = filteredPlaylists[index];
                      return _OfflinePlaylistCard(
                        playlist: pl,
                        onOpen: () => setState(() => _openPlaylistId = pl.id),
                        onPlay: () {
                          if (pl.tracks.isEmpty) return;
                          ref.read(playerProvider.notifier).playQueue(
                                pl.tracks,
                                playlistTitle: pl.name,
                              );
                          context.go('/player');
                        },
                        onEdit: () => _showOfflinePlaylistDialog(existing: pl),
                        onShare: () => showSharePlaylistDialog(
                          context,
                          playlist: pl,
                          onFeedback: (msg) => ref
                              .read(snackBarNoticeProvider.notifier)
                              .show(msg),
                        ),
                        onDelete: () => ref
                            .read(offlineProvider.notifier)
                            .deleteOfflinePlaylist(pl.id),
                      );
                    },
                  ),
          ),
        ],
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

  Future<void> _showOfflinePlaylistDialog({UserPlaylist? existing}) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _OfflinePlaylistDialog(existing: existing),
    );
  }

  Future<void> _showAddToOfflinePlaylistDialog(YouTubeItem song) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _AddToOfflinePlaylistDialog(song: song),
    );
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
            tooltip: 'Add to Offline Playlist',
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

class _OfflinePlaylistCard extends StatelessWidget {
  const _OfflinePlaylistCard({
    required this.playlist,
    required this.onOpen,
    required this.onPlay,
    required this.onEdit,
    required this.onShare,
    required this.onDelete,
  });

  final UserPlaylist playlist;
  final VoidCallback onOpen;
  final VoidCallback onPlay;
  final VoidCallback onEdit;
  final VoidCallback onShare;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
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
                    Text(
                      '${playlist.category} · ${playlist.tracks.length} tracks · ${formatBytes(playlist.totalBytes)}',
                      style: textTheme.labelSmall,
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
                onPressed: onEdit,
                tooltip: 'Edit',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: const Icon(Icons.edit_outlined, size: 20),
              ),
              IconButton(
                onPressed: onShare,
                tooltip: 'Share',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: const Icon(Icons.share_rounded, size: 20),
              ),
              IconButton(
                onPressed: onDelete,
                tooltip: 'Delete',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon:
                    Icon(Icons.delete_outline_rounded, color: colorScheme.error),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OfflinePlaylistDetailView extends ConsumerWidget {
  const _OfflinePlaylistDetailView({
    required this.playlist,
    required this.onBack,
    required this.onEdit,
    required this.onShare,
    required this.onDelete,
  });

  final UserPlaylist playlist;
  final VoidCallback onBack;
  final VoidCallback onEdit;
  final VoidCallback onShare;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
      children: [
        Row(
          children: [
            IconButton(
              onPressed: onBack,
              tooltip: 'Back',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.arrow_back_rounded),
            ),
            Expanded(
              child: Text(
                playlist.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleLarge,
              ),
            ),
            IconButton(
              onPressed: onEdit,
              tooltip: 'Edit',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              onPressed: onShare,
              tooltip: 'Share',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.share_rounded),
            ),
            IconButton(
              onPressed: onDelete,
              tooltip: 'Delete',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: Icon(Icons.delete_outline_rounded, color: colorScheme.error),
            ),
          ],
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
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
            minimumSize: const Size(double.infinity, 48),
          ),
          icon: const Icon(Icons.play_arrow_rounded),
          label: const Text('Play All'),
        ),
        const SizedBox(height: 14),
        for (var i = 0; i < playlist.tracks.length; i++) ...[
          Container(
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
              leading: Icon(
                Icons.offline_pin_rounded,
                color: colorScheme.secondary,
              ),
              title: Text(
                playlist.tracks[i].title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: IconButton(
                onPressed: () => ref
                    .read(offlineProvider.notifier)
                    .removeTrackFromOfflinePlaylist(
                      playlist.id,
                      playlist.tracks[i].id,
                    ),
                tooltip: 'Remove from playlist',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: const Icon(Icons.remove_circle_outline_rounded),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _OfflinePlaylistDialog extends ConsumerStatefulWidget {
  const _OfflinePlaylistDialog({this.existing});

  final UserPlaylist? existing;

  @override
  ConsumerState<_OfflinePlaylistDialog> createState() =>
      _OfflinePlaylistDialogState();
}

class _OfflinePlaylistDialogState
    extends ConsumerState<_OfflinePlaylistDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _customCtrl;
  late String _selectedCategory;
  late bool _isCustom;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameCtrl = TextEditingController(text: existing?.name ?? '');
    final initialCat = existing?.category ?? kPresetPlaylistCategories.first;
    final isPreset = kPresetPlaylistCategories.contains(initialCat);
    _customCtrl = TextEditingController(text: isPreset ? '' : initialCat);
    _selectedCategory = isPreset ? initialCat : kPresetPlaylistCategories.first;
    _isCustom = !isPreset;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _customCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return AlertDialog(
      title: Text(
        existing == null ? 'New Offline Playlist' : 'Edit Offline Playlist',
      ),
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
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _nameCtrl,
          builder: (context, value, _) => FilledButton(
            onPressed: value.text.trim().isEmpty
                ? null
                : () {
                    final cat =
                        _isCustom ? _customCtrl.text.trim() : _selectedCategory;
                    if (existing == null) {
                      ref.read(offlineProvider.notifier).createOfflinePlaylist(
                            name: _nameCtrl.text,
                            category: cat,
                          );
                    } else {
                      ref.read(offlineProvider.notifier).updateOfflinePlaylist(
                            playlistId: existing.id,
                            name: _nameCtrl.text,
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

class _AddToOfflinePlaylistDialog extends ConsumerStatefulWidget {
  const _AddToOfflinePlaylistDialog({required this.song});

  final YouTubeItem song;

  @override
  ConsumerState<_AddToOfflinePlaylistDialog> createState() =>
      _AddToOfflinePlaylistDialogState();
}

class _AddToOfflinePlaylistDialogState
    extends ConsumerState<_AddToOfflinePlaylistDialog> {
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
    final playlists = ref.watch(offlineProvider).playlists;
    return AlertDialog(
      title: const Text('Add to Offline Playlist'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.song.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 12),
            for (final pl in playlists)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(pl.name),
                subtitle: Text('${pl.category} · ${pl.tracks.length} tracks'),
                onTap: () {
                  ref
                      .read(offlineProvider.notifier)
                      .addTrackToOfflinePlaylist(pl.id, widget.song);
                  Navigator.of(context).pop();
                },
              ),
            const Divider(),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                hintText: 'Or create new offline playlist',
              ),
            ),
            const SizedBox(height: 10),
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
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _nameCtrl,
          builder: (context, value, _) => FilledButton(
            onPressed: value.text.trim().isEmpty
                ? null
                : () {
                    final cat =
                        _isCustom ? _customCtrl.text.trim() : _selectedCategory;
                    ref.read(offlineProvider.notifier).createOfflinePlaylist(
                          name: _nameCtrl.text,
                          category: cat,
                          initialTracks: [widget.song],
                        );
                    Navigator.of(context).pop();
                  },
            style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
            child: const Text('Create & Add'),
          ),
        ),
      ],
    );
  }
}
