import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../state/vault_controller.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/security_note.dart';
import '../widgets/vault_layout.dart';
import '../widgets/vault_top_bar.dart';

/// Export or import an encrypted Vaultkit backup.
class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  bool _busy = false;
  String? _busyLabel;

  void _snack(ScaffoldMessengerState messenger, String message) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _backupFileName() {
    final now = DateTime.now();
    String two(int value) => value.toString().padLeft(2, '0');
    return 'vaultkit-backup-'
        '${now.year}${two(now.month)}${two(now.day)}-'
        '${two(now.hour)}${two(now.minute)}.vaultkitbackup';
  }

  Future<void> _export() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _busyLabel = 'export';
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      final backup = await context.read<VaultController>().exportBackup();
      final bytes = Uint8List.fromList(utf8.encode(backup));
      final uri = await FilePicker.saveFile(
        fileName: _backupFileName(),
        bytes: bytes,
        mimeType: 'application/json',
        dialogTitle: 'Save encrypted backup',
      );
      if (!mounted) return;
      if (uri != null) _snack(messenger, 'Encrypted backup exported.');
    } catch (error) {
      if (mounted) _snack(messenger, friendlyError(error));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _busyLabel = null;
        });
      }
    }
  }

  Future<void> _import() async {
    if (_busy) return;
    try {
      final picked = await FilePicker.pickFile(
        dialogTitle: 'Choose a Vaultkit backup',
      );
      if (picked == null || !mounted) return;
      final backup = utf8.decode(await picked.readAsBytes());
      if (!mounted) return;
      final confirmed = await showConfirmDialog(
        context,
        title: 'Import this backup?',
        message:
            'This replaces the vault currently on this device and locks the '
            'app. You will need the backup\'s master password to unlock it.',
        confirmLabel: 'Import backup',
        destructive: true,
      );
      if (!confirmed || !mounted) return;
      setState(() {
        _busy = true;
        _busyLabel = 'import';
      });
      final messenger = ScaffoldMessenger.of(context);
      await context.read<VaultController>().importBackup(backup);
      _snack(messenger, 'Backup imported. Unlock with its master password.');
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(friendlyError(error))));
        setState(() {
          _busy = false;
          _busyLabel = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return VaultScaffold(
      topBar: VaultTopBar(
        title: 'Backup & restore',
        onBack: () => Navigator.of(context).maybePop(),
      ),
      body: VaultScrollBody(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Encrypted backup', style: text.titleLarge),
          const SizedBox(height: 8),
          Text(
            'Export a protected copy of your vault or restore one from a backup file.',
            style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          _BackupCard(
            icon: Symbols.file_save_rounded,
            title: 'Export backup',
            description:
                'Saves an encrypted backup file. Your master password is still '
                'required to open it.',
            buttonLabel: 'Export encrypted backup',
            busy: _busy && _busyLabel == 'export',
            enabled: !_busy,
            onPressed: _export,
          ),
          const SizedBox(height: 12),
          _BackupCard(
            icon: Symbols.settings_backup_restore_rounded,
            title: 'Import backup',
            description:
                'Replaces the current vault on this device with the selected '
                'backup, then locks the app.',
            buttonLabel: 'Choose backup file',
            busy: _busy && _busyLabel == 'import',
            enabled: !_busy,
            onPressed: _import,
          ),
          const SizedBox(height: 16),
          const SecurityNote(
            'Keep backup files somewhere safe. Anyone with both the backup '
            'and your master password can read the vault.',
            icon: Symbols.lock_rounded,
          ),
        ],
      ),
    );
  }
}

class _BackupCard extends StatelessWidget {
  const _BackupCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.buttonLabel,
    required this.busy,
    required this.enabled,
    required this.onPressed,
  });

  final IconData icon;
  final String title;
  final String description;
  final String buttonLabel;
  final bool busy;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 22, color: scheme.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: text.titleMedium?.copyWith(color: scheme.onSurface),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            description,
            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 48,
            width: double.infinity,
            child: OutlinedButton(
              onPressed: enabled ? onPressed : null,
              child: busy
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: scheme.primary,
                      ),
                    )
                  : Text(buttonLabel),
            ),
          ),
        ],
      ),
    );
  }
}
