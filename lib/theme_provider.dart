import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'services/widget_data_service.dart';

/// Central design tokens for the app's "Sanctuary" theme (see stitch design
/// export: DESIGN.md). Nothing outside this file should hardcode a Color —
/// widgets read everything via Theme.of(context).
class AppColors {
  AppColors._();

  // --- Light (verbatim from DESIGN.md) ---
  static const lightPrimary = Color(0xFF003527);
  static const lightOnPrimary = Color(0xFFFFFFFF);
  static const lightPrimaryContainer = Color(0xFF064E3B); // "Primary Emerald"
  static const lightOnPrimaryContainer = Color(0xFF80BEA6);
  static const lightSecondary = Color(0xFF735C00);
  static const lightOnSecondary = Color(0xFFFFFFFF);
  static const lightSecondaryContainer = Color(0xFFFED65B); // visible gold surface
  static const lightOnSecondaryContainer = Color(0xFF745C00);
  static const lightTertiary = Color(0xFF003436);
  static const lightOnTertiary = Color(0xFFFFFFFF);
  static const lightTertiaryContainer = Color(0xFF004C50);
  static const lightOnTertiaryContainer = Color(0xFF52C1C8);
  static const lightError = Color(0xFFBA1A1A);
  static const lightOnError = Color(0xFFFFFFFF);
  static const lightErrorContainer = Color(0xFFFFDAD6);
  static const lightOnErrorContainer = Color(0xFF93000A);
  static const lightSurface = Color(0xFFF9F9F8);
  static const lightOnSurface = Color(0xFF1A1C1C);
  static const lightSurfaceContainerLowest = Color(0xFFFFFFFF);
  static const lightSurfaceContainerLow = Color(0xFFF3F4F3);
  static const lightSurfaceContainer = Color(0xFFEEEEED);
  static const lightSurfaceContainerHigh = Color(0xFFE8E8E7);
  static const lightSurfaceContainerHighest = Color(0xFFE2E2E2);
  static const lightOutline = Color(0xFF707974);
  static const lightOutlineVariant = Color(0xFFBFC9C3);
  static const lightInverseSurface = Color(0xFF2F3130);
  static const lightOnInverseSurface = Color(0xFFF1F1F0);
  static const lightInversePrimary = Color(0xFF95D3BA);

  // --- Dark (derived from DESIGN.md's M3 "fixed" roles + surface-dark) ---
  static const darkPrimary = Color(0xFF95D3BA); // = light inversePrimary
  static const darkOnPrimary = Color(0xFF002117); // = on-primary-fixed
  static const darkPrimaryContainer = Color(0xFF0B513D); // = on-primary-fixed-variant
  static const darkOnPrimaryContainer = Color(0xFFB0F0D6); // = primary-fixed
  static const darkSecondary = Color(0xFFE9C349); // = secondary-fixed-dim
  static const darkOnSecondary = Color(0xFF241A00); // = on-secondary-fixed
  static const darkSecondaryContainer = Color(0xFF574500); // = on-secondary-fixed-variant
  static const darkOnSecondaryContainer = Color(0xFFFFE088); // = secondary-fixed
  static const darkTertiary = Color(0xFF6AD7DE); // = tertiary-fixed-dim
  static const darkOnTertiary = Color(0xFF002022); // = on-tertiary-fixed
  static const darkTertiaryContainer = Color(0xFF004F53); // = on-tertiary-fixed-variant
  static const darkOnTertiaryContainer = Color(0xFF88F3FA); // = tertiary-fixed
  static const darkError = Color(0xFFFFB4AB);
  static const darkOnError = Color(0xFF690005);
  static const darkErrorContainer = Color(0xFF93000A);
  static const darkOnErrorContainer = Color(0xFFFFDAD6);
  static const darkSurface = Color(0xFF022C22); // "Deep Near-Black Green"
  static const darkOnSurface = Color(0xFFE1E3E0);
  static const darkSurfaceContainerLowest = Color(0xFF001A14);
  static const darkSurfaceContainerLow = Color(0xFF07281F);
  static const darkSurfaceContainer = Color(0xFF0C3226);
  static const darkSurfaceContainerHigh = Color(0xFF163D30);
  static const darkSurfaceContainerHighest = Color(0xFF20493B);
  static const darkOutline = Color(0xFF8A9590);
  static const darkOutlineVariant = Color(0xFF404944);
  static const darkInverseSurface = Color(0xFFE2E2E2);
  static const darkOnInverseSurface = Color(0xFF1A1C1C);
  static const darkInversePrimary = Color(0xFF2B6954);

  /// Brand gold, distinct from the M3 secondary role - used per DESIGN.md for
  /// CTAs, the current-prayer glow, and ornamental iconography.
  static const gold = Color(0xFFD4AF37);
  static const sandMuted = Color(0xFFE7E5E4); // card hairline border (light)
  static const calligraphyInk = Color(0xFF111827);
}

class AppThemeProvider extends ChangeNotifier {
  static const _prefsKey = 'app_theme_mode'; // 'system' | 'light' | 'dark'

  ThemeMode _mode = ThemeMode.system;
  ThemeMode get themeMode => _mode;

  AppThemeProvider() {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final v = prefs.getString(_prefsKey);
      switch (v) {
        case 'light':
          _mode = ThemeMode.light;
          break;
        case 'dark':
          _mode = ThemeMode.dark;
          break;
        default:
          _mode = ThemeMode.system;
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_mode == mode) return;
    _mode = mode;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      final v = mode == ThemeMode.system
          ? 'system'
          : (mode == ThemeMode.dark ? 'dark' : 'light');
      await prefs.setString(_prefsKey, v);
      if (defaultTargetPlatform == TargetPlatform.android) {
        await WidgetDataService.refreshWidgets();
      }
    } catch (_) {}
  }

  ThemeData get lightTheme => _buildTheme(
        brightness: Brightness.light,
        colorScheme: const ColorScheme(
          brightness: Brightness.light,
          primary: AppColors.lightPrimary,
          onPrimary: AppColors.lightOnPrimary,
          primaryContainer: AppColors.lightPrimaryContainer,
          onPrimaryContainer: AppColors.lightOnPrimaryContainer,
          secondary: AppColors.lightSecondary,
          onSecondary: AppColors.lightOnSecondary,
          secondaryContainer: AppColors.lightSecondaryContainer,
          onSecondaryContainer: AppColors.lightOnSecondaryContainer,
          tertiary: AppColors.lightTertiary,
          onTertiary: AppColors.lightOnTertiary,
          tertiaryContainer: AppColors.lightTertiaryContainer,
          onTertiaryContainer: AppColors.lightOnTertiaryContainer,
          error: AppColors.lightError,
          onError: AppColors.lightOnError,
          errorContainer: AppColors.lightErrorContainer,
          onErrorContainer: AppColors.lightOnErrorContainer,
          surface: AppColors.lightSurface,
          onSurface: AppColors.lightOnSurface,
          surfaceContainerLowest: AppColors.lightSurfaceContainerLowest,
          surfaceContainerLow: AppColors.lightSurfaceContainerLow,
          surfaceContainer: AppColors.lightSurfaceContainer,
          surfaceContainerHigh: AppColors.lightSurfaceContainerHigh,
          surfaceContainerHighest: AppColors.lightSurfaceContainerHighest,
          outline: AppColors.lightOutline,
          outlineVariant: AppColors.lightOutlineVariant,
          inverseSurface: AppColors.lightInverseSurface,
          onInverseSurface: AppColors.lightOnInverseSurface,
          inversePrimary: AppColors.lightInversePrimary,
        ),
        scaffoldBackground: AppColors.lightSurface,
      );

  ThemeData get darkTheme => _buildTheme(
        brightness: Brightness.dark,
        colorScheme: const ColorScheme(
          brightness: Brightness.dark,
          primary: AppColors.darkPrimary,
          onPrimary: AppColors.darkOnPrimary,
          primaryContainer: AppColors.darkPrimaryContainer,
          onPrimaryContainer: AppColors.darkOnPrimaryContainer,
          secondary: AppColors.darkSecondary,
          onSecondary: AppColors.darkOnSecondary,
          secondaryContainer: AppColors.darkSecondaryContainer,
          onSecondaryContainer: AppColors.darkOnSecondaryContainer,
          tertiary: AppColors.darkTertiary,
          onTertiary: AppColors.darkOnTertiary,
          tertiaryContainer: AppColors.darkTertiaryContainer,
          onTertiaryContainer: AppColors.darkOnTertiaryContainer,
          error: AppColors.darkError,
          onError: AppColors.darkOnError,
          errorContainer: AppColors.darkErrorContainer,
          onErrorContainer: AppColors.darkOnErrorContainer,
          surface: AppColors.darkSurface,
          onSurface: AppColors.darkOnSurface,
          surfaceContainerLowest: AppColors.darkSurfaceContainerLowest,
          surfaceContainerLow: AppColors.darkSurfaceContainerLow,
          surfaceContainer: AppColors.darkSurfaceContainer,
          surfaceContainerHigh: AppColors.darkSurfaceContainerHigh,
          surfaceContainerHighest: AppColors.darkSurfaceContainerHighest,
          outline: AppColors.darkOutline,
          outlineVariant: AppColors.darkOutlineVariant,
          inverseSurface: AppColors.darkInverseSurface,
          onInverseSurface: AppColors.darkOnInverseSurface,
          inversePrimary: AppColors.darkInversePrimary,
        ),
        scaffoldBackground: AppColors.darkSurface,
      );

  ThemeData _buildTheme({
    required Brightness brightness,
    required ColorScheme colorScheme,
    required Color scaffoldBackground,
  }) {
    final base = ThemeData(colorScheme: colorScheme, useMaterial3: true, brightness: brightness);

    // Montserrat for headings/numerals (geometric, authoritative), Inter for
    // functional UI text/labels (maximum legibility) - per DESIGN.md.
    final headlineFont = GoogleFonts.montserratTextTheme(base.textTheme);
    final bodyFont = GoogleFonts.interTextTheme(base.textTheme);
    final textTheme = bodyFont
        .copyWith(
          displayLarge: headlineFont.displayLarge,
          displayMedium: headlineFont.displayMedium,
          displaySmall: headlineFont.displaySmall,
          headlineLarge: headlineFont.headlineLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.4),
          headlineMedium: headlineFont.headlineMedium?.copyWith(fontWeight: FontWeight.w600),
          headlineSmall: headlineFont.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
          titleLarge: headlineFont.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          titleMedium: headlineFont.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        )
        .apply(bodyColor: colorScheme.onSurface, displayColor: colorScheme.onSurface);

    final cardBorderColor = brightness == Brightness.light
        ? AppColors.sandMuted
        : colorScheme.outlineVariant.withValues(alpha: 0.3);

    return base.copyWith(
      scaffoldBackgroundColor: scaffoldBackground,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: scaffoldBackground,
        foregroundColor: colorScheme.primary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: colorScheme.primary),
        actionsIconTheme: IconThemeData(color: colorScheme.primary),
        titleTextStyle: textTheme.titleLarge?.copyWith(color: colorScheme.primary),
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surfaceContainerLow,
        elevation: 1,
        margin: const EdgeInsets.symmetric(vertical: 6),
        shadowColor: colorScheme.primaryContainer.withValues(alpha: 0.15),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16), // "Primary Containers: 16px corner radius"
          side: BorderSide(color: cardBorderColor, width: 0.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colorScheme.primaryContainer,
          foregroundColor: colorScheme.onPrimary,
          disabledBackgroundColor: colorScheme.onSurface.withValues(alpha: 0.12),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          elevation: 0,
          textStyle: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
          shape: const StadiumBorder(), // fully rounded / pill-shaped per spec
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.gold,
          side: const BorderSide(color: AppColors.gold, width: 1.5),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: const StadiumBorder(),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colorScheme.primary,
          shape: const StadiumBorder(),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceContainerHigh,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppColors.gold, width: 1.6),
        ),
        labelStyle: textTheme.bodyMedium,
        hintStyle: textTheme.bodyMedium?.copyWith(color: colorScheme.onSurface.withValues(alpha: 0.45)),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: colorScheme.surfaceContainerLowest,
        selectedItemColor: colorScheme.primary,
        unselectedItemColor: colorScheme.onSurface.withValues(alpha: 0.5),
        showUnselectedLabels: true,
        type: BottomNavigationBarType.fixed,
        elevation: 8,
        selectedLabelStyle: textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colorScheme.surfaceContainerLowest,
        indicatorColor: AppColors.gold.withValues(alpha: 0.22),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelMedium?.copyWith(
            color: selected ? colorScheme.primary : colorScheme.onSurface.withValues(alpha: 0.6),
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          );
        }),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colorScheme.primaryContainer,
        circularTrackColor: colorScheme.primaryContainer.withValues(alpha: 0.15),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? colorScheme.primaryContainer : colorScheme.outline),
        trackColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected)
            ? colorScheme.primaryContainer.withValues(alpha: 0.4)
            : colorScheme.onSurface.withValues(alpha: 0.12)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: colorScheme.surfaceContainerLowest,
          selectedForegroundColor: colorScheme.onSurface,
          foregroundColor: colorScheme.onSurface.withValues(alpha: 0.6),
          side: BorderSide(color: colorScheme.outline.withValues(alpha: 0.3)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: colorScheme.surfaceContainerHigh,
        selectedColor: AppColors.gold.withValues(alpha: 0.25),
        labelStyle: textTheme.labelMedium?.copyWith(color: colorScheme.onSurface),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant.withValues(alpha: 0.4),
        thickness: 1,
        space: 24,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colorScheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: colorScheme.inverseSurface,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: colorScheme.onInverseSurface),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: colorScheme.primary,
        titleTextStyle: textTheme.bodyLarge,
        subtitleTextStyle: textTheme.bodySmall?.copyWith(color: colorScheme.onSurface.withValues(alpha: 0.6)),
        tileColor: colorScheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      iconTheme: IconThemeData(color: colorScheme.onSurface.withValues(alpha: 0.8)),
      splashFactory: InkRipple.splashFactory,
    );
  }
}
