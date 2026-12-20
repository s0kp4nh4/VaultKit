import 'dart:async';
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
import 'package:vaultkit/state/biometric_service.dart';
import 'package:vaultkit/state/vault_controller.dart';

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

class FakeBiometrics implements BiometricService {
  bool available = true;
  bool result = true;
  final reasons = <String>[];
  int availabilityChecks = 0;
  Completer<bool>? pending;

  @override
  Future<bool> isAvailable() async {
    availabilityChecks++;
    return available;
  }

  @override
  Future<bool> authenticate(String reason) async {
    reasons.add(reason);
    final p = pending;
    return p == null ? result : await p.future;
  }
}

class SlowSaveRepository extends VaultRepository {
  SlowSaveRepository({
    required super.file,
    required super.cipher,
    required super.deriver,
    required super.store,
  });

  Completer<void>? gate;

  @override
  Future<void> save(Vault vault, Uint8List key) async {
    final g = gate;
    if (g != null) {
      gate = null;
      await g.future;
    }
    await super.save(vault, key);
  }
}

class FlakySaveRepository extends VaultRepository {
  FlakySaveRepository({
    required super.file,
    required super.cipher,
    required super.deriver,
    required super.store,
  });

  bool failNextSave = false;

  @override
  Future<void> save(Vault vault, Uint8List key) async {
    if (failNextSave) {
      failNextSave = false;
      throw const FileSystemException('disk full');
    }
    await super.save(vault, key);
  }
}

const _password = 'master-password-1';
const _bioKey = 'biometric_vault_key';

void main() {
  late Directory dir;
  late File vaultFile;
  late MemoryStore store;
  late FakeBiometrics biometrics;
  final controllers = <VaultController>[];

  VaultRepository repo({MemoryStore? memory}) => VaultRepository(
        file: vaultFile,
        cipher: AesGcmCipher(),
        deriver: Pbkdf2KeyDeriver(iterations: 200),
        store: memory ?? store,
      );

  VaultController newController({VaultRepository? repository, MemoryStore? memory}) {
    final c = VaultController(repository ?? repo(), memory ?? store, biometrics);
    controllers.add(c);
    return c;
  }

  Future<VaultController> unlockedController() async {
    final c = newController();
    await c.init();
    await c.createVault(_password);
    return c;
  }

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('vaultkit_controller_test');
    vaultFile = File('${dir.path}/vault.vkv');
    store = MemoryStore();
    biometrics = FakeBiometrics();
    controllers.clear();
  });

  tearDown(() async {
    for (final c in controllers) {
      try {
        c.dispose();
      } catch (_) {}
    }
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  });

  int Function() countNotifications(VaultController c) {
    var count = 0;
    c.addListener(() => count++);
    return () => count;
  }

  group('lifecycle', () {
    test('init reports noVault when nothing is stored', () async {
      final c = newController();
      expect(c.status, VaultStatus.loading);
      final notifications = <int>[];
      c.addListener(() => notifications.add(1));

      await c.init();

      expect(c.status, VaultStatus.noVault);
      expect(c.biometricEnabled, isFalse);
      expect(notifications, hasLength(1));
    });

    test('init reports locked when a vault exists', () async {
      await unlockedController();
      final c = newController();
      await c.init();
      expect(c.status, VaultStatus.locked);
      expect(c.biometricEnabled, isFalse);
    });

    test('init detects an enabled biometric key only when a vault exists', () async {
      store.values[_bioKey] = base64Encode(List.filled(32, 1));
      final orphan = newController();
      await orphan.init();
      expect(orphan.status, VaultStatus.noVault);
      expect(orphan.biometricEnabled, isFalse);

      await unlockedController();
      store.values[_bioKey] = base64Encode(List.filled(32, 1));
      final c = newController();
      await c.init();
      expect(c.status, VaultStatus.locked);
      expect(c.biometricEnabled, isTrue);
    });

    test('createVault unlocks an empty vault and persists it', () async {
      final c = newController();
      await c.init();
      var notified = false;
      c.addListener(() => notified = true);

      await c.createVault(_password);

      expect(c.status, VaultStatus.unlocked);
      expect(c.totalCount, 0);
      expect(c.entries, isEmpty);
      expect(c.biometricEnabled, isFalse);
      expect(notified, isTrue);
      expect(await vaultFile.exists(), isTrue);
      expect(store.values.keys, contains('vault_key_data'));
    });

    test('createVault rejects short and empty passwords without side effects', () async {
      final c = newController();
      await c.init();
      for (final bad in ['', '1234567']) {
        await expectLater(c.createVault(bad), throwsArgumentError);
        expect(c.status, VaultStatus.noVault);
      }
      expect(c.biometricEnabled, isFalse);
      await expectLater(c.unlock(_password), throwsA(isA<VaultMissingException>()));
    });

    test('createVault removes a stale biometric key', () async {
      store.values[_bioKey] = base64Encode(List.filled(32, 1));
      final c = newController();
      await c.init();
      await c.createVault(_password);
      expect(store.values.containsKey(_bioKey), isFalse);
      expect(c.biometricEnabled, isFalse);
    });

    test('createVault refuses to overwrite an existing vault', () async {
      final c = await unlockedController();
      c.lock();
      await expectLater(c.createVault(_password), throwsStateError);
      expect(c.status, VaultStatus.locked);
    });

    test('unlock rejects a wrong password and stays locked', () async {
      final first = await unlockedController();
      await first.addEntry(name: 'Mail', username: 'me@x.io', password: 'pw');
      first.lock();

      final c = newController();
      await c.init();
      final notifications = countNotifications(c);
      await expectLater(c.unlock('not-the-password'), throwsA(isA<InvalidPasswordException>()));
      expect(c.status, VaultStatus.locked);
      expect(c.entries, isEmpty);
      expect(notifications(), 0);
    });

    test('unlock loads the stored entries', () async {
      final first = await unlockedController();
      await first.addEntry(name: 'Mail', username: 'me@x.io', password: 'pw');
      first.lock();

      final c = newController();
      await c.init();
      await c.unlock(_password);

      expect(c.status, VaultStatus.unlocked);
      expect(c.entries.single.name, 'Mail');
    });

    test('lock clears memory, search and filter, and is idempotent', () async {
      final c = await unlockedController();
      await c.addEntry(name: 'Mail', username: 'me@x.io', password: 'pw');
      await c.addEntry(name: 'Bank', username: 'me', password: 'pw2');
      c.search('mail');
      c.filterFavorites(true);
      expect(c.entries, isEmpty);

      c.lock();
      expect(c.status, VaultStatus.locked);
      expect(c.entries, isEmpty);
      expect(c.totalCount, 0);

      final notifications = countNotifications(c);
      c.lock();
      expect(notifications(), 0);

      await c.unlock(_password);
      expect(c.entries, hasLength(2), reason: 'query and filter were reset');
      expect(c.favoritesOnly, isFalse);
    });

    test('dispose wipes the key so pending work cannot use it', () async {
      final slowRepo = SlowSaveRepository(
        file: vaultFile,
        cipher: AesGcmCipher(),
        deriver: Pbkdf2KeyDeriver(iterations: 200),
        store: store,
      );
      final c = newController(repository: slowRepo);
      await c.init();
      await c.createVault(_password);
      await c.addEntry(name: 'A', username: 'u', password: 'p');

      final gate = Completer<void>();
      slowRepo.gate = gate;
      final pending = c.addEntry(name: 'B', username: 'u', password: 'p');
      await Future<void>.delayed(Duration.zero);
      c.dispose();
      gate.complete();

      await pending;

      expect(c.entries.map((e) => e.name), ['A'],
          reason: 'no updates after dispose');
    });
  });

  group('entry CRUD', () {
    test('addEntry stores every field and generates unique ids', () async {
      final c = await unlockedController();
      await c.addEntry(
        name: 'GitHub',
        username: 'octocat',
        password: 'hunter2',
        website: 'https://github.com',
        notes: 'work',
      );
      await c.addEntry(name: 'Bank', username: 'me', password: 'pw');

      expect(c.totalCount, 2);
      final first = c.entries.firstWhere((e) => e.name == 'GitHub');
      expect(first.username, 'octocat');
      expect(first.password, 'hunter2');
      expect(first.website, 'https://github.com');
      expect(first.notes, 'work');
      expect(first.isFavorite, isFalse);
      expect(first.createdAt, first.updatedAt);
      expect(c.entries.map((e) => e.id).toSet(), hasLength(2));
    });

    test('addEntry notifies listeners', () async {
      final c = await unlockedController();
      final notifications = countNotifications(c);
      await c.addEntry(name: 'A', username: 'u', password: 'p');
      expect(notifications(), 1);
    });

    test('changes survive a lock/unlock cycle in a new controller', () async {
      final c = await unlockedController();
      await c.addEntry(name: 'Mail', username: 'me', password: 'pw');
      final added = c.entries.single;
      await c.updateEntry(added.copyWith(name: 'Mail 2', isFavorite: true));
      await c.addEntry(name: 'Temp', username: 'x', password: 'y');
      final temp = c.entries.firstWhere((e) => e.name == 'Temp');
      await c.deleteEntry(temp.id);
      c.lock();

      final reopened = newController();
      await reopened.init();
      await reopened.unlock(_password);
      expect(reopened.entries, hasLength(1));
      final restored = reopened.entries.single;
      expect(restored.id, added.id);
      expect(restored.name, 'Mail 2');
      expect(restored.isFavorite, isTrue);
    });

    test('updateEntry bumps updatedAt and keeps createdAt', () async {
      final c = await unlockedController();
      await c.addEntry(name: 'Mail', username: 'me', password: 'pw');
      final original = c.entries.single;
      await Future<void>.delayed(const Duration(milliseconds: 5));

      await c.updateEntry(original.copyWith(password: 'new-pw'));

      final updated = c.entries.single;
      expect(updated.id, original.id);
      expect(updated.password, 'new-pw');
      expect(updated.createdAt, original.createdAt);
      expect(updated.updatedAt.isAfter(original.updatedAt), isTrue);
    });

    test('updateEntry rejects an unknown id without changing state', () async {
      final c = await unlockedController();
      await c.addEntry(name: 'Mail', username: 'me', password: 'pw');
      final ghost = Entry(
        id: 'missing',
        name: 'Ghost',
        username: 'x',
        password: 'y',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      final notifications = countNotifications(c);
      await expectLater(c.updateEntry(ghost), throwsArgumentError);
      expect(c.totalCount, 1);
      expect(c.entries.single.name, 'Mail');
      expect(notifications(), 0);
    });

    test('deleteEntry removes the entry and ignores unknown ids', () async {
      final c = await unlockedController();
      await c.addEntry(name: 'Mail', username: 'me', password: 'pw');
      final entry = c.entries.single;
      final notifications = countNotifications(c);

      await c.deleteEntry(entry.id);
      expect(c.entries, isEmpty);
      expect(notifications(), 1);

      await c.deleteEntry('missing');
      expect(c.totalCount, 0);
    });

    test('mutations are rejected while locked', () async {
      final c = await unlockedController();
      await c.addEntry(name: 'Mail', username: 'me', password: 'pw');
      final entry = c.entries.single;
      c.lock();

      await expectLater(
        c.addEntry(name: 'X', username: 'u', password: 'p'),
        throwsStateError,
      );
      await expectLater(c.updateEntry(entry), throwsStateError);
      await expectLater(c.deleteEntry(entry.id), throwsStateError);
    });

    test('concurrent changes are serialised and all persisted', () async {
      final c = await unlockedController();
      await Future.wait([
        for (var i = 0; i < 6; i++)
          c.addEntry(name: 'E$i', username: 'u$i', password: 'p$i'),
      ]);
      expect(c.totalCount, 6);

      c.lock();
      final reopened = newController();
      await reopened.init();
      await reopened.unlock(_password);
      expect(reopened.entries, hasLength(6));
      expect(reopened.entries.map((e) => e.name).toSet(),
          {'E0', 'E1', 'E2', 'E3', 'E4', 'E5'});
    });

    test('a failed save does not change memory and the queue recovers', () async {
      final flaky = FlakySaveRepository(
        file: vaultFile,
        cipher: AesGcmCipher(),
        deriver: Pbkdf2KeyDeriver(iterations: 200),
        store: store,
      );
      final c = newController(repository: flaky);
      await c.init();
      await c.createVault(_password);
      await c.addEntry(name: 'Kept', username: 'u', password: 'p');

      flaky.failNextSave = true;
      await expectLater(
        c.addEntry(name: 'Lost', username: 'u', password: 'p'),
        throwsA(isA<FileSystemException>()),
      );
      expect(c.entries.map((e) => e.name), ['Kept']);

      await c.addEntry(name: 'Next', username: 'u', password: 'p');
      expect(c.entries.map((e) => e.name).toSet(), {'Kept', 'Next'});

      c.lock();
      final reopened = newController();
      await reopened.init();
      await reopened.unlock(_password);
      expect(reopened.entries.map((e) => e.name).toSet(), {'Kept', 'Next'});
    });

    test('a change finishing after lock updates disk but not memory', () async {
      final slowRepo = SlowSaveRepository(
        file: vaultFile,
        cipher: AesGcmCipher(),
        deriver: Pbkdf2KeyDeriver(iterations: 200),
        store: store,
      );
      final c = newController(repository: slowRepo);
      await c.init();
      await c.createVault(_password);

      final gate = Completer<void>();
      slowRepo.gate = gate;
      final pending = c.addEntry(name: 'Late', username: 'u', password: 'p');
      await Future<void>.delayed(Duration.zero);
      c.lock();
      gate.complete();
      await pending;

      expect(c.status, VaultStatus.locked);
      expect(c.entries, isEmpty);

      await c.unlock(_password);
      expect(c.entries.single.name, 'Late');
    });
  });

  group('search and filter', () {
    late VaultController c;

    setUp(() async {
      c = await unlockedController();
      await c.addEntry(name: 'GitHub', username: 'octocat', password: 'p1',
          website: 'https://github.com');
      await c.addEntry(name: 'Bank', username: 'me@mail.com', password: 'p2',
          website: 'https://bank.example');
      await c.addEntry(name: 'Email', username: 'me@mail.com', password: 'p3');
      final bank = c.entries.firstWhere((e) => e.name == 'Bank');
      await c.updateEntry(bank.copyWith(isFavorite: true));
    });

    test('empty query returns everything', () {
      expect(c.entries, hasLength(3));
      expect(c.totalCount, 3);
    });

    test('matches name, username and website case-insensitively', () {
      c.search('github');
      expect(c.entries.map((e) => e.name), ['GitHub']);

      c.search('OCTOCAT');
      expect(c.entries.map((e) => e.name), ['GitHub']);

      c.search('BANK.EXAMPLE');
      expect(c.entries.map((e) => e.name), ['Bank']);
    });

    test('search is trimmed and matches partial terms across entries', () {
      c.search('  mail  ');
      expect(c.entries.map((e) => e.name).toSet(), {'Bank', 'Email'});
      expect(c.totalCount, 3, reason: 'filtering never hides the real count');
    });

    test('a query with no match returns an empty list', () {
      c.search('nothing-like-this');
      expect(c.entries, isEmpty);
      c.search('');
      expect(c.entries, hasLength(3));
    });

    test('favorites filter hides non-favorite entries', () {
      c.filterFavorites(true);
      expect(c.favoritesOnly, isTrue);
      expect(c.entries.map((e) => e.name), ['Bank']);

      c.filterFavorites(false);
      expect(c.favoritesOnly, isFalse);
      expect(c.entries, hasLength(3));
    });

    test('query and favorites filter combine', () {
      c.search('mail');
      c.filterFavorites(true);
      expect(c.entries.map((e) => e.name), ['Bank']);

      c.search('github');
      expect(c.entries, isEmpty);
    });

    test('unfavoriting an entry updates the filtered list', () async {
      c.filterFavorites(true);
      final bank = c.entries.single;
      await c.updateEntry(bank.copyWith(isFavorite: false));
      expect(c.entries, isEmpty);
      c.filterFavorites(false);
      expect(c.entries, hasLength(3));
    });

    test('search and filter notify listeners', () {
      var notifications = 0;
      c.addListener(() => notifications++);
      c.search('git');
      c.filterFavorites(true);
      expect(notifications, 2);
      expect(c.favoritesOnly, isTrue);
    });

    test('deleting a matching entry updates the results', () async {
      c.search('git');
      expect(c.entries, hasLength(1));
      await c.deleteEntry(c.entries.single.id);
      expect(c.entries, isEmpty);
      expect(c.totalCount, 2);
    });

    test('touch notifies without changing state', () async {
      var notifications = 0;
      c.addListener(() => notifications++);
      final before = c.entries.map((e) => e.name).toList();
      c.touch();
      expect(notifications, 1);
      expect(c.entries.map((e) => e.name).toList(), before);
      expect(c.status, VaultStatus.unlocked);
    });
  });

  group('biometrics', () {
    test('cannot be enabled while locked or unavailable', () async {
      final locked = await unlockedController();
      locked.lock();
      expect(await locked.setBiometric(true), isFalse);
      expect(biometrics.reasons, isEmpty);
      expect(store.values.containsKey(_bioKey), isFalse);

      await vaultFile.delete();
      await store.delete('vault_key_data');
      final c = await unlockedController();
      biometrics.available = false;
      expect(await c.setBiometric(true), isFalse);
      expect(biometrics.reasons, isEmpty);
      expect(c.biometricEnabled, isFalse);
    });

    test('a cancelled prompt does not enable biometrics', () async {
      final c = await unlockedController();
      biometrics.result = false;
      expect(await c.setBiometric(true), isFalse);
      expect(c.biometricEnabled, isFalse);
      expect(store.values.containsKey(_bioKey), isFalse);
      expect(biometrics.reasons, isNotEmpty);
    });

    test('enabling stores the vault key and sets the authenticating flag', () async {
      final c = await unlockedController();
      await c.addEntry(name: 'Mail', username: 'me', password: 'pw');
      bool? authenticatingDuringPrompt;
      late final VaultController special;
      final bio = _CallbackBiometrics(
          onAuthenticate: () => authenticatingDuringPrompt = special.authenticating);
      special = VaultController(repo(), store, bio);
      controllers.add(special);
      await special.init();
      await special.unlock(_password);

      expect(await special.setBiometric(true), isTrue);
      expect(authenticatingDuringPrompt, isTrue);
      expect(special.authenticating, isFalse);
      expect(special.biometricEnabled, isTrue);
      expect(base64Decode(store.values[_bioKey]!), hasLength(32));
      expect(bio.reasons.single, isNotEmpty);
    });

    test('unlockWithBiometrics unlocks the vault when the prompt succeeds', () async {
      final first = await unlockedController();
      await first.addEntry(name: 'Mail', username: 'me', password: 'pw');
      expect(await first.setBiometric(true), isTrue);
      first.lock();
      expect(first.status, VaultStatus.locked);

      final c = newController();
      await c.init();
      expect(c.biometricEnabled, isTrue);

      expect(await c.unlockWithBiometrics(), isTrue);
      expect(c.status, VaultStatus.unlocked);
      expect(c.entries.single.name, 'Mail');
    });

    test('unlockWithBiometrics falls back to password when cancelled', () async {
      final first = await unlockedController();
      expect(await first.setBiometric(true), isTrue);
      first.lock();

      biometrics.result = false;
      final c = newController();
      await c.init();
      expect(await c.unlockWithBiometrics(), isFalse);
      expect(c.status, VaultStatus.locked);

      await c.unlock(_password);
      expect(c.status, VaultStatus.unlocked);
    });

    test('unlockWithBiometrics does nothing when disabled or the key is gone', () async {
      final c = newController();
      await c.init();
      await c.createVault(_password);
      c.lock();
      expect(await c.unlockWithBiometrics(), isFalse);

      expect(await c.setBiometric(true), isFalse, reason: 'still locked');
      await c.unlock(_password);
      expect(await c.setBiometric(true), isTrue);
      c.lock();
      await store.delete(_bioKey);

      final calls = biometrics.reasons.length;
      expect(await c.unlockWithBiometrics(), isFalse);
      expect(biometrics.reasons.length, calls + 1);
      expect(c.status, VaultStatus.locked);
    });

    test('disabling biometrics removes the stored key', () async {
      final c = await unlockedController();
      expect(await c.setBiometric(true), isTrue);
      expect(await c.setBiometric(false), isTrue);
      expect(c.biometricEnabled, isFalse);
      expect(store.values.containsKey(_bioKey), isFalse);

      c.lock();
      final fresh = newController();
      await fresh.init();
      expect(fresh.biometricEnabled, isFalse);
    });

    test('a new vault clears the previous biometric enrollment', () async {
      final first = await unlockedController();
      expect(await first.setBiometric(true), isTrue);
      first.lock();
      await store.delete('vault_key_data');
      await vaultFile.delete();

      final c = newController();
      await c.init();
      expect(c.status, VaultStatus.noVault);
      expect(c.biometricEnabled, isFalse);

      await c.createVault(_password);
      expect(store.values.containsKey(_bioKey), isFalse);
    });
  });
}

class _CallbackBiometrics implements BiometricService {
  _CallbackBiometrics({required this.onAuthenticate});
  final void Function() onAuthenticate;
  final reasons = <String>[];

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<bool> authenticate(String reason) async {
    reasons.add(reason);
    onAuthenticate();
    return true;
  }
}
