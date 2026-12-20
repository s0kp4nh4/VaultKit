import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vaultkit/core/chunked_file_cipher.dart';
import 'package:vaultkit/core/crypto_interfaces.dart';
import 'package:vaultkit/core/envelope_cipher.dart';
import 'package:vaultkit/core/hash_util.dart';

const _password = 'Correct-Horse-9!';
const _wrongPassword = 'Wrong-Horse-9!!';
const _chunk = 4096;

/// magic(4) + version(1) + kind(1) + salt(16) + chunkSize(4) + fileId(16)
const _header = 42;
/// length(4) + IV(12) + wrapped key(32) + tag(16)
const _wrappedRecord = 4 + 12 + 32 + 16;
const _firstRecord = _header + _wrappedRecord;
const _fullRecord = 1 + 4 + 12 + _chunk + 16;
const _footerRecord = 1 + 4 + 12 + 32 + 16;

ChunkedFileCipher _newCipher({int chunkSize = _chunk}) => ChunkedFileCipher(
      chunkSize: chunkSize,
      envelope: EnvelopeCipher(iterations: 200),
    );

Matcher _throwsVaultCryptoError() => throwsA(
      anyOf(isA<TamperedDataException>(), isA<InvalidPasswordException>()),
    );

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('vaultkit_chunked_test');
  });

  tearDown(() async {
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  });

  File file(String name) => File('${dir.path}/$name');

  Future<bool> partExists(String name) => File('${dir.path}/$name.part').exists();

  group('round trips', () {
    test('files of every size around the chunk boundary', () async {
      final cipher = _newCipher();
      for (final size in [0, 1, _chunk - 1, _chunk, _chunk + 1, 5 * _chunk + 17]) {
        final data = Uint8List.fromList(
          List.generate(size, (i) => Random(size + i).nextInt(256)),
        );
        final source = file('src-$size');
        final encrypted = file('enc-$size.vkenc');
        final restored = file('out-$size');
        await source.writeAsBytes(data);

        final encryptResult = await cipher.encryptFile(source, encrypted, _password);
        final decryptResult = await cipher.decryptFile(encrypted, restored, _password);
        final expectedSha = await HashUtil.sha256Hex(data);

        expect(encryptResult.sha256, expectedSha, reason: 'size $size');
        expect(encryptResult.plainBytes, size);
        expect(decryptResult.sha256, expectedSha, reason: 'size $size');
        expect(decryptResult.plainBytes, size);
        expect(await restored.readAsBytes(), equals(data), reason: 'size $size');
        expect(await partExists('enc-$size.vkenc'), isFalse);
        expect(await partExists('out-$size'), isFalse);
      }
    });

    test('the header has the documented format', () async {
      final cipher = _newCipher();
      final data = Uint8List.fromList(List.generate(100, (i) => i));
      await file('plain').writeAsBytes(data);
      final encrypted = file('header.vkenc');
      await cipher.encryptFile(file('plain'), encrypted, _password);

      final bytes = await encrypted.readAsBytes();
      final view = ByteData.sublistView(bytes);
      expect(bytes.sublist(0, 4), equals('VKLK'.codeUnits));
      expect(bytes[4], 1, reason: 'version');
      expect(bytes[5], 0, reason: 'kind = file');
      expect(bytes.sublist(6, 22), isNot(everyElement(0)), reason: 'random salt');
      expect(view.getUint32(22, Endian.big), _chunk);
      expect(bytes.sublist(26, 42), isNot(everyElement(0)), reason: 'random file id');
      expect(view.getUint32(42, Endian.big), 12 + 32 + 16, reason: 'wrapped key length');
    });

    test('the ciphertext does not contain the plaintext', () async {
      final cipher = _newCipher();
      final marker = 'TOP-SECRET-MARKER ' * 500;
      await file('marker').writeAsString(marker);
      final encrypted = file('marker.vkenc');
      await cipher.encryptFile(file('marker'), encrypted, _password);

      final raw = String.fromCharCodes(await encrypted.readAsBytes());
      expect(raw.contains('TOP-SECRET-MARKER'), isFalse);
    });

    test('the same file encrypts differently every time', () async {
      final cipher = _newCipher();
      final data = Uint8List.fromList(List.generate(1000, (i) => i & 0xff));
      await file('same').writeAsBytes(data);
      final first = file('first.vkenc');
      final second = file('second.vkenc');
      await cipher.encryptFile(file('same'), first, _password);
      await cipher.encryptFile(file('same'), second, _password);

      expect(await first.readAsBytes(), isNot(equals(await second.readAsBytes())));
    });

    test('reports progress up to the total size', () async {
      final cipher = _newCipher();
      final data = Uint8List.fromList(List.generate(3 * _chunk, (i) => i & 0xff));
      await file('progress').writeAsBytes(data);
      final encrypted = file('progress.vkenc');
      final restored = file('progress.out');

      final encryptCalls = <List<int>>[];
      final decryptCalls = <List<int>>[];
      await cipher.encryptFile(
        file('progress'),
        encrypted,
        _password,
        onProgress: (done, total) => encryptCalls.add([done, total]),
      );
      await cipher.decryptFile(
        encrypted,
        restored,
        _password,
        onProgress: (done, total) => decryptCalls.add([done, total]),
      );

      for (final (calls, total) in [
        (encryptCalls, data.length),
        (decryptCalls, await encrypted.length()),
      ]) {
        expect(calls, isNotEmpty);
        expect(calls.last, [total, total]);
        for (var i = 1; i < calls.length; i++) {
          expect(calls[i][0], greaterThanOrEqualTo(calls[i - 1][0]));
          expect(calls[i][1], total);
        }
      }
    });

    test('creates missing parent folders for the output', () async {
      final cipher = _newCipher();
      await file('parent-src').writeAsBytes([1, 2, 3]);
      final encrypted = File('${dir.path}/a/b/c/out.vkenc');
      await cipher.encryptFile(file('parent-src'), encrypted, _password);
      expect(await encrypted.exists(), isTrue);
    });

    test('rejects a missing input and the same input/output file', () async {
      final cipher = _newCipher();
      await expectLater(
        cipher.encryptFile(file('missing'), file('out.vkenc'), _password),
        throwsA(isA<FileSystemException>()),
      );
      await expectLater(
        cipher.decryptFile(file('missing'), file('out'), _password),
        throwsA(isA<FileSystemException>()),
      );
      final source = file('same-file');
      await source.writeAsBytes([1, 2, 3]);
      await expectLater(
        cipher.encryptFile(source, source, _password),
        throwsArgumentError,
      );
      await expectLater(
        cipher.decryptFile(source, source, _password),
        throwsArgumentError,
      );
    });

    test('rejects an invalid chunk size', () {
      expect(() => _newCipher(chunkSize: 0), throwsArgumentError);
      expect(
        () => ChunkedFileCipher(chunkSize: ChunkedFileCipher.maxChunkSize + 1),
        throwsArgumentError,
      );
    });
  });

  group('attack tests', () {
    late ChunkedFileCipher cipher;
    late Uint8List data;
    late Uint8List encryptedBytes;
    late File good;

    setUp(() async {
      cipher = _newCipher();
      // 4 full chunks + a shorter last chunk (5 data chunks total).
      data = Uint8List.fromList(List.generate(4 * _chunk + 3616, (i) => (i * 7 + 3) & 0xff));
      final source = file('attack-src');
      await source.writeAsBytes(data);
      good = file('attack.vkenc');
      await cipher.encryptFile(source, good, _password);
      encryptedBytes = await good.readAsBytes();
    });

    Future<void> expectTampered(File input, {String? label, File? existingOutput}) async {
      final outName = 'out-${label ?? input.uri.pathSegments.last}';
      final out = file(outName);
      final before = existingOutput == null ? null : await existingOutput.readAsBytes();
      await expectLater(
        cipher.decryptFile(input, out, _password),
        _throwsVaultCryptoError(),
        reason: label,
      );
      expect(await out.exists(), isFalse, reason: '$label: no output');
      expect(await partExists(outName), isFalse, reason: '$label: no .part');
      if (existingOutput != null) {
        expect(await existingOutput.readAsBytes(), equals(before),
            reason: '$label: existing output untouched');
      }
    }

    test('the layout assumptions used below still hold', () {
      final tail = 1 + 4 + 3616 + 12 + 16;
      expect(
        encryptedBytes.length,
        _header + _wrappedRecord + 4 * _fullRecord + tail + _footerRecord,
      );
      expect(data.length, 4 * _chunk + 3616);
    });

    test('wrong password is rejected and leaves no output', () async {
      final out = file('o1');
      await expectLater(
        cipher.decryptFile(good, out, _wrongPassword),
        throwsA(isA<InvalidPasswordException>()),
      );
      expect(await out.exists(), isFalse);
      expect(await partExists('o1'), isFalse);
    });

    test('a flipped byte inside a chunk is detected', () async {
      await _expectAttack(
        dir,
        cipher,
        encryptedBytes,
        'flipped-chunk',
        (b) => b[_firstRecord + _fullRecord + 100] ^= 1,
      );
    });

    test('swapped chunks are detected', () async {
      await _expectAttack(dir, cipher, encryptedBytes, 'swapped', (b) {
        final one = b.sublist(_firstRecord, _firstRecord + _fullRecord);
        final two = b.sublist(_firstRecord + _fullRecord, _firstRecord + 2 * _fullRecord);
        b.setRange(_firstRecord, _firstRecord + _fullRecord, two);
        b.setRange(_firstRecord + _fullRecord, _firstRecord + 2 * _fullRecord, one);
      });
    });

    test('clearing the last-chunk flag is detected', () async {
      await _expectAttack(
        dir,
        cipher,
        encryptedBytes,
        'last-flag',
        (b) => b[_firstRecord + 4 * _fullRecord] = 0,
      );
    });

    test('taking a chunk from another file is detected', () async {
      final otherSource = file('other-src');
      await otherSource.writeAsBytes(Uint8List.fromList(List.generate(4 * _chunk + 3616, (i) => (i * 7 + 3) & 0xff)));
      final other = file('other.vkenc');
      await cipher.encryptFile(otherSource, other, _password);
      final otherBytes = await other.readAsBytes();

      await _expectAttack(dir, cipher, encryptedBytes, 'moved-chunk', (b) {
        b.setRange(
          _firstRecord + _fullRecord,
          _firstRecord + 2 * _fullRecord,
          otherBytes.sublist(_firstRecord + _fullRecord, _firstRecord + 2 * _fullRecord),
        );
      });
    });

    test('a flipped byte in the integrity footer is detected', () async {
      await _expectAttack(
        dir,
        cipher,
        encryptedBytes,
        'footer',
        (b) => b[b.length - 10] ^= 1,
      );
    });

    test('a flipped byte in the header is detected', () async {
      await _expectAttack(dir, cipher, encryptedBytes, 'chunk-size-header', (b) => b[23] ^= 1);
      await _expectAttack(dir, cipher, encryptedBytes, 'salt', (b) => b[8] ^= 1);
      await _expectAttack(
        dir,
        cipher,
        encryptedBytes,
        'wrapped-key',
        (b) => b[_header + 4 + 20] ^= 1,
      );
    });

    test('a bad magic or version is detected', () async {
      await _expectAttack(dir, cipher, encryptedBytes, 'magic', (b) => b[0] = 0x58, exact: true);
      await _expectAttack(dir, cipher, encryptedBytes, 'version', (b) => b[4] = 9, exact: true);
      await _expectAttack(dir, cipher, encryptedBytes, 'kind', (b) => b[5] = 7, exact: true);
    });

    test('reordering records is detected', () async {
      await _expectAttack(dir, cipher, encryptedBytes, 'reordered', (b) {
        final first = b.sublist(_firstRecord, _firstRecord + _fullRecord);
        final second = b.sublist(_firstRecord + _fullRecord, _firstRecord + 2 * _fullRecord);
        final third = b.sublist(_firstRecord + 2 * _fullRecord, _firstRecord + 3 * _fullRecord);
        b.setRange(_firstRecord, _firstRecord + _fullRecord, second);
        b.setRange(_firstRecord + _fullRecord, _firstRecord + 2 * _fullRecord, third);
        b.setRange(_firstRecord + 2 * _fullRecord, _firstRecord + 3 * _fullRecord, first);
      });
    });

    test('extra data appended at the end is detected', () async {
      final longer = Uint8List.fromList([...encryptedBytes, 0]);
      final extra = file('extra.vkenc');
      await extra.writeAsBytes(longer);
      await expectTampered(extra, label: 'extra');
    });

    test('every truncation point is detected and leaves nothing behind', () async {
      final cuts = <int>[
        0,
        1,
        10,
        _header - 1,
        _header,
        _header + 1,
        _header + _wrappedRecord - 1,
        _header + _wrappedRecord,
        _firstRecord + _fullRecord,
        _firstRecord + 2 * _fullRecord + 3,
        encryptedBytes.length - _footerRecord - 3649,
        encryptedBytes.length - _footerRecord,
        encryptedBytes.length - 1,
      ];
      for (final cut in cuts) {
        final truncated = file('cut-$cut.vkenc');
        await truncated.writeAsBytes(encryptedBytes.sublist(0, cut));
        final outName = 'out-cut-$cut';
        await expectLater(
          cipher.decryptFile(truncated, file(outName), _password),
          _throwsVaultCryptoError(),
          reason: 'truncated to $cut bytes',
        );
        expect(await file(outName).exists(), isFalse, reason: 'cut $cut left output');
        expect(await partExists(outName), isFalse, reason: 'cut $cut left .part');
      }
    });

    test('a failed decryption leaves an existing output file untouched', () async {
      final existing = file('existing-out');
      await existing.writeAsString('keep me');
      final tampered = file('tampered-existing.vkenc');
      final bytes = Uint8List.fromList(encryptedBytes);
      bytes[bytes.length - 10] ^= 1;
      await tampered.writeAsBytes(bytes);

      await expectLater(
        cipher.decryptFile(tampered, existing, _password),
        _throwsVaultCryptoError(),
      );
      expect(await existing.readAsString(), 'keep me');
      expect(await partExists('existing-out'), isFalse);
    });

    test('the original still decrypts after all of those attacks', () async {
      final restored = file('attack-restored');
      final result = await cipher.decryptFile(good, restored, _password);
      expect(await restored.readAsBytes(), equals(data));
      expect(result.sha256, await HashUtil.sha256Hex(data));
    });
  });

  group('large file', () {
    test('encrypts and decrypts a 4 MiB file in 64 KiB chunks', () async {
      const size = 4 * 1024 * 1024;
      const bigChunk = 64 * 1024;
      final cipher = _newCipher(chunkSize: bigChunk);
      final source = file('large.bin');
      final encrypted = file('large.vkenc');
      final restored = file('large-restored.bin');

      final raf = await source.open(mode: FileMode.writeOnly);
      try {
        final block = Uint8List(bigChunk);
        for (var i = 0; i < block.length; i++) {
          block[i] = (i * 31 + (i >> 8)) & 0xff;
        }
        for (var written = 0; written < size; written += block.length) {
          await raf.writeFrom(block);
        }
      } finally {
        await raf.close();
      }

      final expectedSha = await HashUtil.sha256HexOfFile(source, chunkSize: bigChunk);
      final encryptResult = await cipher.encryptFile(source, encrypted, _password);
      expect(encryptResult.sha256, expectedSha);
      expect(encryptResult.plainBytes, size);
      expect(await encrypted.length(), greaterThan(size));

      final decryptResult = await cipher.decryptFile(encrypted, restored, _password);
      expect(decryptResult.sha256, expectedSha);
      expect(decryptResult.plainBytes, size);
      expect(await restored.length(), size);
      expect(
        await HashUtil.sha256HexOfFile(restored, chunkSize: bigChunk),
        expectedSha,
      );
    });
  });
}

Future<void> _expectAttack(
  Directory dir,
  ChunkedFileCipher cipher,
  Uint8List original,
  String label,
  void Function(Uint8List bytes) mutate, {
  bool exact = false,
}) async {
  final input = File('${dir.path}/$label.vkenc');
  final bytes = Uint8List.fromList(original);
  mutate(bytes);
  await input.writeAsBytes(bytes);
  final out = File('${dir.path}/out-$label');
  final matcher = exact
      ? throwsA(isA<TamperedDataException>())
      : throwsA(anyOf(isA<TamperedDataException>(), isA<InvalidPasswordException>()));
  await expectLater(
    cipher.decryptFile(input, out, _password),
    matcher,
    reason: label,
  );
  expect(await out.exists(), isFalse, reason: '$label: no output');
  expect(await File('${out.path}.part').exists(), isFalse,
      reason: '$label: no .part');
}
