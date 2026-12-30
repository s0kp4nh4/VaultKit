import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import 'vault_icon_button.dart';

/// 88dp entry card used in the vault list: icon, name, username, copy action.
class EntryCard extends StatelessWidget {
  const EntryCard({
    super.key,
    required this.entry,
    required this.onTap,
    required this.onCopy,
  });

  final Entry entry;
  final VoidCallback onTap;
  final VoidCallback onCopy;

  static IconData iconFor(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('git') ||
        lower.contains('code') ||
        lower.contains('dev')) {
      return Symbols.code_rounded;
    }
    if (lower.contains('bank') ||
        lower.contains('aba') ||
        lower.contains('pay') ||
        lower.contains('monzo')) {
      return Symbols.account_balance_rounded;
    }
    if (lower.contains('mail') || lower.contains('outlook')) {
      return Symbols.mail_rounded;
    }
    return Symbols.language_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Material(
      color: scheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 88,
          child: Padding(
            padding: const EdgeInsets.only(left: 16, right: 8),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    iconFor(entry.name),
                    size: 24,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleMedium?.copyWith(
                          color: scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        entry.username,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                VaultIconButton(
                  icon: Symbols.content_copy_rounded,
                  tooltip: 'Copy password',
                  onPressed: onCopy,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
