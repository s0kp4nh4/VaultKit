import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../state/settings_controller.dart';
import '../../state/vault_controller.dart';

/// Figma 10 (and 11b). Null callbacks show "Coming soon" until A and C merge.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    this.onChangePassword,
    this.onBackup,
    this.onAbout,
    this.onDarkTheme,
  });

  final VoidCallback? onChangePassword, onBackup, onAbout;
  final ValueChanged<bool>? onDarkTheme;

  void _soon(BuildContext context) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Coming soon')));

  Future<void> _pickAutoLock(BuildContext context) async {
    final settings = context.read<SettingsController>();
    final picked = await showDialog<AutoLock>(
      context: context,
      builder: (c) => SimpleDialog(
        title: const Text('Auto-lock'),
        children: [
          for (final a in AutoLock.values)
            ListTile(
              title: Text(a.label),
              trailing: a == settings.autoLock
                  ? const Icon(Symbols.check_rounded)
                  : null,
              onTap: () => Navigator.pop(c, a),
            ),
        ],
      ),
    );
    if (picked != null) await settings.setAutoLock(picked);
  }

  Future<void> _toggleBiometric(BuildContext context, bool value) async {
    final messenger = ScaffoldMessenger.of(context);
    var ok = false;
    try {
      ok = await context.read<VaultController>().setBiometric(value);
    } catch (_) {}
    if (!ok) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Biometric unlock was not changed. Check that a fingerprint or face is set up on this device.',
          ),
        ),
      );
    }
  }

  Future<void> _confirmLock(BuildContext context) async {
    final vault = context.read<VaultController>();
    final lock = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Lock your vault?'),
        content: const Text(
          "You'll need your master password or biometrics to unlock it again.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Lock vault'),
          ),
        ],
      ),
    );
    if (lock == true) vault.lock();
  }

  Widget _header(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
    child: Text(text, style: Theme.of(context).textTheme.labelLarge),
  );

  Widget _tile(
    IconData icon,
    String title,
    String? subtitle,
    VoidCallback onTap,
  ) => ListTile(
    leading: Icon(icon),
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle),
    trailing: const Icon(Symbols.chevron_right_rounded),
    onTap: onTap,
  );

  @override
  Widget build(BuildContext context) {
    final vault = context.watch<VaultController>();
    final settings = context.watch<SettingsController>();
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          _header(context, 'SECURITY'),
          _tile(
            Symbols.timer_rounded,
            'Auto-lock',
            settings.autoLock.label,
            () => _pickAutoLock(context),
          ),
          SwitchListTile(
            secondary: const Icon(Symbols.fingerprint_rounded),
            title: const Text('Biometric unlock'),
            subtitle: const Text('Use your device biometrics'),
            value: vault.biometricEnabled,
            onChanged: (v) => _toggleBiometric(context, v),
          ),
          _tile(
            Symbols.key_rounded,
            'Change master password',
            null,
            onChangePassword ?? () => _soon(context),
          ),
          _header(context, 'VAULT & PREFERENCES'),
          _tile(
            Symbols.backup_rounded,
            'Backup / export vault',
            'Export an encrypted backup',
            onBackup ?? () => _soon(context),
          ),
          SwitchListTile(
            secondary: const Icon(Symbols.dark_mode_rounded),
            title: const Text('Dark theme'),
            subtitle: const Text('Use dark appearance'),
            value: dark,
            onChanged: (v) =>
                onDarkTheme == null ? _soon(context) : onDarkTheme!(v),
          ),
          _tile(
            Symbols.info_rounded,
            'About Vaultkit',
            'Version 1.0.0',
            onAbout ?? () => _soon(context),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: OutlinedButton.icon(
              icon: const Icon(Symbols.lock_rounded),
              label: const Text('Lock vault'),
              onPressed: () => _confirmLock(context),
            ),
          ),
        ],
      ),
    );
  }
}
