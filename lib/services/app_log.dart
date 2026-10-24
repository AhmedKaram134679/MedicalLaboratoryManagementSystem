import 'package:flutter/foundation.dart';

/// Centralized application logging utility.
/// Provides standardized logging levels, optional stack tracing,
/// and prevents redundant or uncontrolled prints in production environments.
class AppLog {
  AppLog._();

  static void info(String message) {
    if (kDebugMode) {
      debugPrint('[INFO] $message');
    }
  }

  static void warning(String message) {
    if (kDebugMode) {
      debugPrint('[WARNING] $message');
    }
  }

  static void error(String message, [dynamic error, StackTrace? stackTrace]) {
    final buffer = StringBuffer('[ERROR] $message');
    if (error != null) {
      buffer.write(' | Details: $error');
    }
    if (stackTrace != null) {
      buffer.write('\nStackTrace:\n$stackTrace');
    }
    debugPrint(buffer.toString());
  }
}
