import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../core/password_generator.dart';
import '../../state/vault_controller.dart';
import '../entry/password_generator_sheet.dart';

/// Figma 06 (add) and 06b (edit). Pass [entry] to edit.
class AddEditEntryScreen extends StatefulWidget {
  const AddEditEntryScreen({super.key, this.entry, this.onGenerate});

  final Entry? entry;

  /// Member C's bottom sheet plugs in here. Returns null if cancelled.
  final Future<String?> Function(BuildContext context)? onGenerate;

  @override
  State<AddEditEntryScreen> createState() => _AddEditEntryScreenState();
}

class _AddEditEntryScreenState extends State<AddEditEntryScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.entry?.name);
  late final _username = TextEditingController(text: widget.entry?.username);
  late final _password = TextEditingController(text: widget.entry?.password);
  late final _website = TextEditingController(text: widget.entry?.website);
  late final _notes = TextEditingController(text: widget.entry?.notes);
  bool _hidden = true;
  bool _dirty = false;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _username, _password, _website, _notes]) {
      c.dispose();
    }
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
          website: _website.text.trim(),
          notes: _notes.text.trim(),
        );
      } else {
        await vault.updateEntry(old.copyWith(
          name: _name.text.trim(),
          username: _username.text.trim(),
          password: _password.text,
          website: _website.text.trim(),
          notes: _notes.text.trim(),
        ));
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not save the entry. Please try again.')));
    }
  }

  Future<void> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Discard changes?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Keep editing')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Discard')),
        ],
      ),
    );
    if (discard != true || !mounted) return;
    setState(() => _dirty = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool required = false,
    bool password = false,
    int lines = 1,
    String? hint,
    TextInputType? keyboard,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: TextFormField(
          controller: controller,
          obscureText: password && _hidden,
          autocorrect: false,
          enableSuggestions: false,
          keyboardType: keyboard,
          maxLines: lines,
          onChanged: _changed,
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            border: const OutlineInputBorder(),
            suffixIcon: password
                ? IconButton(
                    tooltip: _hidden ? 'Show password' : 'Hide password',
                    icon: Icon(
                        _hidden ? Icons.visibility_off : Icons.visibility),
                    onPressed: () => setState(() => _hidden = !_hidden),
                  )
                : null,
          ),
          validator: required
              ? (v) => (v ?? '').trim().isEmpty ? 'Enter a value' : null
              : null,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final editing = widget.entry != null;
    final strength = checkStrength(_password.text);
    final colors = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscard();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(editing ? 'Edit entry' : 'Add entry'),
          actions: [
            IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).maybePop()),
          ],
        ),
        body: SafeArea(
          child: Form(
            key: _form,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _field(_name, 'Website / app name', required: true),
                  _field(_username, 'Username / email',
                      required: true, keyboard: TextInputType.emailAddress),
                  _field(_password, 'Password',
                      required: true, password: true),
                  if (_password.text.isNotEmpty) ...[
                    LinearProgressIndicator(
                      value: (strength.index + 1) / 3,
                      color: [colors.error, Colors.orange, Colors.green]
                          [strength.index],
                    ),
                    const SizedBox(height: 4),
                    Text('${['Weak', 'Medium', 'Strong'][strength.index]} password'),
                  ],
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                        onPressed: _generate,
                        child: const Text('Generate password')),
                  ),
                  const SizedBox(height: 8),
                  _field(_website, 'Website · optional',
                      keyboard: TextInputType.url),
                  _field(_notes, 'Notes · optional',
                      lines: 3, hint: 'Add a private note'),
                  const Row(children: [
                    Icon(Icons.lock, size: 16),
                    SizedBox(width: 8),
                    Expanded(
                        child: Text(
                            'Saved locally inside your encrypted vault.')),
                  ]),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Text(editing ? 'Save changes' : 'Save entry'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
