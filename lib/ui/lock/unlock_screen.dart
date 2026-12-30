import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/exceptions.dart';
import '../../state/vault_controller.dart';
import '../widgets/help_dialog.dart';
import '../widgets/password_field.dart';
import '../widgets/security_note.dart';
import '../widgets/vault_icon_button.dart';
import '../widgets/vault_layout.dart';
import '../widgets/vault_top_bar.dart';

/// Figma 03: unlock the vault with the master password or biometrics (task 5.5).
class UnlockScreen extends StatefulWidget {
  const UnlockScreen({super.key});

  @override
  State<UnlockScreen> createState() => _UnlockScreenState();
}

class _UnlockScreenState extends State<UnlockScreen> {
  final _password = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    if (_password.text.isEmpty) {
      setState(() => _error = 'Enter your master password.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<VaultController>().unlock(_password.text);
      _password.clear();
    } on InvalidPasswordException {
      if (mounted) {
        setState(() => _error = 'Incorrect master password. Please try again.');
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not unlock the vault. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _unlockWithBiometrics() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final ok = await context.read<VaultController>().unlockWithBiometrics();
      if (!ok && mounted) {
        setState(() {
          _error = 'Biometric unlock was cancelled or is not available.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not unlock the vault. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final vault = context.watch<VaultController>();
    return VaultScaffold(
      topBar: VaultTopBar(
        title: 'Vaultkit',
        actions: [
          VaultIconButton(
            icon: Symbols.help_rounded,
            tooltip: 'Unlock help',
            onPressed: () => showVaultHelpDialog(context),
          ),
        ],
      ),
      body: VaultScrollBody(
        padding: const EdgeInsets.fromLTRB(16, 56, 16, 16),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              width: 80,
              height: 80,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                Symbols.lock_rounded,
                size: 40,
                color: scheme.primary,
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text('Welcome back', style: text.titleLarge),
          const SizedBox(height: 8),
          Text(
            'Unlock your private space.',
            style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 24),
          PasswordField(
            controller: _password,
            label: 'Master password',
            hint: 'Enter your master password',
            hintColor: scheme.onSurface,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _unlock(),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: text.bodySmall?.copyWith(color: scheme.error)),
          ],
          const SizedBox(height: 24),
          SizedBox(
            height: 48,
            child: FilledButton(
              onPressed: _busy ? null : _unlock,
              child: _busy
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: scheme.onPrimary,
                      ),
                    )
                  : const Text('Unlock'),
            ),
          ),
          if (vault.biometricEnabled) ...[
            const SizedBox(height: 24),
            SizedBox(
              height: 48,
              child: OutlinedButton(
                onPressed: _busy ? null : _unlockWithBiometrics,
                child: const Text('Use fingerprint'),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 48,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Symbols.fingerprint_rounded,
                    size: 24,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Touch the fingerprint sensor',
                      style: text.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 24),
          const SecurityNote(
            'For your security, your vault locks when the app goes into the background.',
          ),
        ],
      ),
    );
  }
}
