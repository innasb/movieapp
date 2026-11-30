import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  // ── Cinematic Noir Palette (Dark) ──
  static const Color gold = Color(0xFFD4A843);
  static const Color goldLight = Color(0xFFF2C35B);
  static const Color steel = Color(0xFF8A95A5);
  static const Color canvasBlack = Color(0xFF0D0D0D);
  static const Color surfaceDark = Color(0xFF161618);
  static const Color surfaceElevated = Color(0xFF1C1C1C);
  static const Color borderSubtle = Color(0x0FFFFFFF); // rgba(255,255,255,0.06)

  // ── Cinematic Luxe Light Palette ──
  static const Color lightCanvas = Color(0xFFF5F1E9);
  static const Color lightSurfaceLow = Color(0xFFF6F3ED);
  static const Color lightSurfaceContainer = Color(0xFFE4DED3);
  static const Color lightSurfaceHigh = Color(0xFFE4DED3);
  static const Color lightSurfaceHighest = Color(0xFFDCD6CC);
  static const Color lightSurfaceDim = Color(0xFFDCDAD4);
  static const Color lightOnSurface = Color(0xFF1C1C18);
  static const Color lightOnSurfaceVariant = Color(0xFF504535);
  static const Color lightOutline = Color(0xFF837563);
  static const Color lightOutlineVariant = Color(0xFFD3CBBF);
  static const Color lightPrimary = Color(0xFFB87808);
  static const Color lightPrimaryContainer = Color(0xFFB87808);
  static const Color lightSecondary = Color(0xFF77583E);
  static const Color lightError = Color(0xFFBA1A1A);

  // ── Theme-aware color helpers ──
  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color canvas(BuildContext context) =>
      isDark(context) ? canvasBlack : lightCanvas;

  static Color surface(BuildContext context) =>
      isDark(context) ? surfaceDark : lightSurfaceContainer;

  static Color surfaceHigh(BuildContext context) =>
      isDark(context) ? surfaceElevated : lightSurfaceHigh;

  static Color textPrimary(BuildContext context) =>
      isDark(context) ? Colors.white : lightOnSurface;

  static Color textSecondary(BuildContext context) =>
      isDark(context) ? steel : lightOnSurfaceVariant;

  static Color accent(BuildContext context) =>
      isDark(context) ? gold : lightPrimaryContainer;

  static Color accentText(BuildContext context) =>
      isDark(context) ? gold : lightPrimary;

  static Color onAccent(BuildContext context) =>
      isDark(context) ? canvasBlack : lightCanvas;

  static Color border(BuildContext context) =>
      isDark(context) ? Colors.white.withOpacity(0.08) : lightOutlineVariant;

  static TextStyle font({
    double? fontSize,
    FontWeight? fontWeight,
    double? letterSpacing,
    double? height,
    Color? color,
  }) {
    return GoogleFonts.spaceGrotesk(
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
      height: height,
      color: color,
    );
  }

  static ThemeData get darkTheme {
    final baseTextTheme = GoogleFonts.spaceGroteskTextTheme(
      const TextTheme(
        titleLarge: TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 26,
          letterSpacing: 2.0,
          color: Colors.white,
        ),
        titleMedium: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 18,
          letterSpacing: 1.5,
          color: Colors.white,
        ),
        bodyLarge: TextStyle(
          fontSize: 16,
          height: 1.6,
          color: Colors.white,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          color: steel,
          height: 1.4,
        ),
        labelSmall: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.4,
          color: steel,
        ),
      ),
    );

    return ThemeData(
      brightness: Brightness.dark,
      fontFamily: GoogleFonts.spaceGrotesk().fontFamily,
      scaffoldBackgroundColor: canvasBlack,
      primaryColor: gold,
      colorScheme: const ColorScheme.dark(
        primary: gold,
        secondary: steel,
        surface: surfaceDark,
        onPrimary: canvasBlack,
        onSecondary: Colors.white,
        onSurface: Colors.white,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: GoogleFonts.spaceGrotesk(
          fontSize: 22,
          fontWeight: FontWeight.bold,
          letterSpacing: 3.0,
          color: gold,
        ),
        iconTheme: const IconThemeData(color: Colors.white70),
      ),
      textTheme: baseTextTheme,
      chipTheme: ChipThemeData(
        backgroundColor: surfaceDark,
        selectedColor: gold,
        secondarySelectedColor: gold,
        labelStyle: const TextStyle(
          color: Colors.white70,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.0,
        ),
        secondaryLabelStyle: const TextStyle(color: canvasBlack),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: BorderSide(color: Colors.white.withOpacity(0.08)),
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: surfaceDark,
        selectedItemColor: gold,
        unselectedItemColor: steel,
        showSelectedLabels: true,
        showUnselectedLabels: false,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
    );
  }

  static ThemeData get lightTheme {
    final baseTextTheme = GoogleFonts.spaceGroteskTextTheme(
      const TextTheme(
        titleLarge: TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 26,
          letterSpacing: 2.0,
          color: lightOnSurface,
        ),
        titleMedium: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 18,
          letterSpacing: 1.5,
          color: lightOnSurface,
        ),
        bodyLarge: TextStyle(
          fontSize: 16,
          height: 1.6,
          color: lightOnSurface,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          color: lightOnSurfaceVariant,
          height: 1.4,
        ),
        labelSmall: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.4,
          color: lightOnSurfaceVariant,
        ),
      ),
    );

    return ThemeData(
      brightness: Brightness.light,
      fontFamily: GoogleFonts.spaceGrotesk().fontFamily,
      scaffoldBackgroundColor: lightCanvas,
      primaryColor: lightPrimaryContainer,
      dividerColor: lightOutlineVariant,
      colorScheme: const ColorScheme.light(
        primary: lightPrimaryContainer,
        onPrimary: lightCanvas,
        primaryContainer: lightPrimaryContainer,
        onPrimaryContainer: Color(0xFF412A00),
        secondary: lightSecondary,
        onSecondary: lightCanvas,
        surface: lightSurfaceContainer,
        onSurface: lightOnSurface,
        onSurfaceVariant: lightOnSurfaceVariant,
        outline: lightOutline,
        outlineVariant: lightOutlineVariant,
        error: lightError,
        onError: lightCanvas,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: GoogleFonts.spaceGrotesk(
          fontSize: 22,
          fontWeight: FontWeight.bold,
          letterSpacing: 3.0,
          color: lightPrimary,
        ),
        iconTheme: const IconThemeData(color: lightOnSurfaceVariant),
      ),
      textTheme: baseTextTheme,
      chipTheme: ChipThemeData(
        backgroundColor: lightSurfaceContainer,
        selectedColor: lightPrimaryContainer,
        secondarySelectedColor: lightPrimaryContainer,
        labelStyle: const TextStyle(
          color: lightOnSurfaceVariant,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.0,
        ),
        secondaryLabelStyle: const TextStyle(color: lightCanvas),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: const BorderSide(color: lightOutlineVariant),
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: lightSurfaceLow,
        selectedItemColor: lightPrimary,
        unselectedItemColor: lightOnSurfaceVariant,
        showSelectedLabels: true,
        showUnselectedLabels: false,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
    );
  }
}
