
import 'package:flutter/material.dart';

/// Utility functions for clinical test evaluations and financial allocations
class ClinicalUtils {
  /// Evaluates whether a test result falls outside the defined clinical reference range
  static bool isResultAbnormal(String value, String? range) {
    if (value.isEmpty || range == null) return false;

    // Evaluate via getSmartColor to support numeric ranges, qualitative markers, and keywords
    final style = getSmartColor(value, range);
    if (style.fontWeight == FontWeight.bold ||
        style.color == const Color(0xFFD32F2F) ||
        style.color == const Color(0xFFFBC02D)) {
      return true;
    }

    try {
      final cleanRange = range.trim();
      if (!cleanRange.contains('-')) return false;

      final rawParts = cleanRange
          .split('-')
          .map(
            (e) => double.tryParse(e.replaceAll(RegExp(r'[^0-9.]'), '').trim()),
          )
          .whereType<double>()
          .toList();

      if (rawParts.length >= 2) {
        final double min = rawParts[0] < rawParts[1] ? rawParts[0] : rawParts[1];
        final double max = rawParts[0] > rawParts[1] ? rawParts[0] : rawParts[1];

        if (value.contains('-')) {
          final valParts = value
              .split('-')
              .map(
                (e) => double.tryParse(
                  e.replaceAll(RegExp(r'[^0-9.]'), '').trim(),
                ),
              )
              .whereType<double>()
              .toList();

          if (valParts.length >= 2) {
            final double userMin = valParts[0] < valParts[1] ? valParts[0] : valParts[1];
            final double userMax = valParts[0] > valParts[1] ? valParts[0] : valParts[1];

            if (userMin >= min && userMax <= max) return false;
            return true;
          }
        } else {
          final double? numVal = double.tryParse(
            value.replaceAll(RegExp(r'[^0-9.]'), '').trim(),
          );
          if (numVal != null) {
            if (numVal < min || numVal > max) return true;
            return false;
          }
        }
      }
    } catch (_) {}
    return false;
  }

  /// Distributes global discount and paid amounts proportionally across line items,
  /// guaranteeing that the exact remainder is assigned to the final item so that sum equals total.
  static List<Map<String, dynamic>> distributeFinancials({
    required List<double> prices,
    required double total,
    required double globalDiscount,
    required double globalPaid,
  }) {
    double runningDiscount = 0.0;
    double runningPaid = 0.0;
    final results = <Map<String, dynamic>>[];

    for (int i = 0; i < prices.length; i++) {
      final price = prices[i];
      final bool isLast = i == prices.length - 1;

      double itemDiscount;
      double itemPaid;

      if (isLast) {
        itemDiscount = double.parse((globalDiscount - runningDiscount).toStringAsFixed(2));
        itemPaid = double.parse((globalPaid - runningPaid).toStringAsFixed(2));
      } else {
        final double ratio = total > 0 ? (price / total) : 0;
        itemDiscount = double.parse((globalDiscount * ratio).toStringAsFixed(2));
        itemPaid = double.parse((globalPaid * ratio).toStringAsFixed(2));
        runningDiscount += itemDiscount;
        runningPaid += itemPaid;
      }

      results.add({
        'price': price,
        'discount': itemDiscount,
        'paid': itemPaid,
      });
    }

    return results;
  }

  /// Escapes SQL LIKE special wildcard characters ('%' and '_') with backslash.
  static String escapeLikePattern(String input) {
    return input.replaceAll('\\', '\\\\').replaceAll('%', '\\%').replaceAll('_', '\\_');
  }

  /// Cleans strings intended for PDF rendering by stripping invisible control
  /// characters, non-breaking spaces, and zero-width characters that cause
  /// black square (□) glyph missing artifacts in exported PDF text layers.
  static String sanitizePdfText(String? input) {
    if (input == null || input.isEmpty) return '';
    return input
        // Replace non-breaking spaces, zero-width spaces, and other exotic spaces with standard space
        .replaceAll(RegExp(r'[\u00A0\u2000-\u200A\u202F\u205F\u3000]'), ' ')
        // Remove zero-width spaces, format marks (LRM/RLM), bidi controls, and BOM
        .replaceAll(RegExp(r'[\u200B-\u200F\u202A-\u202E\u2060-\u2069\uFEFF]'), '')
        // Remove ASCII/Unicode C0 and C1 control characters (except common \n, \r, \t)
        .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F-\x9F]'), '')
        .trim();
  }

  /// Unified smart color evaluator for clinical test values against reference ranges.
  /// Handles numeric intervals, Sp.Gr scale normalization, single-sided inequalities,
  /// qualitative clinical keywords, and theme-aware default color tokens.
  static TextStyle getSmartColor(
    String value,
    String ref, [
    dynamic context,
  ]) {
    final Color defaultColor = (context != null)
        ? (context.colorScheme.onSurface as Color)
        : const Color(0xFF000000);

    if (value.isEmpty) return TextStyle(color: defaultColor);

    final val = value.trim().toLowerCase();
    final reference = ref.trim().toLowerCase();

    // 1. Sp.Gr Scale Normalization (e.g. "1.025" -> 1025 vs "1015 - 1025")
    if (reference.contains('1015') || reference.contains('1025')) {
      if (val == '-' || val == 'normal' || val.isEmpty) {
        return TextStyle(color: defaultColor, fontWeight: FontWeight.normal);
      }
      double? spNum = double.tryParse(val);
      if (spNum != null) {
        if (spNum < 10) {
          spNum = spNum * 1000; // e.g. 1.025 -> 1025
        }
        if (spNum < 1015) {
          return const TextStyle(color: Color(0xFFFBC02D), fontWeight: FontWeight.bold); // yellow.shade700
        }
        if (spNum > 1025) {
          return const TextStyle(color: Color(0xFFD32F2F), fontWeight: FontWeight.bold); // red
        }
        return TextStyle(color: defaultColor, fontWeight: FontWeight.normal);
      }
    }

    // 2. Single-sided range handling (e.g. ">400 ml / day" or "> 400")
    if (reference.startsWith('>') || reference.contains('>')) {
      final numStr = reference.replaceAll(RegExp(r'[^0-9.]'), '').trim();
      final threshold = double.tryParse(numStr);
      final numVal = double.tryParse(val.replaceAll(RegExp(r'[^0-9.]'), '').trim());
      if (threshold != null && numVal != null) {
        if (numVal < threshold) {
          return const TextStyle(color: Color(0xFFFBC02D), fontWeight: FontWeight.bold);
        }
        return TextStyle(color: defaultColor, fontWeight: FontWeight.normal);
      }
    }

    // 3. Numeric Range Logic (e.g. 0 - 5 / HPF, 1015 - 1025)
    if (reference.contains('-') && RegExp(r'\d').hasMatch(reference)) {
      try {
        final rawParts = reference
            .split('-')
            .map((e) => double.tryParse(e.replaceAll(RegExp(r'[^0-9.]'), '').trim()) ?? 0.0)
            .toList();

        if (rawParts.length >= 2) {
          final double min = rawParts[0] < rawParts[1] ? rawParts[0] : rawParts[1];
          final double max = rawParts[0] > rawParts[1] ? rawParts[0] : rawParts[1];

          if (val.contains('-')) {
            final valParts = val
                .split('-')
                .map((e) => double.tryParse(e.replaceAll(RegExp(r'[^0-9.]'), '').trim()) ?? 0.0)
                .toList();

            if (valParts.length >= 2) {
              final double userMin = valParts[0] < valParts[1] ? valParts[0] : valParts[1];
              final double userMax = valParts[0] > valParts[1] ? valParts[0] : valParts[1];

              if (userMin >= min && userMax <= max) {
                return TextStyle(color: defaultColor, fontWeight: FontWeight.normal);
              }
              if (userMax > max) {
                return const TextStyle(color: Color(0xFFD32F2F), fontWeight: FontWeight.bold);
              }
              if (userMin < min) {
                return const TextStyle(color: Color(0xFFFBC02D), fontWeight: FontWeight.bold);
              }
            }
          } else {
            final double? numVal = double.tryParse(val.replaceAll(RegExp(r'[^0-9.]'), '').trim());
            if (numVal != null) {
              if (numVal >= min && numVal <= max) {
                return TextStyle(color: defaultColor, fontWeight: FontWeight.normal);
              }
              if (numVal < min) {
                return const TextStyle(color: Color(0xFFFBC02D), fontWeight: FontWeight.bold);
              }
              if (numVal > max) {
                return const TextStyle(color: Color(0xFFD32F2F), fontWeight: FontWeight.bold);
              }
            }
          }
        }
      } catch (_) {}
    }

    // 4. Special Keywords for High / Abnormal Values
    final highAbnormalRegex = RegExp(r'\b(many|plenty|numerous|over\s+\d+)|>\s*\d+', caseSensitive: false);
    if (highAbnormalRegex.hasMatch(val) ||
        (RegExp(r'\bfound\b', caseSensitive: false).hasMatch(val) &&
            !RegExp(r'\bnot\s+found\b', caseSensitive: false).hasMatch(val))) {
      return const TextStyle(color: Color(0xFFD32F2F), fontWeight: FontWeight.bold);
    }

    // 5. Qualitative / Textual comparison
    if (reference == 'nil' ||
        reference == 'negative' ||
        reference == 'clear' ||
        reference == 'yellow' ||
        reference == 'absent' ||
        reference == 'not found' ||
        reference == 'offensive' ||
        reference == 'brown' ||
        reference == 'formed' ||
        reference == 'semi - formed' ||
        reference == 'faecal' ||
        reference == 'few' ||
        reference == '+' ||
        reference == 'acidic' ||
        reference.contains('normal trace')) {
      if (reference.contains('normal trace')) {
        // For Urobilinogen: 'normal trace' or 'trace' is physiological and normal
        if (val == 'normal trace' || val == 'trace' || val == 'normal') {
          return TextStyle(color: defaultColor, fontWeight: FontWeight.normal);
        }
      }

      if (val != reference &&
          val != '-' &&
          val != 'normal' &&
          val != 'negative' &&
          val != 'absent' &&
          val != 'nil') {
        // When reference is 'nil'/'negative' (e.g. Leucocytes, Blood, Albumin),
        // a finding of 'trace' indicates qualitative marker presence (mild pyuria/hematuria) -> bold
        if (val == 'trace' && !reference.contains('normal trace')) {
          return const TextStyle(color: Color(0xFFD32F2F), fontWeight: FontWeight.bold);
        }
        return TextStyle(color: defaultColor, fontWeight: FontWeight.bold);
      }
    }

    return TextStyle(color: defaultColor, fontWeight: FontWeight.normal);
  }

  /// Validates password complexity against the system policy:
  /// - Minimum 8 characters
  /// - Cannot be 'admin'
  static String? validatePasswordComplexity(String password) {
    if (password.length < 8) {
      return 'كلمة المرور يجب أن تكون 8 أحرف على الأقل';
    }
    if (password.trim().toLowerCase() == 'admin') {
      return 'لا يمكن استخدام "admin" ككلمة مرور لأسباب أمنية';
    }
    return null;
  }
}

