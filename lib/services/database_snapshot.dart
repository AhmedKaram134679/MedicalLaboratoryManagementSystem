import 'dart:io';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'app_log.dart';

/// Handles WAL checkpointing, consolidated pre-migration file snapshots, and
/// snapshot retention pruning before schema upgrades.
class DatabaseSnapshotService {
  /// Tracks whether a consolidated pre-migration snapshot has already been taken
  /// for the current upgrade lifecycle so only one snapshot is created per upgrade.
  String? _preMigrationSnapshotCreatedForPath;

  Future<void> checkAndPerformPreMigrationBackup(
    String dbPath,
    int targetVersion,
  ) async {
    _preMigrationSnapshotCreatedForPath = null;
    if (dbPath == ':memory:' || dbPath.isEmpty) return;
    try {
      final dbFile = File(dbPath);
      if (await dbFile.exists()) {
        int currentVersion = 0;
        try {
          final tempDb = await openReadOnlyDatabase(dbPath);
          final res = await tempDb.rawQuery('PRAGMA user_version');
          currentVersion = (res.first.values.first as int?) ?? 0;
          await tempDb.close();
        } catch (e) {
          AppLog.warning('[DatabaseMigration] Could not query user_version of existing database: $e');
        }

        if (currentVersion > 0 && currentVersion < targetVersion) {
          // Flush any pending WAL frames into the main DB file before copying
          try {
            final checkpointDb = await openDatabase(dbPath);
            await checkpointDb.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
            await checkpointDb.close();
          } catch (e) {
            AppLog.warning('[DatabaseMigration] WAL checkpoint prior to snapshot returned warning: $e');
          }

          final dir = dbFile.parent.path;
          final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-').replaceAll('.', '_');
          final backupPath = join(dir, 'mlms_pre_migration_v${currentVersion}_to_v${targetVersion}_$timestamp.bak');
          await dbFile.copy(backupPath);
          _preMigrationSnapshotCreatedForPath = dbPath;
          AppLog.info('[DatabaseMigration] Automated consolidated pre-migration snapshot saved to: $backupPath');
          await prunePreMigrationBackups(dir, maxRetained: 1);
        }
      }
    } catch (e) {
      AppLog.warning('[DatabaseMigration WARNING] Automated pre-migration backup failed: $e');
    }
  }

  Future<void> createPreMigrationBackup(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    final dbPath = db.path;
    if (dbPath == ':memory:' || dbPath.isEmpty) {
      AppLog.info('[DatabaseMigration] In-memory database detected, skipping file snapshot.');
      return;
    }

    // Avoid duplicate snapshot if checkAndPerformPreMigrationBackup already created one for this upgrade
    if (_preMigrationSnapshotCreatedForPath == dbPath) {
      _preMigrationSnapshotCreatedForPath = null;
      return;
    }

    try {
      // Flush WAL frames into the main database file before snapshot copy
      try {
        await db.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
      } catch (e) {
        AppLog.warning('[DatabaseMigration] WAL checkpoint during onUpgrade snapshot warning: $e');
      }

      final file = File(dbPath);
      if (await file.exists()) {
        final dir = file.parent.path;
        final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-').replaceAll('.', '_');
        final backupPath = join(dir, 'mlms_pre_migration_v${oldVersion}_to_v${newVersion}_$timestamp.bak');
        if (!await File(backupPath).exists()) {
          await file.copy(backupPath);
          AppLog.info('[DatabaseMigration] Automated consolidated pre-migration snapshot created at: $backupPath');
          await prunePreMigrationBackups(dir, maxRetained: 1);
        }
      }
    } catch (e) {
      AppLog.warning('[DatabaseMigration WARNING] Could not create onUpgrade backup: $e');
    }
  }

  /// Strict retention policy: prunes automated pre-migration snapshots (*.bak),
  /// retaining at most [maxRetained] newest files to prevent unbounded disk accumulation.
  static Future<void> prunePreMigrationBackups(
    String directoryPath, {
    int maxRetained = 1,
  }) async {
    try {
      final dir = Directory(directoryPath);
      if (!await dir.exists()) return;

      final entities = await dir.list().toList();
      final backupFiles = <File>[];

      for (final entity in entities) {
        if (entity is File) {
          final name = entity.uri.pathSegments.last;
          if (name.startsWith('mlms_pre_migration_') && name.endsWith('.bak')) {
            backupFiles.add(entity);
          }
        }
      }

      if (backupFiles.length <= maxRetained) return;

      // Sort files by last modified time descending (newest first)
      final filesWithTime = <MapEntry<File, DateTime>>[];
      for (final f in backupFiles) {
        try {
          final stat = await f.stat();
          filesWithTime.add(MapEntry(f, stat.modified));
        } catch (e) {
          AppLog.warning('[DatabaseMigration] Could not read modified timestamp for ${f.path}: $e');
          filesWithTime.add(MapEntry(f, DateTime.fromMillisecondsSinceEpoch(0)));
        }
      }

      filesWithTime.sort((a, b) => b.value.compareTo(a.value));

      // Retain the newest `maxRetained` files, delete any older snapshots beyond the limit
      final filesToDelete = filesWithTime.skip(maxRetained);
      for (final entry in filesToDelete) {
        try {
          await entry.key.delete();
          AppLog.info('[DatabaseMigration] Pruned obsolete pre-migration snapshot: ${entry.key.path}');
        } catch (e) {
          AppLog.warning('[DatabaseMigration WARNING] Failed to prune snapshot ${entry.key.path}: $e');
        }
      }
    } catch (e) {
      AppLog.warning('[DatabaseMigration WARNING] Could not enforce pre-migration backup retention policy: $e');
    }
  }
}
