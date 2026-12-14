import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'crypto_interfaces.dart';
import 'models.dart';
import 'secure_store.dart';

class OpenVault {
  OpenVault(this.vault, this.key);
  final Vault vault;
  final Uint8List key;
}

class VaultRepository {
  VaultRepository({
    required this.file,
    required this.cipher,
    required this.deriver,
    required this.store,
  });

  final File file;
  final Cipher cipher;
  final KeyDeriver deriver;
  final SecureStore store;

  // Salt and wrapped key live in one value, so they are always written together.
  static const _keyData = 'vault_key_data';

  static Uint8List _randomBytes(int n) {
    final r = Random.secure();
    return Uint8List.fromList(List.generate(n, (_) => r.nextInt(256)));
  }

  Future<bool> exists() async =>
      await store.read(_keyData) != null && await file.exists();

  Future<OpenVault> create(String password) async {
    if (await exists()) throw StateError('A vault already exists');
    final salt = _randomBytes(16);
    final vaultKey = _randomBytes(32);
    final kek = await deriver.deriveKey(password, salt);
    final wrapped = await cipher.encrypt(vaultKey, kek);
    kek.fillRange(0, kek.length, 0);
    final vault = Vault();
    await save(vault, vaultKey);
    await store.write(_keyData,
        jsonEncode({'salt': base64Encode(salt), 'key': base64Encode(wrapped)}));
    return OpenVault(vault, vaultKey);
  }

  Future<OpenVault> unlock(String password) async {
    final raw = await store.read(_keyData);
    if (raw == null) throw VaultMissingException();
    final Uint8List salt, wrapped;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      salt = base64Decode(j['salt'] as String);
      wrapped = base64Decode(j['key'] as String);
    } catch (_) {
      throw CorruptedVaultException();
    }
    final kek = await deriver.deriveKey(password, salt);
    final Uint8List vaultKey;
    try {
      vaultKey = await cipher.decrypt(wrapped, kek);
    } on TamperedDataException {
      throw InvalidPasswordException();
    } finally {
      kek.fillRange(0, kek.length, 0);
    }
    return OpenVault(await load(vaultKey), vaultKey);
  }

  Future<Vault> load(Uint8List key) async {
    if (!await file.exists()) throw VaultMissingException();
    try {
      final plain = await cipher.decrypt(await file.readAsBytes(), key);
      final json = jsonDecode(utf8.decode(plain)) as Map<String, dynamic>;
      plain.fillRange(0, plain.length, 0);
      return Vault.fromJson(json);
    } catch (_) {
      throw CorruptedVaultException();
    }
  }

  /// Atomic save: write a temporary file, flush it, then rename over the old one.
  Future<void> save(Vault vault, Uint8List key) async {
    final plain = Uint8List.fromList(utf8.encode(jsonEncode(vault.toJson())));
    final data = await cipher.encrypt(plain, key);
    plain.fillRange(0, plain.length, 0);
    final tmp = File('${file.path}.tmp');
    await tmp.parent.create(recursive: true);
    await tmp.writeAsBytes(data, flush: true);
    await tmp.rename(file.path);
  }
}
