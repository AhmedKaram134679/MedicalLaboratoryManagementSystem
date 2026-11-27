import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'app_log.dart';

import '../core/localization/app_localizations.dart';
import '../models/audit_log_model.dart';
import '../utils/clinical_utils.dart';
import '../utils/service_localization.dart';
import 'database_service.dart';

class AuditAlert {
  final String code;
  final int failureCount;
  final String message;
  final DateTime timestamp;
  final dynamic lastError;

  const AuditAlert({
    this.code = ServiceErrorCode.auditPersistenceFailure,
    required this.failureCount,
    required this.message,
    required this.timestamp,
    this.lastError,
  });
}

class AuditService {
  final DatabaseService _dbService = DatabaseService();

  // Failure tracking & visual notification registry
  static int _consecutiveFailureCount = 0;
  static int failureThreshold = 3;
  static final ValueNotifier<AuditAlert?> _failureAlertNotifier = ValueNotifier<AuditAlert?>(null);

  static GlobalKey<NavigatorState>? navigatorKey;
  static GlobalKey<ScaffoldMessengerState>? messengerKey;
  static void Function(AuditAlert alert)? onVisualAlertRequired;

  // Bounded sliding retention & scheduled pruning parameters
  static const int defaultMaxRetainedLogs = 1000;
  static int maxRetainedLogs = defaultMaxRetainedLogs;
  static const int defaultPruneBatchThreshold = 50;
  static int pruneBatchThreshold = defaultPruneBatchThreshold;
  static Duration scheduledPruneInterval = const Duration(hours: 1);

  static int _insertsSinceLastPrune = 0;
  static DateTime? _lastPruneTime;

  static int get consecutiveFailureCount => _consecutiveFailureCount;
  static ValueNotifier<AuditAlert?> get failureAlertNotifier => _failureAlertNotifier;
  static AuditAlert? get activeFailureAlert => _failureAlertNotifier.value;
  static bool get hasActiveFailureAlert => _failureAlertNotifier.value != null;

  static int get insertsSinceLastPrune => _insertsSinceLastPrune;
  static DateTime? get lastPruneTime => _lastPruneTime;

  static void resetFailureCount() {
    _consecutiveFailureCount = 0;
    _failureAlertNotifier.value = null;
  }

  static void resetPruneState() {
    _insertsSinceLastPrune = 0;
    _lastPruneTime = null;
  }

  static void setConsecutiveFailureCountForTesting(int count) {
    _consecutiveFailureCount = count;
    if (count >= failureThreshold) {
      _failureAlertNotifier.value = AuditAlert(
        code: ServiceErrorCode.auditPersistenceFailure,
        failureCount: count,
        message: 'Critical audit persistence failure ($count consecutive failures).',
        timestamp: DateTime.now(),
      );
    } else {
      _failureAlertNotifier.value = null;
    }
  }

  static void _triggerVisualAlert(AuditAlert alert) {
    onVisualAlertRequired?.call(alert);

    final navCtx = navigatorKey?.currentContext;
    final l10n = navCtx != null ? AppLocalizations.of(navCtx) : null;
    final displayMsg = ServiceLocalization.translateAuditAlert(alert, l10n: l10n);

    // 1. Try displaying via global ScaffoldMessengerState key
    final messenger = messengerKey?.currentState;
    if (messenger != null) {
      messenger.removeCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: Colors.white),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  displayMsg,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          backgroundColor: Colors.red.shade800,
          duration: const Duration(seconds: 8),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    // 2. Fallback to navigator context ScaffoldMessenger
    final context = navigatorKey?.currentContext;
    if (context != null) {
      try {
        final ctxMessenger = ScaffoldMessenger.maybeOf(context);
        if (ctxMessenger != null) {
          ctxMessenger.removeCurrentSnackBar();
          ctxMessenger.showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.warning_amber_rounded, color: Colors.white),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      displayMsg,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              backgroundColor: Colors.red.shade800,
              duration: const Duration(seconds: 8),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } catch (e) {
        AppLog.warning('Failed to display visual alert SnackBar in AuditService: $e');
      }
    }
  }

  Future<void> logAction({
    required String action,
    String? actionCode,
    Map<String, dynamic>? params,
    String? userName,
    String? dataType,
    String? details,
    DatabaseExecutor? txn,
  }) async {
    try {
      final DatabaseExecutor executor = txn ?? (await _dbService.database);
      await executor.insert('audit_logs', {
        'user_name': userName ?? 'System',
        'action': action,
        if (actionCode != null) 'action_code': actionCode,
        if (params != null) 'params': jsonEncode(params),
        'data_type': dataType,
        if (details != null) 'details': details,
        'timestamp': DateTime.now().toIso8601String(),
      });

      _insertsSinceLastPrune++;

      // Bounded sliding retention: prune in batches rather than truncating on every single insert
      if (_insertsSinceLastPrune >= pruneBatchThreshold && txn == null) {
        _insertsSinceLastPrune = 0;
        unawaited(pruneAuditLogs(maxRetained: maxRetainedLogs));
      }

      // Reset failure counter upon successful write
      if (_consecutiveFailureCount > 0) {
        _consecutiveFailureCount = 0;
        _failureAlertNotifier.value = null;
      }
    } catch (e) {
      _consecutiveFailureCount++;
      AppLog.warning('[AuditService.logAction Warning] Failed to persist audit log (consecutive: $_consecutiveFailureCount): $e');

      if (_consecutiveFailureCount >= failureThreshold) {
        final alert = AuditAlert(
          code: ServiceErrorCode.auditPersistenceFailure,
          failureCount: _consecutiveFailureCount,
          message: 'Critical audit persistence failure ($_consecutiveFailureCount consecutive failures).',
          timestamp: DateTime.now(),
          lastError: e,
        );
        _failureAlertNotifier.value = alert;
        _triggerVisualAlert(alert);
      }
    }
  }

  /// Performs bounded sliding retention pruning, ensuring audit logs do not exceed [maxRetained].
  /// Utilizes primary key cutoff indexing for fast, low-overhead execution.
  /// Returns the count of pruned old records.
  Future<int> pruneAuditLogs({
    int? maxRetained,
    DatabaseExecutor? executor,
  }) async {
    try {
      final limit = maxRetained ?? maxRetainedLogs;
      final DatabaseExecutor exec = executor ?? (await _dbService.database);

      // Seek cutoff primary key ID at position (limit - 1)
      final cutoffRows = await exec.rawQuery('''
        SELECT id FROM audit_logs 
        ORDER BY id DESC 
        LIMIT 1 OFFSET ?
      ''', [limit - 1]);

      if (cutoffRows.isEmpty) {
        _lastPruneTime = DateTime.now();
        return 0; // Record count is below or equal to limit
      }

      final cutoffId = cutoffRows.first['id'] as int;
      final deletedCount = await exec.delete(
        'audit_logs',
        where: 'id < ?',
        whereArgs: [cutoffId],
      );

      _lastPruneTime = DateTime.now();
      _insertsSinceLastPrune = 0;
      if (deletedCount > 0) {
        AppLog.info('[AuditService] Pruned $deletedCount old audit log(s) (retained latest $limit entries).');
      }
      return deletedCount;
    } catch (e) {
      AppLog.warning('[AuditService.pruneAuditLogs Warning] Failed to prune audit logs: $e');
      return 0;
    }
  }

  /// Checks if scheduled periodic interval has elapsed and executes pruning/archiving.
  Future<bool> checkAndPruneScheduled({
    bool archiveBeforePrune = false,
    String? archiveDirectory,
    int? maxRetained,
  }) async {
    final now = DateTime.now();
    if (_lastPruneTime != null && now.difference(_lastPruneTime!) < scheduledPruneInterval) {
      return false;
    }

    if (archiveBeforePrune) {
      await archiveAndPruneAuditLogs(
        archiveDirectory: archiveDirectory,
        maxRetained: maxRetained ?? maxRetainedLogs,
      );
    } else {
      await pruneAuditLogs(maxRetained: maxRetained ?? maxRetainedLogs);
    }
    return true;
  }

  /// Exports logs exceeding [maxRetained] to a timestamped CSV archive file on disk before pruning.
  Future<Map<String, dynamic>> archiveAndPruneAuditLogs({
    String? archiveDirectory,
    int? maxRetained,
    DatabaseExecutor? executor,
  }) async {
    try {
      final limit = maxRetained ?? maxRetainedLogs;
      final DatabaseExecutor exec = executor ?? (await _dbService.database);

      final cutoffRows = await exec.rawQuery('''
        SELECT id FROM audit_logs 
        ORDER BY id DESC 
        LIMIT 1 OFFSET ?
      ''', [limit - 1]);

      if (cutoffRows.isEmpty) {
        _lastPruneTime = DateTime.now();
        return {'archived': 0, 'pruned': 0, 'archive_path': null};
      }

      final cutoffId = cutoffRows.first['id'] as int;
      final oldLogsRows = await exec.query(
        'audit_logs',
        where: 'id < ?',
        whereArgs: [cutoffId],
        orderBy: 'id ASC',
      );

      String? archivePath;
      if (oldLogsRows.isNotEmpty) {
        final dirPath = archiveDirectory ?? await _resolveDefaultArchiveDirectory();
        final dir = Directory(dirPath);
        if (!await dir.exists()) {
          await dir.create(recursive: true);
        }
        final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-').replaceAll('.', '-');
        final file = File(p.join(dir.path, 'audit_archive_$timestamp.csv'));

        final buffer = StringBuffer();
        buffer.writeln('ID,Timestamp,User,Action,DataType');
        for (final row in oldLogsRows) {
          final safeUser = sanitizeCsvCell(row['user_name'] as String?);
          final safeAction = sanitizeCsvCell(row['action'] as String?);
          final safeType = sanitizeCsvCell(row['data_type'] as String?);
          buffer.writeln('${row['id']},"${row['timestamp']}",$safeUser,$safeAction,$safeType');
        }
        await file.writeAsString(buffer.toString());
        archivePath = file.path;
        AppLog.info('[AuditService] Archived ${oldLogsRows.length} audit logs to $archivePath');
      }

      final deletedCount = await exec.delete(
        'audit_logs',
        where: 'id < ?',
        whereArgs: [cutoffId],
      );

      _lastPruneTime = DateTime.now();
      _insertsSinceLastPrune = 0;
      return {
        'archived': oldLogsRows.length,
        'pruned': deletedCount,
        'archive_path': archivePath,
      };
    } catch (e) {
      AppLog.error('[AuditService.archiveAndPruneAuditLogs Error]: $e');
      return {'archived': 0, 'pruned': 0, 'error': e.toString()};
    }
  }

  Future<String> _resolveDefaultArchiveDirectory() async {
    try {
      final db = await _dbService.database;
      if (db.path.isNotEmpty && db.path != ':memory:') {
        return p.join(p.dirname(db.path), 'audit_archives');
      }
      return Directory.systemTemp.createTempSync('mlms_audit_archives').path;
    } catch (e) {
      AppLog.warning('[AuditService._resolveDefaultArchiveDirectory] Falling back to system temp directory: $e');
      return Directory.systemTemp.createTempSync('mlms_audit_archives').path;
    }
  }

  Future<List<AuditLogModel>> getAllLogs({
    int limit = 1000,
    int offset = 0,
    String? searchQuery,
  }) async {
    try {
      final db = await _dbService.database;
      String? whereClause;
      List<dynamic>? whereArgs;

      if (searchQuery != null && searchQuery.trim().isNotEmpty) {
        final escaped = ClinicalUtils.escapeLikePattern(searchQuery.trim());
        whereClause = 'action LIKE ? ESCAPE \'\\\' OR user_name LIKE ? ESCAPE \'\\\'';
        whereArgs = ['%$escaped%', '%$escaped%'];
      }

      final List<Map<String, dynamic>> maps = await db.query(
        'audit_logs',
        where: whereClause,
        whereArgs: whereArgs,
        orderBy: 'timestamp DESC',
        limit: limit,
        offset: offset,
      );
      return List.generate(maps.length, (i) => AuditLogModel.fromMap(maps[i]));
    } catch (e) {
      AppLog.error('[AuditService.getAllLogs Error] Failed to retrieve logs: $e');
      rethrow;
    }
  }

  /// Retrieve the total count of stored audit logs for bounded pagination
  Future<int> getLogsCount({String? searchQuery}) async {
    try {
      final db = await _dbService.database;
      if (searchQuery != null && searchQuery.trim().isNotEmpty) {
        final escaped = ClinicalUtils.escapeLikePattern(searchQuery.trim());
        final result = await db.rawQuery(
          'SELECT COUNT(*) as count FROM audit_logs WHERE action LIKE ? ESCAPE \'\\\' OR user_name LIKE ? ESCAPE \'\\\'',
          ['%$escaped%', '%$escaped%'],
        );
        return (result.first['count'] as int?) ?? 0;
      } else {
        final result = await db.rawQuery('SELECT COUNT(*) as count FROM audit_logs');
        return (result.first['count'] as int?) ?? 0;
      }
    } catch (e) {
      AppLog.error('[AuditService.getLogsCount Error]: $e');
      return 0;
    }
  }

  /// Sanitizes a CSV cell against formula injection (CSV/Excel Macro Injection).
  ///
  /// Cells starting with '=', '+', '-', or '@' (including leading whitespace followed by these,
  /// or tabs/carriage returns) are prepended with a single quote (') to force spreadsheet
  /// applications (Excel, Calc, Sheets) to treat them strictly as literal text.
  static String sanitizeCsvCell(String? value) {
    if (value == null || value.isEmpty) return '""';
    final trimmed = value.trimLeft();
    String sanitized = value;
    if (trimmed.startsWith('=') ||
        trimmed.startsWith('+') ||
        trimmed.startsWith('-') ||
        trimmed.startsWith('@') ||
        trimmed.startsWith('\t') ||
        trimmed.startsWith('\r')) {
      sanitized = "'$value";
    }
    return '"${sanitized.replaceAll('"', '""')}"';
  }

  /// Exports audit logs formatted as standard CSV with formula injection sanitization,
  /// including a sanitized `Details` column, pagination via [offset], and an explicit
  /// truncation indicator when [limit] is reached with additional records remaining.
  Future<String> exportLogsAsCsv({
    int limit = 1000,
    int offset = 0,
    String? searchQuery,
  }) async {
    final logs = await getAllLogs(limit: limit, offset: offset, searchQuery: searchQuery);
    final totalCount = await getLogsCount(searchQuery: searchQuery);
    final buffer = StringBuffer();
    buffer.writeln('ID,Timestamp,User,Action,DataType,Details');
    for (final log in logs) {
      final safeUser = sanitizeCsvCell(log.userName);
      final safeAction = sanitizeCsvCell(log.action);
      final safeType = sanitizeCsvCell(log.dataType);
      final safeDetails = sanitizeCsvCell(log.details);
      buffer.writeln('${log.id},"${log.timestamp}",$safeUser,$safeAction,$safeType,$safeDetails');
    }
    if (offset + logs.length < totalCount) {
      buffer.writeln(
        '# TRUNCATED: Showing ${logs.length} of $totalCount records (offset: $offset, limit: $limit). Use pagination offset to export remaining records.',
      );
    }
    return buffer.toString();
  }
}
