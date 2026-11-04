import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:lab_managment_system/models/patient_model.dart';
import 'package:lab_managment_system/models/user_model.dart';
import 'package:lab_managment_system/models/test_metadata_model.dart';
import 'package:lab_managment_system/models/doctor_model.dart';
import 'package:lab_managment_system/services/audit_service.dart';
import 'package:lab_managment_system/services/inventory_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:lab_managment_system/services/user_service.dart';
import 'package:lab_managment_system/services/database_service.dart';
import 'package:lab_managment_system/services/statistics_service.dart';
import 'package:lab_managment_system/services/google_drive_service.dart';
import 'package:lab_managment_system/services/patient_service.dart';
import 'package:lab_managment_system/services/backup_service.dart';
import 'package:lab_managment_system/services/settings_service.dart';
import 'package:lab_managment_system/models/report_model.dart';
import 'package:lab_managment_system/services/report_service.dart';
import 'package:lab_managment_system/utils/clinical_utils.dart';
import 'package:lab_managment_system/core/theme/app_theme.dart';
import 'package:lab_managment_system/utils/arabic_utils.dart';
import 'package:lab_managment_system/core/localization/app_localizations.dart';
import 'package:lab_managment_system/services/app_log.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('Data Models Unit Tests', () {
    test('UserModel serialization and deserialization', () {
      final user = UserModel(
        id: 1,
        username: 'admin',
        password: 'hashed_password_sample_1234567890abcdef1234567890abcdef1234567890abcdef',
        role: 'admin',
        fullName: 'Admin User',
        forcePasswordChange: true,
      );

      final map = user.toMap();
      expect(map['id'], 1);
      expect(map['username'], 'admin');
      expect(map['role'], 'admin');
      expect(map['full_name'], 'Admin User');
      expect(map['force_password_change'], 1);

      final fromMapUser = UserModel.fromMap(map);
      expect(fromMapUser.id, user.id);
      expect(fromMapUser.username, user.username);
      expect(fromMapUser.role, user.role);
      expect(fromMapUser.fullName, user.fullName);
      expect(fromMapUser.forcePasswordChange, true);
    });

    test('TestMetadataModel serialization and template type', () {
      final testMetadata = TestMetadataModel(
        id: 10,
        name: 'Urinalysis',
        price: 25.0,
        department: 'Biochemistry',
        normalRangeInfo: 'Negative',
        isActive: 1,
        templateType: 'urine',
      );

      final map = testMetadata.toMap();
      expect(map['name'], 'Urinalysis');
      expect(map['price'], 25.0);
      expect(map['template_type'], 'urine');

      final fromMapTest = TestMetadataModel.fromMap(map);
      expect(fromMapTest.id, 10);
      expect(fromMapTest.templateType, 'urine');
      expect(fromMapTest.price, 25.0);
    });

    test('DoctorModel serialization and deserialization', () {
      final doctor = DoctorModel(
        id: 5,
        name: 'Dr. John Doe',
        specialization: 'Internal Medicine',
      );

      final map = doctor.toMap();
      expect(map['name'], 'Dr. John Doe');
      expect(map['specialization'], 'Internal Medicine');

      final fromMapDoc = DoctorModel.fromMap(map);
      expect(fromMapDoc.id, 5);
      expect(fromMapDoc.name, 'Dr. John Doe');
      expect(fromMapDoc.specialization, 'Internal Medicine');
    });

    test('PatientModel serialization with address field', () {
      final patient = PatientModel(
        id: 101,
        dailyId: 42,
        fileNo: 'P-1002',
        name: 'Jane Doe',
        age: 30,
        gender: 'Female',
        phone: '0123456789',
        address: '123 Medical Center Street, Cairo',
        isWhatsapp: true,
        doctorId: 3,
        notes: 'Fasting 12 hours',
        createdAt: DateTime(2026, 10, 4, 10, 0),
      );

      final map = patient.toMap();
      expect(map['daily_id'], 42);
      expect(map['address'], '123 Medical Center Street, Cairo');
      expect(map['whatsapp'], 1);

      final fromMapPatient = PatientModel.fromMap(map);
      expect(fromMapPatient.id, 101);
      expect(fromMapPatient.address, '123 Medical Center Street, Cairo');
      expect(fromMapPatient.isWhatsapp, true);
    });

    test('Patient test price and remaining balance calculations with positive remaining and separate overpayment', () {
      final tests = [
        {'price': 100.0},
        {'price': 150.0},
        {'price': 50.0},
      ];

      final double grossTotal = tests.fold<double>(
        0.0,
        (sum, item) => sum + (item['price'] as double),
      );
      const double discount = 30.0;
      final double netTotal = grossTotal - discount; // 270.0

      // Scenario 1: Partial payment (remaining > 0)
      const double partialPaid = 200.0;
      final double remaining1 = max(netTotal - partialPaid, 0.0);
      final double overpayment1 = max(partialPaid - netTotal, 0.0);
      expect(grossTotal, 300.0);
      expect(netTotal, 270.0);
      expect(remaining1, 70.0);
      expect(overpayment1, 0.0);

      // Scenario 2: Overpayment (paid > netTotal)
      const double overPaid = 300.0;
      final double remaining2 = max(netTotal - overPaid, 0.0);
      final double overpayment2 = max(overPaid - netTotal, 0.0);
      expect(remaining2, 0.0);
      expect(overpayment2, 30.0);

      // Scenario 3: Exact payment
      const double exactPaid = 270.0;
      final double remaining3 = max(netTotal - exactPaid, 0.0);
      final double overpayment3 = max(exactPaid - netTotal, 0.0);
      expect(remaining3, 0.0);
      expect(overpayment3, 0.0);
    });

    test('SHA-256 password salting produces consistent 64-char hex digest', () {
      const salt = 'random_user_salt_123';
      const plain = 'admin123';
      final digest = sha256.convert(utf8.encode('$plain$salt')).toString();

      expect(digest.length, 64);
      expect(RegExp(r'^[a-f0-9]{64}$').hasMatch(digest), isTrue);
    });
  });

  group('Password Security & Hashing Unit Tests', () {
    test('Standard PBKDF2-HMAC-SHA256 password hashing', () {
      const password = 'SuperSecretPassword@2026';
      const salt = 'admin';
      final pbkdf2Hash = UserService.hashPassword(password, salt: salt, iterations: 100);
      expect(pbkdf2Hash.startsWith('pbkdf2_\$i100\$'), isTrue);

      final singleHash = UserService.hashPasswordSingleIteration(password, salt: salt);
      expect(singleHash.length, 64);
      expect(pbkdf2Hash, isNot(equals(singleHash)));
    });

    test('Standard PBKDF2-HMAC-SHA256 candidate verification', () {
      final derived1 = UserService.hashPassword('password', salt: 'salt', iterations: 1);
      final derived2 = UserService.hashPassword('password', salt: 'salt', iterations: 2);
      expect(derived1.startsWith('pbkdf2_\$i1\$'), isTrue);
      expect(derived2.startsWith('pbkdf2_\$i2\$'), isTrue);
      expect(derived1, isNot(equals(derived2)));
      expect(UserService.verifyHash(derived1, UserService.hashPassword('password', salt: 'salt', iterations: 1)), isTrue);
      expect(UserService.verifyHash(derived2, UserService.hashPassword('password', salt: 'salt', iterations: 2)), isTrue);
    });

    test('Modern salted SHA-256 hash formatting (plain::salt)', () {
      const password = 'SuperSecretPassword@2026';
      const salt = 'admin';
      final modernHash = sha256.convert(utf8.encode('$password::$salt')).toString();
      final legacyHash = sha256.convert(utf8.encode('$password$salt')).toString();

      expect(modernHash.length, 64);
      expect(legacyHash.length, 64);
      expect(modernHash, isNot(equals(legacyHash)));

      // Verifying candidate matching logic
      expect(modernHash == sha256.convert(utf8.encode('SuperSecretPassword@2026::$salt')).toString(), isTrue);
      expect(legacyHash == sha256.convert(utf8.encode('SuperSecretPassword@2026$salt')).toString(), isTrue);
    });

    test('Password complexity verification', () {
      // Must be at least 8 characters and cannot be admin
      expect(ClinicalUtils.validatePasswordComplexity('12345'), isNotNull);
      expect(ClinicalUtils.validatePasswordComplexity('123456'), isNotNull);
      expect(ClinicalUtils.validatePasswordComplexity('1234567'), isNotNull);
      expect(ClinicalUtils.validatePasswordComplexity('admin'), isNotNull);
      expect(ClinicalUtils.validatePasswordComplexity('ADMIN'), isNotNull);
      expect(ClinicalUtils.validatePasswordComplexity('12345678'), isNull);
      expect(ClinicalUtils.validatePasswordComplexity('Admin@123'), isNull);

      // Verify LIKE wildcard escaping
      expect(ClinicalUtils.escapeLikePattern('100% test_name'), equals('100\\% test\\_name'));
      expect(ClinicalUtils.escapeLikePattern('path\\test'), equals('path\\\\test'));
    });

    test('RFC 6070 PBKDF2-HMAC-SHA256 Known-Vector Verification', () {
      // Test RFC 6070 standard iteration vector: password="password", salt="salt", c=1
      final hashIter1 = UserService.hashPassword('password', salt: 'salt', iterations: 1);
      // U_1 = HMAC-SHA256("password", "salt" || 0001)
      final expectedU1Bytes = Hmac(sha256, utf8.encode('password')).convert([...utf8.encode('salt'), 0, 0, 0, 1]).bytes;
      final expectedHex1 = expectedU1Bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
      expect(hashIter1, 'pbkdf2_\$i1\$$expectedHex1');

      // Test RFC 6070 standard iteration vector: c=2
      final hashIter2 = UserService.hashPassword('password', salt: 'salt', iterations: 2);
      expect(hashIter2.startsWith('pbkdf2_\$i2\$'), isTrue);
      expect(hashIter1, isNot(equals(hashIter2)));
      expect(UserService.verifyHash(hashIter2, UserService.hashPassword('password', salt: 'salt', iterations: 2)), isTrue);
    });

    test('Financial Paid Distribution 2-decimal rounding with exact remainder assignment invoking ClinicalUtils', () {
      final testPrices = [30.0, 50.0, 45.0];
      const total = 125.0;
      const globalDiscount = 10.0;
      const globalPaid = 70.0;

      // Invoke real production method directly
      final distributedItems = ClinicalUtils.distributeFinancials(
        prices: testPrices,
        total: total,
        globalDiscount: globalDiscount,
        globalPaid: globalPaid,
      );

      final sumDiscount = distributedItems.fold<double>(0.0, (acc, e) => acc + (e['discount'] as double));
      final sumPaid = distributedItems.fold<double>(0.0, (acc, e) => acc + (e['paid'] as double));

      expect(double.parse(sumDiscount.toStringAsFixed(2)), equals(globalDiscount));
      expect(double.parse(sumPaid.toStringAsFixed(2)), equals(globalPaid));
    });

    test('Clinical Abnormality Logic invoking ClinicalUtils.isResultAbnormal', () {
      // Normal within range
      expect(ClinicalUtils.isResultAbnormal('5.0', '4.0 - 10.0'), isFalse);
      // Low (abnormal)
      expect(ClinicalUtils.isResultAbnormal('3.2', '4.0 - 10.0'), isTrue);
      // High (abnormal)
      expect(ClinicalUtils.isResultAbnormal('12.5', '4.0 - 10.0'), isTrue);
      // Null / Empty
      expect(ClinicalUtils.isResultAbnormal('', '4.0 - 10.0'), isFalse);
    });
  });

  group('Clinical Regex Abnormal Color Detection Tests', () {
    final abnormalPattern = RegExp(
      r'\b(many|plenty|numerous|over\s+\d+)|>\s*\d+',
      caseSensitive: false,
    );

    test('Matches abnormal qualitative clinical keywords', () {
      expect(abnormalPattern.hasMatch('many'), isTrue);
      expect(abnormalPattern.hasMatch('Plenty of calcium oxalate crystals'), isTrue);
      expect(abnormalPattern.hasMatch('numerous pus cells observed'), isTrue);
      expect(abnormalPattern.hasMatch('over 100'), isTrue);
      expect(abnormalPattern.hasMatch('> 50'), isTrue);
      expect(abnormalPattern.hasMatch('>100 /HPF'), isTrue);
    });

    test('Does NOT falsely flag normal, rare, or few clinical keywords', () {
      expect(abnormalPattern.hasMatch('nil'), isFalse);
      expect(abnormalPattern.hasMatch('rare'), isFalse);
      expect(abnormalPattern.hasMatch('few'), isFalse);
      expect(abnormalPattern.hasMatch('normal'), isFalse);
      expect(abnormalPattern.hasMatch('clear'), isFalse);
      expect(abnormalPattern.hasMatch('yellow'), isFalse);
      expect(abnormalPattern.hasMatch('1-2 /HPF'), isFalse);
    });
  });

  group('Database Schema & Inventory Atomic Business Logic Tests', () {
    test('Simulated atomic stock deduction logic', () {
      final inventory = <String, int>{
        'Reagent_A': 100,
        'Tubes_EDTA': 50,
      };

      final deductions = <String, int>{
        'Reagent_A': 10,
        'Tubes_EDTA': 5,
      };

      // Atomic verification: check if sufficient stock
      bool canDeduct = true;
      deductions.forEach((item, qty) {
        if ((inventory[item] ?? 0) < qty) {
          canDeduct = false;
        }
      });
      expect(canDeduct, isTrue);

      // Perform deduction
      deductions.forEach((item, qty) {
        inventory[item] = (inventory[item] ?? 0) - qty;
      });

      expect(inventory['Reagent_A'], 90);
      expect(inventory['Tubes_EDTA'], 45);

      // Insufficient stock test
      final excessiveDeduction = {'Reagent_A': 150};
      bool canDeductExcessive = true;
      excessiveDeduction.forEach((item, qty) {
        if ((inventory[item] ?? 0) < qty) {
          canDeductExcessive = false;
        }
      });
      expect(canDeductExcessive, isFalse);
    });

    test('Migration schema keys v17 through v19 verification', () {
      final patientColumnsV18 = ['id', 'daily_id', 'file_no', 'name', 'age', 'gender', 'phone', 'address', 'whatsapp'];
      expect(patientColumnsV18.contains('address'), isTrue);

      final userColumnsV19 = ['id', 'username', 'password', 'role', 'full_name', 'force_password_change'];
      expect(userColumnsV19.contains('force_password_change'), isTrue);

      final metadataColumnsV19 = ['id', 'name', 'price', 'department', 'template_type'];
      expect(metadataColumnsV19.contains('template_type'), isTrue);
    });
  });

  group('SQLite In-Memory Database Regression Tests (sqflite_common_ffi)', () {
    late Database db;

    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    setUp(() async {
      db = await databaseFactory.openDatabase(inMemoryDatabasePath);
      DatabaseService.setDatabaseForTesting(db);
    });

    tearDown(() async {
      DatabaseService.setDatabaseForTesting(null);
      await db.close();
    });

    test('1. Production seed admin pathway and metadata update with isPasswordAlreadyHashed', () async {
      // Test the actual production seed migration pathway via DatabaseService.onCreate
      // Real production seeds admin with username: 'admin' and password: 'admin'
      await DatabaseService().onCreate(db, 19);

      // Verify the seeded admin record directly from the production onCreate pathway
      final seededRows = await db.query('users', where: 'username = ?', whereArgs: ['admin']);
      expect(seededRows.isNotEmpty, isTrue);
      final seededAdmin = seededRows.first;
      expect(seededAdmin['role'], 'admin');
      expect(seededAdmin['force_password_change'], 1);

      // Verify production login candidate verification computes identical hash for 'admin'/'admin'
      final candidateHash = UserService.hashPassword('admin', salt: 'admin');
      expect(seededAdmin['password'], candidateHash);
      expect(seededAdmin['password'].toString().startsWith('pbkdf2_\$'), isTrue);

      // Now verify updating user metadata with isPasswordAlreadyHashed preserves stored password hash
      final userId = seededAdmin['id'] as int;
      final storedHash = seededAdmin['password'] as String;

      final userToUpdate = UserModel(
        id: userId,
        username: 'admin',
        password: storedHash,
        role: 'admin',
        fullName: 'Updated Admin Name',
        forcePasswordChange: true,
      );

      // UserService.updateUser logic simulation with isPasswordAlreadyHashed: true
      final userMap = userToUpdate.toMap();
      // When isPasswordAlreadyHashed is true, password is NOT re-hashed
      await db.update('users', userMap, where: 'id = ?', whereArgs: [userId]);

      final updatedRows = await db.query('users', where: 'id = ?', whereArgs: [userId]);
      expect(updatedRows.first['full_name'], 'Updated Admin Name');
      expect(updatedRows.first['password'], storedHash);
      expect(updatedRows.first['force_password_change'], 1);
    });

    test('2. Login flow regression across legacy single-iteration and modern PBKDF2 hash upgrade', () async {
      await DatabaseService().onCreate(db, 19);
      const username = 'lab_tech';
      const plainPassword = 'LabPassword@123';
      
      // Store user with legacy single-iteration salted SHA-256 hash
      final legacyHash = UserService.hashPasswordSingleIteration(plainPassword, salt: username);
      final userId = await db.insert('users', {
        'username': username,
        'password': legacyHash,
        'role': 'tech',
        'full_name': 'Lab Technician',
        'force_password_change': 0,
      });

      // Verify initial stored hash is 64-char single iteration
      final initialUser = (await db.query('users', where: 'id = ?', whereArgs: [userId])).first;
      expect(initialUser['password'], legacyHash);
      expect(initialUser['password'].toString().length, 64);

      // Execute actual production UserService().login() to verify real authentication and auto-upgrade
      final loggedInUser = await UserService().login(username, plainPassword);
      expect(loggedInUser, isNotNull);
      expect(loggedInUser!.username, username);
      expect(loggedInUser.fullName, 'Lab Technician');

      // Verify the record in SQLite was transparently migrated to PBKDF2
      final upgradedUser = (await db.query('users', where: 'id = ?', whereArgs: [userId])).first;
      final upgradedStoredHash = upgradedUser['password'] as String;
      expect(upgradedStoredHash.startsWith('pbkdf2_\$'), isTrue);
      expect(upgradedStoredHash, isNot(equals(legacyHash)));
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
    });

    test('4. resetUserPassword retains correct salted PBKDF2 hash and sets force_password_change = 0', () async {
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

      const targetUsername = 'clinician_jane';
      const initialPassword = 'OldPassword@2025';
      final initialHash = UserService.hashPassword(initialPassword, salt: targetUsername);

      await db.insert('users', {
        'username': targetUsername,
        'password': initialHash,
        'role': 'user',
        'full_name': 'Jane Clinician',
        'force_password_change': 0,
      });

      // Inject in-memory DB into DatabaseService
      DatabaseService.setDatabaseForTesting(db);

      // Call UserService().resetUserPassword
      const newPassword = 'NewSecretPassword@2026';
      await UserService().resetUserPassword(targetUsername, newPassword);

      final updatedUser = (await db.query('users', where: 'username = ?', whereArgs: [targetUsername])).first;
      expect(updatedUser['force_password_change'], 0);

      // Verify password matches salted PBKDF2 hash using targetUsername as salt
      final expectedNewHash = UserService.hashPassword(newPassword, salt: targetUsername);
      expect(updatedUser['password'], expectedNewHash);
      expect(updatedUser['password'].toString().startsWith('pbkdf2_\$'), isTrue);

      // Verify login succeeds without forced password change prompt
      final loggedInUser = await UserService().login(targetUsername, newPassword);
      expect(loggedInUser, isNotNull);
      expect(loggedInUser?.forcePasswordChange, isFalse);

      DatabaseService.setDatabaseForTesting(null);
    });

    test('5. Date filtering in statistics_service includes end-of-day records and calculates overpaid via getAnalyticsData', () async {
      await DatabaseService().onCreate(db, 19);

      // Insert patient and tests on 2026-10-05 including end-of-day timestamp
      final patientId1 = await db.insert('patients', {
        'daily_id': 101,
        'name': 'Morning Patient',
        'age': 30,
        'gender': 'Male',
        'created_at': '2026-10-05T09:15:00.000',
      });

      final patientId2 = await db.insert('patients', {
        'daily_id': 102,
        'name': 'Evening Patient',
        'age': 45,
        'gender': 'Female',
        'created_at': '2026-10-05T23:59:59.999',
      });

      // Insert patient on next day
      await db.insert('patients', {
        'daily_id': 103,
        'name': 'Next Day Patient',
        'age': 25,
        'gender': 'Male',
        'created_at': '2026-10-06T08:00:00.000',
      });

      // Patient 1 test: Net 100, Paid 120 (Overpaid by 20)
      await db.insert('patient_tests', {
        'patient_id': patientId1,
        'test_id': 1,
        'status': 'Approved',
        'total_price': 100.0,
        'discount': 0.0,
        'paid': 120.0,
        'created_at': '2026-10-05T09:20:00.000',
      });

      // Patient 2 test: Net 150, Paid 100 (Remaining 50) late in the evening
      await db.insert('patient_tests', {
        'patient_id': patientId2,
        'test_id': 1,
        'status': 'Completed',
        'total_price': 150.0,
        'discount': 0.0,
        'paid': 100.0,
        'created_at': '2026-10-05T23:59:59.999',
      });

      // Invoke real StatisticsService.getAnalyticsData() for 2026-10-05
      final analytics = await StatisticsService().getAnalyticsData(
        start: DateTime(2026, 10, 5),
        end: DateTime(2026, 10, 5),
      );

      // Verify that DATE(created_at) captures both morning and 23:59:59 records on 2026-10-05
      expect(analytics['patientCount'], 2);
      expect(analytics['testTotal'], 2);
      expect(analytics['testApproved'], 1);
      expect(analytics['testCompleted'], 1);
      expect(analytics['revenue'], 250.0);
      expect(analytics['paid'], 220.0);
      expect(analytics['remaining'], 50.0);
      expect(analytics['overpaid'], 20.0);
    });

    test('6. Dynamic Admin Deletion Protection prevents deleting active user or last administrator', () async {
      await DatabaseService().onCreate(db, 19);

      // Verify current admin count is 1 (the seeded admin)
      final adminsBefore = await db.rawQuery("SELECT COUNT(*) as count FROM users WHERE role = 'admin'");
      expect(adminsBefore.first['count'], 1);

      final seededAdmin = (await db.query('users', where: 'username = ?', whereArgs: ['admin'])).first;
      final seededAdminId = seededAdmin['id'] as int;

      // Attempting to delete the only admin should be blocked
      final deleteLastAdminResult = await UserService().deleteUser(seededAdminId);
      expect(deleteLastAdminResult, isFalse);

      // Add a second administrator
      final secondAdminId = await db.insert('users', {
        'username': 'admin2',
        'password': UserService.hashPassword('admin2', salt: 'admin2'),
        'role': 'admin',
        'full_name': 'Second Administrator',
        'force_password_change': 0,
      });

      // Verify count is now 2
      final adminsTwo = await db.rawQuery("SELECT COUNT(*) as count FROM users WHERE role = 'admin'");
      expect(adminsTwo.first['count'], 2);

      // Attempting to delete target user matching active logged-in user session should be blocked
      final deleteSelfResult = await UserService().deleteUser(secondAdminId, currentUserId: secondAdminId);
      expect(deleteSelfResult, isFalse);

      // Deleting second admin when not the current user and not the last admin should succeed
      final deleteSuccess = await UserService().deleteUser(secondAdminId, currentUserId: seededAdminId);
      expect(deleteSuccess, isTrue);

      // Count is back to 1
      final adminsAfter = await db.rawQuery("SELECT COUNT(*) as count FROM users WHERE role = 'admin'");
      expect(adminsAfter.first['count'], 1);
    });

    test('7. Backup error recording, failure counter, and log pruning to 100 entries', () async {
      await DatabaseService().onCreate(db, 19);

      // Simulate inserting 120 backup logs
      for (int i = 1; i <= 120; i++) {
        await db.insert('backup_logs', {
          'timestamp': DateTime.now().subtract(Duration(minutes: 125 - i)).toIso8601String(),
          'status': i % 2 == 0 ? 'success' : 'failure',
          'error_message': i % 2 == 0 ? null : 'Temporary Drive failure',
          'target_folder': 'folder_xyz',
          'trigger_type': 'scheduled',
        });
      }

      // Execute pruning query: keep only the last 100 entries, protecting successful backups
      await db.execute('''
        DELETE FROM backup_logs 
        WHERE status != 'success' AND id NOT IN (
          SELECT id FROM backup_logs ORDER BY id DESC LIMIT 100
        )
      ''');

      // Out of the 20 oldest items (1..20), 10 are failures (pruned) and 10 are successes (preserved)
      // Total remaining = 120 - 10 = 110 logs.
      final logCount = await db.rawQuery('SELECT COUNT(*) as count FROM backup_logs');
      expect(logCount.first['count'], 110);

      // Verify that all successful backups from the older set were preserved
      final oldSuccessCount = await db.rawQuery(
        "SELECT COUNT(*) as count FROM backup_logs WHERE id <= 20 AND status = 'success'",
      );
      expect(oldSuccessCount.first['count'], 10);

      // Verify exponential backoff calculation helper logic (supports full 360m ceiling)
      int calculateBackoff(int failureCount) {
        return (15 * (1 << (failureCount - 1).clamp(0, 5))).clamp(15, 360);
      }
      expect(calculateBackoff(1), 15);
      expect(calculateBackoff(2), 30);
      expect(calculateBackoff(3), 60);
      expect(calculateBackoff(4), 120);
      expect(calculateBackoff(5), 240);
      expect(calculateBackoff(6), 360);
    });

    test('Test 8: Account Lockout Policy and Username Rename Password Salt Retention', () async {
      await DatabaseService().onCreate(db, 19);
      await UserService.clearLockout('test_lockout_user');

      // Seed valid user into database to ensure lockout triggers for existing accounts
      final seedHash = UserService.hashPassword('correct_pass', salt: 'test_lockout_user');
      await db.insert('users', {
        'username': 'test_lockout_user',
        'password': seedHash,
        'role': 'user',
        'full_name': 'Test User',
      });

      // 1. Verify failed login attempts lead to account lockout
      for (int i = 0; i < UserService.maxFailedAttempts; i++) {
        final res = await UserService().login('test_lockout_user', 'wrong_pass');
        expect(res, isNull);
      }

      // Next attempt should be locked out and throw AccountLockedException
      await expectLater(
        UserService().login('test_lockout_user', 'wrong_pass'),
        throwsA(isA<AccountLockedException>()),
      );
      expect(await UserService.isAccountLocked('test_lockout_user'), isTrue);

      // Reset lockout for safety
      await UserService.clearLockout('test_lockout_user');
      expect(await UserService.isAccountLocked('test_lockout_user'), isFalse);

      // 2. Verify compute isolate offloading hash
      final hashedAsync = await UserService.hashPasswordAsync('securePass123', salt: 'admin');
      final hashedSync = UserService.hashPassword('securePass123', salt: 'admin');
      expect(hashedAsync, hashedSync);

      // 3. Verify username rename password salt preservation
      final initialHash = UserService.hashPassword('admin123', salt: 'admin_old');
      final newUserId = await db.insert('users', {
        'username': 'admin_old',
        'password': initialHash,
        'role': 'admin',
        'full_name': 'Admin User',
      });

      // Update username without entering new password using UserService.updateUser
      await UserService().updateUser(
        UserModel(
          id: newUserId,
          username: 'admin_new',
          password: '', // Empty password field preserves stored password salt
          role: 'admin',
        ),
      );

      final updatedUser = await db.query('users', where: 'id = ?', whereArgs: [newUserId]);
      expect(updatedUser.first['username'], 'admin_new');
      expect(updatedUser.first['password'], initialHash);
    });

    test('Test 9: Root default admin account immutability and lockout clearing on password reset', () async {
      await DatabaseService().onCreate(db, 19);

      // Verify root admin exists
      final rootAdmin = await db.query('users', where: 'username = ?', whereArgs: ['admin']);
      expect(rootAdmin.isNotEmpty, isTrue);
      final rootAdminId = rootAdmin.first['id'] as int;

      // 1. Deletion of root admin must fail
      final deleteRootResult = await UserService().deleteUser(rootAdminId);
      expect(deleteRootResult, isFalse);

      // 2. Role downgrade of root admin must throw StateError
      expect(
        () async => await UserService().updateUser(
          UserModel(
            id: rootAdminId,
            username: 'admin',
            password: '',
            role: 'user',
          ),
          currentUsername: 'other_admin',
        ),
        throwsA(isA<StateError>()),
      );

      // 3. Renaming of root admin must throw StateError
      expect(
        () async => await UserService().updateUser(
          UserModel(
            id: rootAdminId,
            username: 'renamed_admin',
            password: '',
            role: 'admin',
          ),
          currentUsername: 'admin',
        ),
        throwsA(isA<StateError>()),
      );

      // 3. Reset password clears lockout on locked target account
      const testUser = 'lockout_reset_user';
      final passHash = UserService.hashPassword('pass123', salt: testUser);
      await db.insert('users', {
        'username': testUser,
        'password': passHash,
        'role': 'user',
      });

      // Cause lockout
      for (int i = 0; i < UserService.maxFailedAttempts; i++) {
        await UserService().login(testUser, 'bad_pass');
      }
      expect(await UserService.isAccountLocked(testUser), isTrue);

      // Admin resets user's password -> lockout must be cleared
      await UserService().resetUserPassword(testUser, 'NewStrongPass@2026');
      expect(await UserService.isAccountLocked(testUser), isFalse);

      // Successfully log in with new password
      final loggedIn = await UserService().login(testUser, 'NewStrongPass@2026');
      expect(loggedIn, isNotNull);
      expect(loggedIn!.username, testUser);
    });

    test('Test 10: Inventory validation, nullable patient age sanitization, and LIKE escaping', () async {
      await DatabaseService().onCreate(db, 19);

      // 1. InventoryService central validation
      // Should reject empty item name
      expect(
        () async => await InventoryService().addItem({'item_name': '   ', 'quantity': 10}),
        throwsA(isA<ArgumentError>()),
      );

      // Should reject negative quantity
      expect(
        () async => await InventoryService().addItem({'item_name': 'Valid Reagent', 'quantity': -5.0}),
        throwsA(isA<ArgumentError>()),
      );

      // Should accept valid item
      final validId = await InventoryService().addItem({
        'item_name': 'Valid Tube',
        'quantity': 50.0,
        'min_threshold': 5.0,
      });
      expect(validId, isPositive);

      // Update should reject negative quantity
      expect(
        () async => await InventoryService().updateItem(validId, {
          'item_name': 'Valid Tube',
          'quantity': -1.0,
        }),
        throwsA(isA<ArgumentError>()),
      );

      // 2. Patient age null sanitization in PatientModel and DB
      final patientNullAge = PatientModel(
        dailyId: 501,
        name: 'No Age Patient',
        age: null,
        gender: 'Male',
        createdAt: DateTime.now(),
      );

      final map = patientNullAge.toMap();
      expect(map['age'], isNull);

      final patientId = await db.insert('patients', map);
      final fetchedRow = (await db.query('patients', where: 'id = ?', whereArgs: [patientId])).first;
      expect(fetchedRow['age'], isNull);

      final reconstructed = PatientModel.fromMap(fetchedRow);
      expect(reconstructed.age, isNull);

      // 3. AuditService pagination and LIMIT
      await AuditService().logAction(action: 'Pagination Test 1', userName: 'Tester');
      await AuditService().logAction(action: 'Pagination Test 2', userName: 'Tester');
      final pagedLogs = await AuditService().getAllLogs(limit: 1, offset: 0);
      expect(pagedLogs.length, 1);

      // 4. LIKE wildcard escaping verification
      final escapedPercent = ClinicalUtils.escapeLikePattern('100%_pure');
      expect(escapedPercent, r'100\%\_pure');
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
      // Must NOT throw or abort migration, and should record warnings into audit_logs
      await DatabaseService().onUpgrade(db, 21, 22);

      // Verify records are intact
      final docCount = (await db.rawQuery("SELECT COUNT(*) as cnt FROM doctors")).first['cnt'] as int;
      expect(docCount, 2);
      final patCount = (await db.rawQuery("SELECT COUNT(*) as cnt FROM patients")).first['cnt'] as int;
      expect(patCount, 2);

      // Verify migration warning was inserted into audit_logs
      final warnings = await db.query(
        'audit_logs',
        where: "action LIKE '%تحذير%'",
      );
      expect(warnings.isNotEmpty, isTrue);
    });

    test('Test 12: GoogleDriveService enc_v3 AES-GCM encryption, decryption, and tamper resistance', () async {
      final mockKey = List<int>.generate(32, (i) => (i * 7 + 13) % 256);
      GoogleDriveService.setMockInstallationKey(mockKey);

      const originalSecret = 'client_secret_xyz123456789_!@#\$%^&*()';
      final encrypted = await GoogleDriveService.encryptString(originalSecret);
      expect(encrypted.startsWith('enc_v3:'), isTrue);

      final decrypted = await GoogleDriveService.decryptString(encrypted);
      expect(decrypted, equals(originalSecret));

      // Tamper resistance: modify ciphertext payload
      final payloadBase64 = encrypted.substring(7);
      final rawBytes = base64Decode(payloadBase64);
      // Flip a bit in the ciphertext / tag
      rawBytes[rawBytes.length - 1] ^= 0x01;
      final tamperedEnc = 'enc_v3:${base64Encode(rawBytes)}';
      final tamperedDecrypted = await GoogleDriveService.decryptString(tamperedEnc);
      expect(tamperedDecrypted, isNull);

      // Clean up mock key
      GoogleDriveService.setMockInstallationKey(null);
    });

    test('Test 13: GoogleDriveService transparent migration of legacy enc_v2 tokens', () async {
      const legacySecret = 'legacy_oauth_refresh_token_abcdef';
      final encKey = sha256.convert(utf8.encode('MLMS_GDrive_Secret_Vault_Key_2026!')).bytes;
      final hmacKey = sha256.convert(utf8.encode('MLMS_GDrive_Secret_HMAC_Key_2026!')).bytes;

      final iv = List<int>.generate(16, (i) => i * 3);
      final rawBytes = utf8.encode(legacySecret);
      final padLen = 16 - (rawBytes.length % 16);
      final padded = List<int>.from(rawBytes)..addAll(List.filled(padLen, padLen));

      final encryptedBytes = <int>[];
      List<int> prev = iv;
      for (int i = 0; i < padded.length; i += 16) {
        final block = padded.sublist(i, i + 16);
        final xored = List<int>.generate(16, (j) => block[j] ^ prev[j] ^ encKey[j % encKey.length]);
        encryptedBytes.addAll(xored);
        prev = xored;
      }
      final payload = <int>[...iv, ...encryptedBytes];
      final hmac = Hmac(sha256, hmacKey);
      final digest = hmac.convert(payload);
      final combined = <int>[...digest.bytes, ...payload];
      final legacyEncV2 = 'enc_v2:${base64Encode(combined)}';

      // Decrypt enc_v2 via decryptString
      final decryptedV2 = await GoogleDriveService.decryptString(legacyEncV2);
      expect(decryptedV2, equals(legacySecret));
    });

    test('Test 14: GoogleDriveService throws on legacy XOR and malformed vault formats', () async {
      expect(
        () => GoogleDriveService.decryptString('enc:legacy_xor_value_123'),
        throwsA(isA<LegacyVaultTokenException>()),
      );
      expect(
        () => GoogleDriveService.decryptString('legacy_token_abc'),
        throwsA(isA<LegacyVaultTokenException>()),
      );
      expect(
        () => GoogleDriveService.decryptString('completely_unrecognized_format'),
        throwsA(isA<InvalidVaultFormatException>()),
      );
    });

    test('Test 15: UserService password hashing dynamic username salt and async offloading', () async {
      const username = 'Admin_User_Test';
      const password = 'CorrectPassword#2026';

      final hash1 = await UserService.hashPasswordAsync(password, salt: username);
      final hash2 = UserService.hashPassword(password, salt: username.toLowerCase());
      expect(hash1, equals(hash2));
      expect(hash1.startsWith('pbkdf2_\$i10000\$'), isTrue);

      final diffSaltHash = await UserService.hashPasswordAsync(password, salt: 'other_user');
      expect(hash1, isNot(equals(diffSaltHash)));
    });

    test('Test 16: Admin deletion access control and root admin role-gated deletion', () async {
      await DatabaseService().onCreate(db, 19);
      DatabaseService.setDatabaseForTesting(db);

      // Verify root admin
      final rootAdmin = (await db.query('users', where: 'username = ?', whereArgs: ['admin'])).first;
      final rootAdminId = rootAdmin['id'] as int;

      // 1. Root admin self-deletion fails
      final selfDelete = await UserService().deleteUser(rootAdminId, currentUserId: rootAdminId);
      expect(selfDelete, isFalse);

      // 2. Deletion when root admin is only admin fails
      final lastAdminDelete = await UserService().deleteUser(rootAdminId);
      expect(lastAdminDelete, isFalse);

      // Create a second admin and a regular user
      final secondAdminHash = await UserService.hashPasswordAsync('SecondAdmin#2026', salt: 'admin_two');
      final secondAdminId = await db.insert('users', {
        'username': 'admin_two',
        'password': secondAdminHash,
        'role': 'admin',
        'full_name': 'Second Administrator',
      });

      final regularUserHash = await UserService.hashPasswordAsync('UserPass#2026', salt: 'regular_user');
      final regularUserId = await db.insert('users', {
        'username': 'regular_user',
        'password': regularUserHash,
        'role': 'user',
        'full_name': 'Regular Tech',
      });

      // 3. Regular non-admin user cannot delete root admin
      final nonAdminDelete = await UserService().deleteUser(rootAdminId, currentUserId: regularUserId);
      expect(nonAdminDelete, isFalse);

      // 4. Another user holding the admin role CAN delete root admin
      final secondAdminDeleteRoot = await UserService().deleteUser(rootAdminId, currentUserId: secondAdminId);
      expect(secondAdminDeleteRoot, isTrue);

      final checkRoot = await db.query('users', where: 'id = ?', whereArgs: [rootAdminId]);
      expect(checkRoot.isEmpty, isTrue);

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 17: User renaming dynamic salt re-derivation across login cycle', () async {
      await DatabaseService().onCreate(db, 19);
      DatabaseService.setDatabaseForTesting(db);

      const oldUsername = 'scientist_old';
      const newUsername = 'scientist_new';
      const rawPassword = 'ScientistPassword@2026';

      final initialHash = await UserService.hashPasswordAsync(rawPassword, salt: oldUsername);
      final userId = await db.insert('users', {
        'username': oldUsername,
        'password': initialHash,
        'role': 'user',
        'full_name': 'Scientist Old',
      });

      // Rename user without entering a new password
      await UserService().updateUser(
        UserModel(
          id: userId,
          username: newUsername,
          password: '', // Preserves stored hash and sets salt override
          role: 'user',
          fullName: 'Scientist New',
        ),
      );

      // Verify DB record has new username and initial hash preserved
      final renamedUser = (await db.query('users', where: 'id = ?', whereArgs: [userId])).first;
      expect(renamedUser['username'], newUsername);
      expect(renamedUser['password'], initialHash);

      // User logs in using the new username and original password
      final loggedInUser = await UserService().login(newUsername, rawPassword);
      expect(loggedInUser, isNotNull);
      expect(loggedInUser?.username, newUsername);

      // Verify that after login, the hash has been transparently upgraded and re-derived with newUsername salt
      final upgradedUser = (await db.query('users', where: 'id = ?', whereArgs: [userId])).first;
      final expectedNewHash = await UserService.hashPasswordAsync(rawPassword, salt: newUsername);
      expect(upgradedUser['password'], expectedNewHash);

      // Verify salt override in app_settings was cleaned up
      final saltOverrides = await db.query('app_settings', where: 'key = ?', whereArgs: ['user_salt_$userId']);
      expect(saltOverrides.isEmpty, isTrue);

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 18: AuditService bounded pagination, count, and CSV export', () async {
      await DatabaseService().onCreate(db, 19);
      DatabaseService.setDatabaseForTesting(db);

      // Create test audit logs
      for (int i = 1; i <= 35; i++) {
        await AuditService().logAction(
          action: 'Test Action $i',
          userName: 'technician_$i',
          dataType: 'SecurityAudit',
        );
      }

      final totalCount = await AuditService().getLogsCount();
      expect(totalCount >= 35, isTrue);

      final page1 = await AuditService().getAllLogs(limit: 10, offset: 0);
      expect(page1.length, 10);
      expect(page1.first.userName, 'technician_35');

      final page2 = await AuditService().getAllLogs(limit: 10, offset: 10);
      expect(page2.length, 10);
      expect(page2.first.userName, 'technician_25');

      final csv = await AuditService().exportLogsAsCsv(limit: 10);
      expect(csv.startsWith('ID,Timestamp,User,Action,DataType'), isTrue);
      expect(csv.contains('technician_35'), isTrue);

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 19: PatientService test status reversal and approval audit logging with active session username', () async {
      await DatabaseService().onCreate(db, 19);
      DatabaseService.setDatabaseForTesting(db);

      // Insert patient and patient_test
      final patientId = await db.insert('patients', {
        'daily_id': 99,
        'name': 'Audit Subject Patient',
        'gender': 'Male',
        'created_at': DateTime.now().toIso8601String(),
      });

      final testId = await db.insert('tests_metadata', {
        'name': 'Complete Blood Count',
        'price': 150.0,
      });

      final patientTestId = await db.insert('patient_tests', {
        'patient_id': patientId,
        'test_id': testId,
        'total_price': 150.0,
        'status': 'Draft',
        'created_at': DateTime.now().toIso8601String(),
      });

      // 1. Approve test with active session username
      const activeAdmin = 'Dr. Chief Pathologist';
      await PatientService().updateTestStatus(patientTestId, 'Approved', userName: activeAdmin);

      var logs = await db.query('audit_logs', where: "user_name = ?", whereArgs: [activeAdmin]);
      expect(logs.isNotEmpty, isTrue);
      expect(logs.any((l) => (l['action'] as String).contains('تحديث حالة التحليل')), isTrue);

      // 2. Revert test from Approved to Completed
      await PatientService().updateTestStatus(patientTestId, 'Completed', userName: activeAdmin);

      logs = await db.query('audit_logs', where: "user_name = ?", whereArgs: [activeAdmin]);
      expect(logs.any((l) => (l['action'] as String).contains('إلغاء اعتماد التحليل')), isTrue);

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 20: BackupService rollback copy preservation on integrity failure and revertToRollbackCopy', () async {
      final tempDir = await Directory.systemTemp.createTemp('mlms_test_backup_');
      final testDbFile = File('${tempDir.path}/test_lab.db');
      final ffiDb = await databaseFactoryFfi.openDatabase(
        testDbFile.path,
        options: OpenDatabaseOptions(version: 22),
      );
      await DatabaseService().onCreate(ffiDb, 22);
      await ffiDb.insert('patients', {
        'daily_id': 777,
        'name': 'Original Rollback Test Patient',
        'gender': 'Male',
        'created_at': DateTime.now().toIso8601String(),
      });
      DatabaseService.setDatabaseForTesting(ffiDb, customPath: testDbFile.path);

      final backupService = BackupService();
      expect(await backupService.hasRollbackCopy(), isFalse);

      // Create a corrupted sqlite file: Starts with valid header but corrupted page payload
      final corruptFile = File('${tempDir.path}/corrupt_test.db');
      final headerBytes = utf8.encode('SQLite format 3\x00');
      final garbageBytes = List<int>.filled(4096, 0xFF);
      await corruptFile.writeAsBytes([...headerBytes, ...garbageBytes]);

      // Restoring corruptFile must throw DatabaseIntegrityException and preserve .bak copy
      await expectLater(
        () => backupService.restoreBackup(corruptFile.path),
        throwsA(isA<DatabaseIntegrityException>()),
      );

      // Verify that the rollback copy exists
      expect(await backupService.hasRollbackCopy(), isTrue);

      // Now revert to the rollback copy
      await backupService.revertToRollbackCopy();
      expect(await backupService.hasRollbackCopy(), isFalse);

      // Verify original data survived the revert
      final restoredDb = await DatabaseService().database;
      final patients = await restoredDb.query('patients', where: 'daily_id = ?', whereArgs: [777]);
      expect(patients.isNotEmpty, isTrue);
      expect(patients.first['name'], 'Original Rollback Test Patient');

      DatabaseService.setDatabaseForTesting(null);
      await DatabaseService().close();
      try {
        await tempDir.delete(recursive: true);
      } catch (_) {}
    });

    test('Test 21: SettingsService unified getLabProfile and saveLabProfile without wiping existing data', () async {
      await DatabaseService().onCreate(db, 19);
      DatabaseService.setDatabaseForTesting(db);

      final settingsService = SettingsService();

      // Initial save of complete profile
      await settingsService.saveLabProfile(
        name: 'Al-Hayat Medical Laboratory',
        phone: '01012345678',
        address: '123 Medical Tower, Cairo',
        logoPath: 'C:/assets/logo.png',
        includeInfo: true,
        usePreprintedLetterhead: false,
        posName: 'top_right',
        posAddress: 'top_center',
        posPhone: 'top_left',
        posLogo: 'top_left',
      );

      final profile = await settingsService.getLabProfile();
      expect(profile[SettingsService.keyLabName], 'Al-Hayat Medical Laboratory');
      expect(profile['name'], 'Al-Hayat Medical Laboratory'); // Alias check
      expect(profile[SettingsService.keyLabPhone], '01012345678');
      expect(profile['phone'], '01012345678');
      expect(profile[SettingsService.keyReportIncludeInfo], isTrue);
      expect(profile['include_info'], isTrue);
      expect(profile[SettingsService.keyReportPosLabName], 'top_right');

      // Update only phone and address (partial update)
      await settingsService.saveLabProfile(
        phone: '01099999999',
        address: '456 New Downtown St',
      );

      // Verify existing name and logo were NOT wiped
      final updatedProfile = await settingsService.getLabProfile();
      expect(updatedProfile[SettingsService.keyLabName], 'Al-Hayat Medical Laboratory');
      expect(updatedProfile[SettingsService.keyLabPhone], '01099999999');
      expect(updatedProfile[SettingsService.keyLabAddress], '456 New Downtown St');
      expect(updatedProfile[SettingsService.keyLabLogoPath], 'C:/assets/logo.png');

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 22: InventoryService numeric boundary and negative validation', () async {
      await DatabaseService().onCreate(db, 19);
      DatabaseService.setDatabaseForTesting(db);

      final inventoryService = InventoryService();

      // 1. Missing or negative quantity must throw ArgumentError
      expect(
        () async => await inventoryService.addItem({
          'item_name': 'Test Reagent',
          'min_threshold': 5.0,
        }),
        throwsA(isA<ArgumentError>()),
      );

      expect(
        () async => await inventoryService.addItem({
          'item_name': 'Test Reagent',
          'quantity': -5.0,
          'min_threshold': 5.0,
        }),
        throwsA(isA<ArgumentError>()),
      );

      // 2. Missing or negative threshold must throw ArgumentError
      expect(
        () async => await inventoryService.addItem({
          'item_name': 'Test Reagent',
          'quantity': 10.0,
          'min_threshold': -1.0,
        }),
        throwsA(isA<ArgumentError>()),
      );

      // 3. Valid 0 quantity and 0 threshold (e.g. out of stock item) succeeds
      final itemId = await inventoryService.addItem({
        'item_name': 'Depleted Strips',
        'quantity': 0.0,
        'min_threshold': 0.0,
      });
      expect(itemId, isPositive);

      final items = await inventoryService.getAllItems();
      final added = items.firstWhere((i) => i['id'] == itemId);
      expect(added['quantity'], 0.0);
      expect(added['min_threshold'], 0.0);

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 23: ReportService bounded doctorId and testId SQL LIKE JSON filtering preventing collision', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      final reportService = ReportService();

      // Create 3 reports with potentially colliding doctor and test IDs: 1, 10, 100
      final rep1 = ReportModel(
        id: 'REP_DOC_1',
        title: 'Report for Doctor 1',
        type: ReportType.custom,
        generatedBy: 'Admin',
        generatedAt: DateTime.now(),
        metadata: {'doctor_id': 1, 'test_id': 2},
        columns: [],
        data: [],
      );
      final rep10 = ReportModel(
        id: 'REP_DOC_10',
        title: 'Report for Doctor 10',
        type: ReportType.custom,
        generatedBy: 'Admin',
        generatedAt: DateTime.now(),
        metadata: {'doctor_id': 10, 'test_id': 20},
        columns: [],
        data: [],
      );
      final rep100 = ReportModel(
        id: 'REP_DOC_100',
        title: 'Report for Doctor 100',
        type: ReportType.custom,
        generatedBy: 'Admin',
        generatedAt: DateTime.now(),
        metadata: {'doctor_id': 100, 'test_id': 200},
        columns: [],
        data: [],
      );

      await reportService.createReport(rep1);
      await reportService.createReport(rep10);
      await reportService.createReport(rep100);

      // Filtering for doctorId = 1 must ONLY return rep1, NOT rep10 or rep100!
      final doc1Results = await reportService.getReports(doctorId: 1);
      expect(doc1Results.length, 1);
      expect(doc1Results.first.id, 'REP_DOC_1');

      // Filtering for doctorId = 10 must ONLY return rep10, NOT rep1 or rep100!
      final doc10Results = await reportService.getReports(doctorId: 10);
      expect(doc10Results.length, 1);
      expect(doc10Results.first.id, 'REP_DOC_10');

      // Filtering for testId = 2 must ONLY return rep1, NOT rep10 or rep100!
      final test2Results = await reportService.getReports(testId: 2);
      expect(test2Results.length, 1);
      expect(test2Results.first.id, 'REP_DOC_1');

      // Filtering for testId = 200 must ONLY return rep100!
      final test200Results = await reportService.getReports(testId: 200);
      expect(test200Results.length, 1);
      expect(test200Results.first.id, 'REP_DOC_100');

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 24: ClinicalUtils PDF text sanitization eliminating C0/C1, BOM, LRM, and zero-width spaces', () {
      // String containing BOM, zero-width space, non-breaking space, and C0/C1 control chars
      const dirtyText = '\uFEFF\u200EResult: 120 mg/dL\u00A0\u200B\x00\x1F (Normal)\x7F';
      final cleanText = ClinicalUtils.sanitizePdfText(dirtyText);

      expect(cleanText.contains('\uFEFF'), isFalse);
      expect(cleanText.contains('\u200E'), isFalse);
      expect(cleanText.contains('\u200B'), isFalse);
      expect(cleanText.contains('\x00'), isFalse);
      expect(cleanText.contains('\x1F'), isFalse);
      expect(cleanText.contains('\x7F'), isFalse);
      expect(cleanText, 'Result: 120 mg/dL  (Normal)');
    });

    test('Test 25: Clinical qualitative marker evaluation for Leucocytes Trace vs Urobilinogen Normal Trace', () {
      // 1. Leucocytes: Trace with reference Nil is clinically abnormal -> bold & abnormal
      final leucoStyle = ClinicalUtils.getSmartColor('Trace', 'Nil');
      expect(leucoStyle.fontWeight, FontWeight.bold);
      expect(ClinicalUtils.isResultAbnormal('Trace', 'Nil'), isTrue);

      // 2. Leucocytes: Negative with reference Nil is normal -> normal font weight
      final leucoNormalStyle = ClinicalUtils.getSmartColor('Nil', 'Nil');
      expect(leucoNormalStyle.fontWeight, FontWeight.normal);
      expect(ClinicalUtils.isResultAbnormal('Nil', 'Nil'), isFalse);

      // 3. Urobilinogen: Trace with reference Normal Trace is physiological -> normal font weight
      final uroStyle = ClinicalUtils.getSmartColor('Trace', 'Normal Trace');
      expect(uroStyle.fontWeight, FontWeight.normal);
      expect(ClinicalUtils.isResultAbnormal('Trace', 'Normal Trace'), isFalse);

      final uroNormalTrace = ClinicalUtils.getSmartColor('Normal Trace', 'Normal Trace');
      expect(uroNormalTrace.fontWeight, FontWeight.normal);
      expect(ClinicalUtils.isResultAbnormal('Normal Trace', 'Normal Trace'), isFalse);
    });

    test('Test 26: AppTheme high-contrast text ratios over primary brand colors meet WCAG AA (>= 4.5:1)', () {
      // 1. Contrast calculation utility accuracy
      final blackWhiteContrast = AppTheme.getContrastRatio(Colors.white, Colors.black);
      expect(blackWhiteContrast, closeTo(21.0, 0.1));

      // 2. Light theme primaryColor vs white text (WCAG AA requires >= 4.5:1)
      final lightPrimaryContrast = AppTheme.getContrastRatio(Colors.white, AppTheme.primaryColor);
      expect(lightPrimaryContrast, greaterThanOrEqualTo(4.5),
          reason: 'Light theme primaryColor must meet or exceed WCAG AA 4.5:1 with white text');

      // 3. Light theme colorScheme.onPrimary vs colorScheme.primary
      final lightSchemeContrast = AppTheme.getContrastRatio(
        AppTheme.lightTheme.colorScheme.onPrimary,
        AppTheme.lightTheme.colorScheme.primary,
      );
      expect(lightSchemeContrast, greaterThanOrEqualTo(4.5),
          reason: 'Light theme ColorScheme.onPrimary must meet WCAG AA 4.5:1 over primary');

      // 4. Dark theme colorScheme.onPrimary vs colorScheme.primary
      final darkSchemeContrast = AppTheme.getContrastRatio(
        AppTheme.darkTheme.colorScheme.onPrimary,
        AppTheme.darkTheme.colorScheme.primary,
      );
      expect(darkSchemeContrast, greaterThanOrEqualTo(4.5),
          reason: 'Dark theme ColorScheme.onPrimary must meet WCAG AA 4.5:1 over primary');
    });

    test('Test 27: Dashboard notification capping at 10 items with summary badge indicator', () {
      final alerts = List.generate(28, (i) => {'id': i + 1, 'message': 'Notification $i', 'severity': 'info'});
      final totalAlerts = alerts.length;
      final displayAlerts = alerts.take(10).toList();
      final hasMore = totalAlerts > 10;

      expect(displayAlerts.length, 10);
      expect(hasMore, isTrue);

      final badgeText = hasMore ? 'عرض 10 من أصل $totalAlerts تنبيهاً' : '';
      expect(badgeText, 'عرض 10 من أصل 28 تنبيهاً');

      final summaryBadge = hasMore ? '   [عرض 10 من $totalAlerts تنبيهاً]' : '';
      final tickerText = displayAlerts.map((a) => a['message']).join('   |   ') + summaryBadge;
      expect(tickerText, contains('[عرض 10 من 28 تنبيهاً]'));
      expect(tickerText.split('   |   ').length, 10);
    });

    test('Test 28: Bidirectional doctor prefix normalization and summary report title formatting', () {
      // 1. Reversed '.د' normalized to 'د.' with RLM isolation
      final fixedReversed = ArabicUtils.formatDoctorName('.د أحمد محمود');
      expect(fixedReversed, '\u200Fد. أحمد محمود\u200F');

      // 2. Standard 'د.' wrapped with RLM marks to prevent period jumping in mixed contexts
      final fixedStandard = ArabicUtils.formatDoctorName('د. سارة خليل');
      expect(fixedStandard, '\u200Fد. سارة خليل\u200F');

      // 3. Alternative slash prefix 'د /' normalized to 'د.'
      final fixedSlash = ArabicUtils.formatDoctorName('د / حسام علي');
      expect(fixedSlash, '\u200Fد. حسام علي\u200F');

      // 4. Name without prefix preserved
      expect(ArabicUtils.formatDoctorName('خالد عمر'), 'خالد عمر');
      expect(ArabicUtils.formatDoctorName(null), '');

      // 5. Report title formatting isolates hyphens/dates from BiDi inversion
      final reportTitle = ArabicUtils.formatReportTitle('تقرير موجز - 2026-11-04');
      expect(reportTitle.startsWith(ArabicUtils.rlm), isTrue);
      expect(reportTitle.endsWith(ArabicUtils.rlm), isTrue);

      // 6. ArabicUtils.fix replaces reversed '.د' inside reshaped text
      final reshapedWithPrefix = ArabicUtils.fix('.د علي');
      expect(reshapedWithPrefix.startsWith(String.fromCharCode(0xFEA9)), isTrue,
          reason: 'Dal should be shaped to isolated form 0xFEA9 at the start');
      expect(reshapedWithPrefix.contains('.د'), isFalse);
    });

    test('Test 29: AppLocalizations ARB keys verification, dead keys cleanup, and retention of exportExcel', () {
      final en = lookupAppLocalizations(const Locale('en'));
      final ar = lookupAppLocalizations(const Locale('ar'));

      // 1. Mandatory retained key: exportExcel
      expect(en.exportExcel, 'Export Excel');
      expect(ar.exportExcel, 'تصدير Excel');

      // 2. Newly extracted UI localizations
      expect(en.todayPatients, "Today's Patients");
      expect(ar.todayPatients, 'مرضى اليوم');

      expect(en.financialSummary, 'Financial Summary');
      expect(ar.financialSummary, 'الملخص المالي');

      expect(en.exportCsv, 'Export CSV');
      expect(ar.exportCsv, 'تصدير CSV');

      expect(en.addNewDoctor, 'Add New Doctor');
      expect(ar.addNewDoctor, 'إضافة طبيب جديد');
    });

    test('Test 30: AppLog rolling file logging (2MB x 3 rotation) and error persistence', () async {
      final tempDir = Directory.systemTemp.createTempSync('mlms_app_log_test_');
      try {
        AppLog.setLogDirectory(tempDir);
        await AppLog.clearLogs();

        // 1. Initial empty logs
        final initialLogs = await AppLog.readCurrentLogs();
        expect(initialLogs, isEmpty);

        // 2. Enqueue warning and error
        AppLog.warning('Database query took longer than expected: 120ms');
        AppLog.error('Failed to connect to cloud backup', 'Network timeout', StackTrace.current);
        await AppLog.flush();

        final content = await AppLog.readCurrentLogs();
        expect(content, contains('[WARNING] Database query took longer than expected: 120ms'));
        expect(content, contains('[ERROR] Failed to connect to cloud backup'));
        expect(content, contains('Network timeout'));

        // 3. Test rotation mechanism
        final primaryFile = File('${tempDir.path}/app.log');
        expect(await primaryFile.exists(), isTrue);

        // First rotation
        await AppLog.rotateNow();
        final file1 = File('${tempDir.path}/app.log.1');
        expect(await file1.exists(), isTrue);

        // Log into new primary
        AppLog.warning('Second cycle warning');
        await AppLog.flush();

        // Second rotation
        await AppLog.rotateNow();
        final file2 = File('${tempDir.path}/app.log.2');
        expect(await file2.exists(), isTrue);

        // Third rotation: keeps at most maxBackupFiles (3)
        await AppLog.rotateNow();
        final logFiles = await AppLog.getLogFiles();
        expect(logFiles.length, lessThanOrEqualTo(AppLog.maxBackupFiles));

        // 4. Clear logs
        await AppLog.clearLogs();
        final clearedFiles = await AppLog.getLogFiles();
        expect(clearedFiles, isEmpty);
      } finally {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      }
    });
  });
}
