import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart' as crypto;

/// SHA-256 helpers (task 4.4).
///
/// All hashing is fed in fixed-size chunks, so hashing a large file never
/// needs the whole file in memory.
class HashUtil {
  static const int defaultChunkSize = 1024 * 1024;

  static crypto.Sha256 get _sha256 => crypto.Sha256();

  /// SHA-256 of [data], fed to the hasher in [chunkSize] pieces.
  static Future<Uint8List> sha256(
    List<int> data, {
    int chunkSize = defaultChunkSize,
  }) async {
    _checkChunkSize(chunkSize);
    final sink = _sha256.newHashSink();
    for (var offset = 0; offset < data.length; offset += chunkSize) {
      final end = min(offset + chunkSize, data.length);
      sink.add(data is Uint8List
          ? Uint8List.sublistView(data, offset, end)
          : data.sublist(offset, end));
    }
    sink.close();
    return Uint8List.fromList((await sink.hash()).bytes);
  }

  /// [sha256] formatted as lowercase hex.
  static Future<String> sha256Hex(
    List<int> data, {
    int chunkSize = defaultChunkSize,
  }) async =>
      toHex(await sha256(data, chunkSize: chunkSize));

  /// Hashes [file] by reading it in [chunkSize] pieces.
  static Future<Uint8List> sha256OfFile(
    File file, {
    int chunkSize = defaultChunkSize,
  }) async {
    _checkChunkSize(chunkSize);
    final sink = _sha256.newHashSink();
    final raf = await file.open();
    try {
      while (true) {
        final chunk = await raf.read(chunkSize);
        if (chunk.isEmpty) {
          break;
        }
        sink.add(chunk);
      }
    } finally {
      await raf.close();
    }
    sink.close();
    return Uint8List.fromList((await sink.hash()).bytes);
  }

  /// [sha256OfFile] formatted as lowercase hex.
  static Future<String> sha256HexOfFile(
    File file, {
    int chunkSize = defaultChunkSize,
  }) async =>
      toHex(await sha256OfFile(file, chunkSize: chunkSize));

  /// Lowercase hexadecimal representation of [bytes].
  static String toHex(List<int> bytes) {
    final buffer = StringBuffer();
    for (final byte in bytes) {
      buffer
        ..write((byte >> 4).toRadixString(16))
        ..write((byte & 0x0f).toRadixString(16));
    }
    return buffer.toString();
  }

  static void _checkChunkSize(int chunkSize) {
    if (chunkSize < 1) {
      throw ArgumentError.value(chunkSize, 'chunkSize', 'must be at least 1');
    }
  }
}
