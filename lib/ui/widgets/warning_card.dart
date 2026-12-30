import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Warning note card shown for irreversible or destructive actions (task 3.9).
class WarningCard extends StatelessWidget {
  final String text;

  const WarningCard({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    final extra =
        Theme.of(context).extension<VaultkitColors>() ?? VaultkitColors.dark;
    final warning = extra.medium;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: warning.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: warning, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
