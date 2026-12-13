import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:tube_plus_v2/models/tubepulse_models.dart';
import 'package:url_launcher/url_launcher.dart';

Future<void> showSharePlaylistDialog(
  BuildContext context, {
  required UserPlaylist playlist,
  required ValueChanged<String> onFeedback,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => SharePlaylistDialog(
      playlist: playlist,
      onFeedback: onFeedback,
    ),
  );
}

class SharePlaylistDialog extends StatelessWidget {
  const SharePlaylistDialog({
    super.key,
    required this.playlist,
    required this.onFeedback,
  });

  final UserPlaylist playlist;
  final ValueChanged<String> onFeedback;

  String _buildShareText() {
    final buffer = StringBuffer()
      ..writeln('${playlist.name} (${playlist.category})')
      ..writeln('${playlist.tracks.length} tracks · Shared from TubePulse');
    if (playlist.description.isNotEmpty) {
      buffer.writeln(playlist.description);
    }
    buffer.writeln();
    for (var i = 0; i < playlist.tracks.length; i++) {
      final t = playlist.tracks[i];
      final link = t.streamUrl ??
          (t.isDirectUrl
              ? ''
              : 'https://www.youtube.com/watch?v=${t.id}');
      buffer.writeln('${i + 1}. ${t.title} — ${t.channel}');
      if (link.isNotEmpty) {
        buffer.writeln('   $link');
      }
    }
    return buffer.toString().trim();
  }

  Future<void> _launchChannel(
    BuildContext context,
    Uri uri,
    String channelName,
  ) async {
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (context.mounted) {
      Navigator.of(context).pop();
    }
    onFeedback(
      launched
          ? 'Opened $channelName to share "${playlist.name}".'
          : 'Could not open $channelName on this device.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final shareText = _buildShareText();
    final encoded = Uri.encodeComponent(shareText);

    return AlertDialog(
      title: const Text('Share Playlist'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: SelectableText(
                  shareText,
                  maxLines: 8,
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: () => _launchChannel(
                      context,
                      Uri.parse('sms:?body=$encoded'),
                      'SMS',
                    ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    icon: const Icon(Icons.sms_rounded, size: 18),
                    label: const Text('SMS'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => _launchChannel(
                      context,
                      Uri.parse('https://wa.me/?text=$encoded'),
                      'WhatsApp',
                    ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    icon: const Icon(Icons.chat_rounded, size: 18),
                    label: const Text('WhatsApp'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => _launchChannel(
                      context,
                      Uri.parse(
                        'mailto:?subject=${Uri.encodeComponent(playlist.name)}&body=$encoded',
                      ),
                      'Email',
                    ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    icon: const Icon(Icons.email_rounded, size: 18),
                    label: const Text('Email'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: shareText));
                      if (context.mounted) {
                        Navigator.of(context).pop();
                      }
                      onFeedback('Copied "${playlist.name}" to clipboard.');
                    },
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: const Text('Copy Text'),
                  ),
                  FilledButton.icon(
                    onPressed: () async {
                      await SharePlus.instance.share(
                        ShareParams(
                          text: shareText,
                          subject: playlist.name,
                        ),
                      );
                      if (context.mounted) {
                        Navigator.of(context).pop();
                      }
                      onFeedback('Opened system share sheet.');
                    },
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    icon: const Icon(Icons.share_rounded, size: 18),
                    label: const Text('System Share'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
