import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/security_note.dart';
import '../widgets/vault_layout.dart';
import '../widgets/vault_top_bar.dart';

/// About Vaultkit screen.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const _features = [
    (
      Symbols.shield_lock_rounded,
      'Encrypted on device',
      'Your vault is protected with AES-256-GCM encryption.',
    ),
    (
      Symbols.key_rounded,
      'Master password only',
      'Vaultkit never sends your master password anywhere.',
    ),
    (
      Symbols.fingerprint_rounded,
      'Biometric unlock',
      'Unlock quickly with your device biometrics when enabled.',
    ),
    (
      Symbols.folder_rounded,
      'File protection',
      'Encrypt files and folders with their own passwords.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return VaultScaffold(
      topBar: VaultTopBar(
        title: 'About Vaultkit',
        onBack: () => Navigator.of(context).maybePop(),
      ),
      body: VaultScrollBody(
        padding: const EdgeInsets.all(16),
        children: [
          const SizedBox(height: 8),
          Center(
            child: Container(
              width: 80,
              height: 80,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(
                Symbols.shield_lock_rounded,
                size: 40,
                color: scheme.primary,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Vaultkit',
            textAlign: TextAlign.center,
            style: text.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Version 1.0.0',
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          Text(
            'A private password vault and file encryption app that keeps your data on your device.',
            textAlign: TextAlign.center,
            style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 24),
          for (var i = 0; i < _features.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(_features[i].$1, size: 24, color: scheme.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _features[i].$2,
                          style: text.titleMedium?.copyWith(
                            color: scheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _features[i].$3,
                          style: text.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          const SecurityNote(
            'Private by design. Your entries and files never leave this device unless you export them.',
            icon: Symbols.shield_lock_rounded,
          ),
        ],
      ),
    );
  }
}
