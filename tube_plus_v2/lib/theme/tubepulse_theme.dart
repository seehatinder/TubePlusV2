import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// TubePulse color tokens and Material 3 themes ("Obsidian Studio" & "Studio Crisp").
abstract final class TubePulseColors {
  // Dark Theme ("Obsidian Studio", default)
  static const Color darkPrimary = Color(0xFFFF3B5C);
  static const Color darkOnPrimary = Color(0xFFFFFFFF);
  static const Color darkSecondary = Color(0xFF00E5C7);
  static const Color darkOnSecondary = Color(0xFF06201C);
  static const Color darkTertiary = Color(0xFFFFB547);
  static const Color darkBackground = Color(0xFF0E1017);
  static const Color darkSurface = Color(0xFF141722);
  static const Color darkSurfaceContainer = Color(0xFF1C2030);
  static const Color darkSurfaceContainerHigh = Color(0xFF252A3D);
  static const Color darkOutline = Color(0xFF333952);
  static const Color darkOutlineVariant = Color(0xFF23283B);
  static const Color darkOnSurface = Color(0xFFF3F5FA);
  static const Color darkOnSurfaceVariant = Color(0xFFA0A8C0);
  static const Color darkError = Color(0xFFFF5A65);

  // Light Theme ("Studio Crisp")
  static const Color lightPrimary = Color(0xFFD91E43);
  static const Color lightOnPrimary = Color(0xFFFFFFFF);
  static const Color lightSecondary = Color(0xFF007A6A);
  static const Color lightOnSecondary = Color(0xFFFFFFFF);
  static const Color lightTertiary = Color(0xFFB36B00);
  static const Color lightBackground = Color(0xFFF6F7FB);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceContainer = Color(0xFFECEFF7);
  static const Color lightSurfaceContainerHigh = Color(0xFFE2E6F2);
  static const Color lightOutline = Color(0xFFD0D6E6);
  static const Color lightOutlineVariant = Color(0xFFE4E8F2);
  static const Color lightOnSurface = Color(0xFF111420);
  static const Color lightOnSurfaceVariant = Color(0xFF535B73);
  static const Color lightError = Color(0xFFBA1A2B);
}

abstract final class TubePulseTheme {
  static ThemeData dark() {
    const colorScheme = ColorScheme.dark(
      primary: TubePulseColors.darkPrimary,
      onPrimary: TubePulseColors.darkOnPrimary,
      primaryContainer: Color(0xFF4A1525),
      onPrimaryContainer: Color(0xFFFFD9E0),
      secondary: TubePulseColors.darkSecondary,
      onSecondary: TubePulseColors.darkOnSecondary,
      secondaryContainer: Color(0xFF0A3832),
      onSecondaryContainer: Color(0xFFB2FFF2),
      tertiary: TubePulseColors.darkTertiary,
      onTertiary: Color(0xFF261700),
      tertiaryContainer: Color(0xFF3B2809),
      onTertiaryContainer: Color(0xFFFFDFB0),
      surface: TubePulseColors.darkSurface,
      onSurface: TubePulseColors.darkOnSurface,
      onSurfaceVariant: TubePulseColors.darkOnSurfaceVariant,
      surfaceContainerLowest: TubePulseColors.darkBackground,
      surfaceContainerLow: TubePulseColors.darkSurface,
      surfaceContainer: TubePulseColors.darkSurfaceContainer,
      surfaceContainerHigh: TubePulseColors.darkSurfaceContainerHigh,
      surfaceContainerHighest: Color(0xFF2E344B),
      outline: TubePulseColors.darkOutline,
      outlineVariant: TubePulseColors.darkOutlineVariant,
      error: TubePulseColors.darkError,
      onError: Color(0xFFFFFFFF),
      errorContainer: Color(0xFF4B141D),
      onErrorContainer: Color(0xFFFFDADC),
    );

    return _buildTheme(
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackground: TubePulseColors.darkBackground,
    );
  }

  static ThemeData light() {
    const colorScheme = ColorScheme.light(
      primary: TubePulseColors.lightPrimary,
      onPrimary: TubePulseColors.lightOnPrimary,
      primaryContainer: Color(0xFFFFD9DF),
      onPrimaryContainer: Color(0xFF400010),
      secondary: TubePulseColors.lightSecondary,
      onSecondary: TubePulseColors.lightOnSecondary,
      secondaryContainer: Color(0xFFC2F5EC),
      onSecondaryContainer: Color(0xFF00201B),
      tertiary: TubePulseColors.lightTertiary,
      onTertiary: Color(0xFFFFFFFF),
      tertiaryContainer: Color(0xFFFFE4BE),
      onTertiaryContainer: Color(0xFF2E1A00),
      surface: TubePulseColors.lightSurface,
      onSurface: TubePulseColors.lightOnSurface,
      onSurfaceVariant: TubePulseColors.lightOnSurfaceVariant,
      surfaceContainerLowest: TubePulseColors.lightSurface,
      surfaceContainerLow: TubePulseColors.lightBackground,
      surfaceContainer: TubePulseColors.lightSurfaceContainer,
      surfaceContainerHigh: TubePulseColors.lightSurfaceContainerHigh,
      surfaceContainerHighest: Color(0xFFD6DCEB),
      outline: TubePulseColors.lightOutline,
      outlineVariant: TubePulseColors.lightOutlineVariant,
      error: TubePulseColors.lightError,
      onError: Color(0xFFFFFFFF),
      errorContainer: Color(0xFFFFDAD9),
      onErrorContainer: Color(0xFF410008),
    );

    return _buildTheme(
      brightness: Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackground: TubePulseColors.lightBackground,
    );
  }

  static ThemeData _buildTheme({
    required Brightness brightness,
    required ColorScheme colorScheme,
    required Color scaffoldBackground,
  }) {
    final textTheme = TextTheme(
      displayLarge: GoogleFonts.spaceGrotesk(
        fontSize: 57,
        fontWeight: FontWeight.w700,
        color: colorScheme.onSurface,
      ),
      displayMedium: GoogleFonts.spaceGrotesk(
        fontSize: 45,
        fontWeight: FontWeight.w700,
        color: colorScheme.onSurface,
      ),
      displaySmall: GoogleFonts.spaceGrotesk(
        fontSize: 36,
        fontWeight: FontWeight.w700,
        color: colorScheme.onSurface,
      ),
      headlineLarge: GoogleFonts.spaceGrotesk(
        fontSize: 32,
        fontWeight: FontWeight.w700,
        color: colorScheme.onSurface,
      ),
      headlineMedium: GoogleFonts.spaceGrotesk(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        color: colorScheme.onSurface,
      ),
      headlineSmall: GoogleFonts.spaceGrotesk(
        fontSize: 22,
        fontWeight: FontWeight.w600,
        color: colorScheme.onSurface,
      ),
      titleLarge: GoogleFonts.spaceGrotesk(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: colorScheme.onSurface,
      ),
      titleMedium: GoogleFonts.plusJakartaSans(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: colorScheme.onSurface,
      ),
      titleSmall: GoogleFonts.plusJakartaSans(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: colorScheme.onSurface,
      ),
      bodyLarge: GoogleFonts.plusJakartaSans(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        color: colorScheme.onSurface,
      ),
      bodyMedium: GoogleFonts.plusJakartaSans(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: colorScheme.onSurface,
      ),
      bodySmall: GoogleFonts.plusJakartaSans(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: colorScheme.onSurfaceVariant,
      ),
      labelLarge: GoogleFonts.spaceGrotesk(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: colorScheme.onSurface,
      ),
      labelMedium: GoogleFonts.jetBrainsMono(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: colorScheme.onSurfaceVariant,
      ),
      labelSmall: GoogleFonts.jetBrainsMono(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.4,
        color: colorScheme.onSurfaceVariant,
      ),
    );

    final navLabelStyle = GoogleFonts.jetBrainsMono(
      fontSize: 11,
      fontWeight: FontWeight.w600,
      letterSpacing: 0,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBackground,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: scaffoldBackground,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colorScheme.surfaceContainer,
        indicatorColor: colorScheme.primary.withValues(alpha: 0.16),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: colorScheme.primary);
          }
          return IconThemeData(color: colorScheme.onSurfaceVariant);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return navLabelStyle.copyWith(color: colorScheme.onSurface);
          }
          return navLabelStyle.copyWith(color: colorScheme.onSurfaceVariant);
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: colorScheme.surfaceContainer,
        indicatorColor: colorScheme.primary.withValues(alpha: 0.16),
        selectedIconTheme: IconThemeData(color: colorScheme.primary),
        unselectedIconTheme: IconThemeData(color: colorScheme.onSurfaceVariant),
        selectedLabelTextStyle: navLabelStyle.copyWith(
          color: colorScheme.onSurface,
        ),
        unselectedLabelTextStyle: navLabelStyle.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: colorScheme.surfaceContainer,
        selectedColor: colorScheme.primaryContainer,
        side: BorderSide(color: colorScheme.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        labelStyle: textTheme.labelMedium,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: colorScheme.surfaceContainerHigh,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurface,
        ),
        actionTextColor: colorScheme.secondary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colorScheme.surfaceContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
    );
  }
}
