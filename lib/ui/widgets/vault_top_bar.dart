import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import 'vault_icon_button.dart';
import 'vault_layout.dart';

/// 64dp top app bar. Back screens use padding 4 and a 4dp gap before the
/// title; root screens use leading padding 16.
class VaultTopBar extends StatelessWidget {
  const VaultTopBar({
    super.key,
    required this.title,
    this.onBack,
    this.actions = const [],
  });

  final String title;
  final VoidCallback? onBack;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Material(
      color: scheme.surface,
      child: SizedBox(
        height: 64,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: vaultMaxContentWidth),
            child: Padding(
              padding: EdgeInsets.only(left: onBack != null ? 4 : 16, right: 4),
              child: Row(
                children: [
                  if (onBack != null) ...[
                    VaultIconButton(
                      icon: Symbols.arrow_back_rounded,
                      tooltip: 'Back',
                      onPressed: onBack,
                    ),
                    const SizedBox(width: 4),
                  ],
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleLarge,
                    ),
                  ),
                  ...actions,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
