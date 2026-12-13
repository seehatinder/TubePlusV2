import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tube_plus_v2/models/tubepulse_models.dart';
import 'package:tube_plus_v2/providers/tubepulse_providers.dart';

Future<void> showSignInScreen(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    builder: (_) => const SignInScreen(),
  );
}

class SignInScreen extends ConsumerWidget {
  const SignInScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          tooltip: 'Back to Guest Mode',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: const Icon(Icons.close_rounded),
        ),
        title: const Text('Optional Cloud Sync Sign-In'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'Sync Your Playlists & Usage',
                style: textTheme.headlineSmall,
              ),
              const SizedBox(height: 6),
              Text(
                'Sign in is completely optional. Your local playlists, profile edits, '
                'and usage history merge automatically when you connect an account.',
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              _ProviderTile(
                icon: Icons.g_mobiledata_rounded,
                title: 'Google / Gmail',
                subtitle: 'Native Google Sign-In',
                onTap: () async {
                  await ref.read(profileProvider.notifier).signInWithProvider(
                        provider: AuthProviderType.google,
                        email: 'listener@gmail.com',
                      );
                  if (context.mounted) Navigator.of(context).pop();
                },
              ),
              const SizedBox(height: 10),
              _ProviderTile(
                icon: Icons.sms_rounded,
                title: 'Phone Number (SMS OTP)',
                subtitle: 'Verify with 6-digit SMS code',
                onTap: () => _showPhoneOtpDialog(context, ref),
              ),
              const SizedBox(height: 10),
              _ProviderTile(
                icon: Icons.mark_email_read_rounded,
                title: 'Passwordless Email Link',
                subtitle: 'Gmail, Hotmail, Outlook, or any email',
                onTap: () => _showEmailLinkDialog(context, ref),
              ),
              const SizedBox(height: 10),
              _ProviderTile(
                icon: Icons.window_rounded,
                title: 'Microsoft / Hotmail',
                subtitle: 'OAuth / Firebase OIDC',
                onTap: () async {
                  await ref.read(profileProvider.notifier).signInWithProvider(
                        provider: AuthProviderType.microsoft,
                        email: 'listener@outlook.com',
                      );
                  if (context.mounted) Navigator.of(context).pop();
                },
              ),
              const SizedBox(height: 10),
              _ProviderTile(
                icon: Icons.facebook_rounded,
                title: 'Facebook',
                subtitle: 'OAuth sign-in',
                onTap: () async {
                  await ref.read(profileProvider.notifier).signInWithProvider(
                        provider: AuthProviderType.facebook,
                      );
                  if (context.mounted) Navigator.of(context).pop();
                },
              ),
              const SizedBox(height: 10),
              _ProviderTile(
                icon: Icons.camera_alt_rounded,
                title: 'Instagram',
                subtitle: 'OIDC / OAuth sign-in',
                onTap: () async {
                  await ref.read(profileProvider.notifier).signInWithProvider(
                        provider: AuthProviderType.instagram,
                      );
                  if (context.mounted) Navigator.of(context).pop();
                },
              ),
              const SizedBox(height: 20),
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                ),
                child: const Text('Continue in Guest Mode'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showPhoneOtpDialog(BuildContext context, WidgetRef ref) async {
    final phoneCtrl = TextEditingController(text: '+1 ');
    final otpCtrl = TextEditingController();
    var codeSent = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setState) => AlertDialog(
          title: const Text('Phone Number (SMS OTP)'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  hintText: '+1 555 123 4567',
                  labelText: 'Phone with country code',
                ),
              ),
              if (codeSent) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: otpCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: const InputDecoration(
                    hintText: '6-digit code',
                    labelText: 'Verification Code',
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              child: const Text('Cancel'),
            ),
            if (!codeSent)
              FilledButton(
                onPressed: () => setState(() => codeSent = true),
                style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                child: const Text('Send Code'),
              )
            else
              FilledButton(
                onPressed: () async {
                  if (otpCtrl.text.trim().length < 6) return;
                  Navigator.of(dialogContext).pop();
                  await ref.read(profileProvider.notifier).signInWithProvider(
                        provider: AuthProviderType.phone,
                        phone: phoneCtrl.text.trim(),
                      );
                  if (context.mounted) Navigator.of(context).pop();
                },
                style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                child: const Text('Verify'),
              ),
          ],
        ),
      ),
    );
    phoneCtrl.dispose();
    otpCtrl.dispose();
  }

  Future<void> _showEmailLinkDialog(BuildContext context, WidgetRef ref) async {
    final emailCtrl = TextEditingController();
    final linkCtrl = TextEditingController();
    var linkSent = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setState) => AlertDialog(
          title: const Text('Passwordless Email Link'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  hintText: 'you@example.com',
                  labelText: 'Email Address',
                ),
              ),
              if (linkSent) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: linkCtrl,
                  decoration: const InputDecoration(
                    hintText: 'Paste sign-in link from email',
                    labelText: 'Verification Link',
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              child: const Text('Cancel'),
            ),
            if (!linkSent)
              FilledButton(
                onPressed: () {
                  if (!emailCtrl.text.contains('@')) return;
                  setState(() => linkSent = true);
                },
                style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                child: const Text('Send Link'),
              )
            else
              FilledButton(
                onPressed: () async {
                  Navigator.of(dialogContext).pop();
                  await ref.read(profileProvider.notifier).signInWithProvider(
                        provider: AuthProviderType.email,
                        email: emailCtrl.text.trim(),
                      );
                  if (context.mounted) Navigator.of(context).pop();
                },
                style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                child: const Text('Complete Sign-In'),
              ),
          ],
        ),
      ),
    );
    emailCtrl.dispose();
    linkCtrl.dispose();
  }
}

class _ProviderTile extends StatelessWidget {
  const _ProviderTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon, color: colorScheme.secondary),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    );
  }
}
