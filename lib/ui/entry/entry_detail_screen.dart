import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../state/vault_controller.dart';
import '../add_edit_entry/add_edit_entry_screen.dart';
import '../security/clipboard_guard.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/password_strength.dart';
import '../widgets/security_note.dart';

/// Figma 05: entry detail with reveal/copy, notes, edit and delete (tasks 5.8, 5.12).
class EntryDetailScreen extends StatefulWidget {
  const EntryDetailScreen({super.key, required this.entryId});

  final String entryId;

  @override
  State<EntryDetailScreen> createState() => _EntryDetailScreenState();
}

class _EntryDetailScreenState extends State<EntryDetailScreen> {
  bool _showPassword = false;
  bool _busy = false;

  void _snack(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _toggleFavorite(Entry entry) async {
    setState(() => _busy = true);
    try {
      await context
          .read<VaultController>()
          .updateEntry(entry.copyWith(isFavorite: !entry.isFavorite));
    } catch (e) {
      if (mounted) _snack(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _edit(Entry entry) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => AddEditEntryScreen(entry: entry),
    ));
  }

  Future<void> _delete(Entry entry) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete this entry?',
      message: '${entry.name} will be permanently removed from your vault. '
          'This cannot be undone.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    try {
      await context.read<VaultController>().deleteEntry(entry.id);
      if (mounted) Navigator.of(context).maybePop();
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        _snack(context, friendlyError(e));
      }
    }
  }

  Future<void> _copyWebsite(String website) async {
    await Clipboard.setData(ClipboardData(text: website));
    if (!mounted) return;
    _snack(context, 'Website link copied. Paste it in your browser.');
  }

  Widget _sectionLabel(BuildContext context, String label) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final vault = context.watch<VaultController>();
    final entry = vault.findEntry(widget.entryId);
    if (entry == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Entry details')),
        body: const Center(child: Text('This entry no longer exists.')),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Entry details'),
        actions: [
          IconButton(
            tooltip: entry.isFavorite
                ? 'Remove from favorites'
                : 'Add to favorites',
            icon: Icon(entry.isFavorite ? Icons.star : Icons.star_border),
            onPressed: _busy ? null : () => _toggleFavorite(entry),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: scheme.primaryContainer,
                  foregroundColor: scheme.onPrimaryContainer,
                  child: Icon(_iconFor(entry.name)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.name,
                        style: text.titleLarge
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      if (entry.website.isNotEmpty)
                        Text(
                          entry.website,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sectionLabel(context, 'Username'),
                    Row(
                      children: [
                        Expanded(
                          child: Text(entry.username, style: text.bodyLarge),
                        ),
                        IconButton(
                          tooltip: 'Copy username',
                          icon: const Icon(Icons.copy),
                          onPressed: entry.username.isEmpty
                              ? null
                              : () => ClipboardGuard.instance
                                  .copyPassword(context, entry.username),
                        ),
                      ],
                    ),
                    const Divider(height: 20),
                    _sectionLabel(context, 'Password'),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _showPassword
                                ? entry.password
                                : '•' * entry.password.length,
                            style: text.bodyLarge?.copyWith(
                              fontFamily: _showPassword ? 'monospace' : null,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip:
                              _showPassword ? 'Hide password' : 'Show password',
                          icon: Icon(_showPassword
                              ? Icons.visibility_off
                              : Icons.visibility),
                          onPressed: () => setState(
                              () => _showPassword = !_showPassword),
                        ),
                        IconButton(
                          tooltip: 'Copy password',
                          icon: const Icon(Icons.copy),
                          onPressed: entry.password.isEmpty
                              ? null
                              : () => ClipboardGuard.instance
                                  .copyPassword(context, entry.password),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: StrengthBar(password: entry.password),
                    ),
                    if (entry.website.isNotEmpty) ...[
                      const Divider(height: 24),
                      _sectionLabel(context, 'Website'),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              entry.website,
                              style: text.bodyLarge
                                  ?.copyWith(color: scheme.primary),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Copy website link',
                            icon: const Icon(Icons.open_in_new),
                            onPressed: () => _copyWebsite(entry.website),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
            if (entry.notes.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('Notes', style: text.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  )),
              const SizedBox(height: 6),
              Text(entry.notes, style: text.bodyLarge),
            ],
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : () => _edit(entry),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit entry'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: scheme.error,
                      side: BorderSide(color: scheme.error.withValues(alpha: 0.6)),
                    ),
                    onPressed: _busy ? null : () => _delete(entry),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Delete'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const SecurityNote(
              'Saved locally inside your encrypted vault.',
              icon: Icons.lock_outline,
            ),
          ],
        ),
      ),
    );
  }

  static IconData _iconFor(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('git') || lower.contains('code') || lower.contains('dev')) {
      return Icons.code;
    }
    if (lower.contains('bank') || lower.contains('aba') || lower.contains('pay')) {
      return Icons.account_balance;
    }
    if (lower.contains('mail') || lower.contains('outlook') || lower.contains('gmail')) {
      return Icons.mail_outline;
    }
    return Icons.language;
  }
}
