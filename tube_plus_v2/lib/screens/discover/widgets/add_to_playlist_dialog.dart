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
  String? _selectedPlaylistId;

  @override
  void dispose() {
    _nameController.dispose();
    _customCategoryController.dispose();
    super.dispose();
  }

  void _addToSelected() {
    final id = _selectedPlaylistId;
    if (id == null) return;
    ref
        .read(playlistsProvider.notifier)
        .addTrackToPlaylist(id, widget.track);
    Navigator.of(context).pop();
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
    final playlists = ref.watch(playlistsProvider);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final validIds = playlists.map((p) => p.id).toSet();
    final selectedId = validIds.contains(_selectedPlaylistId)
        ? _selectedPlaylistId
        : (playlists.isNotEmpty ? playlists.first.id : null);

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
                Text(
                  'Select Existing Playlist',
                  style: textTheme.labelLarge,
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: selectedId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: colorScheme.surfaceContainerHigh,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: colorScheme.outline),
                    ),
                  ),
                  items: [
                    for (final playlist in playlists)
                      DropdownMenuItem<String>(
                        value: playlist.id,
                        child: Text(
                          '${playlist.name} (${playlist.category} · ${playlist.tracks.length})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) {
                    setState(() => _selectedPlaylistId = value);
                  },
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonalIcon(
                    onPressed: selectedId == null
                        ? null
                        : () {
                            _selectedPlaylistId = selectedId;
                            _addToSelected();
                          },
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.playlist_add_check_rounded),
                    label: const Text('Add to Selected Playlist'),
                  ),
                ),
                const SizedBox(height: 10),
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
