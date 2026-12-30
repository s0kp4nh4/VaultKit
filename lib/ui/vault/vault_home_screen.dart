import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../state/vault_controller.dart';
import '../add_edit_entry/add_edit_entry_screen.dart';
import '../entry/entry_detail_screen.dart';
import '../files/files_screen.dart';
import '../security/clipboard_guard.dart';
import '../settings/settings_screen.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/entry_card.dart';
import '../widgets/security_note.dart';
import '../widgets/vault_bottom_nav.dart';
import '../widgets/vault_icon_button.dart';
import '../widgets/vault_layout.dart';
import '../widgets/vault_top_bar.dart';

/// Root shell: Vault, Files, and Settings tabs (task 3.7 / 5.6 / 5.7).
class VaultHomeScreen extends StatefulWidget {
  const VaultHomeScreen({super.key, required this.onDarkTheme});

  final ValueChanged<bool> onDarkTheme;

  @override
  State<VaultHomeScreen> createState() => _VaultHomeScreenState();
}

class _VaultHomeScreenState extends State<VaultHomeScreen> {
  int _tab = 0;

  void _addEntry() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AddEditEntryScreen(onTabSelected: _selectTabFromRoute),
      ),
    );
  }

  void _openEntry(Entry entry) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EntryDetailScreen(
          entryId: entry.id,
          onTabSelected: _selectTabFromRoute,
        ),
      ),
    );
  }

  /// Called by pushed screens (details, add/edit) to return to the root and
  /// switch the active tab.
  void _selectTabFromRoute(int index) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    if (mounted) setState(() => _tab = index);
  }

  Future<void> _confirmLock() async {
    final vault = context.read<VaultController>();
    final lock = await showConfirmDialog(
      context,
      title: 'Lock your vault?',
      message:
          "You'll need your master password or biometrics to unlock it again.",
      confirmLabel: 'Lock vault',
    );
    if (lock) vault.lock();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasEntries = context.select<VaultController, bool>(
      (v) => v.totalCount > 0,
    );
    return Scaffold(
      backgroundColor: scheme.surface,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final contentWidth = constraints.maxWidth < vaultMaxContentWidth
                ? constraints.maxWidth
                : vaultMaxContentWidth;
            final fabRight = (constraints.maxWidth - contentWidth) / 2 + 16;
            return Stack(
              children: [
                IndexedStack(
                  index: _tab,
                  children: [
                    _VaultTab(
                      onAdd: _addEntry,
                      onOpenEntry: _openEntry,
                      onLock: _confirmLock,
                    ),
                    const FilesScreen(),
                    SettingsScreen(onDarkTheme: widget.onDarkTheme),
                  ],
                ),
                if (_tab == 0 && hasEntries)
                  Positioned(
                    right: fabRight,
                    bottom: 16,
                    child: Tooltip(
                      message: 'Add entry',
                      child: Material(
                        color: scheme.primary,
                        borderRadius: BorderRadius.circular(16),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: _addEntry,
                          child: SizedBox(
                            width: 56,
                            height: 56,
                            child: Icon(
                              Symbols.add_rounded,
                              size: 24,
                              color: scheme.onPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
      bottomNavigationBar: VaultBottomNav(
        selectedIndex: _tab,
        onSelected: (i) => setState(() => _tab = i),
      ),
    );
  }
}

class _VaultTab extends StatefulWidget {
  const _VaultTab({
    required this.onAdd,
    required this.onOpenEntry,
    required this.onLock,
  });

  final VoidCallback onAdd;
  final ValueChanged<Entry> onOpenEntry;
  final VoidCallback onLock;

  @override
  State<_VaultTab> createState() => _VaultTabState();
}

class _VaultTabState extends State<_VaultTab> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _showFilters(VaultController vault) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) {
        final scheme = Theme.of(sheetContext).colorScheme;
        final text = Theme.of(sheetContext).textTheme;
        Widget option({
          required IconData icon,
          required String label,
          required bool selected,
          required VoidCallback onTap,
        }) => ListTile(
          leading: Icon(icon, color: scheme.primary),
          title: Text(
            label,
            style: text.bodyLarge?.copyWith(color: scheme.onSurface),
          ),
          trailing: selected
              ? Icon(Symbols.check_circle_rounded, color: scheme.primary)
              : null,
          onTap: () {
            onTap();
            Navigator.of(sheetContext).pop();
          },
        );
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text(
                    'Filter entries',
                    style: text.titleMedium?.copyWith(color: scheme.onSurface),
                  ),
                ),
                option(
                  icon: Symbols.check_rounded,
                  label: 'All entries',
                  selected: !vault.favoritesOnly,
                  onTap: () => vault.filterFavorites(false),
                ),
                option(
                  icon: Symbols.star_rounded,
                  label: 'Favorites',
                  selected: vault.favoritesOnly,
                  onTap: () => vault.filterFavorites(true),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final vault = context.watch<VaultController>();
    final entries = vault.entries;
    final isEmptyVault = vault.totalCount == 0;

    return Column(
      children: [
        VaultTopBar(
          title: 'Vault',
          actions: [
            VaultIconButton(
              icon: Symbols.lock_rounded,
              tooltip: 'Lock vault',
              onPressed: widget.onLock,
            ),
          ],
        ),
        Expanded(
          child: isEmptyVault
              ? _buildEmpty(context, scheme, text)
              : _buildList(context, scheme, text, vault, entries),
        ),
      ],
    );
  }

  Widget _buildEmpty(
    BuildContext context,
    ColorScheme scheme,
    TextTheme text,
  ) => VaultScrollBody(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
    children: [
      Text('A safer place to start', style: text.titleLarge),
      const SizedBox(height: 12),
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 420),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 80,
                height: 80,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  Symbols.shield_lock_rounded,
                  size: 40,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(height: 16),
              Text('Nothing here. Yet.', style: text.titleLarge),
              const SizedBox(height: 16),
              Text(
                'Keep logins, passwords and notes\nsafe in one private place.',
                textAlign: TextAlign.center,
                style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      SizedBox(
        height: 48,
        child: FilledButton(
          onPressed: widget.onAdd,
          child: const Text('Add your first entry'),
        ),
      ),
      const SizedBox(height: 12),
      const SecurityNote(
        'Only your master password can unlock this vault.',
        icon: Symbols.lock_rounded,
      ),
    ],
  );

  Widget _buildList(
    BuildContext context,
    ColorScheme scheme,
    TextTheme text,
    VaultController vault,
    List<Entry> entries,
  ) {
    final countLabel = vault.totalCount == 1 ? 'entry' : 'entries';
    final emptyMessage = vault.favoritesOnly
        ? 'No favorite entries yet. Tap the star on an entry to add one.'
        : 'No entries match your search.';
    return VaultScrollBody(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 72),
      children: [
        Text('Your digital essentials', style: text.titleLarge),
        const SizedBox(height: 8),
        Text(
          '${vault.totalCount} $countLabel · Stored only on this device',
          style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: ColoredBox(
            color: scheme.surfaceContainer,
            child: SizedBox(
              height: 56,
              child: Padding(
                padding: const EdgeInsets.only(left: 16),
                child: Row(
                  children: [
                    Icon(
                      Symbols.search_rounded,
                      size: 24,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _search,
                        textInputAction: TextInputAction.search,
                        onChanged: (value) {
                          vault.search(value);
                          setState(() {});
                        },
                        style: text.bodyLarge?.copyWith(
                          color: scheme.onSurface,
                        ),
                        cursorColor: scheme.primary,
                        decoration: InputDecoration(
                          isCollapsed: true,
                          isDense: true,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                          hintText: 'Search your vault',
                          hintStyle: text.bodyLarge?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                    if (_search.text.isNotEmpty)
                      VaultIconButton(
                        icon: Symbols.close_rounded,
                        tooltip: 'Clear search',
                        onPressed: () {
                          _search.clear();
                          vault.search('');
                          setState(() {});
                        },
                      ),
                    VaultIconButton(
                      icon: Symbols.tune_rounded,
                      tooltip: 'Filter entries',
                      onPressed: () => _showFilters(vault),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _FilterChipButton(
                  width: 150,
                  icon: Symbols.check_rounded,
                  label: 'All entries',
                  selected: !vault.favoritesOnly,
                  onTap: () => vault.filterFavorites(false),
                ),
                _FilterChipButton(
                  width: 120,
                  icon: Symbols.star_rounded,
                  label: 'Favorites',
                  selected: vault.favoritesOnly,
                  onTap: () => vault.filterFavorites(true),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (entries.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Text(
              emptyMessage,
              textAlign: TextAlign.center,
              style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
            ),
          )
        else
          for (var i = 0; i < entries.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            EntryCard(
              entry: entries[i],
              onTap: () => widget.onOpenEntry(entries[i]),
              onCopy: () => ClipboardGuard.instance.copyPassword(
                context,
                entries[i].password,
              ),
            ),
          ],
        const SizedBox(height: 12),
        const SecurityNote(
          'Your vault locks when Vaultkit goes into the background.',
        ),
      ],
    );
  }
}

class _FilterChipButton extends StatelessWidget {
  const _FilterChipButton({
    required this.width,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final double width;
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: SizedBox(
        width: width,
        height: 32,
        child: Material(
          color: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(color: scheme.outline),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18, color: scheme.primary),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: text.labelMedium?.copyWith(color: scheme.onSurface),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
