import 'package:material_ui/material_ui.dart';

import '../../core/password_generator.dart';
import '../theme/app_theme.dart';

/// Password strength meter (task 3.8): weak, medium, or strong.
class StrengthBar extends StatelessWidget {
  const StrengthBar({super.key, required this.password, this.showLabel = true});

  final String password;
  final bool showLabel;

  static String labelFor(PasswordStrength strength) => switch (strength) {
    PasswordStrength.weak => 'Weak password',
    PasswordStrength.medium => 'Medium password',
    PasswordStrength.strong => 'Strong password',
  };

  static Color colorFor(BuildContext context, PasswordStrength strength) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return switch (strength) {
      PasswordStrength.weak => dark
          ? VaultkitColors.weak
          : VaultkitColors.lightError,
      PasswordStrength.medium => dark
          ? VaultkitColors.medium
          : VaultkitColors.lightWarning,
      PasswordStrength.strong => dark
          ? VaultkitColors.strong
          : VaultkitColors.lightSuccess,
    };
  }

  @override
  Widget build(BuildContext context) {
    if (password.isEmpty) return const SizedBox.shrink();
    final strength = checkStrength(password);
    final color = colorFor(context, strength);
    final value = (strength.index + 1) / PasswordStrength.values.length;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: SizedBox(
            height: 4,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: scheme.surfaceContainerHigh),
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: value,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (showLabel) ...[
          const SizedBox(height: 8),
          Text(
            labelFor(strength),
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: color),
          ),
        ],
      ],
    );
  }
}
