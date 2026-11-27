import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../utils/service_localization.dart';
import 'app_log.dart';
import 'database_schema.dart';
import 'database_seeder.dart';
import 'database_snapshot.dart';
import 'user_service.dart';

/// Executes versioned SQLite schema upgrades (`v2`..`v22`), pre-migration
/// snapshots, integrity checks, and migration audit logging.
class DatabaseMigrations {
  const DatabaseMigrations();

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
          'action': AuditActionCode.dbMigrationWarning,
          'action_code': AuditActionCode.dbMigrationWarning,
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

  Future<void> onUpgrade(
    Database db,
    int oldVersion,
    int newVersion, {
    required DatabaseSnapshotService snapshotService,
    Future<bool> Function(int oldVersion, int newVersion)? onMigrationConfirmationRequired,
  }) async {
    // 1. User confirmation before applying schema migrations if handler is registered
    if (onMigrationConfirmationRequired != null) {
      final bool confirmed = await onMigrationConfirmationRequired(oldVersion, newVersion);
      if (!confirmed) {
        AppLog.warning('[DatabaseMigration] Migration from v$oldVersion to v$newVersion was rejected by user.');
        await _recordMigrationAuditLog(
          db,
          action: AuditActionCode.dbMigrationCancelled,
          details: 'Database migration from v$oldVersion to v$newVersion cancelled by user.',
        );
        throw StateError('Database migration from v$oldVersion to v$newVersion was rejected by the user.');
      }
    }

    // 2. Audit log recording at the beginning of migration
    await _recordMigrationAuditLog(
      db,
      action: AuditActionCode.dbMigrationStarted,
      details: 'Started database schema migration from v$oldVersion to v$newVersion.',
    );

    // 3. Automated pre-migration snapshot
    await snapshotService.createPreMigrationBackup(db, oldVersion, newVersion);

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
        await DatabaseSeeder.seedDefaultAdmin(
          db,
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        await DatabaseSeeder.insertSampleData(db);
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
        await DatabaseSchema.createAuditLogsTable(db);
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
        await DatabaseSchema.createAuditLogsTable(db);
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
              action: AuditActionCode.dbDoctorsMerged,
              details: 'Merged duplicate doctor records and updated linked patients: $dupNames',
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
              details: 'Could not enforce unique patient file_no index due to duplicates: $dupList',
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
      action: AuditActionCode.dbMigrationCompleted,
      details: 'Completed database schema migration from v$oldVersion to v$newVersion and verified integrity.',
    );
  }
}
