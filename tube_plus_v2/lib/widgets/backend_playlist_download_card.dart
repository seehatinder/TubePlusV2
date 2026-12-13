import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tube_plus_v2/models/playlist_download_models.dart';
import 'package:tube_plus_v2/models/tubepulse_models.dart';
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
                          : dl.awaitingConfirmation
                              ? '${dl.tracks.length} songs found · Confirmation needed'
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
          ] else if (dl.awaitingConfirmation) ...[
            const SizedBox(height: 10),
            _PlaylistCountPrompt(
              tracks: [
                for (final t in dl.tracks)
                  (
                    id: t.track.videoId,
                    title: t.track.title,
                    subtitle: t.track.formattedDuration.isNotEmpty
                        ? '${t.track.artist} · ${t.track.formattedDuration}'
                        : t.track.artist,
                  ),
              ],
              onConfirmIds: notifier.confirmSelectedTracks,
              onCancel: notifier.dismiss,
            ),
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

/// Prompts the user to confirm how many songs or which specific songs to
/// download when a playlist has more than 25 tracks.
Future<Set<String>?> showPlaylistDownloadCountDialog(
  BuildContext context, {
  required String playlistTitle,
  required List<YouTubeItem> tracks,
}) {
  return showDialog<Set<String>>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: const Text('Large Playlist'),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '"$playlistTitle" has ${tracks.length} songs. '
                  'Choose how many or pick specific songs to download:',
                ),
                const SizedBox(height: 12),
                _PlaylistCountPrompt(
                  tracks: [
                    for (final t in tracks)
                      (
                        id: t.id,
                        title: t.title,
                        subtitle: t.durationLabel.isNotEmpty
                            ? '${t.channel} · ${t.durationLabel}'
                            : t.channel,
                      ),
                  ],
                  onConfirmIds: (ids) => Navigator.of(dialogContext).pop(ids),
                  onCancel: () => Navigator.of(dialogContext).pop(),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

typedef _SelectableTrack = ({String id, String title, String subtitle});

class _PlaylistCountPrompt extends StatefulWidget {
  const _PlaylistCountPrompt({
    required this.tracks,
    required this.onConfirmIds,
    required this.onCancel,
  });

  final List<_SelectableTrack> tracks;
  final ValueChanged<Set<String>> onConfirmIds;
  final VoidCallback onCancel;

  @override
  State<_PlaylistCountPrompt> createState() => _PlaylistCountPromptState();
}

class _PlaylistCountPromptState extends State<_PlaylistCountPrompt> {
  late int _selectedCount = widget.tracks.length.clamp(1, 25);
  late Set<String> _selectedIds = {
    for (final t in widget.tracks.take(_selectedCount)) t.id,
  };
  late final TextEditingController _controller = TextEditingController(
    text: '$_selectedCount',
  );
  bool _showList = false;

  int get _totalTracks => widget.tracks.length;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _setCount(int count) {
    final clamped = count.clamp(1, _totalTracks);
    setState(() {
      _selectedCount = clamped;
      _selectedIds = {
        for (final t in widget.tracks.take(clamped)) t.id,
      };
      _controller.text = '$clamped';
    });
  }

  void _toggleTrack(String id, bool selected) {
    setState(() {
      if (selected) {
        _selectedIds = {..._selectedIds, id};
      } else {
        _selectedIds = {..._selectedIds}..remove(id);
      }
      _selectedCount = _selectedIds.length;
      _controller.text = '${_selectedIds.length}';
    });
  }

  void _selectAll() {
    setState(() {
      _selectedIds = {for (final t in widget.tracks) t.id};
      _selectedCount = _selectedIds.length;
      _controller.text = '$_selectedCount';
    });
  }

  void _clearAll() {
    setState(() {
      _selectedIds = {};
      _selectedCount = 0;
      _controller.text = '0';
    });
  }

  void _submit() {
    if (_showList) {
      if (_selectedIds.isNotEmpty) {
        widget.onConfirmIds(_selectedIds);
      }
      return;
    }
    final parsed = int.tryParse(_controller.text.trim()) ?? _selectedCount;
    final clamped = parsed.clamp(1, _totalTracks);
    widget.onConfirmIds({
      for (final t in widget.tracks.take(clamped)) t.id,
    });
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final presets = <int>[
      25,
      if (_totalTracks > 50) 50,
      if (_totalTracks > 100) 100,
      _totalTracks,
    ];
    final activeCount = _showList ? _selectedIds.length : _selectedCount;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'This playlist has $_totalTracks songs. '
          'Choose how many or select from the list:',
          style: textTheme.bodySmall,
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final preset in presets)
              ChoiceChip(
                label: Text(
                  preset == _totalTracks ? 'All ($preset)' : '$preset',
                ),
                selected: !_showList && _selectedCount == preset,
                onSelected: (_) {
                  if (_showList) {
                    setState(() => _showList = false);
                  }
                  _setCount(preset);
                },
              ),
            FilterChip(
              avatar: const Icon(Icons.checklist_rounded, size: 16),
              label: Text(_showList ? 'Hide Song List' : 'Select Songs'),
              selected: _showList,
              onSelected: (val) => setState(() => _showList = val),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (!_showList)
          TextField(
            controller: _controller,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Number of songs (1–$_totalTracks)',
              border: const OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (value) {
              final parsed = int.tryParse(value.trim());
              if (parsed != null && parsed >= 1 && parsed <= _totalTracks) {
                setState(() {
                  _selectedCount = parsed;
                  _selectedIds = {
                    for (final t in widget.tracks.take(parsed)) t.id,
                  };
                });
              }
            },
            onSubmitted: (_) => _submit(),
          )
        else ...[
          Row(
            children: [
              Text(
                '${_selectedIds.length} of $_totalTracks selected',
                style: textTheme.labelSmall?.copyWith(
                  color: colorScheme.secondary,
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: _selectAll,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                child: const Text('Select All'),
              ),
              TextButton(
                onPressed: _clearAll,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                child: const Text('Clear'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Container(
            constraints: const BoxConstraints(maxHeight: 240),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: widget.tracks.length,
              itemBuilder: (context, index) {
                final track = widget.tracks[index];
                final checked = _selectedIds.contains(track.id);
                return CheckboxListTile(
                  dense: true,
                  value: checked,
                  controlAffinity: ListTileControlAffinity.leading,
                  onChanged: (val) => _toggleTrack(track.id, val ?? false),
                  title: Text(
                    '${index + 1}. ${track.title}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    track.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              },
            ),
          ),
        ],
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: widget.onCancel,
              child: const Text('Cancel'),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: activeCount > 0 ? _submit : null,
              icon: const Icon(Icons.download_rounded, size: 18),
              label: Text('Download $activeCount'),
            ),
          ],
        ),
      ],
    );
  }
}
