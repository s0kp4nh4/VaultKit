import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vaultkit/core/hash_util.dart';
import 'package:vaultkit/core/key_deriver.dart';

void main() {
  group('Pbkdf2KeyDeriver', () {
    test('defaults to 600,000 iterations and generates random 16-byte salts', () {
      expect(Pbkdf2KeyDeriver.defaultIterations, 600000);
      expect(Pbkdf2KeyDeriver().iterations, 600000);

      final first = Pbkdf2KeyDeriver.newSalt();
      final second = Pbkdf2KeyDeriver.newSalt();
      expect(first, hasLength(16));
      expect(second, hasLength(16));
      expect(first, isNot(equals(second)), reason: 'salts must be random');
    });

    test('rejects invalid iterations', () {
      expect(() => Pbkdf2KeyDeriver(iterations: 0), throwsArgumentError);
      expect(() => Pbkdf2KeyDeriver(iterations: -5), throwsArgumentError);
    });

    test('rejects an empty salt', () async {
      final deriver = Pbkdf2KeyDeriver(iterations: 1);
      await expectLater(deriver.deriveKey('password', Uint8List(0)), throwsArgumentError);
    });

    test('matches the published PBKDF2-HMAC-SHA256 test vectors', () async {
      final salt = Uint8List.fromList('salt'.codeUnits);

      final once = await Pbkdf2KeyDeriver(iterations: 1).deriveKey('password', salt);
      expect(
        HashUtil.toHex(once),
        '120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b',
      );

      final twice = await Pbkdf2KeyDeriver(iterations: 2).deriveKey('password', salt);
      expect(
        HashUtil.toHex(twice),
        'ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43',
      );
    });

    test('derives the same 32-byte key for the same password and salt', () async {
      final deriver = Pbkdf2KeyDeriver(iterations: 1000);
      final salt = Uint8List.fromList(List.generate(16, (i) => i));

      final first = await deriver.deriveKey('Correct-Horse-9!', salt);
      final second = await deriver.deriveKey('Correct-Horse-9!', salt);

      expect(first, hasLength(32));
      expect(second, equals(first));
    });

    test('a different salt gives a different key', () async {
      final deriver = Pbkdf2KeyDeriver(iterations: 1000);
      final salt = Uint8List.fromList(List.generate(16, (i) => i));
      final otherSalt = Uint8List.fromList(salt)..[0] ^= 1;

      final a = await deriver.deriveKey('Correct-Horse-9!', salt);
      final b = await deriver.deriveKey('Correct-Horse-9!', otherSalt);
      expect(b, isNot(equals(a)));
    });

    test('a different password gives a different key', () async {
      final deriver = Pbkdf2KeyDeriver(iterations: 1000);
      final salt = Uint8List.fromList(List.generate(16, (i) => i));

      final a = await deriver.deriveKey('Correct-Horse-9!', salt);
      final b = await deriver.deriveKey('Correct-Horse-9?', salt);
      expect(b, isNot(equals(a)));
    });

    test('returns a fresh buffer that the caller may wipe', () async {
      final deriver = Pbkdf2KeyDeriver(iterations: 200);
      final salt = Uint8List.fromList(List.generate(16, (i) => i));

      final first = await deriver.deriveKey('password', salt);
      final copy = Uint8List.fromList(first);
      first.fillRange(0, first.length, 0);
      final second = await deriver.deriveKey('password', salt);

      expect(second, equals(copy));
    });
  });
}
