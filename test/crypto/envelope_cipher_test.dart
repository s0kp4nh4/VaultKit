import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vaultkit/core/crypto_interfaces.dart';
import 'package:vaultkit/core/envelope_cipher.dart';

void main() {
  const password = 'Correct-Horse-9!';
  final envelope = EnvelopeCipher(iterations: 500);

  group('EnvelopeCipher', () {
    test('wraps a random data key and unwraps it with the same password', () async {
      final dataKey = EnvelopeCipher.newDataKey();
      final wrapped = await envelope.wrap(dataKey, password);

      expect(wrapped.salt, hasLength(16));
      expect(wrapped.wrapped, hasLength(12 + 32 + 16));

      final unwrapped = await envelope.unwrap(password, wrapped);
      expect(unwrapped, equals(dataKey));
      expect(unwrapped, hasLength(32));
    });

    test('generates a fresh salt, data key and wrapped key every time', () async {
      final first = await envelope.wrap(EnvelopeCipher.newDataKey(), password);
      final second = await envelope.wrap(EnvelopeCipher.newDataKey(), password);

      expect(first.salt, isNot(equals(second.salt)));
      expect(first.wrapped, isNot(equals(second.wrapped)));
      expect(
        EnvelopeCipher.newDataKey(),
        isNot(equals(EnvelopeCipher.newDataKey())),
      );
    });

    test('a wrong password is rejected with InvalidPasswordException', () async {
      final wrapped = await envelope.wrap(EnvelopeCipher.newDataKey(), password);
      await expectLater(
        envelope.unwrap('Wrong-Horse-9!!', wrapped),
        throwsA(isA<InvalidPasswordException>()),
      );
    });

    test('a modified wrapped key is rejected', () async {
      final wrapped = await envelope.wrap(EnvelopeCipher.newDataKey(), password);
      final tampered = Uint8List.fromList(wrapped.wrapped)..[20] ^= 0x01;

      await expectLater(
        envelope.unwrap(password, WrappedKey(salt: wrapped.salt, wrapped: tampered)),
        throwsA(isA<InvalidPasswordException>()),
      );
    });

    test('a modified salt is rejected', () async {
      final wrapped = await envelope.wrap(EnvelopeCipher.newDataKey(), password);
      final salt = Uint8List.fromList(wrapped.salt)..[0] ^= 0x01;

      await expectLater(
        envelope.unwrap(password, WrappedKey(salt: salt, wrapped: wrapped.wrapped)),
        throwsA(isA<InvalidPasswordException>()),
      );
    });

    test('the wrapped key is bound to its AAD', () async {
      final aad = Uint8List.fromList('header'.codeUnits);
      final dataKey = EnvelopeCipher.newDataKey();
      final wrapped = await envelope.wrap(dataKey, password, aad: aad);

      expect(await envelope.unwrap(password, wrapped, aad: aad), equals(dataKey));
      await expectLater(
        envelope.unwrap(
          password,
          wrapped,
          aad: Uint8List.fromList('headeR'.codeUnits),
        ),
        throwsA(isA<InvalidPasswordException>()),
      );
      await expectLater(
        envelope.unwrap(password, wrapped),
        throwsA(isA<InvalidPasswordException>()),
      );
    });

    test('uses the supplied salt when one is given', () async {
      final salt = Uint8List.fromList(List.generate(16, (i) => i));
      final wrapped = await envelope.wrap(
        EnvelopeCipher.newDataKey(),
        password,
        salt: salt,
      );
      expect(wrapped.salt, equals(salt));
    });

    test('rejects a data key of the wrong size', () async {
      await expectLater(
        envelope.wrap(Uint8List(16), password),
        throwsArgumentError,
      );
    });
  });
}
