import 'package:material_ui/material_ui.dart';
import 'package:tube_plus_v2/providers/backend_playlist_download_provider.dart';

Future<void> showPlayUrlDialog(
  BuildContext context, {
  required ValueChanged<String> onPlayUrl,
  ValueChanged<String>? onDownloadPlaylist,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => PlayUrlDialog(
      onPlayUrl: onPlayUrl,
      onDownloadPlaylist: onDownloadPlaylist,
    ),
  );
}

class PlayUrlDialog extends StatefulWidget {
  const PlayUrlDialog({
    super.key,
    required this.onPlayUrl,
    this.onDownloadPlaylist,
  });

  final ValueChanged<String> onPlayUrl;
  final ValueChanged<String>? onDownloadPlaylist;

  @override
  State<PlayUrlDialog> createState() => _PlayUrlDialogState();
}

class _PlayUrlDialogState extends State<PlayUrlDialog> {
  final TextEditingController _urlController = TextEditingController();

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _urlController.text.trim();
    if (value.isEmpty) return;
    Navigator.of(context).pop();
    widget.onPlayUrl(value);
  }

  void _downloadPlaylist() {
    final value = _urlController.text.trim();
    if (value.isEmpty || widget.onDownloadPlaylist == null) return;
    Navigator.of(context).pop();
    widget.onDownloadPlaylist!(value);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return AlertDialog(
      title: const Text('Play Audio or Stream Link'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Supports YouTube track/playlist links, direct audio URLs '
              '(.mp3, .m4a, .ogg, .wav, .aac, .flac, .opus), podcast RSS feeds, '
              'and .m3u / .m3u8 playlists. Direct audio & feeds auto-save to Offline.',
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _urlController,
              builder: (context, value, _) {
                return TextField(
                  controller: _urlController,
                  autofocus: true,
                  keyboardType: TextInputType.url,
                  textInputAction: TextInputAction.go,
                  onSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    hintText: 'https://...',
                    filled: true,
                    fillColor: colorScheme.surfaceContainerHigh,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: colorScheme.outline),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: colorScheme.outline),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: colorScheme.secondary,
                        width: 1.5,
                      ),
                    ),
                    suffixIcon: value.text.isEmpty
                        ? null
                        : IconButton(
                            onPressed: _urlController.clear,
                            tooltip: 'Clear URL',
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                            icon: const Icon(Icons.close_rounded),
                          ),
                  ),
                );
              },
            ),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _urlController,
              builder: (context, value, _) {
                final isPlaylist =
                    BackendPlaylistDownloadNotifier.isYouTubePlaylistUrl(
                  value.text,
                );
                if (!isPlaylist) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Row(
                    children: [
                      Icon(
                        Icons.playlist_play_rounded,
                        size: 18,
                        color: colorScheme.secondary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'YouTube playlist detected — tap Download Playlist to save all tracks offline.',
                          style: textTheme.labelSmall?.copyWith(
                            color: colorScheme.secondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 48),
          ),
          child: const Text('Cancel'),
        ),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _urlController,
          builder: (context, value, _) {
            final isPlaylist = widget.onDownloadPlaylist != null &&
                BackendPlaylistDownloadNotifier.isYouTubePlaylistUrl(
                  value.text,
                );
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (isPlaylist)
                  FilledButton.tonalIcon(
                    onPressed: _downloadPlaylist,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(
                      Icons.download_for_offline_outlined,
                      size: 18,
                    ),
                    label: const Text('Download Playlist'),
                  ),
                FilledButton(
                  onPressed: value.text.trim().isEmpty ? null : _submit,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Play Now'),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}
