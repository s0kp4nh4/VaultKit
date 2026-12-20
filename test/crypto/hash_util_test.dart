import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vaultkit/core/hash_util.dart';

void main() {
  group('HashUtil', () {
    test('matches published SHA-256 test vectors', () async {
      expect(
        await HashUtil.sha256Hex(const []),
        'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
      );
      expect(
        await HashUtil.sha256Hex('abc'.codeUnits),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
      expect(
        await HashUtil.sha256Hex(
          'abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq'.codeUnits,
        ),
        '248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1',
      );
    });

    test('toHex formats bytes as lowercase hex', () {
      expect(HashUtil.toHex([0x00, 0x0f, 0x10, 0xff]), '000f10ff');
      expect(HashUtil.toHex(const []), '');
    });

    test('rejects an invalid chunk size', () async {
      await expectLater(
        HashUtil.sha256([1, 2, 3], chunkSize: 0),
        throwsArgumentError,
      );
    });

    test('chunked hashing equals one-shot hashing for any chunk size', () async {
      final rng = Random(42);
      final data = Uint8List.fromList(
        List.generate(5000, (_) => rng.nextInt(256)),
      );
      final expected = await HashUtil.sha256Hex(data);

      for (final chunkSize in [1, 2, 13, 55, 56, 63, 64, 65, 1000, 4999, 5000, 5001]) {
        expect(
          await HashUtil.sha256Hex(data, chunkSize: chunkSize),
          expected,
          reason: 'chunk size $chunkSize',
        );
      }
    });

    test('the returned digest is 32 bytes', () async {
      final digest = await HashUtil.sha256('abc'.codeUnits);
      expect(digest, hasLength(32));
    });

    group('sha256OfFile', () {
      late Directory dir;

      setUp(() async {
        dir = await Directory.systemTemp.createTemp('vaultkit_hash_test');
      });

      tearDown(() async {
        if (await dir.exists()) {
          await dir.delete(recursive: true);
        }
      });

      test('hashes files of many sizes in chunks and matches the in-memory hash', () async {
        final rng = Random(7);
        for (final size in [0, 1, 55, 64, 4095, 4096, 100000, 200000]) {
          final data = Uint8List.fromList(
            List.generate(size, (_) => rng.nextInt(256)),
          );
          final file = File('${dir.path}${Platform.pathSeparator}f$size.bin');
          await file.writeAsBytes(data);
          final expected = await HashUtil.sha256Hex(data);

          for (final chunkSize in [1, 64, 4096, 65536]) {
            expect(
              await HashUtil.sha256HexOfFile(file, chunkSize: chunkSize),
              expected,
              reason: 'file size $size, chunk size $chunkSize',
            );
          }
        }
      });

      test('hashes a larger file with a 64 KiB buffer', () async {
        final data = Uint8List.fromList(
          List.generate(2 * 1024 * 1024, (i) => (i * 31 + (i >> 8)) & 0xff),
        );
        final file = File('${dir.path}${Platform.pathSeparator}large.bin');
        await file.writeAsBytes(data);

        expect(
          await HashUtil.sha256HexOfFile(file, chunkSize: 64 * 1024),
          await HashUtil.sha256Hex(data),
        );
      });

      test('rejects an invalid chunk size', () async {
        final file = File('${dir.path}${Platform.pathSeparator}empty.bin');
        await file.writeAsBytes(const []);
        await expectLater(
          HashUtil.sha256OfFile(file, chunkSize: 0),
          throwsArgumentError,
        );
      });
    });
  });
}
