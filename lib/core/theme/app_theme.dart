import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

class AppColors {
  static const background = Color(0xFF0A0A0C);
  static const surface = Color(0xFF16171A);
  static const surfaceVariant = Color(0xFF1E2024);
  static const primary = Color(0xFF45EBA5);
  static const primaryPressed = Color(0xFF38BDF8);
  static const rose = Color(0xFFF472B6);
  static const magenta = Color(0xFFEC4899);
  static const secondary = Color(0xFFF5F6F8);
  static const textMuted = Color(0xFF8A8F99);
  static const border = Color(0xFF272A30);
  static const fieldBorder = Color(0xFF2C3038);
  static const olive = Color(0xFF45EBA5);
  static const solar = Color(0xFFFACC15);
  static const solarSurface = Color(0xFF2B2414);
  static const solarText = Color(0xFF0A0A0C);
  static const sky = Color(0xFF38BDF8);
  static const skySurface = Color(0xFF12222B);
  static const terracotta = rose;
  static const terracottaLight = magenta;
  static const slate = Color(0xFF1F2126);
  static const danger = Color(0xFFF43F5E);
  static const dangerSurface = Color(0xFF2B141A);
  static const mintSurface = Color(0xFF13251F);
  static const lilacSurface = Color(0xFF2B1723);
  static const roseSurface = Color(0xFF2B1925);
  static const blueSurface = Color(0xFF12202B);
  static const peachSurface = Color(0xFF2B1925);
  static const mapSurface = Color(0xFF121316);
}

ThemeData buildAppTheme() {
  final colorScheme = const ColorScheme.dark(
    primary: AppColors.primary,
    onPrimary: AppColors.background,
    secondary: AppColors.solar,
    tertiary: AppColors.sky,
    onSecondary: AppColors.background,
    onTertiary: AppColors.background,
    surface: AppColors.surface,
    onSurface: AppColors.secondary,
    error: AppColors.danger,
    onError: Colors.white,
    brightness: Brightness.dark,
  );

  final baseTextTheme = TextTheme(
    displayLarge: GoogleFonts.plusJakartaSans(
      fontSize: 44,
      fontWeight: FontWeight.w800,
      letterSpacing: -1,
      color: AppColors.secondary,
      fontFeatures: const [FontFeature.tabularFigures()],
    ),
    headlineMedium: GoogleFonts.plusJakartaSans(
      fontSize: 28,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.5,
      color: AppColors.secondary,
    ),
    titleLarge: GoogleFonts.plusJakartaSans(
      fontSize: 20,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.3,
      color: AppColors.secondary,
    ),
    titleMedium: GoogleFonts.plusJakartaSans(
      fontSize: 16,
      fontWeight: FontWeight.w800,
      color: AppColors.secondary,
    ),
    bodyLarge: GoogleFonts.inter(
      fontSize: 16,
      height: 1.4,
      color: AppColors.secondary,
    ),
    bodyMedium: GoogleFonts.inter(
      fontSize: 14,
      height: 1.4,
      color: AppColors.secondary,
    ),
    labelLarge: GoogleFonts.inter(
      fontSize: 14,
      fontWeight: FontWeight.w800,
      color: AppColors.secondary,
    ),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: AppColors.background,
    textTheme: baseTextTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.secondary,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: GoogleFonts.plusJakartaSans(
        fontSize: 22,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.5,
        color: AppColors.secondary,
      ),
    ),
    cardTheme: CardThemeData(
      color: AppColors.surface.withValues(alpha: 0.55),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: AppColors.border, width: 1),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surfaceVariant,
      floatingLabelBehavior: FloatingLabelBehavior.auto,
      labelStyle: GoogleFonts.manrope(color: AppColors.textMuted),
      hintStyle: GoogleFonts.manrope(color: AppColors.textMuted),
      prefixIconColor: AppColors.primary,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.fieldBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.fieldBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: AppColors.primaryPressed,
          width: 1.8,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.danger, width: 2),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 52),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.background,
        disabledBackgroundColor: AppColors.surfaceVariant,
        disabledForegroundColor: AppColors.textMuted,
        textStyle: GoogleFonts.manrope(
          fontSize: 14,
          fontWeight: FontWeight.w800,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 50),
        foregroundColor: AppColors.primary,
        side: const BorderSide(color: AppColors.primary),
        textStyle: GoogleFonts.manrope(
          fontSize: 14,
          fontWeight: FontWeight.w800,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.terracotta,
        foregroundColor: AppColors.surface,
        elevation: 0,
        minimumSize: const Size(0, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primary,
        textStyle: GoogleFonts.manrope(
          fontSize: 14,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
    dividerColor: AppColors.border,
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? AppColors.secondary
            : AppColors.surface,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? AppColors.primary
            : AppColors.border,
      ),
    ),
  );
}
