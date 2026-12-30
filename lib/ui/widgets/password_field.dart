import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import 'vault_icon_button.dart';
import 'vault_text_field.dart';

/// Outlined password input with a show / hide toggle (task 3.5).
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.hintColor,
    this.errorText,
    this.textInputAction,
    this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
    this.validator,
    this.focusNode,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final Color? hintColor;
  final String? errorText;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;
  final String? Function(String?)? validator;
  final FocusNode? focusNode;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) => VaultTextField(
    controller: widget.controller,
    label: widget.label,
    hint: widget.hint,
    hintColor: widget.hintColor,
    obscureText: _hidden,
    keyboardType: TextInputType.visiblePassword,
    textInputAction: widget.textInputAction,
    enableSuggestions: false,
    autocorrect: false,
    onChanged: widget.onChanged,
    onSubmitted: widget.onSubmitted,
    validator: widget.validator,
    focusNode: widget.focusNode,
    autofocus: widget.autofocus,
    errorText: widget.errorText,
    trailing: VaultIconButton(
      tooltip: _hidden ? 'Show password' : 'Hide password',
      icon: _hidden
          ? Symbols.visibility_off_rounded
          : Symbols.visibility_rounded,
      onPressed: () => setState(() => _hidden = !_hidden),
    ),
  );
}
