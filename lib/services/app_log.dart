import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Centralized application logging utility with rolling file persistence.
///
/// Provides standardized logging levels, optional stack tracing,
/// console debugging, and rolling file rotation (2MB x 3 files)
/// to retain warning and error diagnostics across application sessions.
class AppLog {
  AppLog._();

  /// Maximum file size before rotation: 2MB.
  static const int maxFileSizeBytes = 2 * 1024 * 1024;

  /// Maximum rotation files (app.log, app.log.1, app.log.2).
  static const int maxBackupFiles = 3;

  /// Maximum queue capacity for pending log writes to prevent unbounded memory growth.
  static const int maxPendingQueueCapacity = 1000;

  /// Base log filename.
  static const String logFileName = 'app.log';

  static Directory? _customLogDirectory;
  static Completer<void>? _activeWriteCompleter;
  static final List<String> _pendingWriteQueue = [];

  /// Explicitly sets the log directory (useful for testing or custom storage).
  static void setLogDirectory(Directory dir) {
    _customLogDirectory = dir;
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
  }

  /// Resolves the log directory, creating it if it does not exist.
  static Future<Directory> _getLogDirectory() async {
    if (_customLogDirectory != null) {
      if (!await _customLogDirectory!.exists()) {
        await _customLogDirectory!.create(recursive: true);
      }
      return _customLogDirectory!;
    }

    try {
      final docDir = await getApplicationDocumentsDirectory();
      final logDir = Directory(p.join(docDir.path, 'mlms_logs'));
      if (!await logDir.exists()) {
        await logDir.create(recursive: true);
      }
      return logDir;
    } catch (e) {
      // Intentional fallback for headless unit test environments or missing path_provider channels
      if (kDebugMode) {
        debugPrint('[AppLog] Documents directory unavailable, using temp log directory: $e');
      }
      final tempDir = Directory(p.join(Directory.systemTemp.path, 'mlms_default_logs'));
      if (!tempDir.existsSync()) {
        tempDir.createSync(recursive: true);
      }
      return tempDir;
    }
  }

  /// Retrieves the active primary log file.
  static Future<File> _getCurrentLogFile() async {
    final dir = await _getLogDirectory();
    return File(p.join(dir.path, logFileName));
  }

  /// Logs debug-level diagnostic messages to the console in debug mode.
  static void debug(String message) {
    if (kDebugMode) {
      debugPrint('[DEBUG] $message');
    }
  }

  /// Logs informational diagnostic messages to the console.
  static void info(String message) {
    if (kDebugMode) {
      debugPrint('[INFO] $message');
    }
  }

  /// Logs warning messages to the console and persists them to rolling log files.
  static void warning(String message) {
    if (kDebugMode) {
      debugPrint('[WARNING] $message');
    }
    _enqueueLog('WARNING', message);
  }

  /// Logs error diagnostics with optional stack traces to the console and rolling log files.
  static void error(String message, [dynamic error, StackTrace? stackTrace]) {
    final buffer = StringBuffer('[ERROR] $message');
    if (error != null) {
      buffer.write(' | Details: $error');
    }
    if (stackTrace != null) {
      buffer.write('\nStackTrace:\n$stackTrace');
    }
    debugPrint(buffer.toString());
    _enqueueLog('ERROR', message, error, stackTrace);
  }

  /// Enqueues formatted log entries for sequential file writing.
  static void _enqueueLog(String level, String message, [dynamic err, StackTrace? st]) {
    final timestamp = DateTime.now().toIso8601String();
    final buffer = StringBuffer('[$timestamp] [$level] $message');
    if (err != null) {
      buffer.write(' | Details: $err');
    }
    if (st != null) {
      buffer.write('\nStackTrace:\n$st');
    }
    buffer.writeln();

    // Impose max capacity bound on _pendingWriteQueue to prevent memory exhaustion
    if (_pendingWriteQueue.length >= maxPendingQueueCapacity) {
      _pendingWriteQueue.removeAt(0); // Drop oldest unpersisted entry
    }

    _pendingWriteQueue.add(buffer.toString());
    _processWriteQueue();
  }

  /// Sequentially flushes the write queue to the rolling log files.
  static Future<void> _processWriteQueue() async {
    if (_activeWriteCompleter != null) return;
    _activeWriteCompleter = Completer<void>();

    try {
      while (_pendingWriteQueue.isNotEmpty) {
        final entry = _pendingWriteQueue.removeAt(0);
        await _appendToFile(entry);
      }
    } catch (e) {
      debugPrint('[AppLog] Failed to persist log entry: $e');
    } finally {
      final completer = _activeWriteCompleter;
      _activeWriteCompleter = null;
      completer?.complete();
    }
  }

  /// Appends a raw log entry string to the active log file, rotating if file exceeds 2MB.
  static Future<void> _appendToFile(String entry) async {
    try {
      final file = await _getCurrentLogFile();
      final entryBytes = utf8.encode(entry).length; // Exact byte size for UTF-8 encoded text

      if (await file.exists()) {
        final currentLength = await file.length();
        if (currentLength + entryBytes > maxFileSizeBytes) {
          await _rotateLogs(file);
        }
      }

      await file.writeAsString(entry, mode: FileMode.append, flush: true);
    } catch (e) {
      debugPrint('[AppLog] File write error: $e');
    }
  }

  /// Rotates log files:
  /// app.log.2 is removed
  /// app.log.1 -> app.log.2
  /// app.log -> app.log.1
  /// fresh app.log created
  static Future<void> _rotateLogs(File currentFile) async {
    try {
      final dir = currentFile.parent;
      final file2 = File(p.join(dir.path, '$logFileName.2'));
      final file1 = File(p.join(dir.path, '$logFileName.1'));

      if (await file2.exists()) {
        await file2.delete();
      }
      if (await file1.exists()) {
        await file1.rename(file2.path);
      }
      if (await currentFile.exists()) {
        await currentFile.rename(file1.path);
      }
    } catch (e) {
      debugPrint('[AppLog] Rotation failed: $e');
    }
  }

  /// Manually triggers log rotation on demand.
  static Future<void> rotateNow() async {
    final file = await _getCurrentLogFile();
    await _rotateLogs(file);
  }

  /// Returns all existing log files in rotation order ([app.log, app.log.1, app.log.2]).
  static Future<List<File>> getLogFiles() async {
    final dir = await _getLogDirectory();
    final files = <File>[];
    for (int i = 0; i < maxBackupFiles; i++) {
      final name = i == 0 ? logFileName : '$logFileName.$i';
      final file = File(p.join(dir.path, name));
      if (await file.exists()) {
        files.add(file);
      }
    }
    return files;
  }

  /// Reads and returns the content of the primary active log file.
  static Future<String> readCurrentLogs() async {
    final file = await _getCurrentLogFile();
    if (!await file.exists()) return '';
    return await file.readAsString();
  }

  /// Purges all active and rotated log files.
  static Future<void> clearLogs() async {
    final files = await getLogFiles();
    for (final file in files) {
      try {
        if (await file.exists()) {
          await file.delete();
        }
      } catch (e) {
        // Intentional non-fatal fallback if a rotated log file is temporarily locked on Windows
        if (kDebugMode) {
          debugPrint('[AppLog] Could not delete log file ${file.path}: $e');
        }
      }
    }
  }

  /// Awaits all pending log write operations (primarily for test verification).
  static Future<void> flush() async {
    while (_pendingWriteQueue.isNotEmpty || _activeWriteCompleter != null) {
      await Future.delayed(const Duration(milliseconds: 10));
    }
  }
}
