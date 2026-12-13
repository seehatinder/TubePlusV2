import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tube_plus_v2/models/tubepulse_models.dart';
import 'package:tube_plus_v2/providers/download_queue_provider.dart';
import 'package:tube_plus_v2/providers/tubepulse_providers.dart';
import 'package:tube_plus_v2/screens/discover/widgets/add_to_playlist_dialog.dart';
import 'package:tube_plus_v2/services/offline_file_helper.dart';
import 'package:tube_plus_v2/widgets/download_queue_card.dart';

class OfflineScreen extends ConsumerStatefulWidget {
  const OfflineScreen({super.key});

  @override
  ConsumerState<OfflineScreen> createState() => _OfflineScreenState();
}

class _OfflineScreenState extends ConsumerState<OfflineScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  bool _deleteWithoutConfirm = false;
  final Set<String> _expandedGroupIds = {};

  @override
  void initState() {
    super.initState();
    _loadDeletePref();
  }

  Future<void> _loadDeletePref() async {
    final saved =
        await ref.read(localStorageServiceProvider).loadDeleteWithoutConfirm();
    if (mounted) {
      setState(() => _deleteWithoutConfirm = saved);
    }
  }

  Future<void> _setDeleteWithoutConfirm(bool value) async {
    setState(() => _deleteWithoutConfirm = value);
    await ref
        .read(localStorageServiceProvider)
        .saveDeleteWithoutConfirm(value);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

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

  static const _folderChannel = MethodChannel('com.tubepulse/folder_picker');

  String _extractFolderName(Uri folderUri) {
    final segments = folderUri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segments.isEmpty) return 'Imported Folder';
    final decoded = Uri.decodeComponent(segments.last);
    final afterColon = decoded.contains(':') ? decoded.split(':').last : decoded;
    final parts = afterColon
        .split(RegExp(r'[/\\]'))
        .where((s) => s.isNotEmpty)
        .toList();
    return parts.isNotEmpty ? parts.last : 'Imported Folder';
  }

  Future<void> _importFolder() async {
    if (kIsWeb) {
      ref
          .read(snackBarNoticeProvider.notifier)
          .show('Folder import is supported on mobile and desktop.');
      return;
    }
    try {
      final folderUri = await FilePicker.pickDirectory();
      if (folderUri == null) return;

      final folderName = _extractFolderName(folderUri);
      final List<ImportedAudioFile> audioFiles;

      if (folderUri.scheme == 'content') {
        final rawList = await _folderChannel.invokeMethod<List<dynamic>>(
          'listAudioFiles',
          {'treeUri': folderUri.toString()},
        );
        audioFiles = (rawList ?? const [])
            .map((e) {
              final map = Map<String, dynamic>.from(e as Map);
              return ImportedAudioFile(
                path: map['uri'] as String? ?? '',
                name: map['name'] as String? ?? '',
                sizeBytes: (map['sizeBytes'] as num?)?.toInt() ?? 0,
              );
            })
            .where((f) => f.path.isNotEmpty && f.name.isNotEmpty)
            .toList();
      } else {
        audioFiles = await listAudioFilesInDirectory(folderUri.toFilePath());
      }

      if (audioFiles.isEmpty) {
        ref
            .read(snackBarNoticeProvider.notifier)
            .show('No audio files found in "$folderName".');
        return;
      }

      final existingSongs = ref.read(offlineProvider).songs;
      final newSongs = <YouTubeItem>[];
      final playlistTracks = <YouTubeItem>[];

      for (final file in audioFiles) {
        final existing =
            existingSongs.where((s) => s.streamUrl == file.path).firstOrNull;
        if (existing != null) {
          playlistTracks.add(existing);
        } else {
          final item = YouTubeItem(
            id: 'local-${file.path.hashCode.abs()}-${file.name}',
            title: file.name,
            channel: folderName,
            thumbnailUrl: '',
            publishedAt: DateTime.now(),
            isOffline: true,
            isDirectUrl: true,
            streamUrl: file.path,
            fileSizeBytes: file.sizeBytes,
          );
          newSongs.add(item);
          playlistTracks.add(item);
        }
      }

      if (newSongs.isNotEmpty) {
        ref.read(offlineProvider.notifier).importSongs(newSongs);
      }
      ref.read(playlistsProvider.notifier).createPlaylist(
            name: folderName,
            category: 'Music',
            initialTracks: playlistTracks,
          );
      ref.read(snackBarNoticeProvider.notifier).show(
            'Imported ${playlistTracks.length} track(s) into playlist "$folderName".',
          );
      } on MissingPluginException {
        ref.read(snackBarNoticeProvider.notifier).show(
              'Please rebuild/reinstall the app (native Android code updated) to enable folder import.',
            );
      } catch (e) {
        ref
            .read(snackBarNoticeProvider.notifier)
            .show('Could not import folder: $e');
      }
  }

  @override
  Widget build(BuildContext context) {
    final offline = ref.watch(offlineProvider);
    final playlists = ref.watch(playlistsProvider);
    final dlQueue = ref.watch(downloadQueueProvider);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final query = _searchQuery.trim().toLowerCase();
    final filteredSongs = query.isEmpty
        ? offline.songs
        : offline.songs.where((s) {
            if (s.title.toLowerCase().contains(query) ||
                s.channel.toLowerCase().contains(query)) {
              return true;
            }
            return playlists.any(
              (pl) =>
                  pl.name.toLowerCase().contains(query) &&
                  pl.tracks.any((t) => t.id == s.id),
            );
          }).toList();

    final filteredById = {for (final s in filteredSongs) s.id: s};
    final groupedSections = <({UserPlaylist playlist, List<YouTubeItem> songs})>[];
    final groupedSongIds = <String>{};

    for (final pl in playlists) {
      if (pl.tracks.length <= 10) continue;
      final songsInGroup = <YouTubeItem>[];
      for (final track in pl.tracks) {
        final match = filteredById[track.id];
        if (match != null) {
          songsInGroup.add(match);
          groupedSongIds.add(match.id);
        }
      }
      if (songsInGroup.isNotEmpty) {
        groupedSections.add((playlist: pl, songs: songsInGroup));
      }
    }

    final ungroupedSongs = [
      for (final s in filteredSongs)
        if (!groupedSongIds.contains(s.id)) s,
    ];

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
                      onPressed: _importFolder,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.create_new_folder_rounded, size: 18),
                      label: const Text(
                        'Import Folder',
                        maxLines: 1,
                        softWrap: false,
                      ),
                    ),
                    if (offline.songs.isNotEmpty)
                      FilledButton.tonalIcon(
                        onPressed: () {
                          ref.read(playerProvider.notifier).playQueue(
                                offline.songs,
                                startIndex: 0,
                                playlistTitle: 'Offline Library',
                              );
                          context.go('/player');
                        },
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.play_arrow_rounded, size: 18),
                        label: const Text(
                          'Play All',
                          maxLines: 1,
                          softWrap: false,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _searchCtrl,
                  onChanged: (value) => setState(() => _searchQuery = value),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Search offline songs or playlists…',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _searchQuery = '');
                            },
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.close_rounded),
                          )
                        : null,
                    filled: true,
                    fillColor: colorScheme.surfaceContainer,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: colorScheme.outlineVariant),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: colorScheme.outlineVariant),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text('Delete without confirming'),
                  value: _deleteWithoutConfirm,
                  onChanged: _setDeleteWithoutConfirm,
                ),
              ],
            ),
          ),
        ),
        if (dlQueue.isDownloading ||
            dlQueue.queuedSongs.isNotEmpty ||
            dlQueue.completedOrFailedSongs.isNotEmpty)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 4, 20, 10),
              child: DownloadQueueCard(),
            ),
          ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 100),
          sliver: filteredSongs.isEmpty
              ? SliverToBoxAdapter(
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: colorScheme.outlineVariant),
                    ),
                    child: Text(
                      offline.songs.isEmpty
                          ? 'Import local audio files or play direct audio/RSS/M3U links via Play URL to build your zero-data library.'
                          : 'No offline songs match "${_searchQuery.trim()}".',
                      style: textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              : SliverList.list(
                  children: [
                    for (final group in groupedSections) ...[
                      _OfflinePlaylistGroupCard(
                        playlist: group.playlist,
                        offlineSongs: group.songs,
                        isExpanded: _expandedGroupIds
                            .contains(group.playlist.id),
                        onToggleExpand: () {
                          setState(() {
                            if (_expandedGroupIds
                                .contains(group.playlist.id)) {
                              _expandedGroupIds.remove(group.playlist.id);
                            } else {
                              _expandedGroupIds.add(group.playlist.id);
                            }
                          });
                        },
                        onPlayPlaylist: () async {
                          if (group.playlist.tracks.isEmpty) return;
                          final playerNotifier =
                              ref.read(playerProvider.notifier);
                          await playerNotifier.clearQueue();
                          await playerNotifier.playQueue(
                            group.playlist.tracks,
                            playlistTitle: group.playlist.name,
                          );
                          if (context.mounted) context.go('/player');
                        },
                        buildSongCard: (song) {
                          final songPlaylists = [
                            for (final pl in playlists)
                              if (pl.tracks.any((t) => t.id == song.id)) pl,
                          ];
                          return _OfflineSongCard(
                            song: song,
                            playlists: songPlaylists,
                            onPlay: () {
                              ref.read(playerProvider.notifier).playItem(song);
                              context.go('/player');
                            },
                            onTapPlaylist: (pl) async {
                              if (pl.tracks.isEmpty) return;
                              final playerNotifier =
                                  ref.read(playerProvider.notifier);
                              await playerNotifier.clearQueue();
                              await playerNotifier.playQueue(
                                pl.tracks,
                                playlistTitle: pl.name,
                              );
                            },
                            onAddToPlaylist: () =>
                                showAddToPlaylistDialog(context, track: song),
                            onPlayNext: () =>
                                ref.read(playerProvider.notifier).playNext(song),
                            onDelete: () {
                              if (_deleteWithoutConfirm) {
                                ref
                                    .read(offlineProvider.notifier)
                                    .deleteSong(song.id);
                              } else {
                                _confirmDeleteSong(song);
                              }
                            },
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                    ],
                    for (var i = 0; i < ungroupedSongs.length; i++) ...[
                      Builder(
                        builder: (context) {
                          final song = ungroupedSongs[i];
                          final songPlaylists = [
                            for (final pl in playlists)
                              if (pl.tracks.any((t) => t.id == song.id)) pl,
                          ];
                          return _OfflineSongCard(
                            song: song,
                            playlists: songPlaylists,
                            onPlay: () {
                              ref.read(playerProvider.notifier).playItem(song);
                              context.go('/player');
                            },
                            onTapPlaylist: (pl) async {
                              if (pl.tracks.isEmpty) return;
                              final playerNotifier =
                                  ref.read(playerProvider.notifier);
                              await playerNotifier.clearQueue();
                              await playerNotifier.playQueue(
                                pl.tracks,
                                playlistTitle: pl.name,
                              );
                            },
                            onAddToPlaylist: () =>
                                showAddToPlaylistDialog(context, track: song),
                            onPlayNext: () =>
                                ref.read(playerProvider.notifier).playNext(song),
                            onDelete: () {
                              if (_deleteWithoutConfirm) {
                                ref
                                    .read(offlineProvider.notifier)
                                    .deleteSong(song.id);
                              } else {
                                _confirmDeleteSong(song);
                              }
                            },
                          );
                        },
                      ),
                      if (i < ungroupedSongs.length - 1)
                        const SizedBox(height: 10),
                    ],
                  ],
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

class _OfflineSongCard extends StatefulWidget {
  const _OfflineSongCard({
    required this.song,
    this.playlists = const [],
    required this.onPlay,
    required this.onTapPlaylist,
    required this.onAddToPlaylist,
    required this.onPlayNext,
    required this.onDelete,
  });

  final YouTubeItem song;
  final List<UserPlaylist> playlists;
  final VoidCallback onPlay;
  final ValueChanged<UserPlaylist> onTapPlaylist;
  final VoidCallback onAddToPlaylist;
  final VoidCallback onPlayNext;
  final VoidCallback onDelete;

  @override
  State<_OfflineSongCard> createState() => _OfflineSongCardState();
}

class _OfflineSongCardState extends State<_OfflineSongCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _queueAnimController;
  late final Animation<double> _queueCurve;
  bool _addedToQueue = false;
  Timer? _resetTimer;

  @override
  void initState() {
    super.initState();
    _queueAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
      reverseDuration: const Duration(milliseconds: 350),
    );
    _queueCurve = CurvedAnimation(
      parent: _queueAnimController,
      curve: Curves.easeOutBack,
      reverseCurve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    _resetTimer?.cancel();
    _queueAnimController.dispose();
    super.dispose();
  }

  void _handlePlayNext() {
    widget.onPlayNext();
    _resetTimer?.cancel();
    setState(() => _addedToQueue = true);
    _queueAnimController.forward(from: 0.0);
    _resetTimer = Timer(const Duration(milliseconds: 650), () {
      if (!mounted) return;
      _queueAnimController.reverse().whenComplete(() {
        if (mounted) {
          setState(() => _addedToQueue = false);
        }
      });
    });
  }

  String _effectiveThumb(YouTubeItem item) {
    final raw = item.thumbnailUrl.trim();
    if (raw.startsWith('//')) return 'https:$raw';
    if (raw.isNotEmpty) return raw;
    if (!item.isPlaylist &&
        !item.id.startsWith('local-') &&
        !item.id.startsWith('url-') &&
        item.id.isNotEmpty) {
      return 'https://i.ytimg.com/vi/${item.id}/hqdefault.jpg';
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final thumbUrl = _effectiveThumb(widget.song);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: 56,
              height: 44,
              color: colorScheme.surfaceContainerHigh,
              child: thumbUrl.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: thumbUrl,
                      fit: BoxFit.cover,
                      errorWidget: (_, _, _) => Icon(
                        Icons.offline_pin_rounded,
                        color: colorScheme.secondary,
                      ),
                    )
                  : Icon(
                      Icons.offline_pin_rounded,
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
                  widget.song.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Icon(
                      Icons.offline_pin_rounded,
                      size: 13,
                      color: colorScheme.secondary,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        '${widget.song.channel} · ${formatBytes(widget.song.fileSizeBytes)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall,
                      ),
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
                    onPressed: widget.onPlay,
                    tooltip: 'Play',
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
                    onPressed: widget.onAddToPlaylist,
                    tooltip: 'Add to Playlist',
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(
                      minWidth: 40,
                      minHeight: 40,
                    ),
                    icon: const Icon(Icons.playlist_add_rounded, size: 20),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    onPressed: widget.onDelete,
                    tooltip: 'Delete',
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
                  AnimatedBuilder(
                    animation: _queueCurve,
                    builder: (context, _) {
                      final t = _queueCurve.value.clamp(0.0, 1.0);
                      final iconColor = Color.lerp(
                        colorScheme.secondary,
                        colorScheme.primary,
                        t,
                      );
                      final bgColor = colorScheme.primary.withValues(
                        alpha: 0.2 * t,
                      );
                      final scale = 1.0 + (0.25 * _queueCurve.value);
                      return Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: bgColor,
                        ),
                        child: IconButton(
                          onPressed: _handlePlayNext,
                          tooltip: 'Add to Queue',
                          padding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(
                            minWidth: 40,
                            minHeight: 40,
                          ),
                          icon: Transform.scale(
                            scale: scale,
                            child: Icon(
                              _addedToQueue
                                  ? Icons.playlist_add_check_rounded
                                  : Icons.playlist_play_rounded,
                              size: 22,
                              color: iconColor,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ],
          ),
          if (widget.playlists.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final pl in widget.playlists)
                  _AnimatedPlaylistPill(
                    playlist: pl,
                    onTap: () => widget.onTapPlaylist(pl),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _AnimatedPlaylistPill extends StatefulWidget {
  const _AnimatedPlaylistPill({
    required this.playlist,
    required this.onTap,
  });

  final UserPlaylist playlist;
  final VoidCallback onTap;

  @override
  State<_AnimatedPlaylistPill> createState() => _AnimatedPlaylistPillState();
}

class _AnimatedPlaylistPillState extends State<_AnimatedPlaylistPill>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _curve;
  bool _playingFeedback = false;
  Timer? _resetTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
      reverseDuration: const Duration(milliseconds: 350),
    );
    _curve = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutBack,
      reverseCurve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    _resetTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _handleTap() {
    widget.onTap();
    _resetTimer?.cancel();
    setState(() => _playingFeedback = true);
    _controller.forward(from: 0.0);
    _resetTimer = Timer(const Duration(milliseconds: 650), () {
      if (!mounted) return;
      _controller.reverse().whenComplete(() {
        if (mounted) {
          setState(() => _playingFeedback = false);
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return AnimatedBuilder(
      animation: _curve,
      builder: (context, _) {
        final t = _curve.value.clamp(0.0, 1.0);
        final bgColor = Color.lerp(
          colorScheme.secondaryContainer,
          colorScheme.primaryContainer,
          t,
        );
        final fgColor = Color.lerp(
          colorScheme.secondary,
          colorScheme.primary,
          t,
        );
        final scale = 1.0 + (0.12 * _curve.value);
        return Transform.scale(
          scale: scale,
          child: Material(
            color: bgColor,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: _handleTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _playingFeedback
                          ? Icons.play_arrow_rounded
                          : Icons.queue_music_rounded,
                      size: 13,
                      color: fgColor,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      widget.playlist.name,
                      style: textTheme.labelSmall?.copyWith(
                        color: fgColor,
                        fontWeight: _playingFeedback ? FontWeight.w700 : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _OfflinePlaylistGroupCard extends StatelessWidget {
  const _OfflinePlaylistGroupCard({
    required this.playlist,
    required this.offlineSongs,
    required this.isExpanded,
    required this.onToggleExpand,
    required this.onPlayPlaylist,
    required this.buildSongCard,
  });

  final UserPlaylist playlist;
  final List<YouTubeItem> offlineSongs;
  final bool isExpanded;
  final VoidCallback onToggleExpand;
  final VoidCallback onPlayPlaylist;
  final Widget Function(YouTubeItem song) buildSongCard;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isExpanded
                  ? colorScheme.secondary
                  : colorScheme.outlineVariant,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onToggleExpand,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 44,
                    decoration: BoxDecoration(
                      color: colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.folder_copy_rounded,
                      color: colorScheme.secondary,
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
                          style: textTheme.titleSmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${offlineSongs.length} offline songs · ${playlist.category}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: onPlayPlaylist,
                    tooltip: 'Play Playlist',
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    icon: Icon(
                      Icons.play_arrow_rounded,
                      color: colorScheme.primary,
                    ),
                  ),
                  Icon(
                    isExpanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                ],
              ),
            ),
          ),
        ),
        if (isExpanded) ...[
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Column(
              children: [
                for (var i = 0; i < offlineSongs.length; i++) ...[
                  buildSongCard(offlineSongs[i]),
                  if (i < offlineSongs.length - 1) const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
