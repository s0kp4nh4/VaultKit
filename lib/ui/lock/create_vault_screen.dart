import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../state/vault_controller.dart';
import '../widgets/help_dialog.dart';
import '../widgets/password_field.dart';
import '../widgets/password_strength.dart';
import '../widgets/vault_icon_button.dart';
import '../widgets/vault_layout.dart';
import '../widgets/vault_top_bar.dart';

/// Figma 02: choose and confirm the master password (task 5.4).
class CreateVaultScreen extends StatefulWidget {
  const CreateVaultScreen({super.key});

  @override
  State<CreateVaultScreen> createState() => _CreateVaultScreenState();
}

class _CreateVaultScreenState extends State<CreateVaultScreen> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final password = _password.text;
    final confirm = _confirm.text;
    if (password.length < 8) {
      setState(() => _error = 'Use at least 8 characters.');
      return;
    }
    if (password != confirm) {
      setState(() => _error = 'The passwords do not match.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<VaultController>().createVault(password);
    } on ArgumentError catch (e) {
      if (mounted) setState(() => _error = '${e.message}');
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Could not create the vault. Please try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _clearError(String _) {
    if (_error != null) setState(() => _error = null);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final password = _password.text;
    return VaultScaffold(
      topBar: VaultTopBar(
        title: 'Create vault',
        onBack: () => Navigator.of(context).maybePop(),
        actions: [
          VaultIconButton(
            icon: Symbols.help_rounded,
            tooltip: 'Master password help',
            onPressed: () => showVaultHelpDialog(context),
          ),
        ],
      ),
      body: VaultScrollBody(
        padding: const EdgeInsets.all(16),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              width: 64,
              height: 64,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                Symbols.shield_lock_rounded,
                size: 32,
                color: scheme.primary,
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text('A key only you hold', style: text.titleLarge),
          const SizedBox(height: 8),
          Text(
            'Choose a strong master password to protect your vault.',
            style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 20),
          PasswordField(
            controller: _password,
            label: 'Master password',
            textInputAction: TextInputAction.next,
            onChanged: (value) {
              _clearError(value);
              setState(() {});
            },
          ),
          if (password.isNotEmpty) ...[
            const SizedBox(height: 8),
            StrengthBar(password: password),
          ],
          const SizedBox(height: 20),
          PasswordField(
            controller: _confirm,
            label: 'Confirm master password',
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            onChanged: _clearError,
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: text.bodySmall?.copyWith(color: scheme.error)),
          ],
          const SizedBox(height: 20),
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
                  : const Text('Create vault'),
            ),
          ),
        ],
      ),
    );
  }
}
