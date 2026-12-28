import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Design tokens. The palette is a rack of competition plates: yellow leads,
/// and red, blue and green are kept for what a muscle does in an exercise
/// (see MuscleRole).
abstract final class Jijenge {
  static const yellow = Color(0xFFF7C600);

  /// Text on yellow, in both themes.
  static const onYellow = Color(0xFF1D1A19);

  /// Wide, heavy lettering like that cast on iron plates.
  static TextStyle cast(double size, Color color) => TextStyle(
    fontFamily: 'Archivo Expanded',
    fontWeight: FontWeight.w800,
    fontSize: size,
    height: 1.08,
    letterSpacing: -size * 0.015,
    color: color,
  );

  static final light = _build(
    const ColorScheme.light(
      primary: Color(0xFF1D1A19),
      onPrimary: Colors.white,
      surface: Colors.white,
      onSurface: Color(0xFF1D1A19),
      onSurfaceVariant: Color(0xFF625E5A),
      surfaceContainerHighest: Color(0xFFE9E8E4),
      outline: Color(0xFF625E5A),
      outlineVariant: Color(0xFFD3D0CA),
      secondary: yellow,
      onSecondary: onYellow,
      secondaryContainer: yellow,
      onSecondaryContainer: onYellow,
      error: Color(0xFFB02A24),
    ),
  );

  static final dark = _build(
    const ColorScheme.dark(
      primary: Color(0xFFF2F0EC),
      onPrimary: Color(0xFF1D1A19),
      surface: Color(0xFF1A1918),
      onSurface: Color(0xFFF2F0EC),
      onSurfaceVariant: Color(0xFFB3AEA8),
      surfaceContainerHighest: Color(0xFF2B2927),
      outline: Color(0xFFB3AEA8),
      outlineVariant: Color(0xFF45413E),
      secondary: yellow,
      onSecondary: onYellow,
      secondaryContainer: yellow,
      onSecondaryContainer: onYellow,
      error: Color(0xFFFF8A80),
    ),
  );

  static ThemeData _build(ColorScheme scheme) {
    final AppColors(:ink, :page, :field, :line, :muted) = AppColors._(scheme);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(6),
    );
    const label = TextStyle(
      fontFamily: 'Archivo',
      fontWeight: FontWeight.w600,
      fontSize: 16,
    );
    return ThemeData(
      colorScheme: scheme,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
      fontFamily: 'Archivo',
      textTheme: TextTheme(
        headlineMedium: cast(28, ink),
        titleLarge: cast(21, ink),
        titleMedium: label,
        bodyLarge: TextStyle(fontSize: 16, height: 1.45),
        bodyMedium: TextStyle(fontSize: 15, height: 1.45),
        bodySmall: TextStyle(fontSize: 13, height: 1.45, color: muted),
      ),
      appBarTheme: AppBarTheme(
        titleTextStyle: cast(21, ink),
        backgroundColor: page,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: 20,
      ),
      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder: (_) => const Icon(LucideIcons.arrowLeft),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: 22),
          shape: shape,
          textStyle: label,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: shape,
          textStyle: label,
          side: BorderSide(color: ink, width: 1.5),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: shape, textStyle: label),
      ),
      chipTheme: ChipThemeData(
        showCheckmark: false,
        backgroundColor: page,
        selectedColor: ink,
        side: BorderSide(color: line),
        shape: shape,
        labelStyle: label.copyWith(
          fontSize: 14,
          color: WidgetStateColor.resolveWith(
            (s) => s.contains(WidgetState.selected) ? page : ink,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: field,
        border: UnderlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide.none,
        ),
        focusedBorder: UnderlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide(color: ink, width: 2),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: ink,
        padding: EdgeInsets.symmetric(vertical: 14),
        inactiveTrackColor: line,
        thumbColor: ink,
        activeTickMarkColor: Colors.transparent,
        inactiveTickMarkColor: Colors.transparent,
        valueIndicatorColor: ink,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? yellow : muted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? ink : page,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: page,
        surfaceTintColor: Colors.transparent,
        indicatorColor: yellow,
        indicatorShape: shape,
        labelTextStyle: WidgetStatePropertyAll(label.copyWith(fontSize: 13)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: page,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
        ),
      ),
      dividerTheme: DividerThemeData(color: line, space: 1),
    );
  }
}

/// The colours that change between the light and dark theme.
class AppColors {
  const AppColors._(this._scheme);

  final ColorScheme _scheme;

  Color get ink => _scheme.onSurface;
  Color get page => _scheme.surface;
  Color get muted => _scheme.onSurfaceVariant;
  Color get line => _scheme.outlineVariant;

  /// Backdrop of every figure. The 3D viewer uses the same colour.
  Color get field => _scheme.surfaceContainerHighest;

  bool get isDark => _scheme.brightness == Brightness.dark;
}

extension AppColorsOf on BuildContext {
  AppColors get colors => AppColors._(Theme.of(this).colorScheme);
}
