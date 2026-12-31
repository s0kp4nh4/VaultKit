import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../state/vault_controller.dart';
import '../widgets/password_field.dart';
import '../widgets/password_strength.dart';
import '../widgets/security_note.dart';
import '../widgets/vault_layout.dart';
import '../widgets/vault_top_bar.dart';

/// Change the master password by re-wrapping the vault key.
class ChangeMasterPasswordScreen extends StatefulWidget {
  const ChangeMasterPasswordScreen({super.key});

  @override
  State<ChangeMasterPasswordScreen> createState() =>
      _ChangeMasterPasswordScreenState();
}

class _ChangeMasterPasswordScreenState
    extends State<ChangeMasterPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await context.read<VaultController>().changeMasterPassword(
        currentPassword: _current.text,
        newPassword: _new.text,
      );
      if (!mounted) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Master password changed.')),
        );
      navigator.pop();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = friendlyError(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return VaultScaffold(
      topBar: VaultTopBar(
        title: 'Change master password',
        onBack: () => Navigator.of(context).maybePop(),
      ),
      body: Form(
        key: _form,
        child: VaultScrollBody(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Choose a new password for your vault. Your entries stay encrypted with the same vault key.',
              style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            PasswordField(
              controller: _current,
              label: 'Current master password',
              textInputAction: TextInputAction.next,
              validator: (value) => (value ?? '').isEmpty
                  ? 'Enter your current master password'
                  : null,
            ),
            const SizedBox(height: 12),
            PasswordField(
              controller: _new,
              label: 'New master password',
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() {}),
              validator: (value) {
                final password = value ?? '';
                if (password.length < 8) return 'Use at least 8 characters';
                if (password == _current.text) {
                  return 'Choose a different master password';
                }
                return null;
              },
            ),
            if (_new.text.isNotEmpty) ...[
              const SizedBox(height: 12),
              StrengthBar(password: _new.text),
            ],
            const SizedBox(height: 12),
            PasswordField(
              controller: _confirm,
              label: 'Confirm new master password',
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              validator: (value) => value != _new.text
                  ? 'The passwords do not match'
                  : null,
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: text.bodySmall?.copyWith(color: scheme.error),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              height: 48,
              child: FilledButton(
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: scheme.onPrimary,
                        ),
                      )
                    : const Text('Change password'),
              ),
            ),
            const SizedBox(height: 16),
            const SecurityNote(
              'Your new password protects your vault. Vaultkit cannot recover it if you forget it.',
            ),
          ],
        ),
      ),
    );
  }
}
