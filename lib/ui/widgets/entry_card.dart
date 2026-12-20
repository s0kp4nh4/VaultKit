import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';

/// Entry card used in the vault list (task 3.6): icon, name, username, copy.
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
    if (lower.contains('git') || lower.contains('code') || lower.contains('dev')) {
      return Icons.code;
    }
    if (lower.contains('bank') || lower.contains('aba') || lower.contains('pay')) {
      return Icons.account_balance;
    }
    if (lower.contains('mail') || lower.contains('outlook') || lower.contains('gmail')) {
      return Icons.mail_outline;
    }
    return Icons.language;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        leading: CircleAvatar(
          backgroundColor: scheme.primaryContainer,
          foregroundColor: scheme.onPrimaryContainer,
          child: Icon(iconFor(entry.name)),
        ),
        title: Text(
          entry.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          entry.username,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: IconButton(
          tooltip: 'Copy password',
          icon: const Icon(Icons.copy),
          onPressed: onCopy,
        ),
        onTap: onTap,
      ),
    );
  }
}
