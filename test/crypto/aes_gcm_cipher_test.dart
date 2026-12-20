import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vaultkit/core/aes_gcm_cipher.dart';
import 'package:vaultkit/core/crypto_interfaces.dart';

void main() {
  final cipher = AesGcmCipher();
  final key = Uint8List.fromList(List.generate(32, (i) => i * 7 + 3));
  final otherKey = Uint8List.fromList(List.generate(32, (i) => i * 5 + 1));

  group('AesGcmCipher', () {
    test('round trips empty data and bytes of many sizes', () async {
      final inputs = <Uint8List>[
        Uint8List(0),
        Uint8List.fromList([0]),
        Uint8List.fromList('héllo ไทย 😀'.codeUnits),
        Uint8List.fromList(List.generate(4096, (i) => i & 0xff)),
      ];
      for (final plain in inputs) {
        final sealed = await cipher.encrypt(plain, key);
        expect(
          sealed.length,
          plain.length + AesGcmCipher.ivLength + AesGcmCipher.tagLength,
        );
        expect(await cipher.decrypt(sealed, key), equals(plain));
      }
    });

    test('uses a unique random IV for every encryption', () async {
      final plain = Uint8List.fromList('same message'.codeUnits);
      final first = await cipher.encrypt(plain, key);
      final second = await cipher.encrypt(plain, key);

      final firstIv = first.sublist(0, AesGcmCipher.ivLength);
      final secondIv = second.sublist(0, AesGcmCipher.ivLength);
      expect(firstIv, isNot(equals(secondIv)), reason: 'the IV must be random');
      expect(first, isNot(equals(second)));
      expect(
        first.sublist(AesGcmCipher.ivLength),
        isNot(equals(second.sublist(AesGcmCipher.ivLength))),
        reason: 'a different IV produces a different ciphertext and tag',
      );
    });

    test('a wrong key is rejected', () async {
      final sealed = await cipher.encrypt(Uint8List.fromList([1, 2, 3]), key);
      await expectLater(
        cipher.decrypt(sealed, otherKey),
        throwsA(isA<TamperedDataException>()),
      );
    });

    test('a flipped byte anywhere (IV, ciphertext, tag) is rejected', () async {
      final plain = Uint8List.fromList(List.generate(64, (i) => i));
      final sealed = await cipher.encrypt(plain, key);
      final positions = <int>[
        0,
        5,
        AesGcmCipher.ivLength - 1,
        AesGcmCipher.ivLength,
        30,
        sealed.length - AesGcmCipher.tagLength - 1,
        sealed.length - AesGcmCipher.tagLength,
        sealed.length - 1,
      ];
      for (final position in positions) {
        final tampered = Uint8List.fromList(sealed)..[position] ^= 0x01;
        await expectLater(
          cipher.decrypt(tampered, key),
          throwsA(isA<TamperedDataException>()),
          reason: 'flipped byte at offset $position',
        );
      }
    });

    test('truncated data is rejected', () async {
      final sealed = await cipher.encrypt(Uint8List.fromList([1, 2, 3]), key);
      for (final length in [0, 1, AesGcmCipher.ivLength, 27]) {
        await expectLater(
          cipher.decrypt(Uint8List.sublistView(sealed, 0, length), key),
          throwsA(isA<TamperedDataException>()),
          reason: 'truncated to $length bytes',
        );
      }
    });

    test('AAD is authenticated but not encrypted', () async {
      final plain = Uint8List.fromList('secret'.codeUnits);
      final aad = Uint8List.fromList('header'.codeUnits);
      final sealed = await cipher.seal(plain, key, aad: aad);

      final opened = await cipher.open(sealed, key, aad: Uint8List.fromList('header'.codeUnits));
      expect(opened, equals(plain));

      await expectLater(
        cipher.open(sealed, key, aad: Uint8List.fromList('headeR'.codeUnits)),
        throwsA(isA<TamperedDataException>()),
      );
      await expectLater(
        cipher.open(sealed, key),
        throwsA(isA<TamperedDataException>()),
        reason: 'opening without the AAD that was used to seal must fail',
      );
    });

    test('rejects keys that are not 32 bytes', () async {
      final shortKey = Uint8List(16);
      await expectLater(
        cipher.encrypt(Uint8List(4), shortKey),
        throwsArgumentError,
      );
      final sealed = await cipher.encrypt(Uint8List(4), key);
      await expectLater(cipher.decrypt(sealed, shortKey), throwsArgumentError);
    });
  });
}
