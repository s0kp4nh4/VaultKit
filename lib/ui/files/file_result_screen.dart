import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/security_note.dart';
import '../widgets/vault_layout.dart';
import '../widgets/vault_top_bar.dart';

/// One output produced by a file encryption or decryption operation.
class FileResultItem {
  const FileResultItem({required this.name, required this.path});

  final String name;
  final String path;
}

/// Decrypt result / success screen (task 2.5). Also used after encryption.
class FileResultScreen extends StatelessWidget {
  const FileResultScreen({
    super.key,
    required this.title,
    required this.message,
    required this.results,
    this.errors = const [],
  });

  final String title;
  final String message;
  final List<FileResultItem> results;
  final List<String> errors;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final hasResults = results.isNotEmpty;
    return VaultScaffold(
      topBar: VaultTopBar(
        title: title,
        onBack: () => Navigator.of(context).maybePop(),
      ),
      body: VaultScrollBody(
        padding: const EdgeInsets.all(16),
        children: [
          const SizedBox(height: 16),
          Center(
            child: Container(
              width: 80,
              height: 80,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: hasResults
                    ? scheme.primaryContainer
                    : scheme.errorContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(
                hasResults
                    ? Symbols.check_circle_rounded
                    : Symbols.error_rounded,
                size: 40,
                color: hasResults ? scheme.primary : scheme.error,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: text.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
          ),
          if (results.isNotEmpty) ...[
            const SizedBox(height: 24),
            for (var i = 0; i < results.length; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              _ResultCard(item: results[i]),
            ],
          ],
          if (errors.isNotEmpty) ...[
            const SizedBox(height: 16),
            for (var i = 0; i < errors.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              Text(
                errors[i],
                style: text.bodySmall?.copyWith(color: scheme.error),
              ),
            ],
          ],
          const SizedBox(height: 16),
          const SecurityNote(
            'Keep your file password safe. Vaultkit cannot recover it for you.',
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 48,
            child: FilledButton(
              onPressed: () => Navigator.of(context).maybePop(),
              child: const Text('Done'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.item});

  final FileResultItem item;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Symbols.check_circle_rounded,
            size: 24,
            color: scheme.primary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleSmall?.copyWith(color: scheme.onSurface),
                ),
                const SizedBox(height: 2),
                SelectableText(
                  item.path,
                  style: text.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
