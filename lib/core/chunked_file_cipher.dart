import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart' as crypto;

import 'aes_gcm_cipher.dart';
import 'crypto_interfaces.dart';
import 'envelope_cipher.dart';
import 'hash_util.dart';
import 'key_deriver.dart';

/// Called while encrypting or decrypting a file; both values are in bytes.
typedef ProgressCallback = void Function(int done, int total);

/// Result of a successful [ChunkedFileCipher.encryptFile].
class FileEncryptResult {
  const FileEncryptResult({
    required this.output,
    required this.sha256,
    required this.plainBytes,
  });

  final File output;

  /// SHA-256 (hex) of the original data, also stored encrypted in the footer.
  final String sha256;
  final int plainBytes;
}

/// Result of a successful [ChunkedFileCipher.decryptFile].
class FileDecryptResult {
  const FileDecryptResult({
    required this.output,
    required this.sha256,
    required this.plainBytes,
  });

  final File output;

  /// SHA-256 (hex) of the restored data, verified against the stored footer.
  final String sha256;
  final int plainBytes;
}

/// Encrypted file format + chunked AES-256-GCM encryption (task 4.4).
///
/// Envelope encryption: every file gets its own random 256-bit key, wrapped
/// with a key derived from the password (PBKDF2-HMAC-SHA256 with the salt that
/// is stored in the header). Only that small wrapped key touches the
/// password-derived key.
///
/// File layout (integers are big-endian):
/// ```
/// header : "VKLK" (4) | version (1) | kind (1, 0 = file) | salt (16) |
///          chunkSize (4) | fileId (16)                               = 42 bytes
/// key    : length (4) | IV (12) + encrypted file key (32) + tag (16)
/// chunks : [ type (1) | length (4) | IV (12) + ciphertext + tag (16) ] ...
///          type 0 = data, 1 = last data chunk
/// footer : [ type 2 | length (4) | sealed SHA-256 of the whole plaintext ]
/// ```
///
/// Authenticated data (AAD):
/// * the wrapped key is authenticated with the whole header;
/// * every chunk and the footer are authenticated with
///   `fileId (16) || chunk index (8) || record type (1)`, so flipped bytes,
///   swapped or reordered chunks, a missing last chunk, appended data, header
///   edits and chunks taken from another file are all rejected.
///
/// Decryption writes to a temporary `.part` file and renames it to the output
/// path only after every chunk and the integrity footer have been verified, so
/// a tampered, truncated or extended file never leaves partial output behind.
class ChunkedFileCipher {
  ChunkedFileCipher({
    int chunkSize = defaultChunkSize,
    EnvelopeCipher? envelope,
  })  : _chunkSize = chunkSize,
        _envelope = envelope ?? EnvelopeCipher() {
    if (chunkSize < 1 || chunkSize > maxChunkSize) {
      throw ArgumentError.value(
        chunkSize,
        'chunkSize',
        'must be between 1 and $maxChunkSize',
      );
    }
  }

  static const int defaultChunkSize = 1024 * 1024;
  static const int maxChunkSize = 64 * 1024 * 1024;

  /// ASCII "VKLK".
  static const List<int> magic = [0x56, 0x4B, 0x4C, 0x4B];
  static const int version = 1;
  static const int kindFile = 0;
  static const int fileIdLength = 16;
  static const int saltLength = Pbkdf2KeyDeriver.saltLength;

  /// magic (4) + version (1) + kind (1) + salt (16) + chunkSize (4) + fileId (16).
  static const int headerLength = 4 + 1 + 1 + saltLength + 4 + fileIdLength;

  static const int _typeData = 0;
  static const int _typeLast = 1;
  static const int _typeFooter = 2;

  static const int _digestLength = 32;
  static const int _ivAndTag = AesGcmCipher.ivLength + AesGcmCipher.tagLength;
  static const int _recordTypeLength = 1;
  static const int _recordSizeLength = 4;

  static final AesGcmCipher _aes = AesGcmCipher();
  static final crypto.Sha256 _sha256 = crypto.Sha256();

  final int _chunkSize;
  final EnvelopeCipher _envelope;

  /// Encrypts [input] into [output] with [password].
  ///
  /// [output] is replaced atomically: the data goes to `output.part` first.
  /// Returns the SHA-256 of the original file.
  Future<FileEncryptResult> encryptFile(
    File input,
    File output,
    String password, {
    ProgressCallback? onProgress,
  }) async {
    if (!await input.exists()) {
      throw FileSystemException('Input file not found', input.path);
    }
    if (await output.exists() &&
        await FileSystemEntity.identical(input.path, output.path)) {
      throw ArgumentError('Input and output must be different files');
    }

    final total = await input.length();
    final salt = Pbkdf2KeyDeriver.newSalt();
    final fileId = _randomBytes(fileIdLength);
    final header = _buildHeader(kindFile, salt, _chunkSize, fileId);
    final fileKey = EnvelopeCipher.newDataKey();
    final part = File('${output.path}.part');
    final digest = _sha256.newHashSink();
    RandomAccessFile? inputRaf;
    RandomAccessFile? outputRaf;
    var success = false;

    try {
      final wrappedKey = await _envelope.wrap(
        fileKey,
        password,
        salt: salt,
        aad: header,
      );
      await output.parent.create(recursive: true);
      inputRaf = await input.open();
      outputRaf = await part.open(mode: FileMode.writeOnly);

      await outputRaf.writeFrom(header);
      await outputRaf.writeFrom(_encodeUint32(wrappedKey.wrapped.length));
      await outputRaf.writeFrom(wrappedKey.wrapped);

      final lastIndex = await _writeChunks(
        inputRaf,
        outputRaf,
        fileKey,
        fileId,
        digest,
        total,
        onProgress,
      );

      final plainDigest = await _finishDigest(digest);
      final footer = await _aes.seal(
        plainDigest,
        fileKey,
        aad: _chunkAad(fileId, lastIndex + 1, _typeFooter),
      );
      await _writeRecord(outputRaf, _typeFooter, footer);
      onProgress?.call(total, total);

      await outputRaf.flush();
      await outputRaf.close();
      outputRaf = null;
      await inputRaf.close();
      inputRaf = null;

      await part.rename(output.path);
      success = true;
      return FileEncryptResult(
        output: output,
        sha256: HashUtil.toHex(plainDigest),
        plainBytes: total,
      );
    } finally {
      fileKey.fillRange(0, fileKey.length, 0);
      await _closeQuietly(inputRaf);
      await _closeQuietly(outputRaf);
      if (!success) {
        await _deleteQuietly(part);
      }
    }
  }

  /// Decrypts [input] (a file produced by [encryptFile]) into [output].
  ///
  /// Throws [InvalidPasswordException] for a wrong password or a modified
  /// header/wrapped key, and [TamperedDataException] for any other changed,
  /// missing, reordered or extra data. Nothing is left at [output] on failure.
  Future<FileDecryptResult> decryptFile(
    File input,
    File output,
    String password, {
    ProgressCallback? onProgress,
  }) async {
    if (!await input.exists()) {
      throw FileSystemException('Encrypted file not found', input.path);
    }
    if (await output.exists() &&
        await FileSystemEntity.identical(input.path, output.path)) {
      throw ArgumentError('Input and output must be different files');
    }

    final total = await input.length();
    final part = File('${output.path}.part');
    final digest = _sha256.newHashSink();
    Uint8List? fileKey;
    RandomAccessFile? inputRaf;
    RandomAccessFile? outputRaf;
    var success = false;

    try {
      inputRaf = await input.open();

      // ---- header ----
      final header = await _readExactly(inputRaf, headerLength, 'header');
      for (var i = 0; i < magic.length; i++) {
        if (header[i] != magic[i]) {
          throw TamperedDataException('Not a Vaultkit encrypted file');
        }
      }
      if (header[4] != version) {
        throw TamperedDataException('Unsupported file version ${header[4]}');
      }
      final kind = header[5];
      if (kind != kindFile) {
        throw TamperedDataException('Unsupported item kind $kind');
      }
      final headerData = ByteData.sublistView(header);
      final salt = Uint8List.sublistView(header, 6, 6 + saltLength);
      final chunkSize = headerData.getUint32(6 + saltLength, Endian.big);
      if (chunkSize < 1 || chunkSize > maxChunkSize) {
        throw TamperedDataException('Invalid chunk size in header');
      }
      const fileIdStart = 6 + saltLength + 4;
      final fileId = Uint8List.sublistView(header, fileIdStart, headerLength);

      // ---- wrapped file key (envelope encryption) ----
      final wrappedLength = await _readUint32(inputRaf, 'header');
      if (wrappedLength < _ivAndTag || wrappedLength > 1024) {
        throw TamperedDataException('Invalid key block in header');
      }
      final wrapped = await _readExactly(inputRaf, wrappedLength, 'header');
      final wrappedKey = WrappedKey(salt: salt, wrapped: wrapped);
      fileKey = await _envelope.unwrap(password, wrappedKey, aad: header);
      if (fileKey.length != AesGcmCipher.keyLength) {
        throw TamperedDataException('Invalid key block in header');
      }

      // ---- chunks ----
      await output.parent.create(recursive: true);
      outputRaf = await part.open(mode: FileMode.writeOnly);
      var index = 0;
      var plainBytes = 0;
      var consumed = headerLength;
      var sawLast = false;
      final maxChunkRecord = max(chunkSize, _digestLength) + _ivAndTag;

      while (!sawLast) {
        final type = await _readType(inputRaf);
        if (type == -1) {
          throw TamperedDataException(
            'File is truncated: the final chunk is missing',
          );
        }
        if (type != _typeData && type != _typeLast) {
          throw TamperedDataException('Unexpected record in the data section');
        }
        final length = await _readUint32(inputRaf, 'chunk');
        if (length < _ivAndTag || length > maxChunkRecord) {
          throw TamperedDataException('Invalid chunk length (file is damaged)');
        }
        final sealed = await _readExactly(inputRaf, length, 'chunk');
        final Uint8List plain;
        try {
          plain = await _aes.open(
            sealed,
            fileKey,
            aad: _chunkAad(fileId, index, type),
          );
        } on TamperedDataException {
          throw TamperedDataException(
            'Chunk $index failed authentication '
            '(modified, reordered, or from another file)',
          );
        }
        if (plain.length > chunkSize) {
          throw TamperedDataException(
            'Chunk $index is larger than the declared chunk size',
          );
        }
        digest.add(plain);
        await outputRaf.writeFrom(plain);
        plainBytes += plain.length;
        consumed += _recordTypeLength + _recordSizeLength + sealed.length;
        onProgress?.call(min(consumed, total), total);
        sawLast = type == _typeLast;
        index++;
        plain.fillRange(0, plain.length, 0);
      }

      // ---- integrity footer ----
      final footerType = await _readType(inputRaf);
      if (footerType == -1) {
        throw TamperedDataException(
          'File is truncated: the integrity footer is missing',
        );
      }
      if (footerType != _typeFooter) {
        throw TamperedDataException('Unexpected record after the last chunk');
      }
      final footerLength = await _readUint32(inputRaf, 'footer');
      if (footerLength != _digestLength + _ivAndTag) {
        throw TamperedDataException('Invalid footer length (file is damaged)');
      }
      final sealedDigest = await _readExactly(inputRaf, footerLength, 'footer');
      final Uint8List storedDigest;
      try {
        storedDigest = await _aes.open(
          sealedDigest,
          fileKey,
          aad: _chunkAad(fileId, index, _typeFooter),
        );
      } on TamperedDataException {
        throw TamperedDataException('The integrity footer failed authentication');
      }
      final actualDigest = await _finishDigest(digest);
      if (!_constantTimeEquals(storedDigest, actualDigest)) {
        throw TamperedDataException(
          'SHA-256 mismatch: the restored data differs from the original',
        );
      }
      if (await _readType(inputRaf) != -1) {
        throw TamperedDataException(
          'Unexpected extra data at the end of the file',
        );
      }

      await outputRaf.flush();
      await outputRaf.close();
      outputRaf = null;
      await inputRaf.close();
      inputRaf = null;

      await part.rename(output.path);
      success = true;
      onProgress?.call(total, total);
      return FileDecryptResult(
        output: output,
        sha256: HashUtil.toHex(actualDigest),
        plainBytes: plainBytes,
      );
    } finally {
      fileKey?.fillRange(0, fileKey.length, 0);
      await _closeQuietly(inputRaf);
      await _closeQuietly(outputRaf);
      if (!success) {
        await _deleteQuietly(part);
      }
    }
  }

  /// Writes the data chunks and returns the index of the last one.
  Future<int> _writeChunks(
    RandomAccessFile input,
    RandomAccessFile output,
    Uint8List fileKey,
    Uint8List fileId,
    crypto.HashSink digest,
    int total,
    ProgressCallback? onProgress,
  ) async {
    if (total == 0) {
      // An empty file still gets one authenticated (empty) last chunk.
      final sealed = await _aes.seal(
        Uint8List(0),
        fileKey,
        aad: _chunkAad(fileId, 0, _typeLast),
      );
      await _writeRecord(output, _typeLast, sealed);
      return 0;
    }

    var offset = 0;
    var index = 0;
    while (offset < total) {
      final length = min(_chunkSize, total - offset);
      final plain = await _readFully(input, length);
      final last = offset + length >= total;
      final type = last ? _typeLast : _typeData;
      digest.add(plain);
      final sealed = await _aes.seal(
        plain,
        fileKey,
        aad: _chunkAad(fileId, index, type),
      );
      await _writeRecord(output, type, sealed);
      offset += plain.length;
      plain.fillRange(0, plain.length, 0);
      onProgress?.call(offset, total);
      index++;
    }
    return index - 1;
  }

  static Uint8List _buildHeader(
    int kind,
    Uint8List salt,
    int chunkSize,
    Uint8List fileId,
  ) {
    final header = Uint8List(headerLength);
    header.setRange(0, magic.length, magic);
    header[4] = version;
    header[5] = kind;
    header.setRange(6, 6 + saltLength, salt);
    ByteData.sublistView(header).setUint32(6 + saltLength, chunkSize, Endian.big);
    header.setRange(headerLength - fileIdLength, headerLength, fileId);
    return header;
  }

  /// AAD for a chunk or the footer: fileId || chunk index || record type.
  static Uint8List _chunkAad(Uint8List fileId, int index, int type) {
    final aad = Uint8List(fileId.length + 8 + 1);
    aad.setRange(0, fileId.length, fileId);
    ByteData.sublistView(aad).setUint64(fileId.length, index, Endian.big);
    aad[aad.length - 1] = type;
    return aad;
  }

  static Future<void> _writeRecord(
    RandomAccessFile output,
    int type,
    Uint8List sealed,
  ) async {
    final record = Uint8List(_recordTypeLength + _recordSizeLength + sealed.length);
    record[0] = type;
    ByteData.sublistView(record).setUint32(1, sealed.length, Endian.big);
    record.setRange(5, record.length, sealed);
    await output.writeFrom(record);
  }

  static Future<int> _readType(RandomAccessFile input) async {
    final bytes = await input.read(1);
    return bytes.isEmpty ? -1 : bytes[0];
  }

  static Future<int> _readUint32(RandomAccessFile input, String what) async {
    final bytes = await _readExactly(input, 4, what);
    return ByteData.sublistView(bytes).getUint32(0, Endian.big);
  }

  static Uint8List _encodeUint32(int value) {
    final bytes = Uint8List(4);
    ByteData.sublistView(bytes).setUint32(0, value, Endian.big);
    return bytes;
  }

  static Future<Uint8List> _readFully(RandomAccessFile input, int length) async {
    final buffer = Uint8List(length);
    var filled = 0;
    while (filled < length) {
      final chunk = await input.read(length - filled);
      if (chunk.isEmpty) {
        throw FileSystemException('Input file changed while it was being read');
      }
      buffer.setRange(filled, filled + chunk.length, chunk);
      filled += chunk.length;
    }
    return buffer;
  }

  static Future<Uint8List> _readExactly(
    RandomAccessFile input,
    int length,
    String what,
  ) async {
    final buffer = Uint8List(length);
    var filled = 0;
    while (filled < length) {
      final chunk = await input.read(length - filled);
      if (chunk.isEmpty) {
        throw TamperedDataException('File is truncated ($what incomplete)');
      }
      buffer.setRange(filled, filled + chunk.length, chunk);
      filled += chunk.length;
    }
    return buffer;
  }

  static Future<Uint8List> _finishDigest(crypto.HashSink sink) async {
    sink.close();
    return Uint8List.fromList((await sink.hash()).bytes);
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) {
      return false;
    }
    var difference = 0;
    for (var i = 0; i < a.length; i++) {
      difference |= a[i] ^ b[i];
    }
    return difference == 0;
  }

  static Future<void> _closeQuietly(RandomAccessFile? raf) async {
    if (raf == null) {
      return;
    }
    try {
      await raf.close();
    } on FileSystemException {
      // Already closed or never fully opened; nothing useful to do here.
    }
  }

  static Future<void> _deleteQuietly(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } on FileSystemException {
      // Best-effort cleanup; the original error is more important.
    }
  }

  static Uint8List _randomBytes(int length) =>
      Pbkdf2KeyDeriver.randomBytes(length);
}
