import 'package:material_ui/material_ui.dart';

/// Outlined field matching the Figma 64dp fields: a small label above the
/// value and a 48dp trailing action slot. Supports single-line and multiline.
class VaultTextField extends StatefulWidget {
  const VaultTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.hintColor,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.autocorrect = true,
    this.enableSuggestions = true,
    this.onChanged,
    this.onSubmitted,
    this.validator,
    this.trailing,
    this.focusNode,
    this.autofocus = false,
    this.minLines = 1,
    this.maxLines = 1,
    this.errorText,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final Color? hintColor;
  final bool obscureText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final bool autocorrect;
  final bool enableSuggestions;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final String? Function(String?)? validator;
  final Widget? trailing;
  final FocusNode? focusNode;
  final bool autofocus;
  final int minLines;
  final int maxLines;
  final String? errorText;

  @override
  State<VaultTextField> createState() => _VaultTextFieldState();
}

class _VaultTextFieldState extends State<VaultTextField> {
  FocusNode? _ownedFocus;

  FocusNode get _focus => widget.focusNode ?? (_ownedFocus ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocusChanged);
  }

  @override
  void didUpdateWidget(covariant VaultTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _ownedFocus)?.removeListener(_onFocusChanged);
      _focus.addListener(_onFocusChanged);
    }
  }

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocusChanged);
    _ownedFocus?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final multiline = widget.maxLines != 1 || widget.minLines > 1;
    final labelStyle = text.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    final inputStyle = text.bodyLarge?.copyWith(color: scheme.onSurface);
    final hintStyle = text.bodyLarge?.copyWith(
      color: widget.hintColor ?? scheme.onSurfaceVariant,
    );

    return FormField<String>(
      initialValue: widget.controller.text,
      validator: (_) => widget.validator?.call(widget.controller.text),
      builder: (field) {
        final error = field.errorText ?? widget.errorText;
        final focused = _focus.hasFocus;
        final borderColor = error != null
            ? scheme.error
            : focused
            ? scheme.primary
            : scheme.outline;
        final decoration = BoxDecoration(
          border: Border.all(color: borderColor, width: 1),
          borderRadius: BorderRadius.circular(12),
        );

        final input = TextField(
          controller: widget.controller,
          focusNode: _focus,
          obscureText: widget.obscureText,
          autocorrect: widget.autocorrect && !widget.obscureText,
          enableSuggestions: widget.enableSuggestions && !widget.obscureText,
          keyboardType:
              widget.keyboardType ??
              (multiline ? TextInputType.multiline : null),
          textInputAction: widget.textInputAction,
          textCapitalization: widget.textCapitalization,
          minLines: widget.minLines,
          maxLines: widget.maxLines,
          autofocus: widget.autofocus,
          textAlignVertical: multiline ? TextAlignVertical.top : null,
          cursorColor: scheme.primary,
          style: inputStyle,
          decoration: InputDecoration(
            isCollapsed: true,
            isDense: true,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            errorBorder: InputBorder.none,
            focusedErrorBorder: InputBorder.none,
            disabledBorder: InputBorder.none,
            contentPadding: EdgeInsets.zero,
            hintText: widget.hint,
            hintStyle: hintStyle,
          ),
          onChanged: (value) {
            if (widget.validator != null) {
              field.didChange(value);
              if (field.hasError) field.validate();
            }
            widget.onChanged?.call(value);
          },
          onSubmitted: widget.onSubmitted,
        );

        final Widget box;
        if (multiline) {
          box = Container(
            constraints: const BoxConstraints(minHeight: 104),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: decoration,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(widget.label, style: labelStyle),
                const SizedBox(height: 8),
                input,
              ],
            ),
          );
        } else {
          box = Container(
            height: 64,
            padding: EdgeInsets.only(
              left: 16,
              right: widget.trailing != null ? 8 : 16,
            ),
            decoration: decoration,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.label, style: labelStyle),
                      const SizedBox(height: 2),
                      SizedBox(height: 24, child: input),
                    ],
                  ),
                ),
                if (widget.trailing != null) widget.trailing!,
              ],
            ),
          );
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            box,
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(left: 4, top: 6),
                child: Text(
                  error,
                  style: text.bodySmall?.copyWith(color: scheme.error),
                ),
              ),
          ],
        );
      },
    );
  }
}
