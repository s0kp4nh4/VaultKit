import 'package:material_ui/material_ui.dart';

import '../../core/exceptions.dart';

/// One short, user-facing message for every failure the vault can report.
String friendlyError(Object error) {
  if (error is InvalidPasswordException) {
    return 'Incorrect master password. Please try again.';
  }
  if (error is TamperedDataException) {
    return 'The vault data was modified or is damaged.';
  }
  if (error is CorruptedVaultException) {
    return 'The vault file could not be read. It may be damaged.';
  }
  if (error is VaultMissingException) {
    return 'The vault file is missing. Create a new vault to continue.';
  }
  if (error is ArgumentError) {
    return '${error.message}';
  }
  return 'Something went wrong. Please try again.';
}

/// Security note card: lock/shield icon plus one line of explanation.
class SecurityNote extends StatelessWidget {
  const SecurityNote(this.text, {super.key, this.icon = Icons.shield});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: scheme.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}
