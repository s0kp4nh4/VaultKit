import 'package:material_ui/material_ui.dart';

/// Short explanation shown by the help action on the lock screens.
Future<void> showVaultHelpDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Your master password'),
      content: const Text(
        'Choose a strong password of at least 8 characters. '
        'Vaultkit cannot recover it for you, so keep it somewhere safe.',
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Got it'),
        ),
      ],
    ),
  );
}

/// Explains how file and folder encryption works on the Files screen.
Future<void> showFilesHelpDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Encrypt files & folders'),
      content: const Text(
        'Choose a file or folder and enter a file password. '
        'Vaultkit encrypts it with AES-256-GCM and saves a .vaultkit copy. '
        'To restore it, switch to Decrypt, choose the .vaultkit file and '
        'enter the same password. The file password cannot be recovered.',
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Got it'),
        ),
      ],
    ),
  );
}
