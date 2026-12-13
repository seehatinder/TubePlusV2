import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tube_plus_v2/models/tubepulse_models.dart';
import 'package:tube_plus_v2/providers/tubepulse_providers.dart';

const List<String> _playlistCategories = [
  'General',
  'Music',
  'Podcasts',
  'Study & Focus',
  'Workout',
  'Chill',
  'Road Trip',
  'Tech & Dev',
];

Future<void> showAddToPlaylistDialog(
  BuildContext context, {
  required YouTubeItem track,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => AddToPlaylistDialog(track: track),
  );
}

class AddToPlaylistDialog extends ConsumerStatefulWidget {
  const AddToPlaylistDialog({
    super.key,
    required this.track,
  });

  final YouTubeItem track;

  @override
  ConsumerState<AddToPlaylistDialog> createState() =>
      _AddToPlaylistDialogState();
}

class _AddToPlaylistDialogState extends ConsumerState<AddToPlaylistDialog> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _customCategoryController =
      TextEditingController();

  String _selectedCategory = _playlistCategories.first;
  bool _isCustomCategory = false;

  @override
  void dispose() {
    _nameController.dispose();
    _customCategoryController.dispose();
    super.dispose();
  }

  void _createAndAdd() {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    final category = _isCustomCategory
        ? _customCategoryController.text.trim()
        : _selectedCategory;

    ref.read(playlistsProvider.notifier).createPlaylistAndAdd(
          name: name,
          category: category.isEmpty ? 'General' : category,
          track: widget.track,
        );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final playlists = ref.watch(playlistsProvider).take(6).toList();
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return AlertDialog(
      title: const Text('Add to Playlist'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.track.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleSmall?.copyWith(
                  color: colorScheme.secondary,
                ),
              ),
              const SizedBox(height: 12),
              if (playlists.isNotEmpty) ...[
                for (final playlist in playlists)
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      ref
                          .read(playlistsProvider.notifier)
                          .addTrackToPlaylist(playlist.id, widget.track);
                      Navigator.of(context).pop();
                    },
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    playlist.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${playlist.tracks.length} tracks',
                                    style: textTheme.labelSmall,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: colorScheme.surfaceContainerHigh,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: colorScheme.outlineVariant,
                                ),
                              ),
                              child: Text(
                                playlist.category,
                                style: textTheme.labelSmall,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                Divider(color: colorScheme.outlineVariant),
                const SizedBox(height: 8),
              ],
              Text(
                'Or create new playlist',
                style: textTheme.labelLarge,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _nameController,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  hintText: 'Playlist name',
                  filled: true,
                  fillColor: colorScheme.surfaceContainerHigh,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: colorScheme.outline),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final category in _playlistCategories)
                    FilterChip(
                      label: Text(category),
                      selected: !_isCustomCategory &&
                          _selectedCategory == category,
                      onSelected: (_) => setState(() {
                        _isCustomCategory = false;
                        _selectedCategory = category;
                      }),
                    ),
                  FilterChip(
                    label: const Text('Custom'),
                    selected: _isCustomCategory,
                    onSelected: (_) => setState(() {
                      _isCustomCategory = true;
                    }),
                  ),
                ],
              ),
              if (_isCustomCategory) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _customCategoryController,
                  decoration: InputDecoration(
                    hintText: 'Custom category name',
                    filled: true,
                    fillColor: colorScheme.surfaceContainerHigh,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: colorScheme.outline),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          child: const Text('Cancel'),
        ),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _nameController,
          builder: (context, value, _) {
            return FilledButton(
              onPressed: value.text.trim().isEmpty ? null : _createAndAdd,
              style: FilledButton.styleFrom(
                minimumSize: const Size(48, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Create & Add'),
            );
          },
        ),
      ],
    );
  }
}
