import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../state/vault_controller.dart';
import '../entry/password_generator_sheet.dart';
import '../widgets/password_field.dart';
import '../widgets/password_strength.dart';
import '../widgets/security_note.dart';
import '../widgets/vault_bottom_nav.dart';
import '../widgets/vault_icon_button.dart';
import '../widgets/vault_layout.dart';
import '../widgets/vault_text_field.dart';
import '../widgets/vault_top_bar.dart';

/// Figma 06 (add) and 06b (edit). Pass [entry] to edit.
class AddEditEntryScreen extends StatefulWidget {
  const AddEditEntryScreen({
    super.key,
    this.entry,
    this.onGenerate,
    this.onTabSelected,
  });

  final Entry? entry;

  /// Member C's bottom sheet plugs in here. Returns null if cancelled.
  final Future<String?> Function(BuildContext context)? onGenerate;

  /// Called when the shared bottom navigation selects a tab.
  final ValueChanged<int>? onTabSelected;

  @override
  State<AddEditEntryScreen> createState() => _AddEditEntryScreenState();
}

class _AddEditEntryScreenState extends State<AddEditEntryScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.entry?.name);
  late final _username = TextEditingController(text: widget.entry?.username);
  late final _password = TextEditingController(text: widget.entry?.password);
  late final _notes = TextEditingController(text: widget.entry?.notes);
  final _nameFocus = FocusNode();
  final _usernameFocus = FocusNode();
  bool _dirty = false;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _username, _password, _notes]) {
      c.dispose();
    }
    _nameFocus.dispose();
    _usernameFocus.dispose();
    super.dispose();
  }

  void _changed(String _) {
    // Typing counts as activity for the auto-lock timer.
    context.read<VaultController>().touch();
    setState(() => _dirty = true);
  }

  Future<void> _generate() async {
    final value = widget.onGenerate != null
        ? await widget.onGenerate!(context)
        : await showPasswordGeneratorSheet(context);
    if (value == null || !mounted) return;
    _password.text = value;
    _changed(value);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final vault = context.read<VaultController>();
    try {
      final old = widget.entry;
      if (old == null) {
        await vault.addEntry(
          name: _name.text.trim(),
          username: _username.text.trim(),
          password: _password.text,
          notes: _notes.text.trim(),
        );
      } else {
        await vault.updateEntry(
          old.copyWith(
            name: _name.text.trim(),
            username: _username.text.trim(),
            password: _password.text,
            notes: _notes.text.trim(),
          ),
        );
      }
      if (!mounted) return;
      setState(() => _dirty = false);
      // Wait for PopScope to rebuild before leaving.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save the entry. Please try again.'),
        ),
      );
    }
  }

  Future<bool> _askDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Discard changes?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(c).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    return discard == true;
  }

  Future<void> _confirmDiscard() async {
    if (!await _askDiscard() || !mounted) return;
    setState(() => _dirty = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  Future<void> _handleTabSelected(int index) async {
    if (_dirty) {
      final leave = await _askDiscard();
      if (!leave || !mounted) return;
      setState(() => _dirty = false);
    }
    if (!mounted) return;
    final callback = widget.onTabSelected;
    if (callback != null) {
      callback(index);
    } else {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  String? _required(String? value) =>
      (value ?? '').trim().isEmpty ? 'Enter a value' : null;

  @override
  Widget build(BuildContext context) {
    final editing = widget.entry != null;
    final scheme = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscard();
      },
      child: VaultScaffold(
        topBar: VaultTopBar(
          title: editing ? 'Edit entry' : 'Add entry',
          onBack: () => Navigator.of(context).maybePop(),
          actions: [
            VaultIconButton(
              icon: Symbols.close_rounded,
              tooltip: 'Close',
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ],
        ),
        body: Form(
          key: _form,
          child: VaultScrollBody(
            padding: const EdgeInsets.all(16),
            children: [
              VaultTextField(
                controller: _name,
                focusNode: _nameFocus,
                label: 'Website / app name',
                textInputAction: TextInputAction.next,
                onChanged: _changed,
                validator: _required,
                trailing: VaultIconButton(
                  icon: Symbols.edit_rounded,
                  tooltip: 'Edit website / app name',
                  onPressed: () => _nameFocus.requestFocus(),
                ),
              ),
              const SizedBox(height: 12),
              VaultTextField(
                controller: _username,
                focusNode: _usernameFocus,
                label: 'Username / email',
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autocorrect: false,
                enableSuggestions: false,
                onChanged: _changed,
                validator: _required,
                trailing: VaultIconButton(
                  icon: Symbols.edit_rounded,
                  tooltip: 'Edit username / email',
                  onPressed: () => _usernameFocus.requestFocus(),
                ),
              ),
              const SizedBox(height: 12),
              PasswordField(
                controller: _password,
                label: 'Password',
                textInputAction: TextInputAction.done,
                onChanged: _changed,
                validator: (value) =>
                    (value ?? '').isEmpty ? 'Enter a value' : null,
              ),
              if (_password.text.isNotEmpty) ...[
                const SizedBox(height: 12),
                StrengthBar(password: _password.text),
              ],
              const SizedBox(height: 12),
              SizedBox(
                height: 48,
                child: OutlinedButton(
                  onPressed: _generate,
                  child: const Text('Generate password'),
                ),
              ),
              const SizedBox(height: 12),
              VaultTextField(
                controller: _notes,
                label: 'Notes · optional',
                hint: 'Add a private note',
                minLines: 2,
                maxLines: 4,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.sentences,
                onChanged: _changed,
              ),
              const SizedBox(height: 12),
              const SecurityNote(
                'Saved locally inside your encrypted vault.',
                icon: Symbols.lock_rounded,
                transparent: true,
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 48,
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: scheme.onPrimary,
                          ),
                        )
                      : Text(editing ? 'Save changes' : 'Save entry'),
                ),
              ),
            ],
          ),
        ),
        bottomNav: VaultBottomNav(
          selectedIndex: 0,
          onSelected: _handleTabSelected,
        ),
      ),
    );
  }
}
