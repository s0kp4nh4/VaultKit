import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/chunked_file_cipher.dart';
import '../../core/exceptions.dart';
import '../widgets/help_dialog.dart';
import '../widgets/password_field.dart';
import '../widgets/vault_icon_button.dart';
import '../widgets/vault_layout.dart';
import '../widgets/vault_top_bar.dart';

enum _FileOperation { encrypt, decrypt }

/// Figma 08: encrypt or decrypt a file or folder with a password.
class FilesScreen extends StatefulWidget {
  const FilesScreen({super.key});

  @override
  State<FilesScreen> createState() => _FilesScreenState();
}

class _FilesScreenState extends State<FilesScreen> {
  final _password = TextEditingController();
  _FileOperation _operation = _FileOperation.encrypt;
  String? _selectedPath;
  String? _selectedName;
  bool _selectedIsFolder = false;
  bool _busy = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pickFile() async {
    if (_busy) return;
    try {
      final files = await FilePicker.pickFiles(dialogTitle: 'Choose a file');
      if (files.isEmpty || !mounted) return;
      final picked = files.first;
      final path = picked.path;
      if (path == null) {
        _snack('This file is not available on local storage.');
        return;
      }
      setState(() {
        _selectedPath = path;
        _selectedName = picked.name;
        _selectedIsFolder = false;
      });
    } catch (_) {
      if (mounted) _snack('Could not open the file picker.');
    }
  }

  Future<void> _pickFolder() async {
    if (_busy) return;
    if (_operation == _FileOperation.decrypt) {
      _snack('Choose a single .vaultkit file to decrypt.');
      return;
    }
    try {
      final uri = await FilePicker.pickDirectory(
        dialogTitle: 'Choose a folder',
      );
      if (uri == null || !mounted) return;
      if (uri.scheme != 'file') {
        _snack('Choose a folder stored on local storage.');
        return;
      }
      final path = uri.toFilePath();
      setState(() {
        _selectedPath = path;
        _selectedName = _baseName(path);
        _selectedIsFolder = true;
      });
    } catch (_) {
      if (mounted) _snack('Could not open the folder picker.');
    }
  }

  void _setOperation(_FileOperation value) {
    if (_busy || _operation == value) return;
    setState(() => _operation = value);
  }

  void _onProgress(int done, int total) {
    // Progress is tracked by the core cipher; the UI shows a busy spinner.
  }

  void _onPasswordChanged(String _) => setState(() {});

  Future<void> _run() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    final path = _selectedPath;
    if (path == null) {
      _snack(
        _operation == _FileOperation.encrypt
            ? 'Choose a file or folder first.'
            : 'Choose an encrypted .vaultkit file first.',
      );
      return;
    }
    final password = _password.text;
    if (password.isEmpty) {
      _snack('Enter a file password.');
      return;
    }
    if (_operation == _FileOperation.decrypt &&
        (_selectedIsFolder || !path.toLowerCase().endsWith('.vaultkit'))) {
      _snack('Choose an encrypted .vaultkit file to decrypt.');
      return;
    }

    setState(() => _busy = true);
    try {
      final resultPath = _operation == _FileOperation.encrypt
          ? await _encrypt(path, password)
          : await _decrypt(path, password);
      if (!mounted) return;
      _password.clear();
      _snack(
        _operation == _FileOperation.encrypt
            ? 'Encrypted and saved to $resultPath'
            : 'Decrypted and saved to $resultPath',
      );
    } on InvalidPasswordException {
      if (mounted) {
        _snack('Incorrect password for this file. Please try again.');
      }
    } on TamperedDataException {
      if (mounted) {
        _snack('This file is damaged or was modified.');
      }
    } on FileSystemException catch (e) {
      if (mounted) {
        _snack(
          'Could not access the file. ${e.message.isNotEmpty ? e.message : ''}'
              .trim(),
        );
      }
    } on ArgumentError catch (e) {
      if (mounted) _snack('${e.message}');
    } catch (_) {
      if (mounted) _snack('Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String> _encrypt(String path, String password) async {
    final cipher = ChunkedFileCipher();
    final sep = Platform.pathSeparator;

    if (_selectedIsFolder) {
      final folder = Directory(path);
      final folderName = _baseName(path);
      final zipPath = _uniquePath(
        '${Directory.systemTemp.path}$sep'
        'vaultkit_${DateTime.now().microsecondsSinceEpoch}.zip',
        suffix: '.zip',
      );
      final output = _uniquePath(
        '${folder.parent.path}$sep$folderName.zip.vaultkit',
        suffix: '.zip.vaultkit',
      );
      try {
        await Isolate.run(() => _zipFolder(folder.path, zipPath));
        await cipher.encryptFile(
          File(zipPath),
          File(output),
          password,
          onProgress: _onProgress,
        );
        return output;
      } finally {
        try {
          final temporary = File(zipPath);
          if (await temporary.exists()) await temporary.delete();
        } catch (_) {
          // Best-effort cleanup of the temporary archive.
        }
      }
    }

    final input = File(path);
    final output = _uniquePath('${input.path}.vaultkit', suffix: '.vaultkit');
    await cipher.encryptFile(
      input,
      File(output),
      password,
      onProgress: _onProgress,
    );
    return output;
  }

  Future<String> _decrypt(String path, String password) async {
    final input = File(path);
    final cipher = ChunkedFileCipher();
    final sep = Platform.pathSeparator;
    final stripped = path.toLowerCase().endsWith('.vaultkit')
        ? path.substring(0, path.length - '.vaultkit'.length)
        : '$path.decrypted';
    final isFolderArchive = stripped.toLowerCase().endsWith('.zip');
    final restored = _uniquePath(
      stripped,
      suffix: isFolderArchive ? '.zip' : null,
    );

    await cipher.decryptFile(
      input,
      File(restored),
      password,
      onProgress: _onProgress,
    );

    if (!isFolderArchive) return restored;

    final restoredName = _baseName(restored);
    final folderName = restoredName.substring(0, restoredName.length - 4);
    final parent = File(restored).parent.path;
    final folderPath = _uniquePath('$parent$sep$folderName');
    try {
      await Isolate.run(() => _extractZip(restored, folderPath));
      try {
        await File(restored).delete();
      } catch (_) {
        // Keep going even if the temporary archive cannot be removed.
      }
      return folderPath;
    } catch (_) {
      // Leave the recovered .zip in place if it was not a valid archive.
      return restored;
    }
  }

  void _showHelp() => showFilesHelpDialog(context);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final secretLabel = _operation == _FileOperation.encrypt
        ? 'Encrypt file'
        : 'Decrypt file';
    return Column(
      children: [
        VaultTopBar(
          title: 'Files',
          actions: [
            VaultIconButton(
              icon: Symbols.help_rounded,
              tooltip: 'Files help',
              onPressed: _showHelp,
            ),
          ],
        ),
        Expanded(
          child: VaultScrollBody(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Protect more than passwords', style: text.titleLarge),
              const SizedBox(height: 8),
              Text(
                'Encrypt any file or folder with a password.',
                style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
              Material(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(16),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: _busy ? null : _pickFile,
                  child: SizedBox(
                    height: 128,
                    width: double.infinity,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Symbols.create_new_folder_rounded,
                          size: 32,
                          color: scheme.primary,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Select a file or folder',
                          style: text.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Images, videos, audio & documents',
                          style: text.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 48,
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _busy ? null : _pickFile,
                        child: const Text('Choose file'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _busy ? null : _pickFolder,
                        child: const Text('Choose folder'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 48,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: 180,
                    height: 32,
                    child: Material(
                      color: Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: BorderSide(color: scheme.outline),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: _busy ? null : _pickFile,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              _selectedIsFolder
                                  ? Symbols.folder_rounded
                                  : Symbols.description_rounded,
                              size: 18,
                              color: _selectedPath == null
                                  ? scheme.onSurfaceVariant
                                  : scheme.primary,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                _selectedName ?? 'No file selected',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.labelMedium?.copyWith(
                                  color: _selectedPath == null
                                      ? scheme.onSurfaceVariant
                                      : scheme.onSurface,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                height: 48,
                decoration: BoxDecoration(
                  border: Border.all(color: scheme.outline),
                  borderRadius: BorderRadius.circular(12),
                ),
                clipBehavior: Clip.antiAlias,
                child: Row(
                  children: [
                    Expanded(
                      child: _OperationSegment(
                        label: 'Encrypt',
                        selected: _operation == _FileOperation.encrypt,
                        onTap: () => _setOperation(_FileOperation.encrypt),
                      ),
                    ),
                    Expanded(
                      child: _OperationSegment(
                        label: 'Decrypt',
                        selected: _operation == _FileOperation.decrypt,
                        onTap: () => _setOperation(_FileOperation.decrypt),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              PasswordField(
                controller: _password,
                label: 'File password',
                textInputAction: TextInputAction.done,
                onChanged: _onPasswordChanged,
                onSubmitted: (_) => _run(),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 48,
                child: FilledButton(
                  onPressed: _busy ||
                          _selectedPath == null ||
                          _password.text.isEmpty
                      ? null
                      : _run,
                  child: _busy
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: scheme.onPrimary,
                          ),
                        )
                      : Text(secretLabel),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                constraints: const BoxConstraints(minHeight: 56),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      Symbols.info_rounded,
                      size: 24,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Keep this password safe. It cannot be recovered.',
                        style: text.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _OperationSegment extends StatelessWidget {
  const _OperationSegment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Material(
      color: selected ? scheme.primaryContainer : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Semantics(
          button: true,
          selected: selected,
          label: label,
          child: SizedBox(
            height: 48,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (selected) ...[
                  Icon(Symbols.check_rounded, size: 20, color: scheme.primary),
                  const SizedBox(width: 8),
                ],
                Text(
                  label,
                  style: text.titleMedium?.copyWith(
                    color: selected ? scheme.primary : scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _baseName(String path) {
  final normalized = path.replaceAll('\\', '/');
  var end = normalized.length;
  while (end > 1 && normalized[end - 1] == '/') {
    end--;
  }
  final slash = normalized.lastIndexOf('/', end - 1);
  return normalized.substring(slash + 1, end);
}

String _uniquePath(String desired, {String? suffix}) {
  bool taken(String path) =>
      File(path).existsSync() || Directory(path).existsSync();
  if (!taken(desired)) return desired;

  String base;
  String extension;
  if (suffix != null && desired.endsWith(suffix)) {
    base = desired.substring(0, desired.length - suffix.length);
    extension = suffix;
  } else {
    final name = _baseName(desired);
    final dot = name.lastIndexOf('.');
    final slash = desired.lastIndexOf(RegExp(r'[\\/]'));
    if (dot > 0) {
      base = desired.substring(0, slash + 1 + dot);
      extension = desired.substring(slash + 1 + dot);
    } else {
      base = desired;
      extension = '';
    }
  }
  for (var i = 1; i < 10000; i++) {
    final candidate = '$base ($i)$extension';
    if (!taken(candidate)) return candidate;
  }
  return '$base (${DateTime.now().millisecondsSinceEpoch})$extension';
}

/// Zips the contents of [folderPath] into [zipPath] without the outer folder.
void _zipFolder(String folderPath, String zipPath) {
  final archive = Archive();
  final root = Directory(folderPath);
  final normalizedRoot = folderPath.replaceAll('\\', '/');
  final prefixLength = normalizedRoot.endsWith('/')
      ? normalizedRoot.length
      : normalizedRoot.length + 1;
  for (final entity in root.listSync(recursive: true, followLinks: false)) {
    if (entity is! File) continue;
    final normalizedPath = entity.path.replaceAll('\\', '/');
    final relative = normalizedPath.length > prefixLength
        ? normalizedPath.substring(prefixLength)
        : '';
    if (relative.isEmpty) continue;
    archive.addFile(ArchiveFile.bytes(relative, entity.readAsBytesSync()));
  }
  final encoded = ZipEncoder().encodeBytes(archive);
  File(zipPath).writeAsBytesSync(encoded);
}

/// Extracts [zipPath] into [folderPath], ignoring unsafe path segments.
void _extractZip(String zipPath, String folderPath) {
  final bytes = File(zipPath).readAsBytesSync();
  final archive = ZipDecoder().decodeBytes(bytes);
  final root = Directory(folderPath)..createSync(recursive: true);
  for (final entry in archive) {
    if (!entry.isFile) continue;
    final segments = entry.name
        .replaceAll('\\', '/')
        .split('/')
        .where((s) => s.isNotEmpty && s != '.' && s != '..')
        .toList();
    if (segments.isEmpty) continue;
    final outPath =
        '$folderPath${Platform.pathSeparator}${segments.join(Platform.pathSeparator)}';
    final file = File(outPath);
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(entry.content);
  }
  if (root.path.isEmpty) return;
}
