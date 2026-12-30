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

  static Color colorFor(PasswordStrength strength, [VaultkitColors? palette]) {
    final colors = palette ?? VaultkitColors.dark;
    return switch (strength) {
      PasswordStrength.weak => colors.weak,
      PasswordStrength.medium => colors.medium,
      PasswordStrength.strong => colors.strong,
    };
  }

  @override
  Widget build(BuildContext context) {
    if (password.isEmpty) return const SizedBox.shrink();
    final strength = checkStrength(password);
    final colors =
        Theme.of(context).extension<VaultkitColors>() ?? VaultkitColors.dark;
    final color = colorFor(strength, colors);
    final value = (strength.index + 1) / PasswordStrength.values.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: value,
            minHeight: 6,
            color: color,
            backgroundColor: color.withValues(alpha: 0.18),
          ),
        ),
        if (showLabel) ...[
          const SizedBox(height: 6),
          Text(
            labelFor(strength),
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: color),
          ),
        ],
      ],
    );
  }
}
