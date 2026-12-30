import 'package:material_ui/material_ui.dart';

/// VaultKit design tokens. Dark values match the dark Figma frames and light
/// values match the light Figma frames.
class VaultkitColors {
  // Dark (default) tokens.
  static const background = Color(0xFF0A1220);
  static const surfaceContainer = Color(0xFF111C2E);
  static const surfaceVariant = Color(0xFF1A2840);
  static const primary = Color(0xFF9CC2FF);
  static const primaryContainer = Color(0xFF1B3A66);
  static const onPrimary = Color(0xFF0A2E5C);
  static const textPrimary = Color(0xFFE6ECF7);
  static const textSecondary = Color(0xFFA9B8D0);
  static const outline = Color(0xFF5F7391);
  static const success = Color(0xFF83D6A0);
  static const warning = Color(0xFFF0C36B);
  static const error = Color(0xFFFFB4AB);

  // Light tokens from the Light / 02, 04, 07, 08 and 10 Figma frames.
  static const lightBackground = Color(0xFFF6F9FE);
  static const lightSurfaceContainer = Color(0xFFEAF0FA);
  static const lightSurfaceVariant = Color(0xFFE0E8F4);
  static const lightPrimary = Color(0xFF0F4C9A);
  static const lightPrimaryContainer = Color(0xFFD8E6FB);
  static const lightOnPrimary = Color(0xFFFFFFFF);
  static const lightTextPrimary = Color(0xFF0E1A2B);
  static const lightTextSecondary = Color(0xFF43536B);
  static const lightOutline = Color(0xFF6F7F99);
  static const lightSuccess = Color(0xFF1E7A45);
  static const lightWarning = Color(0xFF8A5A00);
  static const lightError = Color(0xFFBA1A1A);

  // Semantic password-strength colors (dark defaults; use StrengthBar helpers
  // for brightness-aware colors).
  static const weak = error;
  static const medium = warning;
  static const strong = success;

  static Color successOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? success : lightSuccess;

  static Color warningOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? warning : lightWarning;

  static Color errorOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? error : lightError;
}

/// Material 3 light and dark themes. The dark theme is the default and follows
/// the VaultKit design tokens; the light theme mirrors the same components.
class VaultkitTheme {
  const VaultkitTheme._();

  static const seed = Color(0xFF2F5F9E);

  static ThemeData light() => _build(Brightness.light);

  static ThemeData dark() => _build(Brightness.dark);

  static ColorScheme _scheme(Brightness brightness) {
    if (brightness == Brightness.dark) {
      final base = ColorScheme.fromSeed(
        seedColor: VaultkitColors.primary,
        brightness: Brightness.dark,
      );
      return base.copyWith(
        primary: VaultkitColors.primary,
        onPrimary: VaultkitColors.onPrimary,
        primaryContainer: VaultkitColors.primaryContainer,
        onPrimaryContainer: VaultkitColors.primary,
        secondary: VaultkitColors.textSecondary,
        onSecondary: VaultkitColors.background,
        secondaryContainer: VaultkitColors.surfaceVariant,
        onSecondaryContainer: VaultkitColors.textPrimary,
        tertiary: VaultkitColors.success,
        onTertiary: VaultkitColors.background,
        tertiaryContainer: const Color(0xFF1F4D35),
        onTertiaryContainer: VaultkitColors.success,
        error: VaultkitColors.error,
        onError: const Color(0xFF690005),
        errorContainer: const Color(0xFF93000A),
        onErrorContainer: const Color(0xFFFFDAD6),
        surface: VaultkitColors.background,
        onSurface: VaultkitColors.textPrimary,
        onSurfaceVariant: VaultkitColors.textSecondary,
        surfaceDim: VaultkitColors.background,
        surfaceBright: VaultkitColors.surfaceVariant,
        surfaceContainerLowest: VaultkitColors.background,
        surfaceContainerLow: const Color(0xFF0E1728),
        surfaceContainer: VaultkitColors.surfaceContainer,
        surfaceContainerHigh: VaultkitColors.surfaceVariant,
        surfaceContainerHighest: VaultkitColors.surfaceVariant,
        outline: VaultkitColors.outline,
        outlineVariant: const Color(0xFF2A3B55),
        shadow: const Color(0xFF000000),
        scrim: const Color(0xFF000000),
        inverseSurface: VaultkitColors.textPrimary,
        onInverseSurface: VaultkitColors.background,
        inversePrimary: VaultkitColors.primaryContainer,
        surfaceTint: Colors.transparent,
      );
    }
    final base = ColorScheme.fromSeed(
      seedColor: VaultkitColors.lightPrimary,
      brightness: Brightness.light,
    );
    return base.copyWith(
      primary: VaultkitColors.lightPrimary,
      onPrimary: VaultkitColors.lightOnPrimary,
      primaryContainer: VaultkitColors.lightPrimaryContainer,
      onPrimaryContainer: VaultkitColors.lightPrimary,
      secondary: VaultkitColors.lightTextSecondary,
      onSecondary: VaultkitColors.lightBackground,
      secondaryContainer: VaultkitColors.lightSurfaceVariant,
      onSecondaryContainer: VaultkitColors.lightTextPrimary,
      tertiary: VaultkitColors.lightSuccess,
      onTertiary: VaultkitColors.lightBackground,
      tertiaryContainer: const Color(0xFFC8EBD5),
      onTertiaryContainer: VaultkitColors.lightSuccess,
      error: VaultkitColors.lightError,
      onError: Colors.white,
      errorContainer: const Color(0xFFFFDAD6),
      onErrorContainer: const Color(0xFF410002),
      surface: VaultkitColors.lightBackground,
      onSurface: VaultkitColors.lightTextPrimary,
      onSurfaceVariant: VaultkitColors.lightTextSecondary,
      surfaceDim: VaultkitColors.lightSurfaceContainer,
      surfaceBright: VaultkitColors.lightBackground,
      surfaceContainerLowest: VaultkitColors.lightBackground,
      surfaceContainerLow: const Color(0xFFF1F5FD),
      surfaceContainer: VaultkitColors.lightSurfaceContainer,
      surfaceContainerHigh: VaultkitColors.lightSurfaceVariant,
      surfaceContainerHighest: VaultkitColors.lightSurfaceVariant,
      outline: VaultkitColors.lightOutline,
      outlineVariant: const Color(0xFFC7D2E3),
      shadow: const Color(0xFF000000),
      scrim: const Color(0xFF000000),
      inverseSurface: VaultkitColors.lightTextPrimary,
      onInverseSurface: VaultkitColors.lightBackground,
      inversePrimary: VaultkitColors.lightPrimaryContainer,
      surfaceTint: Colors.transparent,
    );
  }

  static TextTheme _textTheme(ColorScheme scheme) {
    final base = Typography.material2021(platform: TargetPlatform.android).black
        .apply(
          fontFamily: 'Roboto',
          bodyColor: scheme.onSurface,
          displayColor: scheme.onSurface,
        );
    return base.copyWith(
      headlineLarge: base.headlineLarge?.copyWith(
        fontSize: 32,
        height: 40 / 32,
        fontWeight: FontWeight.w700,
        letterSpacing: 0,
        color: scheme.onSurface,
      ),
      headlineMedium: base.headlineMedium?.copyWith(
        fontSize: 24,
        height: 32 / 24,
        fontWeight: FontWeight.w500,
        letterSpacing: 0,
        color: scheme.onSurface,
      ),
      headlineSmall: base.headlineSmall?.copyWith(
        fontSize: 24,
        height: 32 / 24,
        fontWeight: FontWeight.w500,
        letterSpacing: 0,
        color: scheme.onSurface,
      ),
      titleLarge: base.titleLarge?.copyWith(
        fontSize: 24,
        height: 32 / 24,
        fontWeight: FontWeight.w500,
        letterSpacing: 0,
        color: scheme.onSurface,
      ),
      titleMedium: base.titleMedium?.copyWith(
        fontSize: 16,
        height: 24 / 16,
        fontWeight: FontWeight.w500,
        letterSpacing: 0,
        color: scheme.onSurface,
      ),
      titleSmall: base.titleSmall?.copyWith(
        fontSize: 14,
        height: 20 / 14,
        fontWeight: FontWeight.w500,
        letterSpacing: 0,
        color: scheme.onSurface,
      ),
      bodyLarge: base.bodyLarge?.copyWith(
        fontSize: 16,
        height: 24 / 16,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        color: scheme.onSurface,
      ),
      bodyMedium: base.bodyMedium?.copyWith(
        fontSize: 14,
        height: 20 / 14,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        color: scheme.onSurface,
      ),
      bodySmall: base.bodySmall?.copyWith(
        fontSize: 12,
        height: 16 / 12,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        color: scheme.onSurfaceVariant,
      ),
      labelLarge: base.labelLarge?.copyWith(
        fontSize: 16,
        height: 24 / 16,
        fontWeight: FontWeight.w500,
        letterSpacing: 0,
      ),
      labelMedium: base.labelMedium?.copyWith(
        fontSize: 12,
        height: 16 / 12,
        fontWeight: FontWeight.w500,
        letterSpacing: 0,
      ),
      labelSmall: base.labelSmall?.copyWith(
        fontSize: 11,
        height: 16 / 11,
        fontWeight: FontWeight.w500,
        letterSpacing: 0,
      ),
    );
  }

  static ThemeData _build(Brightness brightness) {
    final scheme = _scheme(brightness);
    final text = _textTheme(scheme);

    OutlineInputBorder outlineBorder(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color, width: width),
        );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: 'Roboto',
      textTheme: text,
      scaffoldBackgroundColor: scheme.surface,
      canvasColor: scheme.surface,
      iconTheme: IconThemeData(color: scheme.onSurfaceVariant, size: 24),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
        iconTheme: IconThemeData(color: scheme.onSurfaceVariant, size: 24),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: false,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        labelStyle: text.bodySmall,
        floatingLabelStyle: text.bodySmall?.copyWith(color: scheme.primary),
        hintStyle: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
        errorStyle: text.bodySmall?.copyWith(color: scheme.error),
        border: outlineBorder(scheme.outline),
        enabledBorder: outlineBorder(scheme.outline),
        focusedBorder: outlineBorder(scheme.primary, 1.5),
        errorBorder: outlineBorder(scheme.error),
        focusedErrorBorder: outlineBorder(scheme.error, 1.5),
        disabledBorder: outlineBorder(scheme.outline.withValues(alpha: 0.55)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: text.labelLarge,
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          disabledBackgroundColor: scheme.primary.withValues(alpha: 0.38),
          disabledForegroundColor: scheme.onPrimary.withValues(alpha: 0.6),
          elevation: 0,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: text.labelLarge,
          foregroundColor: scheme.primary,
          disabledForegroundColor: scheme.onSurface.withValues(alpha: 0.38),
          side: BorderSide(color: scheme.outline),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: text.labelLarge,
          foregroundColor: scheme.primary,
          disabledForegroundColor: scheme.onSurface.withValues(alpha: 0.38),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titleTextStyle: text.titleLarge?.copyWith(
          fontSize: 20,
          height: 28 / 20,
        ),
        contentTextStyle: text.bodyLarge?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: scheme.surfaceContainer,
        showDragHandle: true,
        dragHandleColor: scheme.onSurfaceVariant.withValues(alpha: 0.4),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.surfaceContainerHigh,
        contentTextStyle: text.bodySmall?.copyWith(color: scheme.onSurface),
        actionTextColor: scheme.primary,
        disabledActionTextColor: scheme.onSurface.withValues(alpha: 0.38),
        elevation: 0,
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        textColor: scheme.onSurface,
        titleTextStyle: text.bodyLarge,
        subtitleTextStyle: text.bodySmall,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
