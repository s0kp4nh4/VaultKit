import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../state/vault_controller.dart';
import '../add_edit_entry/add_edit_entry_screen.dart';
import '../security/clipboard_guard.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/entry_card.dart';
import '../widgets/password_strength.dart';
import '../widgets/security_note.dart';
import '../widgets/vault_bottom_nav.dart';
import '../widgets/vault_icon_button.dart';
import '../widgets/vault_layout.dart';
import '../widgets/vault_top_bar.dart';

/// Figma 05: entry detail with reveal/copy, notes, edit and delete
/// (tasks 5.8, 5.12).
class EntryDetailScreen extends StatefulWidget {
  const EntryDetailScreen({
    super.key,
    required this.entryId,
    this.onTabSelected,
  });

  final String entryId;

  /// Called when the shared bottom navigation selects a tab.
  final ValueChanged<int>? onTabSelected;

  @override
  State<EntryDetailScreen> createState() => _EntryDetailScreenState();
}

class _EntryDetailScreenState extends State<EntryDetailScreen> {
  bool _showPassword = false;
  bool _busy = false;

  void _snack(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
      );
  }

  Future<void> _toggleFavorite(Entry entry) async {
    setState(() => _busy = true);
    try {
      await context.read<VaultController>().updateEntry(
        entry.copyWith(isFavorite: !entry.isFavorite),
      );
    } catch (e) {
      if (mounted) _snack(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _edit(Entry entry) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AddEditEntryScreen(
          entry: entry,
          onTabSelected: widget.onTabSelected,
        ),
      ),
    );
  }

  Future<void> _delete(Entry entry) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete this entry?',
      message:
          '${entry.name} will be permanently removed from your vault. '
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

  Future<void> _copyUsername(String username) async {
    await Clipboard.setData(ClipboardData(text: username));
    if (!mounted) return;
    _snack(context, 'Username copied.');
  }

  Future<void> _copyWebsite(String website) async {
    await Clipboard.setData(ClipboardData(text: website));
    if (!mounted) return;
    _snack(context, 'Website link copied. Paste it in your browser.');
  }

  void _handleTab(int index) {
    final callback = widget.onTabSelected;
    if (callback != null) {
      callback(index);
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).maybePop();
    }
  }

  static String _displayWebsite(String website) {
    final value = website.trim();
    if (value.isEmpty) return '';
    final uri = Uri.tryParse(value.contains('://') ? value : 'https://$value');
    final host = uri?.host ?? '';
    if (host.isEmpty) return value;
    return host.startsWith('www.') ? host.substring(4) : host;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final vault = context.watch<VaultController>();
    final entry = vault.findEntry(widget.entryId);
    final bottomNav = VaultBottomNav(selectedIndex: 0, onSelected: _handleTab);

    if (entry == null) {
      return VaultScaffold(
        topBar: VaultTopBar(
          title: 'Entry details',
          onBack: () => Navigator.of(context).maybePop(),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'This entry no longer exists.',
              textAlign: TextAlign.center,
              style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
        ),
        bottomNav: bottomNav,
      );
    }

    // Older entries stored a dedicated website field; newer ones use the
    // "Website / app name" input, so fall back to a domain-like name.
    final websiteSource = entry.website.isNotEmpty
        ? entry.website
        : (entry.name.contains('.') && !entry.name.contains(' ')
              ? entry.name
              : '');
    final websiteLabel = _displayWebsite(websiteSource);
    return VaultScaffold(
      topBar: VaultTopBar(
        title: 'Entry details',
        onBack: () => Navigator.of(context).maybePop(),
        actions: [
          VaultIconButton(
            icon: Symbols.star_rounded,
            tooltip: entry.isFavorite
                ? 'Remove from favorites'
                : 'Add to favorites',
            color: entry.isFavorite ? scheme.primary : null,
            onPressed: _busy ? null : () => _toggleFavorite(entry),
          ),
          VaultIconButton(
            icon: Symbols.edit_rounded,
            tooltip: 'Edit entry',
            onPressed: _busy ? null : () => _edit(entry),
          ),
        ],
      ),
      body: VaultScrollBody(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        children: [
          SizedBox(
            height: 64,
            child: Row(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    EntryCard.iconFor(entry.name),
                    size: 32,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleLarge,
                      ),
                      if (websiteLabel.isNotEmpty)
                        Text(
                          websiteLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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
          const SizedBox(height: 16),
          _DetailCard(
            color: scheme.surfaceContainer,
            label: 'Username',
            value: entry.username,
            trailing: [
              VaultIconButton(
                icon: Symbols.content_copy_rounded,
                tooltip: 'Copy username',
                onPressed: entry.username.isEmpty
                    ? null
                    : () => _copyUsername(entry.username),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _DetailCard(
            color: scheme.surfaceContainerHigh,
            label: 'Password',
            value: _showPassword ? entry.password : '•' * entry.password.length,
            valueStyle: _showPassword
                ? text.bodyLarge?.copyWith(
                    color: scheme.onSurface,
                    fontFamily: 'monospace',
                  )
                : null,
            trailing: [
              VaultIconButton(
                icon: _showPassword
                    ? Symbols.visibility_rounded
                    : Symbols.visibility_off_rounded,
                tooltip: _showPassword ? 'Hide password' : 'Show password',
                onPressed: () => setState(() => _showPassword = !_showPassword),
              ),
              VaultIconButton(
                icon: Symbols.content_copy_rounded,
                tooltip: 'Copy password',
                onPressed: entry.password.isEmpty
                    ? null
                    : () => ClipboardGuard.instance.copyPassword(
                        context,
                        entry.password,
                      ),
              ),
            ],
          ),
          if (websiteSource.isNotEmpty) ...[
            const SizedBox(height: 16),
            _DetailCard(
              color: scheme.surfaceContainer,
              label: 'Website',
              value: websiteSource,
              trailing: [
                VaultIconButton(
                  icon: Symbols.open_in_new_rounded,
                  tooltip: 'Copy website link',
                  onPressed: () => _copyWebsite(websiteSource),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          StrengthBar(password: entry.password),
          if (entry.notes.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              constraints: const BoxConstraints(minHeight: 88),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Notes',
                    style: text.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    entry.notes,
                    style: text.bodyLarge?.copyWith(color: scheme.onSurface),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            height: 48,
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _busy ? null : () => _edit(entry),
                    child: const Text('Edit entry'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextButton(
                    style: TextButton.styleFrom(foregroundColor: scheme.error),
                    onPressed: _busy ? null : () => _delete(entry),
                    child: const Text('Delete'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNav: bottomNav,
    );
  }
}

/// 72dp field card: label above value, with optional 48dp action buttons.
class _DetailCard extends StatelessWidget {
  const _DetailCard({
    required this.color,
    required this.label,
    required this.value,
    this.trailing = const [],
    this.valueStyle,
  });

  final Color color;
  final String label;
  final String value;
  final List<Widget> trailing;
  final TextStyle? valueStyle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Container(
      height: 72,
      padding: const EdgeInsets.only(left: 16, right: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: text.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      valueStyle ??
                      text.bodyLarge?.copyWith(color: scheme.onSurface),
                ),
              ],
            ),
          ),
          for (final button in trailing) ...[const SizedBox(width: 8), button],
        ],
      ),
    );
  }
}
