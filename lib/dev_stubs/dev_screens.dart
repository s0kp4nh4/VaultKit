// TEMPORARY: replace with Member C's screens.
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/models.dart';
import '../state/vault_controller.dart';
import '../ui/add_edit_entry/add_edit_entry_screen.dart';
import '../ui/security/clipboard_guard.dart';
import '../ui/settings/settings_screen.dart';

/// Create vault (no vault yet) or Unlock (locked).
class DevLockScreen extends StatefulWidget {
  const DevLockScreen({super.key});

  @override
  State<DevLockScreen> createState() => _DevLockScreenState();
}

class _DevLockScreenState extends State<DevLockScreen> {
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

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on ArgumentError catch (e) {
      _error = '${e.message}';
    } catch (e) {
      _error = '$e';
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final vault = context.watch<VaultController>();
    final creating = vault.status == VaultStatus.noVault;
    return Scaffold(
      appBar: AppBar(title: Text(creating ? 'Create vault' : 'Unlock')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _password,
            obscureText: true,
            decoration: InputDecoration(
                labelText: 'Master password', errorText: _error),
          ),
          if (creating)
            TextField(
              controller: _confirm,
              obscureText: true,
              decoration:
                  const InputDecoration(labelText: 'Confirm master password'),
            ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy
                ? null
                : () => _run(() async {
                      if (creating) {
                        if (_password.text != _confirm.text) {
                          throw ArgumentError('Passwords do not match');
                        }
                        await vault.createVault(_password.text);
                      } else {
                        await vault.unlock(_password.text);
                      }
                    }),
            child: Text(creating ? 'Create vault' : 'Unlock'),
          ),
          if (!creating && vault.biometricEnabled)
            TextButton(
              onPressed: _busy
                  ? null
                  : () => _run(() async {
                        await vault.unlockWithBiometrics();
                      }),
              child: const Text('Use biometrics'),
            ),
        ],
      ),
    );
  }
}

class DevHome extends StatefulWidget {
  const DevHome({super.key, required this.onDarkTheme});
  final ValueChanged<bool> onDarkTheme;

  @override
  State<DevHome> createState() => _DevHomeState();
}

class _DevHomeState extends State<DevHome> {
  int _tab = 0;

  void _openForm(BuildContext context, [Entry? entry]) => Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => AddEditEntryScreen(entry: entry)));

  Widget _list(BuildContext context) {
    final vault = context.watch<VaultController>();
    return Scaffold(
      appBar: AppBar(title: const Text('Vault')),
      floatingActionButton: FloatingActionButton(
          onPressed: () => _openForm(context), child: const Icon(Icons.add)),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              decoration:
                  const InputDecoration(labelText: 'Search your vault'),
              onChanged: vault.search,
            ),
          ),
          for (final e in vault.entries)
            ListTile(
              title: Text(e.name),
              subtitle: Text(e.username),
              onTap: () => _openForm(context, e),
              onLongPress: () => vault.deleteEntry(e.id),
              trailing: IconButton(
                icon: const Icon(Icons.copy),
                onPressed: () => ClipboardGuard.instance
                    .copyPassword(context, e.password),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: [
          _list(context),
          const Center(child: Text("Files: Member A's screens")),
          SettingsScreen(onDarkTheme: widget.onDarkTheme),
        ][_tab],
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.shield), label: 'Vault'),
            NavigationDestination(icon: Icon(Icons.folder), label: 'Files'),
            NavigationDestination(
                icon: Icon(Icons.settings), label: 'Settings'),
          ],
        ),
      );
}
