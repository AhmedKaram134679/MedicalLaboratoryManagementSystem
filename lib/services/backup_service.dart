import 'dart:io';
import '../utils/service_localization.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:intl/intl.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../core/localization/app_localizations.dart';
import 'database_service.dart';
import 'google_drive_service.dart';
import 'settings_service.dart';
import 'app_log.dart';

class DatabaseIntegrityException implements Exception {
  final String backupPath;
  final String details;

  DatabaseIntegrityException(this.backupPath, this.details);

  @override
  String toString() =>
      'DatabaseIntegrityException: Restored database failed integrity check: $details. Preserved rollback copy at: $backupPath';
}

class BackupService {
  final DatabaseService _dbService = DatabaseService();
  final GoogleDriveService _gDriveService = GoogleDriveService();
  final SettingsService _settingsService = SettingsService();

  Future<File> createLocalBackup(String targetPath) async {
    final db = await _dbService.database;
    try {
      await db.execute("VACUUM INTO ?", [targetPath]);
      return File(targetPath);
    } catch (e) {
      File src = File(db.path);
      if (await src.exists()) {
        return await src.copy(targetPath);
      }
      rethrow;
    }
  }

  Future<void> performFullBackup({
    Function(double)? onProgress,
    Function(String)? onStatus,
    String triggerType = 'manual',
    AppLocalizations? l10n,
  }) async {
    String? error;
    String? folderId;
    try {
      onStatus?.call(l10n?.checkingConnection ?? 'Checking connection...');
      if (!await _gDriveService.isConnected()) {
        throw Exception('Google Drive is not authenticated or connected.');
      }

      folderId = await _settingsService.getSetting('gdrive_backup_folder_id');
      if (folderId == null || folderId.trim().isEmpty) {
        throw Exception('Google Drive backup folder has not been selected in Settings.');
      }

      onStatus?.call(l10n?.creatingLocalBackup ?? 'Creating local backup...');
      final tempDir = await getTemporaryDirectory();
      final timestamp = DateFormat(
        'yyyy-MM-dd_HH-mm-ss',
      ).format(DateTime.now());
      final fileName = 'LabBackup_$timestamp.db';
      final tempPath = p.join(tempDir.path, fileName);

      final localFile = await createLocalBackup(tempPath);
      onProgress?.call(0.1);

      onStatus?.call(l10n?.uploadingToDrive ?? 'Uploading to Google Drive...');
      await _gDriveService.uploadFile(
        file: localFile,
        remoteName: fileName,
        onProgress: (p) => onProgress?.call(0.1 + (p * 0.9)),
      );

      // Cleanup temp file
      if (await localFile.exists()) {
        await localFile.delete();
      }

      final nowIso = DateTime.now().toIso8601String();
      await _settingsService.saveSetting('last_backup_at', nowIso);
      await _settingsService.saveSetting('last_backup_attempt_at', nowIso);
      await _settingsService.saveSetting('backup_failure_count', '0');
      onStatus?.call(l10n?.backupCompletedSuccessfully ?? 'Backup completed successfully.');
      await _logBackupAttempt(
        'success',
        triggerType: triggerType,
        folder: folderId,
      );
    } catch (e) {
      error = e.toString();
      final nowIso = DateTime.now().toIso8601String();
      await _settingsService.saveSetting('last_backup_error', error);
      await _settingsService.saveSetting('last_backup_attempt_at', nowIso);
      
      final currentFailures = int.tryParse(
            await _settingsService.getSetting('backup_failure_count') ?? '0',
          ) ??
          0;
      await _settingsService.saveSetting(
        'backup_failure_count',
        (currentFailures + 1).toString(),
      );

      await _logBackupAttempt(
        'failure',
        error: error,
        triggerType: triggerType,
        folder: folderId,
      );
      rethrow;
    }
  }

  Future<void> restoreFromGDrive(
    String fileId, {
    Function(double)? onProgress,
  }) async {
    final tempDir = await getTemporaryDirectory();
    final tempPath = p.join(tempDir.path, 'restore_temp.db');

    try {
      // 1. Download
      await _gDriveService.downloadFile(
        fileId: fileId,
        localPath: tempPath,
        onProgress: (p) => onProgress?.call(p * 0.7),
      );

      // 2. Pre-restore database integrity verification on temporary copy prior to overwriting live database
      await verifyFileIntegrity(tempPath);
      onProgress?.call(0.85);

      // 3. Restore verified database
      await restoreBackup(tempPath);
      onProgress?.call(1.0);
    } finally {
      // 4. Cleanup temporary copy
      File temp = File(tempPath);
      if (await temp.exists()) await temp.delete();
    }
  }

  /// Verifies database integrity on a SQLite file using PRAGMA integrity_check.
  /// Throws [DatabaseIntegrityException] if the file fails integrity check or cannot be opened.
  static Future<void> verifyFileIntegrity(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) {
      throw DatabaseIntegrityException(filePath, 'File does not exist: $filePath');
    }

    final bytes = await file.openRead(0, 16).first;
    final headerStr = String.fromCharCodes(bytes);
    if (!headerStr.startsWith('SQLite format 3')) {
      throw DatabaseIntegrityException(filePath, 'Invalid backup file: Not a valid SQLite database header.');
    }

    Database? db;
    try {
      db = await databaseFactoryFfi.openDatabase(
        filePath,
        options: OpenDatabaseOptions(readOnly: true),
      );
      final integrityCheck = await db.rawQuery('PRAGMA integrity_check');
      if (integrityCheck.isEmpty ||
          integrityCheck.first.values.first.toString().toLowerCase() != 'ok') {
        throw DatabaseIntegrityException(filePath, 'PRAGMA integrity_check failed: $integrityCheck');
      }
    } catch (e) {
      if (e is DatabaseIntegrityException) rethrow;
      throw DatabaseIntegrityException(filePath, 'Integrity check error: $e');
    } finally {
      if (db != null && db.isOpen) {
        await db.close();
      }
    }
  }

  Future<void> restoreBackup(String sourcePath, {bool verifyPreRestore = true}) async {
    final src = File(sourcePath);
    if (!await src.exists()) {
      throw Exception('Backup file does not exist: $sourcePath');
    }

    // Validate SQLite file header: Must start with "SQLite format 3\000"
    final bytes = await src.openRead(0, 16).first;
    final headerStr = String.fromCharCodes(bytes);
    if (!headerStr.startsWith('SQLite format 3')) {
      throw Exception('Invalid backup file: Not a valid SQLite database.');
    }

    // Mandatory pre-restore integrity check by default before touching the live database
    if (verifyPreRestore) {
      await verifyFileIntegrity(sourcePath);
    }

    final db = await _dbService.database;
    final String dbPath = db.path;
    await _dbService.close();

    final target = File(dbPath);
    final rollbackTimestamp = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '-')
        .replaceAll('.', '_');
    final backupCopy = File('$dbPath.rollback_$rollbackTimestamp.bak');
    final walFile = File('$dbPath-wal');
    final shmFile = File('$dbPath-shm');

    bool overwriteSuccess = false;
    try {
      if (await target.exists()) {
        await target.copy(backupCopy.path);
        await target.delete();
      }
      if (await walFile.exists()) {
        await walFile.delete();
      }
      if (await shmFile.exists()) {
        await shmFile.delete();
      }
      await src.copy(dbPath);
      overwriteSuccess = true;
    } catch (e) {
      // Rollback if failure occurred during overwrite
      if (await backupCopy.exists()) {
        await backupCopy.copy(dbPath);
      }
      rethrow;
    }

    if (overwriteSuccess) {
      bool integrityOk = false;
      String integrityDetails = '';
      try {
        final restoredDb = await _dbService.database;
        final integrityCheck = await restoredDb.rawQuery('PRAGMA integrity_check');
        if (integrityCheck.isNotEmpty &&
            integrityCheck.first.values.first.toString().toLowerCase() == 'ok') {
          integrityOk = true;
          if (await backupCopy.exists()) {
            await backupCopy.delete();
          }
        } else {
          integrityDetails = integrityCheck.toString();
          AppLog.warning(
            'Database restored with integrity warnings: $integrityCheck. Retaining $backupCopy',
          );
        }
      } catch (e) {
        integrityDetails = e.toString();
        AppLog.error('Failed to verify restored database: $e. Retaining $backupCopy');
      }

      if (!integrityOk) {
        throw DatabaseIntegrityException(backupCopy.path, integrityDetails);
      }
    }
  }

  /// Locates the newest timestamped rollback copy (`<db>.rollback_*.bak`),
  /// falling back to a legacy `<db>.bak` file if present.
  Future<File?> _findLatestRollbackCopy(String dbPath) async {
    final dbFile = File(dbPath);
    final dir = dbFile.parent;
    final baseName = p.basename(dbPath);
    final rollbackPrefix = '$baseName.rollback_';

    if (await dir.exists()) {
      final candidates = <File>[];
      await for (final entity in dir.list()) {
        if (entity is File) {
          final name = p.basename(entity.path);
          if (name.startsWith(rollbackPrefix) && name.endsWith('.bak')) {
            candidates.add(entity);
          }
        }
      }
      if (candidates.isNotEmpty) {
        candidates.sort((a, b) => p.basename(b.path).compareTo(p.basename(a.path)));
        return candidates.first;
      }
    }

    final legacyBak = File('$dbPath.bak');
    if (await legacyBak.exists()) {
      return legacyBak;
    }
    return null;
  }

  /// Checks whether a rollback backup copy (.bak) exists from a previous failed restore.
  Future<bool> hasRollbackCopy() async {
    final db = await _dbService.database;
    final backupCopy = await _findLatestRollbackCopy(db.path);
    return backupCopy != null;
  }

  /// Restores the database from the preserved rollback copy (.bak) and validates integrity.
  Future<void> revertToRollbackCopy() async {
    final db = await _dbService.database;
    final String dbPath = db.path;
    final backupCopy = await _findLatestRollbackCopy(dbPath);
    if (backupCopy == null || !await backupCopy.exists()) {
      throw Exception('${ServiceErrorCode.backupNoRollbackCopy}: No previous rollback backup copy (.bak) available.');
    }

    await _dbService.close();

    final target = File(dbPath);
    final walFile = File('$dbPath-wal');
    final shmFile = File('$dbPath-shm');

    try {
      if (await target.exists()) await target.delete();
      if (await walFile.exists()) await walFile.delete();
      if (await shmFile.exists()) await shmFile.delete();

      await backupCopy.copy(dbPath);
      await backupCopy.delete();
    } catch (e) {
      AppLog.error('Error during rollback copy restoration: $e');
      rethrow;
    }

    // Verify restored DB
    final revertedDb = await _dbService.database;
    final integrityCheck = await revertedDb.rawQuery('PRAGMA integrity_check');
    if (integrityCheck.isEmpty ||
        integrityCheck.first.values.first.toString().toLowerCase() != 'ok') {
      AppLog.error('Reverted database failed integrity check: $integrityCheck');
      throw DatabaseIntegrityException(
        backupCopy.path,
        '${ServiceErrorCode.backupRollbackIntegrityFailed}: Database integrity check failed after rollback: $integrityCheck',
      );
    }
    AppLog.info('Successfully reverted database to pre-restore rollback copy.');
  }

  Future<void> _logBackupAttempt(
    String status, {
    String? error,
    required String triggerType,
    String? folder,
  }) async {
    final db = await _dbService.database;
    await db.insert('backup_logs', {
      'timestamp': DateTime.now().toLocal().toIso8601String(),
      'status': status,
      'error_message': error,
      'target_folder': folder,
      'trigger_type': triggerType,
    });

    // Prune backup_logs: cap successful logs at 50, and recent failure/attempt logs at 100
    try {
      await db.execute('''
        DELETE FROM backup_logs 
        WHERE status = 'success' 
        AND id NOT IN (
          SELECT id FROM backup_logs WHERE status = 'success' ORDER BY id DESC LIMIT 50
        )
      ''');
      await db.execute('''
        DELETE FROM backup_logs 
        WHERE status != 'success' 
        AND id NOT IN (
          SELECT id FROM backup_logs WHERE status != 'success' ORDER BY id DESC LIMIT 100
        )
      ''');
    } catch (e) {
      AppLog.error('Backup log pruning error: $e');
    }
  }

  // Scheduling logic
  bool _isScheduledRunning = false;
  DateTime? _lastCheckedMemoryTime;

  Future<void> checkAndRunScheduledBackup() async {
    if (_isScheduledRunning) return;
    _isScheduledRunning = true;

    try {
      final enabled =
          await _settingsService.getSetting('backup_auto_enabled') == 'true';
      if (!enabled) return;

      final now = DateTime.now();

      // Throttle 'last_checked_at' DB writes: update only once every 10 minutes to save disk IO
      if (_lastCheckedMemoryTime == null ||
          now.difference(_lastCheckedMemoryTime!).inMinutes >= 10) {
        _lastCheckedMemoryTime = now;
        await _settingsService.saveSetting(
          'last_checked_at',
          now.toIso8601String(),
        );
      }

      final lastBackupStr = await _settingsService.getSetting('last_backup_at');
      final lastAttemptStr =
          await _settingsService.getSetting('last_backup_attempt_at');
      final failureCount = int.tryParse(
            await _settingsService.getSetting('backup_failure_count') ?? '0',
          ) ??
          0;

      // Exponential backoff check for failed scheduled attempts (15m, 30m, 60m, 120m, 240m, up to 360m / 6h)
      if (failureCount > 0 && lastAttemptStr != null) {
        final lastAttempt = DateTime.tryParse(lastAttemptStr);
        if (lastAttempt != null) {
          final backoffMinutes = (15 * (1 << (failureCount - 1).clamp(0, 5))).clamp(15, 360);
          if (now.difference(lastAttempt).inMinutes < backoffMinutes) {
            // Still in backoff window, skip retry
            return;
          }
        }
      }

      final frequency =
          await _settingsService.getSetting('backup_frequency') ?? 'Daily';
      final timeStr =
          await _settingsService.getSetting('backup_time') ?? '00:00';
      final dayOfWeek = int.tryParse(
            await _settingsService.getSetting('backup_day_of_week') ?? '1',
          ) ??
          1;
      final rawDayOfMonth = int.tryParse(
            await _settingsService.getSetting('backup_day_of_month') ?? '1',
          ) ??
          1;
      // Constrain monthly backup day to valid calendar boundaries [1, 28] to prevent silent skipping bugs on shorter months (e.g. February)
      final dayOfMonth = rawDayOfMonth.clamp(1, 28);
      final month = int.tryParse(
            await _settingsService.getSetting('backup_month') ?? '0',
          ) ??
          0;

      final lastBackup = lastBackupStr != null
          ? DateTime.tryParse(lastBackupStr)
          : null;

      DateTime lastScheduledOccurrence = _calculateLastScheduledOccurrence(
        now,
        frequency,
        timeStr,
        dayOfWeek,
        dayOfMonth,
        month,
      );

      bool shouldBackup = false;
      // Deterministic check: if we haven't backed up since the last scheduled window began
      if (lastBackup == null || lastBackup.isBefore(lastScheduledOccurrence)) {
        shouldBackup = true;
      }

      if (shouldBackup) {
        // Prevent continuous re-attempts within the exact same minute window if an attempt already occurred
        if (lastAttemptStr != null) {
          final lastAttempt = DateTime.tryParse(lastAttemptStr);
          if (lastAttempt != null && now.difference(lastAttempt).inMinutes < 5) {
            return;
          }
        }

        // Re-verify connection silently
        if (await _gDriveService.isConnected()) {
          try {
            await performFullBackup(triggerType: 'scheduled');
          } catch (e) {
            AppLog.error('Scheduled backup failed: $e');
          }
        } else {
          final nowIso = now.toIso8601String();
          await _settingsService.saveSetting('last_backup_attempt_at', nowIso);
          final currentFailures = failureCount + 1;
          await _settingsService.saveSetting(
            'backup_failure_count',
            currentFailures.toString(),
          );
          // Only log a failure record if the previous logged failure was more than 15 minutes ago
          final lastFailureLoggedStr = await _settingsService.getSetting('last_backup_failure_logged_at');
          bool shouldLogFailure = true;
          if (lastFailureLoggedStr != null) {
            final lastLogged = DateTime.tryParse(lastFailureLoggedStr);
            if (lastLogged != null && now.difference(lastLogged).inMinutes < 15) {
              shouldLogFailure = false;
            }
          }
          if (shouldLogFailure) {
            await _settingsService.saveSetting('last_backup_failure_logged_at', nowIso);
            await _logBackupAttempt(
              'failure',
              error: '${ServiceErrorCode.backupDriveConnectionFailed}: Google Drive connection or authentication failed during scheduled backup.',
              triggerType: 'scheduled',
            );
          }
        }
      }
    } finally {
      _isScheduledRunning = false;
    }
  }

  DateTime calculateLastScheduledOccurrence(
    DateTime now,
    String frequency,
    String timeStr,
    int dayOfWeek,
    int dayOfMonth,
    int month,
  ) => _calculateLastScheduledOccurrence(now, frequency, timeStr, dayOfWeek, dayOfMonth, month);

  DateTime _calculateLastScheduledOccurrence(
    DateTime now,
    String frequency,
    String timeStr,
    int dayOfWeek,
    int dayOfMonth,
    int month,
  ) {
    final timeParts = timeStr.split(':');
    final hour = timeParts.isNotEmpty ? (int.tryParse(timeParts[0]) ?? 0) : 0;
    final minute = timeParts.length > 1 ? (int.tryParse(timeParts[1]) ?? 0) : 0;

    DateTime scheduledToday = DateTime(
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );

    if (frequency == 'Daily') {
      return now.isAfter(scheduledToday)
          ? scheduledToday
          : scheduledToday.subtract(const Duration(days: 1));
    } else if (frequency == 'Weekly') {
      int diff = now.weekday - dayOfWeek;
      if (diff < 0) diff += 7;

      DateTime lastOccurrenceDay = scheduledToday.subtract(
        Duration(days: diff),
      );
      if (now.isBefore(lastOccurrenceDay)) {
        lastOccurrenceDay = lastOccurrenceDay.subtract(const Duration(days: 7));
      }
      return lastOccurrenceDay;
    } else if (frequency == 'Monthly') {
      // Clamp day of month to days 1–28 to eliminate date-skipping anomalies on shorter months (February and 30-day months)
      final validDay = dayOfMonth.clamp(1, 28);
      DateTime target = DateTime(now.year, now.month, validDay, hour, minute);

      if (month != 0) {
        // Annual backup for a specific month
        target = DateTime(now.year, month, validDay, hour, minute);
        if (now.isBefore(target)) {
          target = DateTime(now.year - 1, month, validDay, hour, minute);
        }
      } else {
        // Every month
        if (now.isBefore(target)) {
          // DateTime handles month overflow (e.g., month 0 becomes December of previous year)
          target = DateTime(now.year, now.month - 1, validDay, hour, minute);
        }
      }
      return target;
    }
    return DateTime(2000);
  }
}
