import 'dart:typed_data';

import 'aes_gcm_cipher.dart';
import 'crypto_interfaces.dart';
import 'key_deriver.dart';

/// A random data key ("DEK") encrypted ("wrapped") with a password-derived
/// key ("KEK"), together with the salt needed to derive the KEK again.
class WrappedKey {
  WrappedKey({required Uint8List salt, required Uint8List wrapped})
      : salt = Uint8List.fromList(salt),
        wrapped = Uint8List.fromList(wrapped);

  final Uint8List salt;
  final Uint8List wrapped;
}

/// Envelope encryption (task 4.4).
///
/// The password only protects a random 256-bit data key; the data key does the
/// actual encryption. Changing the password therefore only means wrapping the
/// data key again, and a wrong password is detected when unwrapping fails.
class EnvelopeCipher {
  EnvelopeCipher({
    AesGcmCipher? cipher,
    KeyDeriver? deriver,
    int iterations = Pbkdf2KeyDeriver.defaultIterations,
  })  : _cipher = cipher ?? AesGcmCipher(),
        _deriver = deriver ?? Pbkdf2KeyDeriver(iterations: iterations);

  static const int dataKeyLength = 32;

  final AesGcmCipher _cipher;
  final KeyDeriver _deriver;

  /// A fresh random data key, one per vault or per encrypted file.
  static Uint8List newDataKey() =>
      Pbkdf2KeyDeriver.randomBytes(dataKeyLength);

  /// Wraps [dataKey] with a key derived from [password].
  ///
  /// [salt] defaults to a new random salt. Pass one when the salt must be
  /// written before wrapping (for example in an encrypted file header).
  /// [aad] is authenticated together with the wrapped key.
  Future<WrappedKey> wrap(
    Uint8List dataKey,
    String password, {
    Uint8List? salt,
    Uint8List? aad,
  }) async {
    if (dataKey.length != dataKeyLength) {
      throw ArgumentError.value(
        dataKey.length,
        'dataKey.length',
        'must be $dataKeyLength bytes',
      );
    }
    final actualSalt = salt ?? Pbkdf2KeyDeriver.newSalt();
    final kek = await _deriveKek(password, actualSalt);
    try {
      final wrapped = await _cipher.seal(dataKey, kek, aad: aad);
      return WrappedKey(salt: actualSalt, wrapped: wrapped);
    } finally {
      kek.fillRange(0, kek.length, 0);
    }
  }

  /// Recovers the data key.
  ///
  /// Throws [InvalidPasswordException] if the password is wrong or the wrapped
  /// key (or the [aad] it was bound to) was modified. The returned buffer
  /// belongs to the caller and should be wiped when no longer needed.
  Future<Uint8List> unwrap(
    String password,
    WrappedKey wrappedKey, {
    Uint8List? aad,
  }) async {
    final kek = await _deriveKek(password, wrappedKey.salt);
    try {
      final dataKey = await _cipher.open(
        wrappedKey.wrapped,
        kek,
        aad: aad,
      );
      if (dataKey.length != dataKeyLength) {
        dataKey.fillRange(0, dataKey.length, 0);
        throw TamperedDataException();
      }
      return dataKey;
    } on TamperedDataException {
      throw InvalidPasswordException();
    } finally {
      kek.fillRange(0, kek.length, 0);
    }
  }

  Future<Uint8List> _deriveKek(String password, Uint8List salt) async {
    final kek = await _deriver.deriveKey(password, salt);
    if (kek.length != AesGcmCipher.keyLength) {
      kek.fillRange(0, kek.length, 0);
      throw StateError(
        'The key deriver returned ${kek.length} bytes, '
        'expected ${AesGcmCipher.keyLength}',
      );
    }
    return kek;
  }
}
