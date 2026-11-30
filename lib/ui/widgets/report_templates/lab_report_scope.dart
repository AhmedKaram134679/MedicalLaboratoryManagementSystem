import 'package:flutter/material.dart';

/// A scope widget ensuring clinical laboratory report previews and prints
/// strictly maintain English Left-to-Right (LTR) layout directionality,
/// an English locale override, and a fixed light theme (white background,
/// dark text/borders) irrespective of global app dark theme or Arabic locale.
class LabReportScope extends StatelessWidget {
  static const Color backgroundColor = Colors.white;
  static const Color textColor = Colors.black;
  static const Color borderColor = Colors.black87;
  static const Color dividerColor = Colors.black26;
  static const Color tableHeaderColor = Color(0xFFEEEEEE);

  final Widget child;

  const LabReportScope({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    // Standard fixed clinical report theme: pure white canvas, crisp black text & outlines
    final reportTheme = ThemeData.light().copyWith(
      scaffoldBackgroundColor: backgroundColor,
      cardColor: backgroundColor,
      dividerColor: dividerColor,
      colorScheme: const ColorScheme.light(
        surface: backgroundColor,
        onSurface: textColor,
        outline: borderColor,
        surfaceContainerHighest: tableHeaderColor,
      ),
      textTheme: ThemeData.light().textTheme.apply(
        bodyColor: textColor,
        displayColor: textColor,
      ),
    );

    return Localizations.override(
      context: context,
      locale: const Locale('en'),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Theme(
          data: reportTheme,
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: textColor),
            child: ColoredBox(
              color: backgroundColor,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
