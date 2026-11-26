import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'user_service.dart';
import 'app_log.dart';

class DatabaseService {
  static const int _databaseVersion = 22;
  static final DatabaseService _instance = DatabaseService._internal();
  static Database? _database;

  factory DatabaseService() => _instance;

  DatabaseService._internal();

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
    await _checkAndPerformPreMigrationBackup(path);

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

  /// Tracks whether a consolidated pre-migration snapshot has already been taken
  /// for the current upgrade lifecycle so only one snapshot is created per upgrade.
  String? _preMigrationSnapshotCreatedForPath;

  Future<void> _checkAndPerformPreMigrationBackup(String dbPath) async {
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

        if (currentVersion > 0 && currentVersion < _databaseVersion) {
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
          final backupPath = join(dir, 'mlms_pre_migration_v${currentVersion}_to_v${_databaseVersion}_$timestamp.bak');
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

  Future<void> _createPreMigrationBackup(Database db, int oldVersion, int newVersion) async {
    final dbPath = db.path;
    if (dbPath == ':memory:' || dbPath.isEmpty) {
      AppLog.info('[DatabaseMigration] In-memory database detected, skipping file snapshot.');
      return;
    }

    // Avoid duplicate snapshot if _checkAndPerformPreMigrationBackup already created one for this upgrade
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
  static Future<void> prunePreMigrationBackups(String directoryPath, {int maxRetained = 1}) async {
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

  /// Single source of truth for creating the audit_logs table and its index.
  static Future<void> createAuditLogsTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS audit_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_name TEXT,
        action TEXT NOT NULL,
        action_code TEXT,
        params TEXT,
        data_type TEXT,
        details TEXT,
        timestamp TEXT NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_audit_logs_timestamp ON audit_logs(timestamp);');
  }

  /// Ensures `action_code` and `params` columns exist on pre-existing `audit_logs` tables.
  static Future<void> ensureAuditLogsStructuredColumns(DatabaseExecutor db) async {
    try {
      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name='audit_logs'",
      );
      if (tables.isEmpty) return;
      final cols = await db.rawQuery('PRAGMA table_info(audit_logs)');
      final colNames = cols.map((c) => c['name']?.toString()).toSet();
      if (!colNames.contains('action_code')) {
        await db.execute('ALTER TABLE audit_logs ADD COLUMN action_code TEXT');
      }
      if (!colNames.contains('params')) {
        await db.execute('ALTER TABLE audit_logs ADD COLUMN params TEXT');
      }
    } catch (e) {
      AppLog.warning('Could not ensure structured columns on audit_logs: $e');
    }
  }

  Future<void> _recordMigrationAuditLog(
    DatabaseExecutor db, {
    required String action,
    required String details,
    String? userName,
  }) async {
    try {
      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name='audit_logs'",
      );
      if (tables.isNotEmpty) {
        await db.insert('audit_logs', {
          'user_name': userName ?? 'System/Migration',
          'action': action,
          'data_type': 'DatabaseMigration',
          'details': details,
          'timestamp': DateTime.now().toIso8601String(),
        });
      }
    } catch (e) {
      AppLog.warning('Could not record migration audit log: $e');
    }
  }

  Future<void> _recordMigrationWarning(
    DatabaseExecutor db, {
    required String dataType,
    required String details,
  }) async {
    try {
      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name='audit_logs'",
      );
      if (tables.isNotEmpty) {
        await db.insert('audit_logs', {
          'user_name': 'System/Migration',
          'action': 'تحذير ترقية قاعدة البيانات (Uniqueness)',
          'data_type': dataType,
          'details': details,
          'timestamp': DateTime.now().toIso8601String(),
        });
      }
    } catch (e) {
      AppLog.warning('Could not record migration warning to audit_logs: $e');
    }
  }

  Future<void> _runMigrationStep(
    String stepName,
    Future<void> Function() action, {
    bool isCritical = true,
  }) async {
    try {
      await action();
      AppLog.info('[DatabaseMigration] Successfully executed: $stepName');
    } catch (e, stack) {
      AppLog.error('[DatabaseMigration ERROR] Failure during $stepName: $e', e, stack);
      if (isCritical) {
        throw StateError('Critical migration failure at $stepName: $e');
      }
    }
  }

  Future onUpgrade(Database db, int oldVersion, int newVersion) async {
    // 1. User confirmation before applying schema migrations if handler is registered
    if (onMigrationConfirmationRequired != null) {
      final bool confirmed = await onMigrationConfirmationRequired!(oldVersion, newVersion);
      if (!confirmed) {
        AppLog.warning('[DatabaseMigration] Migration from v$oldVersion to v$newVersion was rejected by user.');
        await _recordMigrationAuditLog(
          db,
          action: 'إلغاء ترقية قاعدة البيانات',
          details: 'تم إلغاء ترقية قاعدة البيانات من الإصدار $oldVersion إلى $newVersion بناءً على اختيار المستخدم.',
        );
        throw StateError('Database migration from v$oldVersion to v$newVersion was rejected by the user.');
      }
    }

    // 2. Audit log recording at the beginning of migration
    await _recordMigrationAuditLog(
      db,
      action: 'بدء ترقية قاعدة البيانات',
      details: 'بدء تنفيذ ترقية مخطط قاعدة البيانات من الإصدار $oldVersion إلى $newVersion.',
    );

    // 3. Automated pre-migration snapshot
    await _createPreMigrationBackup(db, oldVersion, newVersion);

    if (oldVersion < 2) {
      await _runMigrationStep('v2 base tables and sample data', () async {
        await db.execute('''
          CREATE TABLE IF NOT EXISTS test_results (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            patient_test_id INTEGER NOT NULL,
            field_name TEXT NOT NULL,
            result_value TEXT,
            unit TEXT,
            normal_range TEXT,
            is_abnormal INTEGER DEFAULT 0,
            FOREIGN KEY (patient_test_id) REFERENCES patient_tests (id)
          )
        ''');
        await db.execute('''
          CREATE TABLE IF NOT EXISTS inventory (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            item_name TEXT NOT NULL,
            quantity REAL DEFAULT 0,
            unit TEXT,
            min_threshold REAL DEFAULT 5,
            last_updated TEXT
          )
        ''');
        final adminPassword = await UserService.hashPasswordAsync(
          'admin',
          salt: UserService.generateRandomSalt(),
        );
        await db.insert('users', {
          'username': 'admin',
          'password': adminPassword,
          'role': 'admin',
          'full_name': 'مدير النظام',
          'force_password_change': 0,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        await _insertSampleData(db);
      });
    }

    if (oldVersion < 3) {
      await _runMigrationStep('v3 patients file_no', () async {
        await db.execute('ALTER TABLE patients ADD COLUMN file_no TEXT');
      });
      await _runMigrationStep('v3 patient_tests sort_order', () async {
        await db.execute(
          'ALTER TABLE patient_tests ADD COLUMN sort_order INTEGER DEFAULT 0',
        );
      });
    }

    if (oldVersion < 4) {
      await _runMigrationStep('v4 audit_logs & app_settings', () async {
        await createAuditLogsTable(db);
        await db.execute('''
          CREATE TABLE IF NOT EXISTS app_settings (
            key TEXT PRIMARY KEY,
            value TEXT
          )
        ''');
      });
    }

    if (oldVersion < 5) {
      await _runMigrationStep('v5 tests_metadata is_active', () async {
        await db.execute(
          'ALTER TABLE tests_metadata ADD COLUMN is_active INTEGER DEFAULT 1',
        );
      });
    }

    if (oldVersion < 6) {
      await _runMigrationStep('v6 patient_tests comment', () async {
        await db.execute('ALTER TABLE patient_tests ADD COLUMN comment TEXT');
      });
    }

    if (oldVersion < 7) {
      await _runMigrationStep('v7 inventory category, expiry_date, notes', () async {
        await db.execute('ALTER TABLE inventory ADD COLUMN category TEXT');
        await db.execute('ALTER TABLE inventory ADD COLUMN expiry_date TEXT');
        await db.execute('ALTER TABLE inventory ADD COLUMN notes TEXT');

        await db.execute('''
          CREATE TABLE test_inventory_consumption (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            test_metadata_id INTEGER NOT NULL,
            inventory_item_id INTEGER NOT NULL,
            quantity_consumed REAL NOT NULL,
            FOREIGN KEY (test_metadata_id) REFERENCES tests_metadata (id),
            FOREIGN KEY (inventory_item_id) REFERENCES inventory (id)
          )
        ''');

        final cols = await db.rawQuery("PRAGMA table_info(audit_logs)");
        final colNames = cols.map((c) => c['name'] as String).toSet();
        if (!colNames.contains('details')) {
          await db.execute('ALTER TABLE audit_logs ADD COLUMN details TEXT');
        }
      });
    }

    if (oldVersion < 8) {
      await _runMigrationStep('v8 patients notes', () async {
        await db.execute('ALTER TABLE patients ADD COLUMN notes TEXT');
      });
    }

    if (oldVersion < 9) {
      await _runMigrationStep('v9 admin_requests', () async {
        await db.execute('''
          CREATE TABLE admin_requests (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            username TEXT NOT NULL,
            request_type TEXT NOT NULL,
            details TEXT,
            status TEXT DEFAULT 'Pending',
            created_at TEXT NOT NULL
          )
        ''');
      });
    }

    if (oldVersion < 11) {
      await _runMigrationStep('v11 reports table', () async {
        await db.execute('''
          CREATE TABLE reports (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            type TEXT NOT NULL,
            generated_by TEXT,
            generated_at TEXT NOT NULL,
            status TEXT NOT NULL,
            metadata TEXT,
            columns TEXT,
            data TEXT,
            item_count INTEGER,
            notes TEXT
          )
        ''');
      });
    }

    if (oldVersion < 12) {
      await _runMigrationStep('v12 backup_logs table', () async {
        await db.execute('''
          CREATE TABLE backup_logs (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            timestamp TEXT NOT NULL,
            status TEXT NOT NULL,
            error_message TEXT,
            target_folder TEXT,
            trigger_type TEXT NOT NULL
          )
        ''');
      });
    }

    if (oldVersion < 14) {
      await _runMigrationStep('v14 test_inventory_usage table', () async {
        await db.execute('''
          CREATE TABLE test_inventory_usage (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            test_id INTEGER NOT NULL,
            inventory_id INTEGER NOT NULL,
            quantity REAL NOT NULL,
            FOREIGN KEY (test_id) REFERENCES tests_metadata (id),
            FOREIGN KEY (inventory_id) REFERENCES inventory (id)
          )
        ''');

        final tables = await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type='table' AND name='test_inventory_consumption'",
        );
        if (tables.isNotEmpty) {
          await db.execute('''
            INSERT INTO test_inventory_usage (test_id, inventory_id, quantity)
            SELECT test_metadata_id, inventory_item_id, quantity_consumed
            FROM test_inventory_consumption
          ''');
          await db.execute('DROP TABLE test_inventory_consumption');
        }
      });
    }

    if (oldVersion < 15) {
      await _runMigrationStep('v15 updated_at timestamp columns', () async {
        await db.execute(
          'ALTER TABLE patient_tests ADD COLUMN updated_at TEXT',
        );
        await db.execute('ALTER TABLE patients ADD COLUMN updated_at TEXT');

        await db.execute('UPDATE patient_tests SET updated_at = created_at');
        await db.execute('UPDATE patients SET updated_at = created_at');
      });
    }

    if (oldVersion < 16) {
      await _runMigrationStep('v16 performance indexes', () async {
        await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_patients_created_at ON patients (created_at)',
        );
        await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_pt_status_patient ON patient_tests (status, patient_id)',
        );
        await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_pt_created_at ON patient_tests (created_at)',
        );
        await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_tr_patient_test_id ON test_results (patient_test_id)',
        );
        await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_inv_qty_expiry ON inventory (quantity, expiry_date)',
        );
      });
    }

    if (oldVersion < 17) {
      await _runMigrationStep('v17 test_inventory_usage IF NOT EXISTS', () async {
        await db.execute('''
          CREATE TABLE IF NOT EXISTS test_inventory_usage (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            test_id INTEGER NOT NULL,
            inventory_id INTEGER NOT NULL,
            quantity REAL NOT NULL,
            FOREIGN KEY (test_id) REFERENCES tests_metadata (id),
            FOREIGN KEY (inventory_id) REFERENCES inventory (id)
          )
        ''');

        final tables = await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type='table' AND name='test_inventory_consumption'",
        );
        if (tables.isNotEmpty) {
          await db.execute('''
            INSERT INTO test_inventory_usage (test_id, inventory_id, quantity)
            SELECT test_metadata_id, inventory_item_id, quantity_consumed
            FROM test_inventory_consumption
          ''');
          await db.execute('DROP TABLE test_inventory_consumption');
        }
      });

      await _runMigrationStep('v17 tests_metadata template_type', () async {
        await db.execute('ALTER TABLE tests_metadata ADD COLUMN template_type TEXT');

        await db.rawUpdate('''
          UPDATE tests_metadata 
          SET template_type = CASE 
            WHEN LOWER(name) LIKE '%urine%' OR LOWER(name) LIKE '%بول%' THEN 'urine'
            WHEN LOWER(name) LIKE '%stool%' OR LOWER(name) LIKE '%براز%' THEN 'stool'
            WHEN LOWER(name) LIKE '%vitamin d%' OR LOWER(name) LIKE '%فيتامين د%' OR LOWER(name) LIKE '%vit d%' THEN 'vitamin_d'
            ELSE 'generic'
          END
        ''');
      });
    }

    if (oldVersion < 18 && newVersion >= 18) {
      await _runMigrationStep('v18 force_password_change column', () async {
        await db.execute(
          'ALTER TABLE users ADD COLUMN force_password_change INTEGER DEFAULT 0',
        );
      }, isCritical: true);

      await _runMigrationStep('v18 password hash migration', () async {
        final userList = await db.query('users');
        for (var u in userList) {
          final String username = (u['username'] as String?) ?? '';
          final String pwd = (u['password'] as String?) ?? '';
          final bool isAlreadyHashed = pwd.startsWith('pbkdf2_') || (pwd.length == 64 && RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(pwd));
          if (pwd.isNotEmpty && !isAlreadyHashed) {
            final hashed = await UserService.hashPasswordAsync(pwd, salt: username);
            await db.update(
              'users',
              {'password': hashed},
              where: 'id = ?',
              whereArgs: [u['id']],
            );
          }
        }
      }, isCritical: true);

      await _runMigrationStep('v18 normalize stool test result field names', () async {
        await db.rawUpdate('''
          UPDATE test_results
          SET field_name = 'Pus cells'
          WHERE LOWER(field_name) = 'pus cells'
        ''');
        await db.rawUpdate('''
          UPDATE test_results
          SET field_name = 'RBCs'
          WHERE LOWER(field_name) = 'r.b.cs' OR LOWER(field_name) = 'rbcs'
        ''');
        await db.rawUpdate('''
          UPDATE test_results
          SET field_name = 'Starch granules'
          WHERE LOWER(field_name) = 'starch granules'
        ''');
        await db.rawUpdate('''
          UPDATE test_results
          SET field_name = 'Fat globules'
          WHERE LOWER(field_name) = 'fat globules'
        ''');
        await db.rawUpdate('''
          UPDATE test_results
          SET field_name = 'Vegetable cells'
          WHERE LOWER(field_name) = 'vegetable cells'
        ''');
        await db.rawUpdate('''
          UPDATE test_results
          SET field_name = 'Muscle fibers'
          WHERE LOWER(field_name) = 'muscle fibers' OR LOWER(field_name) = 'muscle fibres'
        ''');
      }, isCritical: true);
    }

    if (oldVersion < 19 && newVersion >= 19) {
      await _runMigrationStep('v19 patients address column', () async {
        await db.execute('ALTER TABLE patients ADD COLUMN address TEXT');
      }, isCritical: true);
    }

    if (oldVersion < 20 && newVersion >= 20) {
      await _runMigrationStep('v20 audit_logs timestamp index', () async {
        await createAuditLogsTable(db);
      }, isCritical: true);
    }

    if (oldVersion < 21 && newVersion >= 21) {
      await _runMigrationStep('v21 nullable patients age', () async {
        final tables = await db.rawQuery("SELECT name FROM sqlite_master WHERE type='table' AND name='patients'");
        if (tables.isNotEmpty) {
          final patientCols = await db.rawQuery("PRAGMA table_info(patients)");
          final colNames = patientCols.map((c) => c['name'] as String).toSet();

          // Safely disable foreign key checks during table drop and replacement
          await db.execute('PRAGMA foreign_keys = OFF;');
          await db.execute('PRAGMA defer_foreign_keys = ON;');
          await db.execute('PRAGMA legacy_alter_table = ON;');
          try {
            // If age is already nullable or if patients table is in early intermediate migration state without file_no, handle dynamically
            final hasAge = colNames.contains('age');
            final hasFileNo = colNames.contains('file_no');
            final hasAddress = colNames.contains('address');
            final hasNotes = colNames.contains('notes');
            final hasGender = colNames.contains('gender');
            final hasPhone = colNames.contains('phone');

            await db.execute('DROP TABLE IF EXISTS patients_new;');
            await db.execute('''
              CREATE TABLE patients_new (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                daily_id INTEGER NOT NULL,
                file_no TEXT,
                name TEXT NOT NULL,
                age INTEGER,
                gender TEXT,
                phone TEXT,
                address TEXT,
                whatsapp INTEGER DEFAULT 0,
                doctor_id INTEGER,
                notes TEXT,
                created_at TEXT NOT NULL,
                updated_at TEXT
              )
            ''');

            final ageExpr = hasAge ? 'CASE WHEN age = 0 THEN NULL ELSE age END' : 'NULL';
            final fileNoExpr = hasFileNo ? 'file_no' : 'NULL';
            final addressExpr = hasAddress ? 'address' : 'NULL';
            final notesExpr = hasNotes ? 'notes' : 'NULL';
            final genderExpr = hasGender ? 'gender' : 'NULL';
            final phoneExpr = hasPhone ? 'phone' : 'NULL';
            final whatsappExpr = colNames.contains('whatsapp') ? 'whatsapp' : '0';
            final doctorIdExpr = colNames.contains('doctor_id') ? 'doctor_id' : 'NULL';
            final updatedAtExpr = colNames.contains('updated_at') ? 'updated_at' : 'NULL';

            await db.execute('''
              INSERT INTO patients_new (id, daily_id, file_no, name, age, gender, phone, address, whatsapp, doctor_id, notes, created_at, updated_at)
              SELECT id, daily_id, $fileNoExpr, name, $ageExpr, $genderExpr, $phoneExpr, $addressExpr, $whatsappExpr, $doctorIdExpr, $notesExpr, created_at, $updatedAtExpr
              FROM patients
            ''');
            await db.execute('DROP TABLE patients');
            await db.execute('ALTER TABLE patients_new RENAME TO patients');
            await db.execute('CREATE INDEX IF NOT EXISTS idx_patients_created_at ON patients (created_at);');
          } finally {
            // Always restore foreign key constraints and verify integrity
            await db.execute('PRAGMA legacy_alter_table = OFF;');
            await db.execute('PRAGMA defer_foreign_keys = OFF;');
            await db.execute('PRAGMA foreign_keys = ON;');
            final fkViolations = await db.rawQuery('PRAGMA foreign_key_check;');
            if (fkViolations.isNotEmpty) {
              AppLog.error('[DatabaseMigration ERROR] Foreign key constraint violations detected after v21 migration: $fkViolations');
              throw StateError('Foreign key constraint violations detected after v21 migration: $fkViolations');
            }
          }
        }
      }, isCritical: true);
    }

    if (oldVersion < 22 && newVersion >= 22) {
      await _runMigrationStep('v22 uniqueness constraints on doctors and file_no', () async {
        // 1. Doctor names uniqueness with automatic deduplication and foreign key re-linking
        try {
          // Identify duplicate doctor names
          final dupDoctors = await db.rawQuery('''
            SELECT name, COUNT(*) as cnt 
            FROM doctors 
            GROUP BY name 
            HAVING COUNT(*) > 1
          ''');

          if (dupDoctors.isNotEmpty) {
            final dupNames = dupDoctors.map((d) => "'${d['name']}' (${d['cnt']} records)").join(', ');
            AppLog.info('[DatabaseMigration] Merging duplicate doctors before creating unique index: $dupNames');

            // For each duplicate doctor name, retain the lowest ID (canonical) and merge subsequent duplicates
            for (final dup in dupDoctors) {
              final docName = dup['name'] as String;
              final matchingRecords = await db.rawQuery(
                'SELECT id FROM doctors WHERE name = ? ORDER BY id ASC',
                [docName],
              );

              if (matchingRecords.length > 1) {
                final canonicalId = matchingRecords.first['id'] as int;
                final redundantIds = matchingRecords.skip(1).map((r) => r['id'] as int).toList();

                // Re-link patients foreign keys from redundant doctor IDs to canonical ID
                for (final oldId in redundantIds) {
                  await db.rawUpdate(
                    'UPDATE patients SET doctor_id = ? WHERE doctor_id = ?',
                    [canonicalId, oldId],
                  );
                }

                // Delete redundant doctor records
                final placeholders = List.filled(redundantIds.length, '?').join(', ');
                await db.rawDelete(
                  'DELETE FROM doctors WHERE id IN ($placeholders)',
                  redundantIds,
                );

                AppLog.info('[DatabaseMigration] Successfully merged doctor "$docName": kept id $canonicalId, purged $redundantIds');
              }
            }

            await _recordMigrationAuditLog(
              db,
              action: 'دمج الأطباء المكررين تلقائياً',
              details: 'تم دمج السجلات المكررة لأسماء الأطباء وتحديث المرضى المرتبطين بها: $dupNames',
            );
          }

          // Create the unique index on doctors(name)
          await db.execute('CREATE UNIQUE INDEX IF NOT EXISTS idx_unique_doctor_name ON doctors(name);');

          // Verify existence in sqlite_master
          final indexCheck = await db.rawQuery(
            "SELECT name FROM sqlite_master WHERE type = 'index' AND name = 'idx_unique_doctor_name'",
          );
          if (indexCheck.isEmpty) {
            throw StateError('Unique index idx_unique_doctor_name verification failed in sqlite_master');
          }

          AppLog.info('[DatabaseMigration] Successfully enforced and verified unique index idx_unique_doctor_name.');
        } catch (e, stack) {
          AppLog.error('[DatabaseMigration ERROR] Failed to enforce doctor uniqueness: $e', e, stack);
          rethrow;
        }

        // 2. Patient file_no partial uniqueness (ignoring NULL or empty strings)
        try {
          final dupFiles = await db.rawQuery('''
            SELECT file_no, COUNT(*) as cnt 
            FROM patients 
            WHERE file_no IS NOT NULL AND TRIM(file_no) != ''
            GROUP BY file_no 
            HAVING COUNT(*) > 1
          ''');
          if (dupFiles.isNotEmpty) {
            final dupList = dupFiles.map((f) => "'${f['file_no']}' (${f['cnt']} records)").join(', ');
            AppLog.warning(
              '[DatabaseMigration WARNING] Cannot create unique index idx_unique_patient_file_no: '
              'Duplicate patient file numbers detected in database: $dupList. '
              'Unique constraint deferred until duplicates are resolved.'
            );
            await _recordMigrationWarning(
              db,
              dataType: 'Patients',
              details: 'تعذر تطبيق القيد الفريد لأرقام ملفات المرضى لوجود أرقام مكررة: $dupList',
            );
          } else {
            await db.execute('''
              CREATE UNIQUE INDEX IF NOT EXISTS idx_unique_patient_file_no 
              ON patients(file_no) 
              WHERE file_no IS NOT NULL AND TRIM(file_no) != '';
            ''');
            AppLog.info('[DatabaseMigration] Successfully enforced unique index idx_unique_patient_file_no.');
          }
        } catch (e, stack) {
          AppLog.error('[DatabaseMigration ERROR] Failed to enforce patient file_no uniqueness: $e', e, stack);
          rethrow;
        }

        // 3. Case-insensitive username uniqueness on LOWER(username)
        try {
          final usersTableExists = await db.rawQuery(
            "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'users'",
          );
          if (usersTableExists.isNotEmpty) {
            await db.execute('''
              CREATE UNIQUE INDEX IF NOT EXISTS idx_users_username_lower 
              ON users(LOWER(username));
            ''');
            final indexCheck = await db.rawQuery(
              "SELECT name FROM sqlite_master WHERE type = 'index' AND name = 'idx_users_username_lower'",
            );
            if (indexCheck.isEmpty) {
              throw StateError('Unique index idx_users_username_lower verification failed in sqlite_master');
            }
            AppLog.info('[DatabaseMigration] Successfully enforced and verified case-insensitive unique index idx_users_username_lower.');
          }
        } catch (e, stack) {
          AppLog.error('[DatabaseMigration ERROR] Failed to enforce case-insensitive username uniqueness: $e', e, stack);
          rethrow;
        }
      }, isCritical: true);
    }

    // Post-migration database integrity and foreign key validation
    final integrityRows = await db.rawQuery('PRAGMA integrity_check;');
    final integrityResult = integrityRows.isNotEmpty ? integrityRows.first.values.first?.toString() : 'unknown';
    if (integrityResult?.toLowerCase() != 'ok') {
      final msg = 'Database integrity check failed after migration ($oldVersion -> $newVersion): $integrityResult';
      AppLog.error('[DatabaseMigration ERROR] $msg');
      throw StateError(msg);
    }

    final postFkViolations = await db.rawQuery('PRAGMA foreign_key_check;');
    if (postFkViolations.isNotEmpty) {
      final msg = 'Post-migration foreign key violations detected ($oldVersion -> $newVersion): $postFkViolations';
      AppLog.error('[DatabaseMigration ERROR] $msg');
      throw StateError(msg);
    }

    // 4. Audit log recording upon successful migration completion
    await _recordMigrationAuditLog(
      db,
      action: 'اكتمال ترقية قاعدة البيانات بنجاح',
      details: 'اكتملت ترقية مخطط قاعدة البيانات بنجاح من الإصدار $oldVersion إلى $newVersion وتم التحقق من سلامة البيانات.',
    );
  }

  Future onCreate(Database db, int version) async {
    // Users table
    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        username TEXT UNIQUE NOT NULL,
        password TEXT NOT NULL,
        role TEXT NOT NULL,
        full_name TEXT,
        force_password_change INTEGER DEFAULT 0
      )
    ''');

    // Patients table
    await db.execute('''
      CREATE TABLE patients (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        daily_id INTEGER NOT NULL,
        file_no TEXT,
        name TEXT NOT NULL,
        age INTEGER,
        gender TEXT NOT NULL,
        phone TEXT,
        address TEXT,
        whatsapp INTEGER DEFAULT 0,
        doctor_id INTEGER,
        notes TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT
      )
    ''');

    // Doctors table
    await db.execute('''
      CREATE TABLE doctors (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        specialization TEXT
      )
    ''');

    // Tests metadata table
    await db.execute('''
      CREATE TABLE tests_metadata (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        price REAL NOT NULL,
        department TEXT,
        normal_range_info TEXT,
        is_active INTEGER DEFAULT 1,
        template_type TEXT DEFAULT 'generic'
      )
    ''');

    // Test Fields table (for specific items in a test, e.g., WBC, RBC in CBC)
    await db.execute('''
      CREATE TABLE test_fields (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        test_metadata_id INTEGER NOT NULL,
        field_name TEXT NOT NULL,
        unit TEXT,
        default_range TEXT,
        FOREIGN KEY (test_metadata_id) REFERENCES tests_metadata (id)
      )
    ''');

    // Patient Tests table
    await db.execute('''
      CREATE TABLE patient_tests (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        patient_id INTEGER NOT NULL,
        test_id INTEGER NOT NULL,
        sort_order INTEGER DEFAULT 0,
        total_price REAL NOT NULL,
        discount REAL DEFAULT 0,
        paid REAL DEFAULT 0,
        status TEXT DEFAULT 'Pending',
        comment TEXT,
        inventory_deducted INTEGER DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT,
        FOREIGN KEY (patient_id) REFERENCES patients (id),
        FOREIGN KEY (test_id) REFERENCES tests_metadata (id)
      )
    ''');

    // Audit Logs table
    await createAuditLogsTable(db);

    // App Settings table
    await db.execute('''
      CREATE TABLE app_settings (
        key TEXT PRIMARY KEY,
        value TEXT
      )
    ''');

    // Test Results table
    await db.execute('''
      CREATE TABLE test_results (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        patient_test_id INTEGER NOT NULL,
        field_name TEXT NOT NULL,
        result_value TEXT,
        unit TEXT,
        normal_range TEXT,
        is_abnormal INTEGER DEFAULT 0,
        FOREIGN KEY (patient_test_id) REFERENCES patient_tests (id)
      )
    ''');

    // Inventory table
    await db.execute('''
      CREATE TABLE inventory (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        item_name TEXT NOT NULL,
        category TEXT,
        quantity REAL DEFAULT 0,
        unit TEXT,
        min_threshold REAL DEFAULT 5,
        expiry_date TEXT,
        notes TEXT,
        last_updated TEXT
      )
    ''');

    // Test Inventory Usage mapping
    await db.execute('''
      CREATE TABLE test_inventory_usage (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        test_id INTEGER NOT NULL,
        inventory_id INTEGER NOT NULL,
        quantity REAL NOT NULL,
        FOREIGN KEY (test_id) REFERENCES tests_metadata (id),
        FOREIGN KEY (inventory_id) REFERENCES inventory (id)
      )
    ''');

    // Admin Requests table
    await db.execute('''
      CREATE TABLE admin_requests (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        username TEXT NOT NULL,
        request_type TEXT NOT NULL,
        details TEXT,
        status TEXT DEFAULT 'Pending',
        created_at TEXT NOT NULL
      )
    ''');

    // Reports table
    await db.execute('''
      CREATE TABLE reports (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        type TEXT NOT NULL,
        generated_by TEXT,
        generated_at TEXT NOT NULL,
        status TEXT NOT NULL,
        metadata TEXT,
        columns TEXT,
        data TEXT,
        item_count INTEGER,
        notes TEXT
      )
    ''');

    // Backup Logs table
    await db.execute('''
      CREATE TABLE backup_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        timestamp TEXT NOT NULL,
        status TEXT NOT NULL,
        error_message TEXT,
        target_folder TEXT,
        trigger_type TEXT NOT NULL
      )
    ''');

    // Insert Default Admin with randomized cryptographic salt and non-blocking warning (force_password_change = 0)
    final adminPassword = await UserService.hashPasswordAsync(
      'admin',
      salt: UserService.generateRandomSalt(),
    );
    await db.insert('users', {
      'username': 'admin',
      'password': adminPassword,
      'role': 'admin',
      'full_name': 'مدير النظام',
      'force_password_change': 0,
    });

    // Sample Data: Tests, Fields & Inventory
    await _insertSampleData(db);

    // Create Indexes
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_patients_created_at ON patients (created_at)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_pt_status_patient ON patient_tests (status, patient_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_pt_created_at ON patient_tests (created_at)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_tr_patient_test_id ON test_results (patient_test_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_inv_qty_expiry ON inventory (quantity, expiry_date)',
    );
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_unique_doctor_name ON doctors (name)',
    );
    await db.execute('''
      CREATE UNIQUE INDEX IF NOT EXISTS idx_unique_patient_file_no 
      ON patients (file_no) 
      WHERE file_no IS NOT NULL AND TRIM(file_no) != ''
    ''');
    await db.execute('''
      CREATE UNIQUE INDEX IF NOT EXISTS idx_users_username_lower 
      ON users (LOWER(username))
    ''');
  }

  Future<void> _insertSampleData(Database db) async {
    // Clean sample data: do not insert dummy tests or inventory
  }
}
