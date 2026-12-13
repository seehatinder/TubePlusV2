import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tube_plus_v2/models/tubepulse_models.dart';
import 'package:tube_plus_v2/providers/tubepulse_providers.dart';
import 'package:tube_plus_v2/screens/auth/sign_in_screen.dart';
import 'package:tube_plus_v2/widgets/category_picker.dart';

class UsageScreen extends ConsumerStatefulWidget {
  const UsageScreen({super.key});

  @override
  ConsumerState<UsageScreen> createState() => _UsageScreenState();
}

class _UsageScreenState extends ConsumerState<UsageScreen> {
  final TextEditingController _webhookController = TextEditingController();
  bool _initializedWebhook = false;

  @override
  void dispose() {
    _webhookController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider);
    final themeMode = ref.watch(themeModeProvider);
    final player = ref.watch(playerProvider);
    final usage = ref.watch(usageProvider);

    if (!_initializedWebhook && usage.webhookUrl.isNotEmpty) {
      _webhookController.text = usage.webhookUrl;
      _initializedWebhook = true;
    }

    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final subtitle = profile.email.isNotEmpty
        ? profile.email
        : (profile.phone.isNotEmpty ? profile.phone : profile.displayName);

    final audioOnlyBytes = usage.sessions
        .where((s) => s.isAudioOnly)
        .fold<int>(0, (sum, s) => sum + s.totalBytes);
    final videoBytes = usage.sessions
        .where((s) => !s.isAudioOnly)
        .fold<int>(0, (sum, s) => sum + s.totalBytes);
    final totalRx = usage.sessions.fold<int>(0, (sum, s) => sum + s.rxBytes) +
        usage.liveRxBytes;
    final totalTx = usage.sessions.fold<int>(0, (sum, s) => sum + s.txBytes) +
        usage.liveTxBytes;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 100),
      children: [
        // Header
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Profile, Theme & Usage', style: textTheme.headlineMedium),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelSmall?.copyWith(
                      color: colorScheme.secondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            if (!profile.isSignedIn)
              FilledButton.icon(
                onPressed: () => showSignInScreen(context),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.login_rounded, size: 18),
                label: const Text('Sign In', maxLines: 1, softWrap: false),
              )
            else
              OutlinedButton.icon(
                onPressed: () => ref.read(profileProvider.notifier).signOut(),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: const Text('Sign Out', maxLines: 1, softWrap: false),
              ),
          ],
        ),
        const SizedBox(height: 16),

        // User Profile Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colorScheme.outlineVariant),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: colorScheme.primaryContainer,
                child: Text(
                  profile.initials,
                  style: textTheme.titleMedium?.copyWith(
                    color: colorScheme.primary,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            profile.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleMedium,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.secondaryContainer,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            profile.provider.label,
                            style: textTheme.labelSmall?.copyWith(
                              color: colorScheme.secondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (profile.email.isNotEmpty || profile.phone.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          [
                            if (profile.email.isNotEmpty) profile.email,
                            if (profile.phone.isNotEmpty) profile.phone,
                          ].join(' · '),
                          style: textTheme.bodySmall,
                        ),
                      ),
                    const SizedBox(height: 4),
                    Text(
                      '${profile.favoriteCategory} · ${profile.bio}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              TextButton(
                onPressed: () => _showEditProfileDialog(profile, themeMode),
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                child: const Text('Edit'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Appearance Theme Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colorScheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('APPEARANCE THEME', style: textTheme.labelSmall),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _ThemeTile(
                      label: 'Dark',
                      icon: Icons.dark_mode_rounded,
                      isSelected: themeMode == ThemeMode.dark,
                      onTap: () => ref
                          .read(themeModeProvider.notifier)
                          .setThemeMode(ThemeMode.dark),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ThemeTile(
                      label: 'Light',
                      icon: Icons.light_mode_rounded,
                      isSelected: themeMode == ThemeMode.light,
                      onTap: () => ref
                          .read(themeModeProvider.notifier)
                          .setThemeMode(ThemeMode.light),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ThemeTile(
                      label: 'System',
                      icon: Icons.brightness_auto_rounded,
                      isSelected: themeMode == ThemeMode.system,
                      onTap: () => ref
                          .read(themeModeProvider.notifier)
                          .setThemeMode(ThemeMode.system),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Backend Server Sync Card
        Material(
          color: colorScheme.surfaceContainer,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: colorScheme.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
              Text('BACKEND SERVER SYNC', style: textTheme.labelSmall),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _webhookController,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        hintText: 'https://your-backend.example/sync',
                        labelText: 'Custom HTTPS Backend URL',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: () => ref
                        .read(usageProvider.notifier)
                        .saveWebhookUrl(_webhookController.text),
                    style:
                        FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                    child: const Text('Save URL'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Auto-forward analytics events'),
                value: usage.autoForwardAnalytics,
                onChanged: (v) => ref
                    .read(usageProvider.notifier)
                    .setAutoForwardAnalytics(v),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: usage.isSyncing
                    ? null
                    : () => ref.read(usageProvider.notifier).pushAllToBackend(),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: usage.isSyncing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.cloud_upload_rounded),
                label: const Text('Push All Data to Backend'),
              ),
              if (usage.lastPushedAt != null) ...[
                const SizedBox(height: 10),
                Text(
                  'Last pushed: ${usage.lastPushedAt!.toLocal().toString().split('.').first} ${usage.lastPushSummary}',
                  style: textTheme.labelSmall?.copyWith(
                    color: colorScheme.secondary,
                  ),
                ),
              ],
            ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Current Live Session Hero Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(
              colors: [Color(0xFF0A3330), Color(0xFF141B2D)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(
              color: colorScheme.secondary.withValues(alpha: 0.35),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.circle,
                        size: 10,
                        color: colorScheme.secondary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'CURRENT LIVE SESSION',
                        style: textTheme.labelSmall?.copyWith(
                          color: colorScheme.secondary,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    formatDurationMmSs(
                      Duration(seconds: usage.liveElapsedSeconds),
                    ),
                    style: textTheme.labelMedium?.copyWith(
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                formatBytes(usage.liveTotalBytes),
                style: textTheme.displaySmall?.copyWith(color: Colors.white),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _MetricPill(
                    label: 'Downloaded (RX)',
                    value: formatBytes(usage.liveRxBytes),
                  ),
                  _MetricPill(
                    label: 'Uploaded (TX)',
                    value: formatBytes(usage.liveTxBytes),
                  ),
                  _MetricPill(
                    label: 'Tracks Played',
                    value: '${usage.liveTracksPlayed}',
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Data Saver Controls Card
        Material(
          color: colorScheme.surfaceContainer,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: colorScheme.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
              Text('DATA SAVER CONTROLS', style: textTheme.labelSmall),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final preset in DataSaverPreset.values)
                    ChoiceChip(
                      label: Text(preset.title, maxLines: 1, softWrap: false),
                      selected: player.dataSaverPreset == preset,
                      onSelected: (_) => ref
                          .read(playerProvider.notifier)
                          .setDataSaverPreset(preset),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Skip Thumbnails'),
                subtitle: const Text(
                  'Hide network images on Discover, Player, Playlists & MiniPlayer',
                ),
                value: player.skipThumbnails,
                onChanged: (v) =>
                    ref.read(playerProvider.notifier).setSkipThumbnails(v),
              ),
            ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Historical Data Usage Analytics
        Text('HISTORICAL DATA USAGE', style: textTheme.labelSmall),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final g in UsageGranularity.values) ...[
                ChoiceChip(
                  label: Text(g.label, maxLines: 1, softWrap: false),
                  selected: usage.granularity == g,
                  onSelected: (_) =>
                      ref.read(usageProvider.notifier).setGranularity(g),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colorScheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 170,
                child: BarChart(
                  BarChartData(
                    borderData: FlBorderData(show: false),
                    gridData: const FlGridData(show: false),
                    titlesData: const FlTitlesData(
                      topTitles: AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                    ),
                    barGroups: [
                      for (var i = 0; i < usage.sessions.length; i++)
                        BarChartGroupData(
                          x: i,
                          barRods: [
                            BarChartRodData(
                              toY: (usage.sessions[i].totalBytes /
                                      (1024 * 1024))
                                  .clamp(0.5, 200.0),
                              width: 18,
                              borderRadius: BorderRadius.circular(6),
                              color: usage.sessions[i].isAudioOnly
                                  ? colorScheme.secondary
                                  : colorScheme.primary,
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 6,
                children: [
                  Text(
                    'Audio-Only: ${formatBytes(audioOnlyBytes)}',
                    style: textTheme.labelSmall?.copyWith(
                      color: colorScheme.secondary,
                    ),
                  ),
                  Text(
                    'Video: ${formatBytes(videoBytes)}',
                    style: textTheme.labelSmall?.copyWith(
                      color: colorScheme.primary,
                    ),
                  ),
                  Text(
                    'Total RX: ${formatBytes(totalRx)} · TX: ${formatBytes(totalTx)}',
                    style: textTheme.labelSmall,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final session in usage.sessions) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        session.startedAt.toLocal().toString().split('.').first,
                        style: textTheme.titleSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${formatDurationMmSs(Duration(seconds: session.durationSeconds))} · ${session.tracksPlayed} tracks',
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: session.isAudioOnly
                        ? colorScheme.secondaryContainer
                        : colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    session.isAudioOnly ? 'AUDIO' : 'VIDEO',
                    style: textTheme.labelSmall?.copyWith(
                      color: session.isAudioOnly
                          ? colorScheme.secondary
                          : colorScheme.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  formatBytes(session.totalBytes),
                  style: textTheme.labelMedium,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  Future<void> _showEditProfileDialog(
    UserProfile profile,
    ThemeMode currentTheme,
  ) async {
    final nameCtrl = TextEditingController(text: profile.displayName);
    final emailCtrl = TextEditingController(text: profile.email);
    final phoneCtrl = TextEditingController(text: profile.phone);
    final bioCtrl = TextEditingController(text: profile.bio);
    final isPreset = kPresetPlaylistCategories.contains(profile.favoriteCategory);
    final customCatCtrl = TextEditingController(
      text: isPreset ? '' : profile.favoriteCategory,
    );
    var selectedCategory =
        isPreset ? profile.favoriteCategory : kPresetPlaylistCategories.first;
    var isCustom = !isPreset;
    var chosenTheme = currentTheme;

    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Edit Profile'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Display Name'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: emailCtrl,
                    decoration: const InputDecoration(labelText: 'Email'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: phoneCtrl,
                    decoration:
                        const InputDecoration(labelText: 'Phone Number'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: bioCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Bio'),
                  ),
                  const SizedBox(height: 12),
                  CategoryPicker(
                    selectedCategory: selectedCategory,
                    isCustom: isCustom,
                    customController: customCatCtrl,
                    onSelectPreset: (c) => setDialogState(() {
                      isCustom = false;
                      selectedCategory = c;
                    }),
                    onSelectCustom: () => setDialogState(() => isCustom = true),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<ThemeMode>(
                    initialValue: chosenTheme,
                    decoration: const InputDecoration(labelText: 'Theme Mode'),
                    items: const [
                      DropdownMenuItem(
                        value: ThemeMode.dark,
                        child: Text('Dark (Obsidian Studio)'),
                      ),
                      DropdownMenuItem(
                        value: ThemeMode.light,
                        child: Text('Light (Studio Crisp)'),
                      ),
                      DropdownMenuItem(
                        value: ThemeMode.system,
                        child: Text('System'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => chosenTheme = v);
                    },
                  ),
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
            FilledButton(
              onPressed: () async {
                final cat = isCustom
                    ? customCatCtrl.text.trim()
                    : selectedCategory;
                await ref.read(profileProvider.notifier).updateProfile(
                      displayName: nameCtrl.text,
                      email: emailCtrl.text,
                      phone: phoneCtrl.text,
                      bio: bioCtrl.text,
                      favoriteCategory: cat,
                    );
                await ref
                    .read(themeModeProvider.notifier)
                    .setThemeMode(chosenTheme);
                if (context.mounted) Navigator.of(context).pop();
              },
              style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    nameCtrl.dispose();
    emailCtrl.dispose();
    phoneCtrl.dispose();
    bioCtrl.dispose();
    customCatCtrl.dispose();
  }
}

class _ThemeTile extends StatelessWidget {
  const _ThemeTile({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? colorScheme.primaryContainer
              : colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? colorScheme.primary : colorScheme.outlineVariant,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: isSelected
                  ? colorScheme.primary
                  : colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: textTheme.labelMedium?.copyWith(
                color: isSelected
                    ? colorScheme.onSurface
                    : colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricPill extends StatelessWidget {
  const _MetricPill({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: textTheme.labelSmall?.copyWith(color: Colors.white70),
          ),
          Text(
            value,
            style: textTheme.labelMedium?.copyWith(color: Colors.white),
          ),
        ],
      ),
    );
  }
}
