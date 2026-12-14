// TEMPORARY: replace with Member A's code. THIS IS NOT REAL ENCRYPTION.
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../core/crypto_interfaces.dart';

void _debugOnly() {
  if (kReleaseMode) throw StateError('Test cipher cannot run in release mode');
}

int _hash(List<int> data, [int seed = 0x1505]) {
  var h = seed;
  for (final b in data) {
    h = ((h * 33) ^ b) & 0x7fffffff;
  }
  return h;
}

class DevCipher implements Cipher {
  Uint8List _xor(List<int> data, List<int> key, List<int> nonce) {
    final r = Random(_hash(nonce, _hash(key)));
    return Uint8List.fromList([for (final b in data) b ^ r.nextInt(256)]);
  }

  List<int> _tag(List<int> key, List<int> body) {
    final h = _hash(body, _hash(key));
    return [for (var i = 0; i < 4; i++) (h >> (i * 8)) & 0xff];
  }

  @override
  Future<Uint8List> encrypt(Uint8List plain, Uint8List key) async {
    _debugOnly();
    final r = Random.secure();
    final nonce = List.generate(16, (_) => r.nextInt(256));
    final body = [...nonce, ..._xor(plain, key, nonce)];
    return Uint8List.fromList([...body, ..._tag(key, body)]);
  }

  @override
  Future<Uint8List> decrypt(Uint8List data, Uint8List key) async {
    _debugOnly();
    if (data.length < 20) throw TamperedDataException();
    final body = data.sublist(0, data.length - 4);
    if (!listEquals(_tag(key, body), data.sublist(data.length - 4))) {
      throw TamperedDataException();
    }
    return _xor(body.sublist(16), key, body.sublist(0, 16));
  }
}

class DevKeyDeriver implements KeyDeriver {
  @override
  Future<Uint8List> deriveKey(String password, Uint8List salt) async {
    _debugOnly();
    final input = [...utf8.encode(password), ...salt];
    return Uint8List.fromList(
        List.generate(32, (i) => _hash(input, i + 1) & 0xff));
  }
}
