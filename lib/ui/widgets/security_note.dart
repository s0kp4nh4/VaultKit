import 'package:material_symbols_icons/symbols.dart';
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

/// Security guidance card: 24dp rounded icon plus a short explanation.
/// Used as a 72dp surface-container card, or as a 48dp transparent row in
/// entry forms.
class SecurityNote extends StatelessWidget {
  const SecurityNote(
    this.text, {
    super.key,
    this.icon = Symbols.shield_lock_rounded,
    this.transparent = false,
  });

  final String text;
  final IconData icon;
  final bool transparent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final color = scheme.onSurfaceVariant;
    return Container(
      constraints: BoxConstraints(minHeight: transparent ? 48 : 72),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: transparent ? Colors.transparent : scheme.surfaceContainer,
        borderRadius: transparent ? null : BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 24, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: textTheme.bodySmall?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}
