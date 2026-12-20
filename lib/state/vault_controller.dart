import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../core/models.dart';
import '../core/secure_store.dart';
import '../core/vault_repository.dart';
import 'biometric_service.dart';

enum VaultStatus { loading, noVault, locked, unlocked }

class VaultController extends ChangeNotifier {
  VaultController(this._repo, this._store, this._biometrics);

  final VaultRepository _repo;
  final SecureStore _store;
  final BiometricService _biometrics;

  static const _bioKey = 'biometric_vault_key';

  VaultStatus status = VaultStatus.loading;
  bool biometricEnabled = false;

  /// True while the system biometric prompt is open.
  bool authenticating = false;

  Vault _vault = Vault();
  Uint8List? _key;
  String _query = '';
  bool _favoritesOnly = false;
  Future<void> _queue = Future.value();

  List<Entry> get entries =>
      _vault.search(_query, favoritesOnly: _favoritesOnly);
  int get totalCount => _vault.entries.length;
  bool get favoritesOnly => _favoritesOnly;

  /// Finds an entry by id regardless of the active search or filter.
  Entry? findEntry(String id) {
    for (final entry in _vault.entries) {
      if (entry.id == id) return entry;
    }
    return null;
  }

  Future<void> init() async {
    final exists = await _repo.exists();
    biometricEnabled = exists && await _store.read(_bioKey) != null;
    status = exists ? VaultStatus.locked : VaultStatus.noVault;
    notifyListeners();
  }

  Future<void> createVault(String password) async {
    if (password.length < 8) {
      throw ArgumentError('Use at least 8 characters');
    }
    await _store.delete(_bioKey);
    biometricEnabled = false;
    final open = await _repo.create(password);
    _open(open.vault, open.key);
  }

  Future<void> unlock(String password) async {
    final open = await _repo.unlock(password);
    _open(open.vault, open.key);
  }

  Future<bool> unlockWithBiometrics() async {
    if (!biometricEnabled) return false;
    if (!await _prompt('Unlock your vault')) return false;
    final saved = await _store.read(_bioKey);
    if (saved == null) return false;
    final key = base64Decode(saved);
    _open(await _repo.load(key), key);
    return true;
  }

  Future<bool> setBiometric(bool enabled) async {
    if (enabled) {
      if (_key == null) return false;
      if (!await _biometrics.isAvailable()) return false;
      if (!await _prompt('Turn on biometric unlock')) return false;
      final key = _key;
      if (key == null) return false; // Locked while the prompt was open.
      await _store.write(_bioKey, base64Encode(key));
    } else {
      await _store.delete(_bioKey);
    }
    biometricEnabled = enabled;
    notifyListeners();
    return true;
  }

  Future<bool> _prompt(String reason) async {
    authenticating = true;
    try {
      return await _biometrics.authenticate(reason);
    } finally {
      authenticating = false;
    }
  }

  void _open(Vault vault, Uint8List key) {
    _vault = vault;
    _key = key;
    status = VaultStatus.unlocked;
    notifyListeners();
  }

  void lock() {
    if (status != VaultStatus.unlocked) return;
    _key?.fillRange(0, _key!.length, 0);
    _key = null;
    _vault = Vault();
    _query = '';
    _favoritesOnly = false;
    status = VaultStatus.locked;
    notifyListeners();
  }

  Future<void> addEntry({
    required String name,
    required String username,
    required String password,
    String website = '',
    String notes = '',
  }) {
    final now = DateTime.now();
    final r = Random.secure();
    final id = List.generate(16, (_) => r.nextInt(16).toRadixString(16)).join();
    return _change((v) => v.add(Entry(
          id: id,
          name: name,
          username: username,
          password: password,
          website: website,
          notes: notes,
          createdAt: now,
          updatedAt: now,
        )));
  }

  Future<void> updateEntry(Entry e) =>
      _change((v) => v.update(e.copyWith(updatedAt: DateTime.now())));

  Future<void> deleteEntry(String id) => _change((v) => v.remove(id));

  /// Reports user activity so the auto-lock timer restarts.
  void touch() => notifyListeners();

  void search(String query) {
    _query = query;
    notifyListeners();
  }

  void filterFavorites(bool value) {
    _favoritesOnly = value;
    notifyListeners();
  }

  @override
  void dispose() {
    _key?.fillRange(0, _key!.length, 0);
    _key = null;
    super.dispose();
  }

  /// Saves one change at a time and only updates memory if the save worked.
  Future<void> _change(Vault Function(Vault) edit) {
    final result = _queue.then((_) async {
      final key = _key;
      if (key == null) throw StateError('The vault is locked');
      final next = edit(_vault);
      final copy = Uint8List.fromList(key); // lock() may wipe the original.
      try {
        await _repo.save(next, copy);
      } finally {
        copy.fillRange(0, copy.length, 0);
      }
      if (identical(_key, key)) {
        _vault = next;
        notifyListeners();
      }
    });
    _queue = result.catchError((_) {});
    return result;
  }
}
