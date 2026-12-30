import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/password_generator.dart';
import '../widgets/password_strength.dart';
import '../widgets/vault_icon_button.dart';

/// Figma 07: password generator bottom sheet (task 5.11).
/// Returns the chosen password, or null when dismissed.
Future<String?> showPasswordGeneratorSheet(BuildContext context) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: false,
    barrierColor: Colors.black.withValues(alpha: 0.64),
    backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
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

  /// The length row opens a compact options dialog so the sheet itself keeps
  /// the exact Figma 07 layout while length and character types stay editable.
  Future<void> _showOptions() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          void update(VoidCallback change) {
            _apply(change);
            setDialogState(() {});
          }

          return AlertDialog(
            title: const Text('Generator options'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Password length',
                        style: Theme.of(dialogContext).textTheme.bodyLarge,
                      ),
                      const Spacer(),
                      Text(
                        '$_length characters',
                        style: Theme.of(dialogContext).textTheme.labelMedium
                            ?.copyWith(
                              color: Theme.of(dialogContext).colorScheme.primary,
                            ),
                      ),
                    ],
                  ),
                  Slider(
                    value: _length.toDouble(),
                    min: 8,
                    max: 32,
                    divisions: 24,
                    label: '$_length',
                    onChanged: (v) => update(() => _length = v.round()),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilterChip(
                        label: const Text('Uppercase'),
                        selected: _upper,
                        onSelected: (v) => update(() => _upper = v),
                      ),
                      FilterChip(
                        label: const Text('Lowercase'),
                        selected: _lower,
                        onSelected: (v) => update(() => _lower = v),
                      ),
                      FilterChip(
                        label: const Text('Digits'),
                        selected: _digits,
                        onSelected: (v) => update(() => _digits = v),
                      ),
                      FilterChip(
                        label: const Text('Symbols'),
                        selected: _symbols,
                        onSelected: (v) => update(() => _symbols = v),
                      ),
                    ],
                  ),
                  if (_selectedCount == 0) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Select at least one character type.',
                      style: Theme.of(dialogContext).textTheme.bodySmall
                          ?.copyWith(
                            color: Theme.of(dialogContext).colorScheme.error,
                          ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Done'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final hasTypes = _selectedCount > 0;
    final allTypes = _selectedCount == 4;
    final strength = hasTypes
        ? checkStrength(_password)
        : PasswordStrength.weak;
    final strengthColor = hasTypes
        ? StrengthBar.colorFor(context, strength)
        : scheme.error;
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 12),
              Center(
                child: Container(
                  width: 32,
                  height: 4,
                  decoration: BoxDecoration(
                    color: scheme.outline,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 48,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Password generator',
                        style: text.titleLarge,
                      ),
                    ),
                    VaultIconButton(
                      icon: Symbols.close_rounded,
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Container(
                height: 72,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'GENERATED PASSWORD',
                      style: text.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    SizedBox(
                      height: 32,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: SelectableText(
                          _password,
                          maxLines: 1,
                          style: text.titleLarge?.copyWith(
                            color: scheme.primary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              if (hasTypes)
                StrengthBar(password: _password)
              else
                const SizedBox(height: 32),
              const SizedBox(height: 8),
              InkWell(
                onTap: _showOptions,
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  height: 24,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Password length',
                          style: text.bodyLarge?.copyWith(
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                      Text(
                        '$_length characters',
                        style: text.labelMedium?.copyWith(
                          color: scheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 48,
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: hasTypes ? _regenerate : null,
                        child: const Text('Generate'),
                      ),
                    ),
                    const SizedBox(width: 8),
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
              ),
              const SizedBox(height: 8),
              Text(
                hasTypes
                    ? '${_strengthLabel(strength)} · '
                          '${allTypes ? 'Uses all selected character types' : 'Uses selected character types'}'
                    : 'Select at least one character type.',
                style: text.bodySmall?.copyWith(color: strengthColor),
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
}
