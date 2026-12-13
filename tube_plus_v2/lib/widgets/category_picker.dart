import 'package:material_ui/material_ui.dart';
import 'package:tube_plus_v2/models/tubepulse_models.dart';

class CategoryPicker extends StatelessWidget {
  const CategoryPicker({
    super.key,
    required this.selectedCategory,
    required this.isCustom,
    required this.customController,
    required this.onSelectPreset,
    required this.onSelectCustom,
  });

  final String selectedCategory;
  final bool isCustom;
  final TextEditingController customController;
  final ValueChanged<String> onSelectPreset;
  final VoidCallback onSelectCustom;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final category in kPresetPlaylistCategories)
              FilterChip(
                label: Text(category, maxLines: 1, softWrap: false),
                selected: !isCustom && selectedCategory == category,
                onSelected: (_) => onSelectPreset(category),
              ),
            FilterChip(
              label: const Text('Custom', maxLines: 1, softWrap: false),
              selected: isCustom,
              onSelected: (_) => onSelectCustom(),
            ),
          ],
        ),
        if (isCustom) ...[
          const SizedBox(height: 10),
          TextField(
            controller: customController,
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
    );
  }
}
