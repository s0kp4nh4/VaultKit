import 'package:material_ui/material_ui.dart';

/// Semantic colors shared by strength meters, status notes, and warnings.
class VaultkitColors extends ThemeExtension<VaultkitColors> {
  final Color weak;
  final Color medium;
  final Color strong;
  final Color surfaceContainer;
  final Color outline;

  const VaultkitColors({
    required this.weak,
    required this.medium,
    required this.strong,
    required this.surfaceContainer,
    required this.outline,
  });

  static const dark = VaultkitColors(
    weak: Color(0xFFF87171),
    medium: Color(0xFFF59E0B),
    strong: Color(0xFF34D399),
    surfaceContainer: Color(0xFF1A1F26),
    outline: Color(0xFF3A434E),
  );

  static const light = VaultkitColors(
    weak: Color(0xFFDC2626),
    medium: Color(0xFFD97706),
    strong: Color(0xFF059669),
    surfaceContainer: Color(0xFFFFFFFF),
    outline: Color(0xFFD5DCE4),
  );

  @override
  VaultkitColors copyWith({
    Color? weak,
    Color? medium,
    Color? strong,
    Color? surfaceContainer,
    Color? outline,
  }) => VaultkitColors(
    weak: weak ?? this.weak,
    medium: medium ?? this.medium,
    strong: strong ?? this.strong,
    surfaceContainer: surfaceContainer ?? this.surfaceContainer,
    outline: outline ?? this.outline,
  );

  @override
  VaultkitColors lerp(ThemeExtension<VaultkitColors>? other, double t) {
    if (other is! VaultkitColors) return this;
    return VaultkitColors(
      weak: Color.lerp(weak, other.weak, t)!,
      medium: Color.lerp(medium, other.medium, t)!,
      strong: Color.lerp(strong, other.strong, t)!,
      surfaceContainer: Color.lerp(
        surfaceContainer,
        other.surfaceContainer,
        t,
      )!,
      outline: Color.lerp(outline, other.outline, t)!,
    );
  }
}

/// Material 3 light and dark themes (Phase 3).
class VaultkitTheme {
  const VaultkitTheme._();

  static const seed = Color(0xFF0E9F6E);

  static ThemeData light() => _build(Brightness.light, VaultkitColors.light);
  static ThemeData dark() => _build(Brightness.dark, VaultkitColors.dark);

  static ThemeData _build(Brightness brightness, VaultkitColors extra) {
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: brightness == Brightness.dark
          ? const Color(0xFF0F1216)
          : const Color(0xFFF7F9FB),
      extensions: [extra],
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: extra.surfaceContainer,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: extra.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: extra.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48)),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }
}
