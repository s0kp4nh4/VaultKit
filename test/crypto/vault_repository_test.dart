import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vaultkit/core/aes_gcm_cipher.dart';
import 'package:vaultkit/core/crypto_interfaces.dart';
import 'package:vaultkit/core/key_deriver.dart';
import 'package:vaultkit/core/models.dart';
import 'package:vaultkit/core/secure_store.dart';
import 'package:vaultkit/core/vault_repository.dart';

class MemoryStore implements SecureStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

const _keyData = 'vault_key_data';
const _password = 'vault-password-123';

Entry _entry({String id = 'e1', String password = 'hunter2'}) => Entry(
      id: id,
      name: 'GitHub',
      username: 'octocat',
      password: password,
      website: 'https://github.com',
      notes: 'work account',
      isFavorite: true,
      createdAt: DateTime.utc(2026, 1, 2, 3, 4, 5),
      updatedAt: DateTime.utc(2026, 1, 2, 3, 4, 5),
    );

void main() {
  late Directory dir;
  late File vaultFile;
  late MemoryStore store;

  VaultRepository newRepo() => VaultRepository(
        file: vaultFile,
        cipher: AesGcmCipher(),
        deriver: Pbkdf2KeyDeriver(iterations: 200),
        store: store,
      );

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('vaultkit_repo_test');
    vaultFile = File('${dir.path}/vault.vk');
    store = MemoryStore();
  });

  tearDown(() async {
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  });

  group('create and unlock', () {
    test('a fresh repository has no vault yet', () async {
      final repo = newRepo();
      expect(await repo.exists(), isFalse);
      await expectLater(repo.unlock(_password), throwsA(isA<VaultMissingException>()));
    });

    test('create then unlock returns the same vault', () async {
      final repo = newRepo();
      final created = await repo.create(_password);
      expect(created.vault.entries, isEmpty);
      expect(await repo.exists(), isTrue);

      final unlocked = await repo.unlock(_password);
      expect(unlocked.vault.entries, isEmpty);
      expect(unlocked.key, equals(created.key));
      expect(unlocked.key.length, 32);
    });

    test('saved entries survive a lock/unlock round trip', () async {
      final repo = newRepo();
      final open = await repo.create(_password);
      final entry = _entry();
      final saved = open.vault.add(entry);
      await repo.save(saved, open.key);
      open.key.fillRange(0, open.key.length, 0);

      final reopened = await newRepo().unlock(_password);
      expect(reopened.vault.entries, hasLength(1));
      final restored = reopened.vault.entries.single;
      expect(restored.id, entry.id);
      expect(restored.name, entry.name);
      expect(restored.username, entry.username);
      expect(restored.password, entry.password);
      expect(restored.website, entry.website);
      expect(restored.notes, entry.notes);
      expect(restored.isFavorite, entry.isFavorite);
      expect(restored.createdAt, entry.createdAt);
      expect(restored.updatedAt, entry.updatedAt);
    });

    test('updates and removals are persisted', () async {
      final repo = newRepo();
      final open = await repo.create(_password);
      final v1 = open.vault.add(_entry());
      await repo.save(v1, open.key);
      final v2 = v1
          .update(_entry().copyWith(
            password: 'changed',
            updatedAt: DateTime.utc(2026, 5, 6),
          ))
          .add(_entry(id: 'e2', password: 'second'));
      await repo.save(v2, open.key);
      final v3 = (await repo.load(open.key)).remove('e2');
      await repo.save(v3, open.key);

      final unlocked = await repo.unlock(_password);
      expect(unlocked.vault.entries, hasLength(1));
      expect(unlocked.vault.entries.single.password, 'changed');
      expect(unlocked.vault.entries.single.updatedAt, DateTime.utc(2026, 5, 6));
    });

    test('the vault file never contains plaintext secrets', () async {
      final repo = newRepo();
      final open = await repo.create(_password);
      await repo.save(
        open.vault.add(_entry(password: 'SUPER-SECRET-PASSWORD')),
        open.key,
      );

      final raw = String.fromCharCodes(await vaultFile.readAsBytes());
      expect(raw.contains('SUPER-SECRET-PASSWORD'), isFalse);
      expect(raw.contains('GitHub'), isFalse);
      expect(raw.contains('octocat'), isFalse);
      expect(raw.contains('entries'), isFalse);

      final keyData = store.values[_keyData]!;
      expect(keyData.contains(_password), isFalse);
      expect(keyData.contains('SUPER-SECRET-PASSWORD'), isFalse);
      final json = jsonDecode(keyData) as Map<String, dynamic>;
      expect(base64Decode(json['salt'] as String), hasLength(16));
      expect((base64Decode(json['key'] as String)).length, greaterThan(32));
    });

    test('the store holds a random salt and wrapped key, not the vault key', () async {
      final repo = newRepo();
      final open = await repo.create(_password);
      final json = jsonDecode(store.values[_keyData]!) as Map<String, dynamic>;
      final wrapped = base64Decode(json['key'] as String);

      final keyInStore = wrapped
          .toString()
          .contains(open.key.map((b) => b.toString()).join(','));
      expect(keyInStore, isFalse);
      expect(open.key, isNot(everyElement(0)));

      final rawVault = await vaultFile.readAsBytes();
      // The vault key must not appear verbatim in the vault file either.
      var foundKey = false;
      for (var i = 0; i + open.key.length <= rawVault.length; i++) {
        var match = true;
        for (var j = 0; j < open.key.length; j++) {
          if (rawVault[i + j] != open.key[j]) {
            match = false;
            break;
          }
        }
        if (match) {
          foundKey = true;
          break;
        }
      }
      expect(foundKey, isFalse);
    });

    test('creating the same vault twice produces different salts and keys', () async {
      final first = await newRepo().create(_password);
      final firstKeyData = store.values[_keyData]!;

      final secondStore = MemoryStore();
      final secondFile = File('${dir.path}/vault2.vk');
      final second = await VaultRepository(
        file: secondFile,
        cipher: AesGcmCipher(),
        deriver: Pbkdf2KeyDeriver(iterations: 200),
        store: secondStore,
      ).create(_password);

      expect(second.key, isNot(equals(first.key)));
      expect(
        (jsonDecode(secondStore.values[_keyData]!) as Map)['salt'],
        isNot(equals((jsonDecode(firstKeyData) as Map)['salt'])),
      );
    });

    test('create refuses to overwrite an existing vault', () async {
      final repo = newRepo();
      await repo.create(_password);
      await expectLater(repo.create(_password), throwsStateError);
    });

    test('save is atomic and leaves no temporary file behind', () async {
      final repo = newRepo();
      final open = await repo.create(_password);
      await repo.save(open.vault.add(_entry()), open.key);
      expect(await File('${vaultFile.path}.tmp').exists(), isFalse);
      expect(await vaultFile.exists(), isTrue);
    });

    test('save creates missing parent folders', () async {
      final nested = File('${dir.path}/deep/er/vault.vk');
      final repo = VaultRepository(
        file: nested,
        cipher: AesGcmCipher(),
        deriver: Pbkdf2KeyDeriver(iterations: 200),
        store: MemoryStore(),
      );
      final open = await repo.create(_password);
      expect(await nested.exists(), isTrue);
      expect((await repo.unlock(_password)).vault.entries, isEmpty);
      expect(open.key, hasLength(32));
    });
  });

  group('failures', () {
    test('wrong password is rejected', () async {
      final repo = newRepo();
      final open = await repo.create(_password);
      await repo.save(open.vault.add(_entry()), open.key);

      await expectLater(repo.unlock('wrong-password'), throwsA(isA<InvalidPasswordException>()));
    });

    test('a missing store entry means the vault is missing', () async {
      final repo = newRepo();
      await repo.create(_password);
      await store.delete(_keyData);

      expect(await repo.exists(), isFalse);
      await expectLater(repo.unlock(_password), throwsA(isA<VaultMissingException>()));
    });

    test('a missing vault file means the vault is missing', () async {
      final repo = newRepo();
      await repo.create(_password);
      await vaultFile.delete();

      expect(await repo.exists(), isFalse);
      await expectLater(repo.unlock(_password), throwsA(isA<VaultMissingException>()));
    });

    test('malformed key metadata is reported as a corrupted vault', () async {
      final repo = newRepo();
      await repo.create(_password);
      for (final bad in ['not json', '{}', '{"salt": 1, "key": 2}', '[]', '']) {
        store.values[_keyData] = bad;
        await expectLater(
          repo.unlock(_password),
          throwsA(isA<CorruptedVaultException>()),
          reason: bad,
        );
      }
    });

    test('a tampered wrapped key is treated as a wrong password', () async {
      final repo = newRepo();
      await repo.create(_password);
      final json = jsonDecode(store.values[_keyData]!) as Map<String, dynamic>;
      final wrapped = base64Decode(json['key'] as String);
      final damaged = Uint8List.fromList(wrapped)..[wrapped.length - 5] ^= 1;
      store.values[_keyData] = jsonEncode({
        'salt': json['salt'],
        'key': base64Encode(damaged),
      });

      await expectLater(repo.unlock(_password), throwsA(isA<InvalidPasswordException>()));
    });

    test('a tampered vault file is rejected as corrupted', () async {
      final repo = newRepo();
      final open = await repo.create(_password);
      await repo.save(open.vault.add(_entry()), open.key);
      final bytes = Uint8List.fromList(await vaultFile.readAsBytes());
      bytes[bytes.length - 3] ^= 1;
      await vaultFile.writeAsBytes(bytes);

      await expectLater(repo.unlock(_password), throwsA(isA<CorruptedVaultException>()));
    });

    test('truncated or empty vault files are rejected as corrupted', () async {
      final repo = newRepo();
      final open = await repo.create(_password);
      await repo.save(open.vault.add(_entry()), open.key);
      final bytes = await vaultFile.readAsBytes();

      for (final content in [<int>[], bytes.sublist(0, bytes.length ~/ 2), bytes.sublist(1)]) {
        await vaultFile.writeAsBytes(content);
        await expectLater(
          repo.unlock(_password),
          throwsA(isA<CorruptedVaultException>()),
        );
      }
    });

    test('loading with the wrong raw key fails without touching the file', () async {
      final repo = newRepo();
      final open = await repo.create(_password);
      await repo.save(open.vault.add(_entry()), open.key);
      final before = await vaultFile.readAsBytes();
      final wrongKey = Uint8List.fromList(open.key)..[0] ^= 1;

      await expectLater(repo.load(wrongKey), throwsA(isA<CorruptedVaultException>()));
      expect(await vaultFile.readAsBytes(), equals(before));
    });
  });
}
