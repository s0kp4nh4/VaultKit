import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/exceptions.dart';
import '../../state/vault_controller.dart';
import '../widgets/password_field.dart';
import '../widgets/security_note.dart';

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
        setState(() => _error = 'Could not unlock the vault. Please try again.');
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
        setState(() => _error = 'Could not unlock the vault. Please try again.');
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
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          children: [
            Row(
              children: [
                Icon(Icons.shield, color: scheme.primary),
                const SizedBox(width: 8),
                Text(
                  'Vaultkit',
                  style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                Icon(Icons.lock_outline, color: scheme.onSurfaceVariant),
              ],
            ),
            const SizedBox(height: 48),
            Text(
              'Welcome back',
              style: text.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Unlock your private space.',
              style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 28),
            PasswordField(
              controller: _password,
              label: 'Master password',
              hint: 'Enter your master password',
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _unlock(),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: text.bodyMedium?.copyWith(color: scheme.error),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _busy ? null : _unlock,
              child: _busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Unlock'),
            ),
            if (vault.biometricEnabled) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _busy ? null : _unlockWithBiometrics,
                icon: const Icon(Icons.fingerprint),
                label: const Text('Use biometrics'),
              ),
              const SizedBox(height: 8),
              Text(
                'Touch the fingerprint sensor or use face unlock.',
                textAlign: TextAlign.center,
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
            const SizedBox(height: 28),
            const SecurityNote(
              'For your security, your vault locks when the app goes into the background.',
              icon: Icons.shield,
            ),
          ],
        ),
      ),
    );
  }
}
