import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart' as crypto;

import 'crypto_interfaces.dart';

/// Derives 256-bit AES keys from a master password with PBKDF2-HMAC-SHA256
/// and a random salt (task 4.2).
///
/// The password itself is never stored or used as a key directly.
class Pbkdf2KeyDeriver implements KeyDeriver {
  Pbkdf2KeyDeriver({this.iterations = defaultIterations}) {
    if (iterations < 1) {
      throw ArgumentError.value(iterations, 'iterations', 'must be at least 1');
    }
  }

  /// OWASP's 2023 recommendation for PBKDF2-HMAC-SHA256.
  static const int defaultIterations = 600000;

  static const int saltLength = 16;
  static const int keyLength = 32;

  final int iterations;

  /// A fresh cryptographically random salt.
  static Uint8List newSalt() => randomBytes(saltLength);

  /// [length] cryptographically random bytes.
  static Uint8List randomBytes(int length) {
    if (length < 0) {
      throw ArgumentError.value(length, 'length', 'must not be negative');
    }
    final rng = Random.secure();
    final bytes = Uint8List(length);
    for (var i = 0; i < length; i++) {
      bytes[i] = rng.nextInt(256);
    }
    return bytes;
  }

  /// Returns a 32-byte key derived from [password] and [salt].
  @override
  Future<Uint8List> deriveKey(String password, Uint8List salt) async {
    if (salt.isEmpty) {
      throw ArgumentError.value(salt, 'salt', 'must not be empty');
    }
    final kdf = crypto.Pbkdf2(
      macAlgorithm: crypto.Hmac.sha256(),
      iterations: iterations,
      bits: keyLength * 8,
    );
    final derived = await kdf.deriveKeyFromPassword(
      password: password,
      nonce: salt,
    );
    final data = await derived.extract();
    try {
      return Uint8List.fromList(data.bytes);
    } finally {
      data.destroy();
    }
  }
}
