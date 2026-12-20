// What Member B needs from Member A (tasks 4.2 to 4.4).
// When A's versions are merged, keep one definition and update the imports.
import 'dart:typed_data';

abstract class Cipher {
  Future<Uint8List> encrypt(Uint8List plain, Uint8List key);

  /// Throws [TamperedDataException] if the key is wrong or the data changed.
  Future<Uint8List> decrypt(Uint8List data, Uint8List key);
}

abstract class KeyDeriver {
  /// Must return 32 bytes.
  Future<Uint8List> deriveKey(String password, Uint8List salt);
}

class InvalidPasswordException implements Exception {
  const InvalidPasswordException([this.message = 'Wrong master password.']);

  final String message;

  @override
  String toString() => message;
}

class TamperedDataException implements Exception {
  const TamperedDataException([this.message = 'The data was modified or damaged.']);

  final String message;

  @override
  String toString() => message;
}

class VaultMissingException implements Exception {
  @override
  String toString() => 'No vault was found on this device.';
}

class CorruptedVaultException implements Exception {
  @override
  String toString() => 'The vault file is damaged and cannot be opened.';
}
