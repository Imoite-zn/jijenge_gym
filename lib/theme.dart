import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Design tokens. The palette is a rack of competition plates: yellow leads,
/// and red, blue and green are kept for what a muscle does in an exercise.
abstract final class Jijenge {
  static const yellow = Color(0xFFF7C600);
  static const red = Color(0xFFC8362F);
  static const blue = Color(0xFF2B5FC4);
  static const green = Color(0xFF1F9D6B);
  static const ink = Color(0xFF1D1A19);
  static const muted = Color(0xFF625E5A);
  static const line = Color(0xFFD3D0CA);

  /// Bone grey behind every figure. The 3D viewer uses the same colour.
  static const field = Color(0xFFE9E8E4);

  /// Wide, heavy lettering like that cast on iron plates.
  static TextStyle cast(double size) => TextStyle(
    fontFamily: 'Archivo Expanded',
    fontWeight: FontWeight.w800,
    fontSize: size,
    height: 1.08,
    letterSpacing: -size * 0.015,
    color: ink,
  );

  static ThemeData get theme {
    const scheme = ColorScheme.light(
      primary: ink,
      onPrimary: Colors.white,
      secondary: yellow,
      onSecondary: ink,
      secondaryContainer: yellow,
      onSecondaryContainer: ink,
      surface: Colors.white,
      onSurface: ink,
      onSurfaceVariant: muted,
      surfaceContainerHighest: field,
      outline: muted,
      outlineVariant: line,
      error: red,
    );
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
        headlineMedium: cast(28),
        titleLarge: cast(21),
        titleMedium: label,
        bodyLarge: const TextStyle(fontSize: 16, height: 1.45),
        bodyMedium: const TextStyle(fontSize: 15, height: 1.45),
        bodySmall: const TextStyle(fontSize: 13, height: 1.45, color: muted),
      ),
      appBarTheme: AppBarTheme(
        titleTextStyle: cast(21),
        backgroundColor: Colors.white,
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
          side: const BorderSide(color: ink, width: 1.5),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: shape, textStyle: label),
      ),
      chipTheme: ChipThemeData(
        showCheckmark: false,
        backgroundColor: Colors.white,
        selectedColor: ink,
        side: const BorderSide(color: line),
        shape: shape,
        labelStyle: label.copyWith(
          fontSize: 14,
          color: WidgetStateColor.resolveWith(
            (s) => s.contains(WidgetState.selected) ? Colors.white : ink,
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
          borderSide: const BorderSide(color: ink, width: 2),
        ),
      ),
      sliderTheme: const SliderThemeData(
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
          (s) => s.contains(WidgetState.selected) ? ink : Colors.white,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: yellow,
        indicatorShape: shape,
        labelTextStyle: WidgetStatePropertyAll(label.copyWith(fontSize: 13)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ink,
        actionTextColor: yellow,
        contentTextStyle: label.copyWith(fontSize: 15, color: Colors.white),
        shape: shape,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
        ),
      ),
      dividerTheme: const DividerThemeData(color: line, space: 1),
    );
  }
}
