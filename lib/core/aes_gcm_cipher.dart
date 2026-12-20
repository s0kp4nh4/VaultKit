import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart' as crypto;

import 'crypto_interfaces.dart';

/// AES-256-GCM authenticated encryption (task 4.3).
///
/// Every call to [encrypt] (or [seal]) uses a fresh random 96-bit IV (nonce).
/// The output layout is `IV (12 bytes) || ciphertext || tag (16 bytes)`.
///
/// Optional additional authenticated data (AAD) is authenticated but not
/// encrypted: changing it makes decryption fail.
class AesGcmCipher implements Cipher {
  AesGcmCipher();

  static const int keyLength = 32;
  static const int ivLength = 12;
  static const int tagLength = 16;
  static const int _overhead = ivLength + tagLength;

  static final crypto.AesGcm _algorithm = crypto.AesGcm.with256bits();

  @override
  Future<Uint8List> encrypt(Uint8List plain, Uint8List key) => seal(plain, key);

  @override
  Future<Uint8List> decrypt(Uint8List data, Uint8List key) => open(data, key);

  /// Encrypts [plain] with [key], authenticating [aad] without encrypting it.
  Future<Uint8List> seal(
    Uint8List plain,
    Uint8List key, {
    Uint8List? aad,
  }) async {
    _checkKey(key);
    final iv = _randomBytes(ivLength);
    final box = await _algorithm.encrypt(
      plain,
      secretKey: crypto.SecretKey(key),
      nonce: iv,
      aad: aad ?? const <int>[],
    );
    final cipherText = box.cipherText;
    final mac = box.mac.bytes;
    final out = Uint8List(_overhead + cipherText.length);
    out.setRange(0, ivLength, iv);
    out.setRange(ivLength, ivLength + cipherText.length, cipherText);
    out.setRange(ivLength + cipherText.length, out.length, mac);
    return out;
  }

  /// Reverses [seal].
  ///
  /// Throws [TamperedDataException] if the key is wrong, the data was changed,
  /// or the authenticated [aad] does not match.
  Future<Uint8List> open(
    Uint8List data,
    Uint8List key, {
    Uint8List? aad,
  }) async {
    _checkKey(key);
    if (data.length < _overhead) {
      throw TamperedDataException();
    }
    final iv = Uint8List.sublistView(data, 0, ivLength);
    final cipherText =
        Uint8List.sublistView(data, ivLength, data.length - tagLength);
    final macBytes = Uint8List.sublistView(data, data.length - tagLength);
    final box = crypto.SecretBox(
      cipherText,
      nonce: iv,
      mac: crypto.Mac(macBytes),
    );
    try {
      final plain = await _algorithm.decrypt(
        box,
        secretKey: crypto.SecretKey(key),
        aad: aad ?? const <int>[],
      );
      return Uint8List.fromList(plain);
    } on crypto.SecretBoxAuthenticationError {
      throw TamperedDataException();
    }
  }

  static void _checkKey(Uint8List key) {
    if (key.length != keyLength) {
      throw ArgumentError.value(
        key.length,
        'key.length',
        'AES-256 needs a $keyLength-byte key',
      );
    }
  }

  static Uint8List _randomBytes(int length) {
    final rng = Random.secure();
    final bytes = Uint8List(length);
    for (var i = 0; i < length; i++) {
      bytes[i] = rng.nextInt(256);
    }
    return bytes;
  }
}
