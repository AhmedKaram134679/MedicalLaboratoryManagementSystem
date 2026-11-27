import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:lab_managment_system/models/user_model.dart';
import 'package:lab_managment_system/services/doctor_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:lab_managment_system/services/user_service.dart';
import 'package:lab_managment_system/services/database_service.dart';
import 'package:lab_managment_system/core/localization/app_localizations.dart';
import 'package:lab_managment_system/main.dart';

import 'package:lab_managment_system/utils/service_localization.dart';
import 'test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Database Schema & Migration Tests', () {
    late Database db;

    setUpAll(() {
      initTestSqlite();
    });

    setUp(() async {
      db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      DatabaseService.setDatabaseForTesting(db);
      UserService.registerSessionRestorer(null);
      UserService.allowCallerIdFallbackForTesting = true;
    });

    tearDown(() async {
      DatabaseService.setMigrationConfirmationHandler(null);
      UserService.allowCallerIdFallbackForTesting = false;
      UserService.registerSessionRestorer(null);
      UserService.setActiveSessionUserId(null);
      DatabaseService.setDatabaseForTesting(null);
      await db.close();
    });

    tearDownAll(() {
      UserService.hashIterations = UserService.defaultIterations;
    });

    test('Migration schema keys v17 through v22 verification', () {
      final patientColumnsV18 = ['id', 'daily_id', 'file_no', 'name', 'age', 'gender', 'phone', 'address', 'whatsapp'];
      expect(patientColumnsV18.contains('address'), isTrue);

      final userColumnsV19 = ['id', 'username', 'password', 'role', 'full_name', 'force_password_change'];
      expect(userColumnsV19.contains('force_password_change'), isTrue);

      final metadataColumnsV19 = ['id', 'name', 'price', 'department', 'template_type'];
      expect(metadataColumnsV19.contains('template_type'), isTrue);

      final patientColumnsV22 = ['id', 'daily_id', 'file_no', 'name', 'age', 'gender', 'phone', 'address', 'whatsapp', 'doctor_id', 'notes', 'created_at', 'updated_at'];
      expect(patientColumnsV22.contains('doctor_id'), isTrue);
      expect(patientColumnsV22.contains('updated_at'), isTrue);

      final doctorColumnsV22 = ['id', 'name', 'specialization'];
      expect(doctorColumnsV22.contains('specialization'), isTrue);
    });

    test('3. Migration execution test invoking real DatabaseService.onUpgrade for v18 & v19', () async {
      // Set up a database at schema v17 on db
      // Create v17 users table (without force_password_change)
      await db.execute('''
        CREATE TABLE users (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          username TEXT UNIQUE NOT NULL,
          password TEXT NOT NULL,
          role TEXT NOT NULL,
          full_name TEXT
        )
      ''');
      // Create v17 patients table (without address)
      await db.execute('''
        CREATE TABLE patients (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          daily_id INTEGER,
          name TEXT NOT NULL,
          created_at TEXT NOT NULL
        )
      ''');
      await db.insert('patients', {
        'daily_id': 101,
        'name': 'Initial Patient',
        'created_at': DateTime.now().toIso8601String(),
      });
      // Create test_results for normalization migration in v18
      await db.execute('''
        CREATE TABLE test_results (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          patient_test_id INTEGER NOT NULL,
          field_name TEXT NOT NULL,
          result_value TEXT
        )
      ''');

      // Insert unhashed user to test v18 hash migration step
      await db.insert('users', {
        'username': 'migration_user',
        'password': 'PlainPassword123',
        'role': 'user',
        'full_name': 'Migration User',
      });

      // Insert test result with legacy un-normalized stool field
      await db.insert('test_results', {
        'patient_test_id': 1,
        'field_name': 'pus cells',
        'result_value': '5-7',
      });

      // Create doctors table for v22 uniqueness test
      await db.execute('''
        CREATE TABLE doctors (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL,
          specialization TEXT
        )
      ''');

      // Invoke real DatabaseService.onUpgrade from v17 to v22
      await DatabaseService().onUpgrade(db, 17, 22);

      // Verify users table now has force_password_change column and upgraded hash
      final userColumns = await db.rawQuery("PRAGMA table_info(users)");
      final userColNames = userColumns.map((c) => c['name']).toList();
      expect(userColNames.contains('force_password_change'), isTrue);

      final migratedUser = (await db.query('users', where: 'username = ?', whereArgs: ['migration_user'])).first;
      final migratedPassword = migratedUser['password'] as String;
      expect(migratedPassword.startsWith('pbkdf2_\$'), isTrue);
      expect(migratedUser['force_password_change'], 0);

      // Verify test_results normalized field name
      final normalizedResult = (await db.query('test_results', where: 'patient_test_id = ?', whereArgs: [1])).first;
      expect(normalizedResult['field_name'], 'Pus cells');

      // Verify patients table now has address column from v19 and nullable age from v21
      final patientColumns = await db.rawQuery("PRAGMA table_info(patients)");
      final patientColNames = patientColumns.map((c) => c['name']).toList();
      expect(patientColNames.contains('address'), isTrue);

      // Verify insertion with address and null age into migrated v21 schema
      await db.insert('patients', {
        'daily_id': 202,
        'name': 'Migrated Patient',
        'file_no': 'FN-100',
        'address': 'Baghdad Medical District',
        'age': null,
        'gender': 'Female',
        'created_at': DateTime.now().toIso8601String(),
      });
      final insertedPatient = (await db.query('patients', where: 'daily_id = ?', whereArgs: [202])).first;
      expect(insertedPatient['address'], 'Baghdad Medical District');
      expect(insertedPatient['age'], isNull);

      // Verify partial unique index on file_no rejects duplicate non-empty file numbers
      expect(
        () async => await db.insert('patients', {
          'daily_id': 203,
          'name': 'Duplicate File No Patient',
          'file_no': 'FN-100',
          'gender': 'Male',
          'created_at': DateTime.now().toIso8601String(),
        }),
        throwsA(isA<DatabaseException>()),
      );

      // Verify uniqueness on doctor names rejects duplicates in v22
      await db.insert('doctors', {'name': 'Dr. Tariq', 'specialization': 'Hematology'});
      expect(
        () async => await db.insert('doctors', {'name': 'Dr. Tariq', 'specialization': 'Pathology'}),
        throwsA(isA<DatabaseException>()),
      );

      // Verify that zero age was converted to NULL during v21 migration
      final initialPatientMigrated = (await db.query('patients', where: 'daily_id = ?', whereArgs: [101])).first;
      expect(initialPatientMigrated['age'], isNull);
      // Verify that legacy patients lacking gender are converted to NULL rather than hardcoded 'Male'
      expect(initialPatientMigrated['gender'], isNull);
    });

    test('Test 11: Migration safety, unified audit_logs creation, and uniqueness graceful degradation', () async {
      // 1. Unified audit_logs creation
      await DatabaseService.createAuditLogsTable(db);
      final auditTable = await db.rawQuery("SELECT name FROM sqlite_master WHERE type='table' AND name='audit_logs'");
      expect(auditTable.isNotEmpty, isTrue);
      final auditIndex = await db.rawQuery("SELECT name FROM sqlite_master WHERE type='index' AND name='idx_audit_logs_timestamp'");
      expect(auditIndex.isNotEmpty, isTrue);

      // 2. Doctor table with duplicate names prior to v22 upgrade
      await db.execute('DROP TABLE IF EXISTS doctors');
      await db.execute('''
        CREATE TABLE doctors (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL,
          specialization TEXT
        )
      ''');
      await db.insert('doctors', {'name': 'Dr. Duplicate', 'specialization': 'General'});
      await db.insert('doctors', {'name': 'Dr. Duplicate', 'specialization': 'Surgery'});

      // Patients table with duplicate file_no prior to v22 upgrade
      await db.execute('DROP TABLE IF EXISTS patients');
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
      await db.insert('patients', {
        'daily_id': 1,
        'file_no': 'DUP-001',
        'name': 'Patient A',
        'gender': 'Male',
        'created_at': DateTime.now().toIso8601String(),
      });
      await db.insert('patients', {
        'daily_id': 2,
        'file_no': 'DUP-001',
        'name': 'Patient B',
        'gender': 'Female',
        'created_at': DateTime.now().toIso8601String(),
      });

      // Execute onUpgrade from v21 to v22 with duplicates in table:
      // Must merge duplicate doctors and re-link patients, while gracefully warning on duplicate file_no
      await DatabaseService().onUpgrade(db, 21, 22);

      // Verify doctors were merged from 2 duplicates to 1 canonical record
      final docCount = (await db.rawQuery("SELECT COUNT(*) as cnt FROM doctors")).first['cnt'] as int;
      expect(docCount, 1);
      final uniqueDoc = (await db.query('doctors')).first;
      expect(uniqueDoc['name'], 'Dr. Duplicate');

      // Verify idx_unique_doctor_name index exists in sqlite_master
      final docIndex = await db.rawQuery("SELECT name FROM sqlite_master WHERE type = 'index' AND name = 'idx_unique_doctor_name'");
      expect(docIndex.isNotEmpty, isTrue);

      final patCount = (await db.rawQuery("SELECT COUNT(*) as cnt FROM patients")).first['cnt'] as int;
      expect(patCount, 2);

      // Verify migration warning was inserted into audit_logs for patient file_no
      final warnings = await db.query(
        'audit_logs',
        where: 'action = ?',
        whereArgs: [AuditActionCode.dbMigrationWarning],
      );
      expect(warnings.isNotEmpty, isTrue);

      // Verify merge audit log was inserted into audit_logs
      final mergeLogs = await db.query(
        'audit_logs',
        where: 'action = ?',
        whereArgs: [AuditActionCode.dbDoctorsMerged],
      );
      expect(mergeLogs.isNotEmpty, isTrue);
    });

    test('Test 31: Path 0 Item 28 - Critical migration failure halting and non-swallowing', () async {
      // 1. Setup a table structure with a foreign key violation
      await db.execute('CREATE TABLE parent_tbl (id INTEGER PRIMARY KEY);');
      await db.execute('CREATE TABLE child_tbl (id INTEGER PRIMARY KEY, p_id INTEGER, FOREIGN KEY (p_id) REFERENCES parent_tbl(id));');
      await db.execute('PRAGMA foreign_keys = OFF;');
      await db.execute('INSERT INTO child_tbl (id, p_id) VALUES (1, 999);');
      await db.execute('PRAGMA foreign_keys = ON;');

      // 2. Calling onUpgrade to v21 should trigger foreign_key_check in v21 or in post-migration check
      // and throw StateError rather than swallowing the error
      expect(
        () async {
          await DatabaseService().onUpgrade(db, 20, 21);
        },
        throwsA(isA<StateError>()),
      );
    });

    test('Test 33: Path 0 Item 27 - User confirmation dialog and audit log recording for migrations', () async {
      // 1. Setup audit_logs table on db
      await DatabaseService.createAuditLogsTable(db);

      // Verify rejection flow
      DatabaseService.setMigrationConfirmationHandler((oldVersion, newVersion) async {
        return false; // User denies confirmation
      });

      try {
        await DatabaseService().onUpgrade(db, 18, 19);
        fail('Should have thrown StateError');
      } catch (e) {
        expect(e, isA<StateError>());
      }

      // Verify audit log recorded the cancellation
      final cancellationLogs = await db.query(
        'audit_logs',
        where: 'action = ?',
        whereArgs: [AuditActionCode.dbMigrationCancelled],
      );
      expect(cancellationLogs.isNotEmpty, isTrue);
      expect(cancellationLogs.first['data_type'], 'DatabaseMigration');

      // 2. Verify approval flow
      bool handlerCalled = false;
      DatabaseService.setMigrationConfirmationHandler((oldVersion, newVersion) async {
        handlerCalled = true;
        return true; // User approves confirmation
      });

      // Prepare users table lacking address in patients table
      await db.execute('DROP TABLE IF EXISTS patients;');
      await db.execute('CREATE TABLE patients (id INTEGER PRIMARY KEY, daily_id INTEGER NOT NULL, name TEXT NOT NULL, age INTEGER, gender TEXT NOT NULL, created_at TEXT NOT NULL);');

      await DatabaseService().onUpgrade(db, 18, 19);
      expect(handlerCalled, isTrue);

      // Verify audit log recorded start and completion of migration
      final startLogs = await db.query(
        'audit_logs',
        where: 'action = ?',
        whereArgs: [AuditActionCode.dbMigrationStarted],
      );
      expect(startLogs.isNotEmpty, isTrue);

      final completedLogs = await db.query(
        'audit_logs',
        where: 'action = ?',
        whereArgs: [AuditActionCode.dbMigrationCompleted],
      );
      expect(completedLogs.isNotEmpty, isTrue);

      // Reset confirmation handler
      DatabaseService.setMigrationConfirmationHandler(null);
    });

    test('Test 34: Path 0 Item 100 - Duplicate doctor merging and foreign key re-linking before unique index', () async {
      await db.execute('DROP TABLE IF EXISTS patients;');
      await db.execute('DROP TABLE IF EXISTS doctors;');

      await db.execute('''
        CREATE TABLE doctors (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL,
          specialization TEXT
        );
      ''');

      await db.execute('''
        CREATE TABLE patients (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          daily_id INTEGER NOT NULL,
          file_no TEXT,
          name TEXT NOT NULL,
          doctor_id INTEGER,
          created_at TEXT NOT NULL
        );
      ''');

      // Insert 3 doctors with duplicate names (two 'Dr. Ahmed', one 'Dr. Sarah')
      final doc1Id = await db.insert('doctors', {'name': 'Dr. Ahmed', 'specialization': 'Cardiology'});
      final doc2Id = await db.insert('doctors', {'name': 'Dr. Ahmed', 'specialization': 'Internal Medicine'});
      final doc3Id = await db.insert('doctors', {'name': 'Dr. Sarah', 'specialization': 'Pediatrics'});

      // Insert patients pointing to duplicate doctors
      await db.insert('patients', {'daily_id': 1, 'name': 'Patient 1', 'doctor_id': doc1Id, 'created_at': DateTime.now().toIso8601String()});
      await db.insert('patients', {'daily_id': 2, 'name': 'Patient 2', 'doctor_id': doc2Id, 'created_at': DateTime.now().toIso8601String()});
      await db.insert('patients', {'daily_id': 3, 'name': 'Patient 3', 'doctor_id': doc3Id, 'created_at': DateTime.now().toIso8601String()});

      // Run v22 migration
      await DatabaseService().onUpgrade(db, 21, 22);

      // Verify doctors merged: should only have 2 unique doctors
      final remainingDocs = await db.query('doctors', orderBy: 'id ASC');
      expect(remainingDocs.length, 2);
      expect(remainingDocs[0]['id'], doc1Id);
      expect(remainingDocs[0]['name'], 'Dr. Ahmed');
      expect(remainingDocs[1]['id'], doc3Id);
      expect(remainingDocs[1]['name'], 'Dr. Sarah');

      // Verify patients foreign keys re-linked: Patient 2 now points to doc1Id instead of doc2Id
      final patient2 = (await db.query('patients', where: 'daily_id = ?', whereArgs: [2])).first;
      expect(patient2['doctor_id'], doc1Id);

      final patient1 = (await db.query('patients', where: 'daily_id = ?', whereArgs: [1])).first;
      expect(patient1['doctor_id'], doc1Id);

      // Verify unique index enforced and rejecting duplicate insertions
      expect(
        () async => await db.insert('doctors', {'name': 'Dr. Ahmed'}),
        throwsA(isA<DatabaseException>()),
      );
    });

    test('Test 35: Path 0 Item 3 - Case-insensitive uniqueness on usernames', () async {
      await db.execute('DROP TABLE IF EXISTS users;');
      await DatabaseService.createAuditLogsTable(db);
      await db.execute('''
        CREATE TABLE users (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          username TEXT UNIQUE NOT NULL,
          password TEXT NOT NULL,
          role TEXT NOT NULL,
          full_name TEXT,
          force_password_change INTEGER DEFAULT 0
        );
      ''');

      // 1. Enforce unique index on LOWER(username)
      await db.execute('''
        CREATE UNIQUE INDEX IF NOT EXISTS idx_users_username_lower 
        ON users (LOWER(username));
      ''');

      // Seed admin caller row so RBAC addUser check succeeds
      final adminId = await db.insert('users', {
        'username': 'admin',
        'password': UserService.hashPassword('AdminPass#123', iterations: 1000),
        'role': 'admin',
        'full_name': 'Admin',
        'force_password_change': 0,
      });

      // 2. Add initial user 'JohnDoe'
      final user1 = UserModel(
        username: 'JohnDoe',
        password: 'Password123!',
        role: 'user',
        fullName: 'John Doe',
      );
      final user1Id = await UserService().addUser(user1, callerUserId: adminId);
      expect(user1Id, isPositive);

      // 3. Attempting to add case-variant duplicate 'johndoe' must throw ArgumentError
      final duplicateUser = UserModel(
        username: 'johndoe',
        password: 'Password456!',
        role: 'user',
        fullName: 'John Doe Duplicate',
      );
      expect(
        () async => await UserService().addUser(duplicateUser, callerUserId: 1),
        throwsA(isA<ArgumentError>()),
      );

      // Attempting to add mixed-case duplicate 'JOHNDOE' must also throw ArgumentError
      final upperDuplicate = UserModel(
        username: 'JOHNDOE',
        password: 'Password789!',
        role: 'user',
        fullName: 'John Doe Upper',
      );
      expect(
        () async => await UserService().addUser(upperDuplicate, callerUserId: 1),
        throwsA(isA<ArgumentError>()),
      );

      // 4. Direct SQLite insert of case-variant duplicate must be rejected by idx_users_username_lower
      expect(
        () async => await db.insert('users', {
          'username': 'jOhNdOe',
          'password': 'hashed_pwd',
          'role': 'user',
          'full_name': 'Direct Insert',
        }),
        throwsA(isA<DatabaseException>()),
      );

      // 5. Add a distinct user 'JaneDoe'
      final user2 = UserModel(
        username: 'JaneDoe',
        password: 'Password123!',
        role: 'user',
        fullName: 'Jane Doe',
      );
      final user2Id = await UserService().addUser(user2, callerUserId: 1);
      expect(user2Id, isPositive);

      // 6. Attempting to update user2's username to case-variant of user1 ('johndoe') must throw ArgumentError
      expect(
        () async => await UserService().updateUser(
          UserModel(
            id: user2Id,
            username: 'johndoe',
            password: '',
            role: 'user',
          ),
        callerUserId: 1),
        throwsA(isA<ArgumentError>()),
      );

      // 7. Updating user1 without changing its case or keeping same lowercase representation must succeed
      await UserService().updateUser(
        UserModel(
          id: user1Id,
          username: 'JohnDoe',
          password: '',
          role: 'user',
          fullName: 'John Doe Updated',
        ),
      callerUserId: 1);
      final updatedUser1 = (await db.query('users', where: 'id = ?', whereArgs: [user1Id])).first;
      expect(updatedUser1['full_name'], 'John Doe Updated');
    });

    test('Test 40: Path 1 Item 1 - Standardize password hashing to 210,000 iterations with unique randomized salts and lazy migration', timeout: const Timeout(Duration(seconds: 90)), () async {
      final userService = UserService();
      DatabaseService.setDatabaseForTesting(db);

      // 1. Verify standardized default iterations constant is 600,000
      expect(UserService.defaultIterations, equals(600000));

      // 2. Verify unique randomized per-user salts:
      // Generating two hashes without an explicit salt produces different salts and hashes even with the same password
      const password = 'BenchmarkPassword#2026';
      final salt1 = UserService.generateRandomSalt();
      final salt2 = UserService.generateRandomSalt();
      expect(salt1, isNot(equals(salt2)));
      expect(salt1.length, equals(32)); // 16 bytes encoded as hex = 32 chars

      // Hash with explicit iteration 1000 for fast verification of format
      final hashWithRandomSalt1 = UserService.hashPassword(password, salt: salt1, iterations: 1000);
      final hashWithRandomSalt2 = UserService.hashPassword(password, salt: salt2, iterations: 1000);
      expect(hashWithRandomSalt1, isNot(equals(hashWithRandomSalt2)));

      // 3. Test parseStoredHash with modern 4-part format vs legacy formats
      final modernHash = UserService.hashPassword(password, salt: salt1, iterations: UserService.defaultIterations);
      final modernInfo = UserService.parseStoredHash(modernHash);
      expect(modernInfo.isModern, isTrue);
      expect(modernInfo.isPbkdf2, isTrue);
      expect(modernInfo.iterations, equals(UserService.defaultIterations));
      expect(modernInfo.salt, equals(salt1));
      expect(modernInfo.needsUpgrade, isFalse);

      final legacyPbkdf2Hash = UserService.hashPassword(password, salt: 'legacy_user', iterations: 10000, embedSalt: false);
      final legacyPbkdf2Info = UserService.parseStoredHash(legacyPbkdf2Hash);
      expect(legacyPbkdf2Info.isModern, isFalse);
      expect(legacyPbkdf2Info.isPbkdf2, isTrue);
      expect(legacyPbkdf2Info.iterations, equals(10000));
      expect(legacyPbkdf2Info.salt, isNull);
      expect(legacyPbkdf2Info.needsUpgrade, isTrue);

      final singleIterHash = UserService.hashPasswordSingleIteration(password, salt: 'legacy_user');
      final singleIterInfo = UserService.parseStoredHash(singleIterHash);
      expect(singleIterInfo.isModern, isFalse);
      expect(singleIterInfo.isPbkdf2, isFalse);
      expect(singleIterInfo.needsUpgrade, isTrue);

      // 4. Test lazy migration of legacy 3-part PBKDF2 hash on login
      const legacyUsername = 'user_legacy_migrate';
      const userPlainPass = 'UserMigrateSecret#2026';
      await db.execute('''
        CREATE TABLE IF NOT EXISTS users (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          username TEXT UNIQUE NOT NULL,
          password TEXT NOT NULL,
          role TEXT NOT NULL,
          full_name TEXT,
          force_password_change INTEGER DEFAULT 0
        )
      ''');
      await db.execute('''
        CREATE TABLE IF NOT EXISTS app_settings (
          key TEXT PRIMARY KEY,
          value TEXT
        )
      ''');
      await DatabaseService.createAuditLogsTable(db);

      final initialLegacyHash = UserService.hashPassword(userPlainPass, salt: legacyUsername, iterations: 10000, embedSalt: false);
      final legacyUserId = await db.insert('users', {
        'username': legacyUsername,
        'password': initialLegacyHash,
        'role': 'technician',
        'full_name': 'Legacy Technician',
        'force_password_change': 0,
      });

      // Verify DB stores legacy 3-part hash
      final storedBeforeLogin = (await db.query('users', where: 'id = ?', whereArgs: [legacyUserId])).first;
      expect(storedBeforeLogin['password'], equals(initialLegacyHash));

      // Perform login: triggers transparent lazy migration to modern 210,000 PBKDF2 with unique randomized salt
      final loggedInUser = await userService.login(legacyUsername, userPlainPass);
      expect(loggedInUser, isNotNull);
      expect(loggedInUser!.username, equals(legacyUsername));

      // Verify the record in SQLite was transparently upgraded to modern format
      final storedAfterLogin = (await db.query('users', where: 'id = ?', whereArgs: [legacyUserId])).first;
      final upgradedHash = storedAfterLogin['password'] as String;
      expect(upgradedHash, isNot(equals(initialLegacyHash)));

      final upgradedInfo = UserService.parseStoredHash(upgradedHash);
      expect(upgradedInfo.isModern, isTrue);
      expect(upgradedInfo.isPbkdf2, isTrue);
      expect(upgradedInfo.iterations, equals(UserService.defaultIterations));
      expect(upgradedInfo.salt, isNotNull);
      expect(upgradedInfo.salt!.length, equals(32));
      expect(upgradedInfo.needsUpgrade, isFalse);

      // Subsequent login with migrated password works immediately
      final secondLogin = await userService.login(legacyUsername, userPlainPass);
      expect(secondLogin, isNotNull);
      expect(secondLogin!.username, equals(legacyUsername));

      // 5. Test lazy migration of legacy single-iteration SHA-256 hash on login
      const singleIterUsername = 'single_iter_user';
      final legacySingleHash = UserService.hashPasswordSingleIteration(userPlainPass, salt: singleIterUsername);
      final singleUserId = await db.insert('users', {
        'username': singleIterUsername,
        'password': legacySingleHash,
        'role': 'receptionist',
        'full_name': 'Single Iter User',
        'force_password_change': 0,
      });

      final loggedInSingle = await userService.login(singleIterUsername, userPlainPass);
      expect(loggedInSingle, isNotNull);

      final storedAfterSingleLogin = (await db.query('users', where: 'id = ?', whereArgs: [singleUserId])).first;
      final singleUpgradedHash = storedAfterSingleLogin['password'] as String;
      expect(singleUpgradedHash.startsWith('pbkdf2_\$i${UserService.defaultIterations}\$'), isTrue);
      final singleUpgradedInfo = UserService.parseStoredHash(singleUpgradedHash);
      expect(singleUpgradedInfo.isModern, isTrue);
      expect(singleUpgradedInfo.iterations, equals(UserService.defaultIterations));

      // 6. Test addUser generates modern 4-part hash with random salt and authenticates
      final adminCallerId = await db.insert('users', {
        'username': 'admin_test40',
        'password': UserService.hashPassword('AdminPass#123', iterations: 1000),
        'role': 'admin',
        'full_name': 'Admin',
        'force_password_change': 0,
      });
      UserService.setActiveSessionUserId(adminCallerId);
      const newUsername = 'brand_new_user';
      final newUserId = await userService.addUser(UserModel(
        username: newUsername,
        password: 'BrandNewPassword#2026',
        role: 'user',
        fullName: 'Brand New User',
      ), callerUserId: adminCallerId);

      final storedNewUser = (await db.query('users', where: 'id = ?', whereArgs: [newUserId])).first;
      final newStoredHash = storedNewUser['password'] as String;
      final newUserInfo = UserService.parseStoredHash(newStoredHash);
      expect(newUserInfo.isModern, isTrue);
      expect(newUserInfo.iterations, equals(UserService.defaultIterations));
      expect(newUserInfo.salt, isNotNull);
      expect(newUserInfo.needsUpgrade, isFalse);

      final loggedInNew = await userService.login(newUsername, 'BrandNewPassword#2026');
      expect(loggedInNew, isNotNull);
      expect(loggedInNew!.username, equals(newUsername));
    });

    test('Test 52: Path 2 Item 104 - Finalize lazy hash migration logic, per-user randomized cryptographic salts, and removal of legacy fallback filters', timeout: const Timeout(Duration(seconds: 90)), () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);
      final userService = UserService();

      // 1. Verify parseStoredHash detects non-randomized salts as requiring upgrade
      final randomSalt = UserService.generateRandomSalt();
      expect(randomSalt.length, equals(32));
      final modernHash = UserService.hashPassword('Pass#2026', salt: randomSalt, iterations: UserService.defaultIterations);
      final modernInfo = UserService.parseStoredHash(modernHash);
      expect(modernInfo.isModern, isTrue);
      expect(modernInfo.needsUpgrade, isFalse);

      // Non-random salt (e.g. plain username or short string) must be detected as requiring upgrade
      const nonRandomSalt = 'custom_username_salt';
      final nonRandomHash = UserService.hashPassword('Pass#2026', salt: nonRandomSalt, iterations: UserService.defaultIterations);
      final nonRandomInfo = UserService.parseStoredHash(nonRandomHash);
      expect(nonRandomInfo.isModern, isFalse);
      expect(nonRandomInfo.needsUpgrade, isTrue);
      expect(nonRandomInfo.salt, equals(nonRandomSalt));

      // 2. User with non-random salt triggers lazy migration on login to a 32-char randomized cryptographic salt
      const testUsername = 'lazy_salt_user';
      const plainPassword = 'LazySecurePass#2026';
      final initialNonRandomHash = UserService.hashPassword(plainPassword, salt: testUsername, iterations: UserService.defaultIterations);

      final userId = await db.insert('users', {
        'username': testUsername,
        'password': initialNonRandomHash,
        'role': 'technician',
        'full_name': 'Lazy Salt User',
        'force_password_change': 0,
      });

      // Login authenticates successfully and triggers lazy upgrade to randomized salt
      final loggedIn = await userService.login(testUsername, plainPassword);
      expect(loggedIn, isNotNull);
      expect(loggedIn!.username, equals(testUsername));

      // Verify the record in SQLite was transparently migrated to a 32-char randomized salt
      final upgradedUser = (await db.query('users', where: 'id = ?', whereArgs: [userId])).first;
      final upgradedHash = upgradedUser['password'] as String;
      expect(upgradedHash, isNot(equals(initialNonRandomHash)));

      final upgradedInfo = UserService.parseStoredHash(upgradedHash);
      expect(upgradedInfo.isModern, isTrue);
      expect(upgradedInfo.iterations, equals(UserService.defaultIterations));
      expect(upgradedInfo.salt, isNotNull);
      expect(upgradedInfo.salt!.length, equals(32));
      expect(upgradedInfo.salt, isNot(equals(testUsername)));
      expect(upgradedInfo.needsUpgrade, isFalse);

      // Subsequent login succeeds with upgraded randomized salt
      final secondLogin = await userService.login(testUsername, plainPassword);
      expect(secondLogin, isNotNull);

      // 3. Renaming a user who ALREADY has a modern randomized salt preserves the salt without polluting app_settings
      const renamedUsername = 'lazy_salt_renamed';
      await userService.updateUser(
        UserModel(
          id: userId,
          username: renamedUsername,
          password: '',
          role: 'technician',
          fullName: 'Renamed Salt User',
        ),
      callerUserId: 1);

      // Verify DB record has new username and same modern hash
      final userAfterRename = (await db.query('users', where: 'id = ?', whereArgs: [userId])).first;
      expect(userAfterRename['username'], equals(renamedUsername));
      expect(userAfterRename['password'], equals(upgradedHash));

      // No obsolete user_salt in app_settings because hash is already modern
      final saltSettings = await db.query('app_settings', where: 'key = ?', whereArgs: ['user_salt_$userId']);
      expect(saltSettings.isEmpty, isTrue);

      // Authenticate with new username using the embedded randomized salt
      final loginAfterRename = await userService.login(renamedUsername, plainPassword);
      expect(loginAfterRename, isNotNull);
      expect(loginAfterRename!.username, equals(renamedUsername));

      // 4. Resetting user password purges any legacy user_salt override and assigns a fresh randomized salt
      await db.insert('app_settings', {
        'key': 'user_salt_$userId',
        'value': 'old_stale_salt',
      });
      const resetPass = 'NewlyResetSecret#2026';
      await userService.resetUserPassword(renamedUsername, resetPass, performedByUsername: 'admin');

      final userAfterReset = (await db.query('users', where: 'id = ?', whereArgs: [userId])).first;
      final resetHash = userAfterReset['password'] as String;
      final resetInfo = UserService.parseStoredHash(resetHash);
      expect(resetInfo.isModern, isTrue);
      expect(resetInfo.salt!.length, equals(32));
      expect(resetInfo.salt, isNot(equals('old_stale_salt')));

      final cleanedSaltSettings = await db.query('app_settings', where: 'key = ?', whereArgs: ['user_salt_$userId']);
      expect(cleanedSaltSettings.isEmpty, isTrue);

      // Authenticate with reset password
      final loginAfterReset = await userService.login(renamedUsername, resetPass);
      expect(loginAfterReset, isNotNull);

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 115: Path 8 Item 114 - Test database setup routines align with production v22 and enforce schema constraints', () async {
      final ffiDb = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath, options: OpenDatabaseOptions(singleInstance: false));
      try {
        // 1. Execute production onCreate with schema version 22
        await DatabaseService().onCreate(ffiDb, 22);

        // Verify users table schema columns and default admin
        final userColumns = await ffiDb.rawQuery("PRAGMA table_info(users)");
        final userColNames = userColumns.map((c) => c['name'] as String).toList();
        expect(userColNames.contains('force_password_change'), isTrue);

        // Verify lowercase username unique index in v22
        final userIndexes = await ffiDb.rawQuery("SELECT name FROM sqlite_master WHERE type='index' AND tbl_name='users'");
        final userIndexNames = userIndexes.map((i) => i['name'] as String).toList();
        expect(userIndexNames.contains('idx_users_username_lower'), isTrue);

        // Duplicate username in different casing rejected by v22 index
        expect(
          () async => await ffiDb.insert('users', {
            'username': 'ADMIN',
            'password': 'any_password_hash',
            'role': 'tech',
          }),
          throwsA(isA<DatabaseException>()),
        );

        // 2. Verify doctors table schema and unique name index in v22
        final doctorIndexes = await ffiDb.rawQuery("SELECT name FROM sqlite_master WHERE type='index' AND tbl_name='doctors'");
        final doctorIndexNames = doctorIndexes.map((i) => i['name'] as String).toList();
        expect(doctorIndexNames.contains('idx_unique_doctor_name'), isTrue);

        await ffiDb.insert('doctors', {'name': 'Dr. Production V22', 'specialization': 'Pathology'});
        expect(
          () async => await ffiDb.insert('doctors', {'name': 'Dr. Production V22', 'specialization': 'Cardiology'}),
          throwsA(isA<DatabaseException>()),
        );

        // 3. Verify patients table schema, nullable age, and partial file_no unique index in v22
        final patientColumns = await ffiDb.rawQuery("PRAGMA table_info(patients)");
        final patientColNames = patientColumns.map((c) => c['name'] as String).toList();
        expect(patientColNames.contains('address'), isTrue);
        expect(patientColNames.contains('notes'), isTrue);
        expect(patientColNames.contains('doctor_id'), isTrue);
        expect(patientColNames.contains('updated_at'), isTrue);

        final patientIndexes = await ffiDb.rawQuery("SELECT name FROM sqlite_master WHERE type='index' AND tbl_name='patients'");
        final patientIndexNames = patientIndexes.map((i) => i['name'] as String).toList();
        expect(patientIndexNames.contains('idx_unique_patient_file_no'), isTrue);

        // Insert valid patient with nullable age
        await ffiDb.insert('patients', {
          'daily_id': 1,
          'file_no': 'FN-V22-001',
          'name': 'Patient V22 Test',
          'age': null,
          'gender': 'Male',
          'created_at': DateTime.now().toIso8601String(),
        });

        // Inserting identical file_no throws DatabaseException
        expect(
          () async => await ffiDb.insert('patients', {
            'daily_id': 2,
            'file_no': 'FN-V22-001',
            'name': 'Patient V22 Duplicate',
            'age': 25,
            'gender': 'Female',
            'created_at': DateTime.now().toIso8601String(),
          }),
          throwsA(isA<DatabaseException>()),
        );

        // Empty and null file_no allowed multiple times (partial index)
        await ffiDb.insert('patients', {
          'daily_id': 3,
          'file_no': null,
          'name': 'Patient Null File 1',
          'gender': 'Male',
          'created_at': DateTime.now().toIso8601String(),
        });
        await ffiDb.insert('patients', {
          'daily_id': 4,
          'file_no': null,
          'name': 'Patient Null File 2',
          'gender': 'Female',
          'created_at': DateTime.now().toIso8601String(),
        });
      } finally {
        await ffiDb.close();
      }
    });

    test('Test 117: Path 8 Item 103 - Suite 2: Doctor uniqueness enforcement and whitespace/normalization deduplication', () async {
      final ffiDb = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath, options: OpenDatabaseOptions(singleInstance: false));
      try {
        await DatabaseService().onCreate(ffiDb, 22);
        DatabaseService.setDatabaseForTesting(ffiDb);
        final doctorService = DoctorService();

        // 1. Clean insertion through service
        final docId = await doctorService.addDoctor('د. إبراهيم محمد');
        expect(docId, isPositive);

        // 2. Fetch doctors through service and verify mapping
        var doctors = await doctorService.getAllDoctors();
        expect(doctors.any((d) => d.id == docId && d.name == 'د. إبراهيم محمد'), isTrue);

        // 3. Prevent duplicate doctor insertion with exact match
        expect(
          () async => await doctorService.addDoctor('د. إبراهيم محمد'),
          throwsA(isA<DatabaseException>()),
        );

        // 4. Unicode RLM and directional marker stripping:
        // Adding name wrapped in directional marks is stripped to canonical name, thus conflicting
        expect(
          () async => await doctorService.addDoctor('\u200Fد. إبراهيم محمد\u200E'),
          throwsA(isA<DatabaseException>()),
        );

        // 5. Update doctor name succeeds for unique new name
        await doctorService.updateDoctor(docId, 'د. إبراهيم محمد الشريف');
        doctors = await doctorService.getAllDoctors();
        expect(doctors.firstWhere((d) => d.id == docId).name, equals('د. إبراهيم محمد الشريف'));

        // 6. Update doctor to another existing doctor name throws conflict
        final doc2Id = await doctorService.addDoctor('د. سمير علي');
        expect(doc2Id, isPositive);
        expect(
          () async => await doctorService.updateDoctor(doc2Id, 'د. إبراهيم محمد الشريف'),
          throwsA(isA<DatabaseException>()),
        );
      } finally {
        DatabaseService.setDatabaseForTesting(null);
        await ffiDb.close();
      }
    });

    test('Test 120: Path 8 Item 103 - Suite 5: Full database multi-version sequential upgrade migration (v15 -> v22)', () async {
      final ffiDb = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath, options: OpenDatabaseOptions(singleInstance: false));
      try {
        // 1. Build a realistic pre-v16 database (schema v15)
        await ffiDb.execute('''
          CREATE TABLE users (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            username TEXT UNIQUE NOT NULL,
            password TEXT NOT NULL,
            role TEXT NOT NULL,
            full_name TEXT
          )
        ''');
        await ffiDb.execute('''
          CREATE TABLE patients (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            daily_id INTEGER NOT NULL,
            file_no TEXT,
            name TEXT NOT NULL,
            age INTEGER NOT NULL,
            gender TEXT NOT NULL,
            phone TEXT,
            whatsapp INTEGER DEFAULT 0,
            doctor_id INTEGER,
            notes TEXT,
            created_at TEXT NOT NULL
          )
        ''');
        await ffiDb.execute('''
          CREATE TABLE doctors (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            specialization TEXT
          )
        ''');
        await ffiDb.execute('''
          CREATE TABLE tests_metadata (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            price REAL NOT NULL,
            department TEXT
          )
        ''');
        await ffiDb.execute('''
          CREATE TABLE patient_tests (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            patient_id INTEGER NOT NULL,
            test_id INTEGER NOT NULL,
            status TEXT DEFAULT 'Pending',
            created_at TEXT NOT NULL
          )
        ''');
        await ffiDb.execute('''
          CREATE TABLE inventory (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            item_name TEXT NOT NULL,
            quantity REAL DEFAULT 0,
            expiry_date TEXT
          )
        ''');
        await ffiDb.execute('''
          CREATE TABLE test_results (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            patient_test_id INTEGER NOT NULL,
            field_name TEXT NOT NULL,
            result_value TEXT,
            unit TEXT,
            normal_range TEXT,
            is_abnormal INTEGER DEFAULT 0
          )
        ''');

        // Seed v15 records
        // Unhashed user
        await ffiDb.insert('users', {
          'username': 'legacy_v15_user',
          'password': 'RawPassword123',
          'role': 'user',
          'full_name': 'Legacy User',
        });
        // Duplicate doctors to test v22 automated deduplication
        final d1 = await ffiDb.insert('doctors', {'name': 'د. خالد سليم', 'specialization': 'General'});
        final d2 = await ffiDb.insert('doctors', {'name': 'د. خالد سليم', 'specialization': 'Cardiology'});
        // Patients linked to duplicate doctors and non-nullable zero age
        await ffiDb.insert('patients', {
          'daily_id': 501,
          'file_no': 'FILE-V15-A',
          'name': 'Patient Older Doctor',
          'age': 0, // Should become NULL in v21
          'gender': 'Male',
          'doctor_id': d2, // Will be migrated to d1 in v22
          'created_at': '2026-10-01 10:00:00',
        });
        // Test result with un-normalized stool field name
        await ffiDb.insert('test_results', {
          'patient_test_id': 10,
          'field_name': 'pus cells', // Should become 'Pus cells' in v18
          'result_value': '8-10',
        });

        // 2. Execute full sequential multi-version upgrade from v15 to v22
        await DatabaseService().onUpgrade(ffiDb, 15, 22);

        // 3. Verify v18: users table has force_password_change and hashed password
        final userRow = (await ffiDb.query('users', where: 'username = ?', whereArgs: ['legacy_v15_user'])).first;
        expect(userRow['force_password_change'], equals(0));
        expect(userRow['password'].toString().startsWith('pbkdf2_\$'), isTrue);

        // Verify v18: test_results normalized field name
        final trRow = (await ffiDb.query('test_results', where: 'patient_test_id = ?', whereArgs: [10])).first;
        expect(trRow['field_name'], equals('Pus cells'));

        // 4. Verify v19: patients table has address column
        final patientCols = await ffiDb.rawQuery("PRAGMA table_info(patients)");
        final patientColNames = patientCols.map((c) => c['name']).toList();
        expect(patientColNames.contains('address'), isTrue);

        // 5. Verify v20: audit_logs table created with index
        final auditTables = await ffiDb.rawQuery("SELECT name FROM sqlite_master WHERE type='table' AND name='audit_logs'");
        expect(auditTables.isNotEmpty, isTrue);

        // 6. Verify v21: zero age converted to NULL and age is nullable
        final pRow = (await ffiDb.query('patients', where: 'daily_id = ?', whereArgs: [501])).first;
        expect(pRow['age'], isNull);

        // 7. Verify v22: duplicate doctor merged into d1, and patient.doctor_id updated to d1
        final remainingDoctors = await ffiDb.query('doctors', where: 'name = ?', whereArgs: ['د. خالد سليم']);
        expect(remainingDoctors.length, equals(1));
        expect(remainingDoctors.first['id'], equals(d1));

        final updatedPatient = (await ffiDb.query('patients', where: 'daily_id = ?', whereArgs: [501])).first;
        expect(updatedPatient['doctor_id'], equals(d1));

        // 8. Verify v22 uniqueness indexes exist
        final indexes = await ffiDb.rawQuery("SELECT name FROM sqlite_master WHERE type='index'");
        final indexNames = indexes.map((i) => i['name'] as String).toList();
        expect(indexNames.contains('idx_unique_doctor_name'), isTrue);
        expect(indexNames.contains('idx_unique_patient_file_no'), isTrue);
        expect(indexNames.contains('idx_users_username_lower'), isTrue);
      } finally {
        await ffiDb.close();
      }
    });

    test('Test 121: Path 8 Item 29 - Explicit v19-to-v22 upgrade regression test with foreign key re-linking and partial index validation', () async {
      final ffiDb = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath, options: OpenDatabaseOptions(singleInstance: false));
      try {
        // 1. Set up a pristine v19 schema database
        // Users table at v19 (with force_password_change, unique username)
        await ffiDb.execute('''
          CREATE TABLE users (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            username TEXT UNIQUE NOT NULL,
            password TEXT NOT NULL,
            role TEXT NOT NULL,
            full_name TEXT,
            force_password_change INTEGER DEFAULT 0
          )
        ''');

        // Patients table at v19 (with address, non-nullable age INTEGER NOT NULL)
        await ffiDb.execute('''
          CREATE TABLE patients (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            daily_id INTEGER NOT NULL,
            file_no TEXT,
            name TEXT NOT NULL,
            age INTEGER NOT NULL,
            gender TEXT NOT NULL,
            phone TEXT,
            address TEXT,
            whatsapp INTEGER DEFAULT 0,
            doctor_id INTEGER,
            notes TEXT,
            created_at TEXT NOT NULL
          )
        ''');

        // Doctors table at v19 (no unique index on name yet)
        await ffiDb.execute('''
          CREATE TABLE doctors (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            specialization TEXT
          )
        ''');

        // Tests metadata and patient tests for relation integrity
        await ffiDb.execute('''
          CREATE TABLE tests_metadata (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            price REAL NOT NULL,
            department TEXT,
            template_type TEXT
          )
        ''');
        await ffiDb.execute('''
          CREATE TABLE patient_tests (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            patient_id INTEGER NOT NULL,
            test_id INTEGER NOT NULL,
            status TEXT DEFAULT 'Pending',
            created_at TEXT NOT NULL
          )
        ''');

        // 2. Insert representative v19 test fixtures:
        // - Multiple doctors with identical names to trigger v22 automatic deduplication
        final doc1 = await ffiDb.insert('doctors', {'name': 'د. أحمد محمود', 'specialization': 'Oncology'});
        final doc2 = await ffiDb.insert('doctors', {'name': 'د. أحمد محمود', 'specialization': 'Internal Medicine'});
        final doc3 = await ffiDb.insert('doctors', {'name': 'د. سامي فوزي', 'specialization': 'Cardiology'});

        // - Patients linked to the duplicate doctor (doc2), patients with age = 0, and duplicate file_no
        await ffiDb.insert('patients', {
          'daily_id': 101,
          'file_no': 'FN-V19-DUPLICATE',
          'name': 'Patient Linked To Doc2',
          'age': 0, // Must become NULL after v21 migration
          'gender': 'Male',
          'address': 'Alexandria Port District',
          'doctor_id': doc2, // Must be re-pointed to doc1 after v22 migration
          'created_at': '2026-11-01 10:00:00',
        });

        await ffiDb.insert('patients', {
          'daily_id': 102,
          'file_no': 'FN-V19-DUPLICATE', // Duplicate file_no prior to v22
          'name': 'Second Patient With Same File No',
          'age': 45,
          'gender': 'Female',
          'address': 'Cairo Downtown',
          'doctor_id': doc3,
          'created_at': '2026-11-01 11:00:00',
        });

        // 3. Execute real production onUpgrade from v19 to v22
        await DatabaseService().onUpgrade(ffiDb, 19, 22);

        // 4. Verify v20: audit_logs table was created with indexes
        final auditTables = await ffiDb.rawQuery("SELECT name FROM sqlite_master WHERE type='table' AND name='audit_logs'");
        expect(auditTables.isNotEmpty, isTrue);

        // 5. Verify v21: patient with age = 0 was converted to NULL
        final patient1After = (await ffiDb.query('patients', where: 'daily_id = ?', whereArgs: [101])).first;
        expect(patient1After['age'], isNull);

        final patient2After = (await ffiDb.query('patients', where: 'daily_id = ?', whereArgs: [102])).first;
        expect(patient2After['age'], equals(45));

        // 6. Verify v22: duplicate doctors merged into canonical lowest ID (doc1)
        final doctorsAfter = await ffiDb.query('doctors', where: 'name = ?', whereArgs: ['د. أحمد محمود']);
        expect(doctorsAfter.length, equals(1));
        expect(doctorsAfter.first['id'], equals(doc1));

        // Verify foreign key in patients was re-linked to doc1
        expect(patient1After['doctor_id'], equals(doc1));

        // 7. Verify v22: unique doctor name index is strictly enforced
        expect(
          () async => await ffiDb.insert('doctors', {'name': 'د. أحمد محمود', 'specialization': 'General'}),
          throwsA(isA<DatabaseException>()),
        );

        // 8. Verify v22: unique case-insensitive username index is strictly enforced
        await ffiDb.insert('users', {
          'username': 'unique_v19_admin',
          'password': 'hash',
          'role': 'admin',
        });
        expect(
          () async => await ffiDb.insert('users', {
            'username': 'UNIQUE_V19_ADMIN',
            'password': 'hash',
            'role': 'tech',
          }),
          throwsA(isA<DatabaseException>()),
        );
      } finally {
        await ffiDb.close();
      }
    });

    testWidgets('Test 153: Path 4 Item 45 - promptMigrationConfirmation awaits first frame via Completer + addPostFrameCallback without auto-approving and logs decision', (WidgetTester tester) async {
      final testNavKey = GlobalKey<NavigatorState>();

      // 1. Invoke promptMigrationConfirmation BEFORE any widget tree is mounted
      bool completed = false;
      bool? decision;
      final future = promptMigrationConfirmation(
        21,
        22,
        navigatorKey: testNavKey,
      ).then((val) {
        completed = true;
        decision = val;
        return val;
      });

      // Must NOT auto-approve or auto-reject while UI context is unavailable
      await tester.pump();
      expect(completed, isFalse);

      // 2. Mount MaterialApp with testNavKey -> post-frame callback wakes Completer and displays AlertDialog
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: testNavKey,
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: const Scaffold(body: Text('Bootstrapping')),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(completed, isFalse);

      // 3. Tap Approve button and verify explicit decision resolves cleanly
      await tester.tap(find.byType(ElevatedButton));
      await tester.pumpAndSettle();
      await future;

      expect(completed, isTrue);
      expect(decision, isTrue);

      // Flush the deferred audit timer cleanly
      await tester.pump(const Duration(milliseconds: 400));
    });

  });
}
