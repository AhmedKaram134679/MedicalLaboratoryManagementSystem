import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'app_log.dart';
import 'database_migrations.dart';
import 'database_schema.dart';
import 'database_snapshot.dart';

export 'database_migrations.dart';
export 'database_schema.dart';
export 'database_seeder.dart';
export 'database_snapshot.dart';

/// Singleton facade managing SQLite connection lifecycle and delegating
/// schema creation, versioned migrations, pre-migration snapshots, and seeding.
class DatabaseService {
  static const int _databaseVersion = 22;
  static final DatabaseService _instance = DatabaseService._internal();
  static Database? _database;

  factory DatabaseService() => _instance;

  DatabaseService._internal();

  final DatabaseSnapshotService _snapshotService = DatabaseSnapshotService();
  final DatabaseMigrations _migrations = const DatabaseMigrations();

  static String? _customDbPath;

  /// Optional callback to confirm schema migrations with the user before execution.
  /// If provided and returns false, migration is aborted.
  static Future<bool> Function(int oldVersion, int newVersion)? onMigrationConfirmationRequired;

  static void setMigrationConfirmationHandler(Future<bool> Function(int oldVersion, int newVersion)? handler) {
    onMigrationConfirmationRequired = handler;
  }

  @visibleForTesting
  static void setDatabaseForTesting(Database? testDb, {String? customPath}) {
    _database = testDb;
    _customDbPath = customPath ?? (testDb != null && testDb.path != ':memory:' ? testDb.path : null);
    _dbOpenCompleter = null;
  }

  static Completer<Database>? _dbOpenCompleter;

  Future<Database> get database async {
    if (_database != null) return _database!;
    if (_dbOpenCompleter != null) return _dbOpenCompleter!.future;

    _dbOpenCompleter = Completer<Database>();
    try {
      _database = await _initDatabase();
      _dbOpenCompleter!.complete(_database);
    } catch (e) {
      _dbOpenCompleter!.completeError(e);
      _dbOpenCompleter = null; // Reset to allow retry
      rethrow;
    }
    return _dbOpenCompleter!.future;
  }

  /// Initiates database opening in background without waiting for result.
  void preWarm() async {
    try {
      await database;
    } catch (e) {
      AppLog.error('DB Pre-warm error: $e');
    }
  }

  Future<void> close() async {
    final db = _database;
    if (db != null) {
      await db.close();
      _database = null;
      _dbOpenCompleter = null;
    }
  }

  Future<Database> _initDatabase() async {
    String path;
    if (_customDbPath != null && _customDbPath!.isNotEmpty) {
      path = _customDbPath!;
    } else {
      Directory documentsDirectory = await getApplicationDocumentsDirectory();
      path = join(documentsDirectory.path, 'mlms_database.db');
    }

    // Automatically snapshot database before applying migrations if upgrading
    await _snapshotService.checkAndPerformPreMigrationBackup(path, _databaseVersion);

    Database db = await openDatabase(
      path,
      version: _databaseVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA journal_mode=WAL;');
        await db.execute('PRAGMA busy_timeout=5000;');
      },
      onCreate: onCreate,
      onUpgrade: onUpgrade,
      onOpen: (db) async {
        await db.execute('PRAGMA foreign_keys = ON;');
        await ensureAuditLogsStructuredColumns(db);
      },
    );

    return db;
  }

  /// Strict retention policy: prunes automated pre-migration snapshots (*.bak),
  /// retaining at most [maxRetained] newest files to prevent unbounded disk accumulation.
  static Future<void> prunePreMigrationBackups(String directoryPath, {int maxRetained = 1}) =>
      DatabaseSnapshotService.prunePreMigrationBackups(directoryPath, maxRetained: maxRetained);

  /// Single source of truth for creating the audit_logs table and its index.
  static Future<void> createAuditLogsTable(DatabaseExecutor db) =>
      DatabaseSchema.createAuditLogsTable(db);

  /// Ensures `action_code` and `params` columns exist on pre-existing `audit_logs` tables.
  static Future<void> ensureAuditLogsStructuredColumns(DatabaseExecutor db) =>
      DatabaseSchema.ensureAuditLogsStructuredColumns(db);

  Future onUpgrade(Database db, int oldVersion, int newVersion) =>
      _migrations.onUpgrade(
        db,
        oldVersion,
        newVersion,
        snapshotService: _snapshotService,
        onMigrationConfirmationRequired: onMigrationConfirmationRequired,
      );

  Future onCreate(Database db, int version) =>
      DatabaseSchema.onCreate(db, version);
}
