import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tube_plus_v2/models/tubepulse_models.dart';
import 'package:tube_plus_v2/providers/tubepulse_providers.dart';

/// Switches the active backend stream server, prompting for a Local LAN IP
/// address when [StreamServerPreset.localLan] is selected.
Future<void> selectStreamServerWithPrompt(
  BuildContext context,
  WidgetRef ref,
  StreamServerPreset server,
) async {
  if (server != StreamServerPreset.localLan) {
    ref.read(playerProvider.notifier).setStreamProxyUrl(server.baseUrl);
    return;
  }

  final currentUrl = ref.read(playerProvider).streamProxyUrl.trim();
  final currentPreset = StreamServerPreset.fromUrl(currentUrl);
  final initialHost = currentPreset == StreamServerPreset.localLan
      ? _extractHostOrHostPort(currentUrl)
      : _extractHostOrHostPort(StreamServerPreset.localLan.baseUrl);

  final normalizedUrl = await showDialog<String>(
    context: context,
    builder: (dialogContext) => _LocalLanIpDialog(initialValue: initialHost),
  );

  if (normalizedUrl == null || normalizedUrl.isEmpty) return;
  ref.read(playerProvider.notifier).setStreamProxyUrl(normalizedUrl);
}

String _extractHostOrHostPort(String rawUrl) {
  final uri = Uri.tryParse(rawUrl.trim());
  if (uri == null || uri.host.isEmpty) return '192.168.68.107';
  if (uri.hasPort && uri.port != 8000) {
    return '${uri.host}:${uri.port}';
  }
  return uri.host;
}

String normalizeLocalLanServerUrl(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) return '';
  final withScheme =
      trimmed.contains('://') ? trimmed : 'http://$trimmed';
  final uri = Uri.tryParse(withScheme);
  if (uri == null || uri.host.isEmpty) return '';
  final port = uri.hasPort ? uri.port : 8000;
  return uri.replace(port: port, path: '').toString();
}

class _LocalLanIpDialog extends StatefulWidget {
  const _LocalLanIpDialog({required this.initialValue});

  final String initialValue;

  @override
  State<_LocalLanIpDialog> createState() => _LocalLanIpDialogState();
}

class _LocalLanIpDialogState extends State<_LocalLanIpDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue,
  );
  String? _errorText;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final normalized = normalizeLocalLanServerUrl(_controller.text);
    if (normalized.isEmpty) {
      setState(() => _errorText = 'Enter a valid IP address (e.g. 192.168.1.50)');
      return;
    }
    Navigator.of(context).pop(normalized);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Local LAN Server IP'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enter your computer\'s LAN IP address (defaults to port 8000):',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              autofocus: true,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                labelText: 'IP Address or IP:Port',
                hintText: '192.168.68.107',
                prefixText: 'http://',
                errorText: _errorText,
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) {
                if (_errorText != null) {
                  setState(() => _errorText = null);
                }
              },
              onSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Connect'),
        ),
      ],
    );
  }
}
