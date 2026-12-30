import 'package:material_ui/material_ui.dart';

import '../../core/password_generator.dart';
import '../theme/app_theme.dart';

/// Figma 07: password generator bottom sheet (task 5.11).
/// Returns the chosen password, or null when dismissed.
Future<String?> showPasswordGeneratorSheet(BuildContext context) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const PasswordGeneratorSheet(),
  );
}

class PasswordGeneratorSheet extends StatefulWidget {
  const PasswordGeneratorSheet({super.key, this.generator});

  final PasswordGenerator? generator;

  @override
  State<PasswordGeneratorSheet> createState() => _PasswordGeneratorSheetState();
}

class _PasswordGeneratorSheetState extends State<PasswordGeneratorSheet> {
  late final PasswordGenerator _generator =
      widget.generator ?? PasswordGenerator();
  int _length = 16;
  bool _upper = true;
  bool _lower = true;
  bool _digits = true;
  bool _symbols = true;
  late String _password = _make();

  int get _selectedCount =>
      [_upper, _lower, _digits, _symbols].where((on) => on).length;

  String _make() => _generator.generate(
    length: _length,
    uppercase: _upper,
    lowercase: _lower,
    digits: _digits,
    symbols: _symbols,
  );

  void _apply(VoidCallback change) {
    setState(() {
      change();
      if (_selectedCount > 0) _password = _make();
    });
  }

  void _regenerate() {
    if (_selectedCount == 0) return;
    setState(() => _password = _make());
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final colors =
        Theme.of(context).extension<VaultkitColors>() ?? VaultkitColors.dark;
    final hasTypes = _selectedCount > 0;
    final strength = hasTypes
        ? checkStrength(_password)
        : PasswordStrength.weak;
    final strengthColor = hasTypes
        ? _strengthColor(strength, colors)
        : scheme.error;
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Password generator',
                      style: text.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'GENERATED PASSWORD',
                style: text.labelSmall?.copyWith(
                  letterSpacing: 1.2,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SelectableText(
                  _password,
                  style: text.titleLarge?.copyWith(
                    fontFamily: 'monospace',
                    letterSpacing: 1,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              if (hasTypes)
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: strengthColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${_strengthLabel(strength)} · '
                        'Uses the selected character types',
                        style: text.bodySmall?.copyWith(color: strengthColor),
                      ),
                    ),
                  ],
                )
              else
                Text(
                  'Select at least one character type.',
                  style: text.bodySmall?.copyWith(color: scheme.error),
                ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Text('Password length', style: text.labelLarge),
                  const Spacer(),
                  Text('$_length characters', style: text.bodySmall),
                ],
              ),
              Slider(
                value: _length.toDouble(),
                min: 8,
                max: 32,
                divisions: 24,
                label: '$_length',
                onChanged: (v) => _apply(() => _length = v.round()),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  FilterChip(
                    label: const Text('Uppercase'),
                    selected: _upper,
                    onSelected: (v) => _apply(() => _upper = v),
                  ),
                  FilterChip(
                    label: const Text('Lowercase'),
                    selected: _lower,
                    onSelected: (v) => _apply(() => _lower = v),
                  ),
                  FilterChip(
                    label: const Text('Digits'),
                    selected: _digits,
                    onSelected: (v) => _apply(() => _digits = v),
                  ),
                  FilterChip(
                    label: const Text('Symbols'),
                    selected: _symbols,
                    onSelected: (v) => _apply(() => _symbols = v),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: hasTypes ? _regenerate : null,
                      icon: const Icon(Icons.autorenew),
                      label: const Text('Generate'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: hasTypes
                          ? () => Navigator.of(context).pop(_password)
                          : null,
                      child: const Text('Use password'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _strengthLabel(PasswordStrength strength) => switch (strength) {
    PasswordStrength.weak => 'Weak',
    PasswordStrength.medium => 'Medium',
    PasswordStrength.strong => 'Strong',
  };

  static Color _strengthColor(
    PasswordStrength strength,
    VaultkitColors colors,
  ) => switch (strength) {
    PasswordStrength.weak => colors.weak,
    PasswordStrength.medium => colors.medium,
    PasswordStrength.strong => colors.strong,
  };
}
