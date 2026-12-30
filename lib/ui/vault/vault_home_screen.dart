import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../state/vault_controller.dart';
import '../add_edit_entry/add_edit_entry_screen.dart';
import '../entry/entry_detail_screen.dart';
import '../files/files_placeholder.dart';
import '../security/clipboard_guard.dart';
import '../settings/settings_screen.dart';
import '../widgets/entry_card.dart';
import '../widgets/security_note.dart';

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
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const AddEditEntryScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: _tab == 0
          ? AppBar(
              title: Row(
                children: [
                  Icon(Icons.shield, color: scheme.primary),
                  const SizedBox(width: 8),
                  const Text('Vault lock'),
                ],
              ),
            )
          : null,
      body: [
        _VaultTab(onAdd: _addEntry),
        const FilesPlaceholder(),
        SettingsScreen(onDarkTheme: widget.onDarkTheme),
      ][_tab],
      floatingActionButton: _tab == 0
          ? FloatingActionButton(
              tooltip: 'Add entry',
              onPressed: _addEntry,
              child: const Icon(Icons.add),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.shield), label: 'Vault'),
          NavigationDestination(icon: Icon(Icons.folder), label: 'Files'),
          NavigationDestination(icon: Icon(Icons.settings), label: 'Settings'),
        ],
      ),
    );
  }
}

class _VaultTab extends StatefulWidget {
  const _VaultTab({required this.onAdd});

  final VoidCallback onAdd;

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

  void _openEntry(Entry entry) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => EntryDetailScreen(entryId: entry.id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final vault = context.watch<VaultController>();
    final entries = vault.entries;

    if (vault.totalCount == 0) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
        children: [
          const SizedBox(height: 12),
          Center(
            child: Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.lock_outline,
                size: 42,
                color: scheme.onPrimaryContainer,
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'A safer place to start',
            textAlign: TextAlign.center,
            style: text.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          Text(
            'Nothing here. Yet.',
            textAlign: TextAlign.center,
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            'Keep logins, passwords and notes safe in one private place.',
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: widget.onAdd,
            icon: const Icon(Icons.add),
            label: const Text('Add your first entry'),
          ),
          const SizedBox(height: 24),
          const SecurityNote(
            'Only your master password can unlock this vault.',
            icon: Icons.lock_outline,
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Your digital essentials',
                style: text.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                '${vault.totalCount} '
                '${vault.totalCount == 1 ? 'entry' : 'entries'} · '
                'Stored only on this device',
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            onChanged: vault.search,
            decoration: InputDecoration(
              labelText: 'Search your vault',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _search.clear();
                        vault.search('');
                        setState(() {});
                      },
                    ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('All entries'),
                selected: !vault.favoritesOnly,
                onSelected: (_) => vault.filterFavorites(false),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                avatar: Icon(
                  vault.favoritesOnly ? Icons.star : Icons.star_border,
                  size: 18,
                ),
                label: const Text('Favorites'),
                selected: vault.favoritesOnly,
                onSelected: (selected) => vault.filterFavorites(selected),
              ),
            ],
          ),
        ),
        Expanded(
          child: entries.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      vault.favoritesOnly
                          ? 'No favorite entries yet. Tap the star on an entry to add one.'
                          : 'No entries match your search.',
                      textAlign: TextAlign.center,
                      style: text.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  itemCount: entries.length,
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    return EntryCard(
                      title: entry.name,
                      subtitle: entry.username,
                      icon: EntryCard.iconFor(entry.name),
                      onTap: () => _openEntry(entry),
                      onCopy: () => ClipboardGuard.instance.copyPassword(
                        context,
                        entry.password,
                      ),
                    );
                  },
                ),
        ),
        if (entries.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: SecurityNote(
              'Your vault locks when Vaultkit goes into the background.',
              icon: Icons.shield,
            ),
          ),
      ],
    );
  }
}
