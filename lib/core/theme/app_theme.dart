import 'package:flutter/material.dart';

class AppTheme {
  // Brand Colors
  /// Primary brand color optimized for high accessibility contrast.
  /// #0072A8 provides a 5.23:1 contrast ratio against pure white text, exceeding WCAG AA (4.5:1).
  static const Color primaryColor = Color(0xFF0072A8);
  /// Vibrant accent blue preserved for graphical indicators or secondary accents.
  static const Color primaryAccent = Color(0xFF00ADEE);
  static const Color secondaryColor = Color(0xFF006699);
  static const Color accentColor = Color(0xFFFF5252); // Soft Red for alerts

  static const Color lightBg = Color(0xFFF8FAFC);
  static const Color darkBg = Color(0xFF0F172A); // Modern Dark Blue/Black

  /// Computes the WCAG relative contrast ratio between two colors (>= 1.0).
  static double getContrastRatio(Color foreground, Color background) {
    final double l1 = foreground.computeLuminance();
    final double l2 = background.computeLuminance();
    final double lighter = l1 > l2 ? l1 : l2;
    final double darker = l1 > l2 ? l2 : l1;
    return (lighter + 0.05) / (darker + 0.05);
  }

  static ThemeData lightTheme = ThemeData(
    useMaterial3: true,
    fontFamily: 'Cairo',
    brightness: Brightness.light,
    primaryColor: primaryColor,
    scaffoldBackgroundColor: lightBg,
    colorScheme: ColorScheme.fromSeed(
      seedColor: primaryColor,
      brightness: Brightness.light,
      surface: Colors.white,
    ).copyWith(
      primary: primaryColor,
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFE0F2FE),
      onPrimaryContainer: const Color(0xFF034A6E),
    ),
    textTheme: ThemeData.light().textTheme.apply(fontFamily: 'Cairo'),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      elevation: 0,
      centerTitle: true,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
      ),
    ),
  );

  static ThemeData darkTheme = ThemeData(
    useMaterial3: true,
    fontFamily: 'Cairo',
    brightness: Brightness.dark,
    primaryColor: primaryColor,
    scaffoldBackgroundColor: darkBg,
    colorScheme: ColorScheme.fromSeed(
      seedColor: primaryColor,
      brightness: Brightness.dark,
      surface: const Color(0xFF1E293B),
    ).copyWith(
      primary: const Color(0xFF38BDF8), // Sky 400
      onPrimary: const Color(0xFF082F49), // Sky 950 (contrast > 6.5:1)
      primaryContainer: const Color(0xFF0C4A6E),
      onPrimaryContainer: const Color(0xFFBAE6FD),
      surface: const Color(0xFF1E293B),
      onSurface: const Color(0xFFF1F5F9),
    ),
    textTheme: ThemeData.dark().textTheme.apply(fontFamily: 'Cairo'),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF38BDF8),
        foregroundColor: const Color(0xFF082F49),
      ),
    ),
  );
}
