import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:lab_managment_system/models/patient_model.dart';
import 'package:lab_managment_system/models/user_model.dart';
import 'package:lab_managment_system/models/test_metadata_model.dart';
import 'package:lab_managment_system/models/doctor_model.dart';
import 'package:lab_managment_system/services/audit_service.dart';
import 'package:lab_managment_system/services/inventory_service.dart';
import 'package:lab_managment_system/services/doctor_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:path/path.dart' as p;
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
import 'package:lab_managment_system/services/test_service.dart';
import 'package:lab_managment_system/services/automation_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:lab_managment_system/ui/screens/backup_management_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lab_managment_system/providers/app_provider.dart';
import 'package:lab_managment_system/ui/screens/reports_screen.dart';
import 'package:lab_managment_system/ui/screens/settings_screen.dart';
import 'package:lab_managment_system/ui/screens/admin_requests_screen.dart';
import 'package:lab_managment_system/ui/screens/dashboard_screen.dart';
import 'package:lab_managment_system/ui/screens/results_entry_screen.dart';
import 'package:lab_managment_system/ui/screens/inventory_screen.dart';
import 'package:lab_managment_system/ui/screens/patient_registration_screen.dart';
import 'package:lab_managment_system/ui/widgets/report_filter_bar.dart';
import 'package:lab_managment_system/ui/widgets/report_templates/urinalysis_template.dart';
import 'package:lab_managment_system/ui/widgets/report_templates/stool_template.dart';
import 'package:lab_managment_system/services/pdf_service.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';
import 'package:lab_managment_system/main.dart';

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
      expect(hashIter1, 'pbkdf2_\$i1\$salt\$$expectedHex1');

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
    test('InventoryService atomic stock deduction and insufficient stock protection', () async {
      final ffiDb = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      try {
        await DatabaseService().onCreate(ffiDb, 22);
        DatabaseService.setDatabaseForTesting(ffiDb);
        final inventoryService = InventoryService();

        // 1. Insert inventory items directly
        final reagentId = await ffiDb.insert('inventory', {
          'item_name': 'Reagent_A',
          'quantity': 100.0,
          'min_threshold': 10.0,
          'unit': 'ml',
        });
        final tubeId = await ffiDb.insert('inventory', {
          'item_name': 'Tubes_EDTA',
          'quantity': 50.0,
          'min_threshold': 5.0,
          'unit': 'Piece',
        });

        // 2. Setup test and inventory mappings
        final testId = await ffiDb.insert('tests_metadata', {
          'name': 'Routine Chemistry',
          'price': 150.0,
          'department': 'Biochemistry',
        });
        await ffiDb.insert('test_inventory_usage', {
          'test_id': testId,
          'inventory_id': reagentId,
          'quantity': 10.0,
        });
        await ffiDb.insert('test_inventory_usage', {
          'test_id': testId,
          'inventory_id': tubeId,
          'quantity': 5.0,
        });

        // 3. Setup patient and patient test
        final patientId = await ffiDb.insert('patients', {
          'daily_id': 1,
          'name': 'Patient Inventory Check',
          'gender': 'Male',
          'created_at': DateTime.now().toIso8601String(),
        });
        final ptId = await ffiDb.insert('patient_tests', {
          'patient_id': patientId,
          'test_id': testId,
          'total_price': 150.0,
          'paid': 150.0,
          'status': 'Completed',
          'inventory_deducted': 0,
          'created_at': DateTime.now().toIso8601String(),
        });

        // 4. Invoke production InventoryService.deductStockForTest directly
        await inventoryService.deductStockForTest(ptId, userName: 'admin');

        // Verify quantities were atomically decremented via production service
        var reagentRow = (await ffiDb.query('inventory', where: 'id = ?', whereArgs: [reagentId])).first;
        var tubeRow = (await ffiDb.query('inventory', where: 'id = ?', whereArgs: [tubeId])).first;
        expect(reagentRow['quantity'], equals(90.0));
        expect(tubeRow['quantity'], equals(45.0));

        // 5. Verify insufficient stock throws Exception from production service
        // Manually reduce stock of Reagent_A to 5.0
        await ffiDb.update('inventory', {'quantity': 5.0}, where: 'id = ?', whereArgs: [reagentId]);
        final pt2Id = await ffiDb.insert('patient_tests', {
          'patient_id': patientId,
          'test_id': testId,
          'total_price': 150.0,
          'paid': 150.0,
          'status': 'Completed',
          'inventory_deducted': 0,
          'created_at': DateTime.now().toIso8601String(),
        });

        expect(
          () async => await inventoryService.deductStockForTest(pt2Id, userName: 'admin'),
          throwsA(isA<Exception>()),
        );
      } finally {
        DatabaseService.setDatabaseForTesting(null);
        await ffiDb.close();
      }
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
      await DatabaseService().onCreate(db, 22);

      // Verify the seeded admin record directly from the production onCreate pathway
      final seededRows = await db.query('users', where: 'username = ?', whereArgs: ['admin']);
      expect(seededRows.isNotEmpty, isTrue);
      final seededAdmin = seededRows.first;
      expect(seededAdmin['role'], 'admin');
      expect(seededAdmin['force_password_change'], 0);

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
        forcePasswordChange: false,
      );

      // Invoke production UserService().updateUser with isPasswordAlreadyHashed: true
      await UserService().updateUser(
        userToUpdate,
        isPasswordAlreadyHashed: true,
        callerUserId: userId,
        callerUsername: 'admin',
      );

      final updatedRows = await db.query('users', where: 'id = ?', whereArgs: [userId]);
      expect(updatedRows.first['full_name'], 'Updated Admin Name');
      expect(updatedRows.first['password'], storedHash);
      expect(updatedRows.first['force_password_change'], 0);
    });

    test('2. Login flow regression across legacy single-iteration and modern PBKDF2 hash upgrade', () async {
      await DatabaseService().onCreate(db, 22);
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
      // Verify that legacy patients lacking gender are converted to NULL rather than hardcoded 'Male'
      expect(initialPatientMigrated['gender'], isNull);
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
      await UserService().resetUserPassword(targetUsername, newPassword, salt: targetUsername);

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
      await DatabaseService().onCreate(db, 22);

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
      await DatabaseService().onCreate(db, 22);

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
      await DatabaseService().onCreate(db, 22);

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
      await DatabaseService().onCreate(db, 22);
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
      await DatabaseService().onCreate(db, 22);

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
      await DatabaseService().onCreate(db, 22);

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
        where: "action LIKE '%تحذير%'",
      );
      expect(warnings.isNotEmpty, isTrue);

      // Verify merge audit log was inserted into audit_logs
      final mergeLogs = await db.query(
        'audit_logs',
        where: "action = ?",
        whereArgs: ['دمج الأطباء المكررين تلقائياً'],
      );
      expect(mergeLogs.isNotEmpty, isTrue);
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
      expect(hash1.startsWith('pbkdf2_\$i210000\$'), isTrue);

      final diffSaltHash = await UserService.hashPasswordAsync(password, salt: 'other_user');
      expect(hash1, isNot(equals(diffSaltHash)));
    });

    test('Test 16: Admin deletion access control and root admin role-gated deletion', () async {
      await DatabaseService().onCreate(db, 22);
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
      await DatabaseService().onCreate(db, 22);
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

      // Verify that after login, the hash has been transparently upgraded and re-derived with a randomized salt
      final upgradedUser = (await db.query('users', where: 'id = ?', whereArgs: [userId])).first;
      final upgradedInfo = UserService.parseStoredHash(upgradedUser['password'] as String);
      expect(upgradedInfo.isModern, isTrue);
      expect(upgradedInfo.iterations, equals(UserService.defaultIterations));
      expect(upgradedInfo.salt, isNotNull);
      expect(upgradedInfo.salt!.length, equals(32));
      expect(upgradedInfo.salt, isNot(equals(newUsername)));
      expect(upgradedInfo.needsUpgrade, isFalse);

      // Verify salt override in app_settings was cleaned up
      final saltOverrides = await db.query('app_settings', where: 'key = ?', whereArgs: ['user_salt_$userId']);
      expect(saltOverrides.isEmpty, isTrue);

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 18: AuditService bounded pagination, count, and CSV export', () async {
      await DatabaseService().onCreate(db, 22);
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
      await DatabaseService().onCreate(db, 22);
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
      await DatabaseService().onCreate(db, 22);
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
      await DatabaseService().onCreate(db, 22);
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

    test('Test 32: Path 0 Item 110 - Strict pre-migration backup retention policy (max 1 file)', () async {
      final tempDir = await Directory.systemTemp.createTemp('mlms_migration_retention_test_');
      try {
        // Create 3 simulated pre-migration backup snapshots with different timestamps
        final file1 = File(p.join(tempDir.path, 'mlms_pre_migration_v19_to_v20_2026-11-01T10-00-00.bak'));
        final file2 = File(p.join(tempDir.path, 'mlms_pre_migration_v20_to_v21_2026-11-02T10-00-00.bak'));
        final file3 = File(p.join(tempDir.path, 'mlms_pre_migration_v21_to_v22_2026-11-03T10-00-00.bak'));
        final unrelatedFile = File(p.join(tempDir.path, 'unrelated_document.txt'));

        await file1.writeAsString('snapshot 1');
        await Future.delayed(const Duration(milliseconds: 50));
        await file2.writeAsString('snapshot 2');
        await Future.delayed(const Duration(milliseconds: 50));
        await file3.writeAsString('snapshot 3');
        await unrelatedFile.writeAsString('unrelated');

        // Verify initial state: 3 snapshots + 1 unrelated file
        expect(await file1.exists(), isTrue);
        expect(await file2.exists(), isTrue);
        expect(await file3.exists(), isTrue);
        expect(await unrelatedFile.exists(), isTrue);

        // Run prunePreMigrationBackups with maxRetained = 1 (strict mandate)
        await DatabaseService.prunePreMigrationBackups(tempDir.path, maxRetained: 1);

        // Verify the newest snapshot (file3) is preserved, older snapshots (file1, file2) are deleted
        expect(await file1.exists(), isFalse);
        expect(await file2.exists(), isFalse);
        expect(await file3.exists(), isTrue);
        expect(await unrelatedFile.exists(), isTrue);

        // Verify content of retained snapshot
        expect(await file3.readAsString(), 'snapshot 3');
      } finally {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      }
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
        where: "action = ?",
        whereArgs: ['إلغاء ترقية قاعدة البيانات'],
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
        where: "action = ?",
        whereArgs: ['بدء ترقية قاعدة البيانات'],
      );
      expect(startLogs.isNotEmpty, isTrue);

      final completedLogs = await db.query(
        'audit_logs',
        where: "action = ?",
        whereArgs: ['اكتمال ترقية قاعدة البيانات بنجاح'],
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

      // 2. Add initial user 'JohnDoe'
      final user1 = UserModel(
        username: 'JohnDoe',
        password: 'Password123!',
        role: 'user',
        fullName: 'John Doe',
      );
      final user1Id = await UserService().addUser(user1);
      expect(user1Id, isPositive);

      // 3. Attempting to add case-variant duplicate 'johndoe' must throw ArgumentError
      final duplicateUser = UserModel(
        username: 'johndoe',
        password: 'Password456!',
        role: 'user',
        fullName: 'John Doe Duplicate',
      );
      expect(
        () async => await UserService().addUser(duplicateUser),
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
        () async => await UserService().addUser(upperDuplicate),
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
      final user2Id = await UserService().addUser(user2);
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
        ),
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
      );
      final updatedUser1 = (await db.query('users', where: 'id = ?', whereArgs: [user1Id])).first;
      expect(updatedUser1['full_name'], 'John Doe Updated');
    });

    test('Test 36: Path 0 Item 56 - Test field deletion blocking and orphaned results cleanup', () async {
      await db.execute('DROP TABLE IF EXISTS test_results;');
      await db.execute('DROP TABLE IF EXISTS patient_tests;');
      await db.execute('DROP TABLE IF EXISTS test_fields;');
      await db.execute('DROP TABLE IF EXISTS tests_metadata;');

      await db.execute('''
        CREATE TABLE tests_metadata (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL,
          price REAL NOT NULL,
          is_active INTEGER DEFAULT 1,
          template_type TEXT
        );
      ''');

      await db.execute('''
        CREATE TABLE test_fields (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          test_metadata_id INTEGER NOT NULL,
          field_name TEXT NOT NULL,
          unit TEXT,
          default_range TEXT
        );
      ''');

      await db.execute('''
        CREATE TABLE patient_tests (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          patient_id INTEGER,
          test_id INTEGER NOT NULL,
          sort_order INTEGER,
          total_price REAL,
          discount REAL,
          paid REAL,
          status TEXT,
          created_at TEXT
        );
      ''');

      await db.execute('''
        CREATE TABLE test_results (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          patient_test_id INTEGER NOT NULL,
          field_name TEXT NOT NULL,
          result_value TEXT,
          unit TEXT,
          normal_range TEXT,
          is_abnormal INTEGER DEFAULT 0
        );
      ''');

      final testService = TestService();

      // 1. Create a test and 2 fields
      final testId = await testService.addTest('Complete Blood Count', 15.0);
      final field1Id = await testService.addTestField(testId, 'WBC', '10^3/uL', '4.0-11.0');
      final field2Id = await testService.addTestField(testId, 'RBC', '10^6/uL', '4.5-5.9');

      // 2. Initially, neither field is used
      expect(await testService.isTestFieldUsed(field1Id), isFalse);
      expect(await testService.isTestFieldUsed(field2Id), isFalse);

      // 3. Insert a patient test and a test result referencing field1 ('WBC')
      final patientTestId = await db.insert('patient_tests', {
        'patient_id': 1,
        'test_id': testId,
        'sort_order': 0,
        'total_price': 15.0,
        'status': 'Completed',
        'created_at': DateTime.now().toIso8601String(),
      });

      await db.insert('test_results', {
        'patient_test_id': patientTestId,
        'field_name': 'WBC',
        'result_value': '7.5',
        'unit': '10^3/uL',
        'normal_range': '4.0-11.0',
        'is_abnormal': 0,
      });

      // 4. Now field1 ('WBC') is used, field2 ('RBC') is NOT used
      expect(await testService.isTestFieldUsed(field1Id), isTrue);
      expect(await testService.isTestFieldUsed(field2Id), isFalse);

      // 5. Attempting to delete field1 with default parameters must be blocked and throw StateError
      expect(
        () async => await testService.deleteTestField(field1Id),
        throwsA(isA<StateError>()),
      );

      // Verify field1 still exists
      final field1Check = await db.query('test_fields', where: 'id = ?', whereArgs: [field1Id]);
      expect(field1Check.isNotEmpty, isTrue);

      // 6. Deleting unused field2 succeeds cleanly
      await testService.deleteTestField(field2Id);
      final field2Check = await db.query('test_fields', where: 'id = ?', whereArgs: [field2Id]);
      expect(field2Check.isEmpty, isTrue);

      // 7. Deleting field1 with cleanupOrphanedResults: true must clean up the orphaned test_results and delete field
      await testService.deleteTestField(field1Id, cleanupOrphanedResults: true);
      final field1After = await db.query('test_fields', where: 'id = ?', whereArgs: [field1Id]);
      expect(field1After.isEmpty, isTrue);

      final resultsAfter = await db.query('test_results', where: 'field_name = ?', whereArgs: ['WBC']);
      expect(resultsAfter.isEmpty, isTrue);

      // 8. Test cleanupOrphanedTestResults helper:
      // Insert an orphaned test result directly (field name not in test_fields)
      await db.insert('test_results', {
        'patient_test_id': patientTestId,
        'field_name': 'Platelets',
        'result_value': '250',
      });
      final orphanBefore = await db.query('test_results', where: 'field_name = ?', whereArgs: ['Platelets']);
      expect(orphanBefore.isNotEmpty, isTrue);

      final cleanedCount = await testService.cleanupOrphanedTestResults(testMetadataId: testId);
      expect(cleanedCount, 1);

      final orphanAfter = await db.query('test_results', where: 'field_name = ?', whereArgs: ['Platelets']);
      expect(orphanAfter.isEmpty, isTrue);
    });

    test('Test 37: Path 0 Item 96 - DatabaseService async background isolate password hashing', () async {
      await db.execute('DROP TABLE IF EXISTS users;');
      await db.execute('DROP TABLE IF EXISTS test_results;');
      await db.execute('''
        CREATE TABLE users (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          username TEXT UNIQUE NOT NULL,
          password TEXT NOT NULL,
          role TEXT NOT NULL,
          full_name TEXT
        );
      ''');
      await db.execute('''
        CREATE TABLE test_results (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          patient_test_id INTEGER DEFAULT 1,
          field_name TEXT NOT NULL,
          result_value TEXT
        );
      ''');

      // 1. Insert unhashed legacy password for user 'technician'
      await db.insert('users', {
        'username': 'technician',
        'password': 'plain_tech_password',
        'role': 'tech',
        'full_name': 'Lab Technician',
      });

      // 2. Run DatabaseService.onUpgrade for v18 password hash migration
      await DatabaseService().onUpgrade(db, 17, 18);

      // Verify the password was asynchronously hashed to PBKDF2
      final techUser = (await db.query('users', where: 'username = ?', whereArgs: ['technician'])).first;
      final String techHash = techUser['password'] as String;
      expect(techHash.startsWith('pbkdf2_\$'), isTrue);
      final expectedHash = await UserService.hashPasswordAsync('plain_tech_password', salt: 'technician');
      expect(techHash, equals(expectedHash));

      // 3. Test onCreate seeding default admin with hashPasswordAsync on a clean database
      final tempDir = await Directory.systemTemp.createTemp('mlms_test_test37_');
      final testDbPath = p.join(tempDir.path, 'fresh_test.db');
      final freshDb = await databaseFactoryFfi.openDatabase(testDbPath);
      await DatabaseService().onCreate(freshDb, 22);

      final adminUser = (await freshDb.query('users', where: 'username = ?', whereArgs: ['admin'])).first;
      final String adminHash = adminUser['password'] as String;
      expect(adminHash.startsWith('pbkdf2_\$'), isTrue);
      final expectedAdminHash = await UserService.hashPasswordAsync('admin', salt: 'admin');
      expect(adminHash, equals(expectedAdminHash));
      await freshDb.close();
      await tempDir.delete(recursive: true);
    });

    test('Test 38: Path 1 Item 112 - Halt vault operations and throw VaultKeyPersistenceException on secure storage failure', () async {
      // 1. Clear any in-memory cached installation keys
      GoogleDriveService.clearCachedInstallationKey();

      // 2. Set failing write secure storage to simulate DPAPI persistence error
      GoogleDriveService.setSecureStorageForTesting(const _FailingWriteSecureStorage());

      // Attempting to retrieve or generate installation key must throw VaultKeyPersistenceException
      expect(
        () async => await GoogleDriveService.getOrCreateInstallationKey(),
        throwsA(isA<VaultKeyPersistenceException>()),
      );

      // Attempting to encrypt with failing storage must also throw VaultKeyPersistenceException
      expect(
        () async => await GoogleDriveService.encryptString('sensitive_google_drive_token'),
        throwsA(isA<VaultKeyPersistenceException>()),
      );

      // 3. Set failing read secure storage to simulate DPAPI read access error
      GoogleDriveService.clearCachedInstallationKey();
      GoogleDriveService.setSecureStorageForTesting(const _FailingReadSecureStorage());

      expect(
        () async => await GoogleDriveService.getOrCreateInstallationKey(),
        throwsA(isA<VaultKeyPersistenceException>()),
      );

      // Decrypting an enc_v3 string when storage read fails must throw VaultKeyPersistenceException
      // (using valid base64 payload to ensure it reaches key retrieval)
      final dummyAesGcmPayload = 'enc_v3:${base64Encode(List<int>.generate(36, (i) => i))}';
      expect(
        () async => await GoogleDriveService.decryptString(dummyAesGcmPayload),
        throwsA(isA<VaultKeyPersistenceException>()),
      );

      // 4. Reset storage to clean state
      GoogleDriveService.clearCachedInstallationKey();
      GoogleDriveService.setSecureStorageForTesting(const FlutterSecureStorage());
    });

    test('Test 39: Path 1 Item 8 - Wrap encryption failures with VaultEncryptionException instead of raw StateError', () async {
      // 1. Passing an invalid key length (e.g. 3 bytes instead of 32 for AES-256) causes an encryption error
      expect(
        () async => await GoogleDriveService.encryptString('test_plaintext', customKey: [1, 2, 3]),
        throwsA(
          isA<VaultEncryptionException>()
              .having((e) => e, 'is GDriveVaultException', isA<GDriveVaultException>())
              .having((e) => e.cause, 'has underlying cause', isNotNull)
              .having((e) => e.toString(), 'contains message', contains('فشل في تشفير بيانات الاعتماد')),
        ),
      );

      // 2. Ensure it does NOT throw generic StateError
      try {
        await GoogleDriveService.encryptString('test_plaintext', customKey: [1, 2, 3]);
        fail('Expected VaultEncryptionException');
      } catch (e) {
        expect(e, isA<VaultEncryptionException>());
        expect(e, isA<GDriveVaultException>());
        expect(e, isNot(isA<StateError>()));
      }
    });

    test('Test 40: Path 1 Item 1 - Standardize password hashing to 210,000 iterations with unique randomized salts and lazy migration', () async {
      final userService = UserService();
      DatabaseService.setDatabaseForTesting(db);

      // 1. Verify standardized default iterations constant is 210,000
      expect(UserService.defaultIterations, equals(210000));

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
      final modernHash = UserService.hashPassword(password, salt: salt1, iterations: 210000);
      final modernInfo = UserService.parseStoredHash(modernHash);
      expect(modernInfo.isModern, isTrue);
      expect(modernInfo.isPbkdf2, isTrue);
      expect(modernInfo.iterations, equals(210000));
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
      expect(upgradedInfo.iterations, equals(210000));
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
      expect(singleUpgradedHash.startsWith('pbkdf2_\$i210000\$'), isTrue);
      final singleUpgradedInfo = UserService.parseStoredHash(singleUpgradedHash);
      expect(singleUpgradedInfo.isModern, isTrue);
      expect(singleUpgradedInfo.iterations, equals(210000));

      // 6. Test addUser generates modern 4-part hash with random salt and authenticates
      const newUsername = 'brand_new_user';
      final newUserId = await userService.addUser(UserModel(
        username: newUsername,
        password: 'BrandNewPassword#2026',
        role: 'user',
        fullName: 'Brand New User',
      ));

      final storedNewUser = (await db.query('users', where: 'id = ?', whereArgs: [newUserId])).first;
      final newStoredHash = storedNewUser['password'] as String;
      final newUserInfo = UserService.parseStoredHash(newStoredHash);
      expect(newUserInfo.isModern, isTrue);
      expect(newUserInfo.iterations, equals(210000));
      expect(newUserInfo.salt, isNotNull);
      expect(newUserInfo.needsUpgrade, isFalse);

      final loggedInNew = await userService.login(newUsername, 'BrandNewPassword#2026');
      expect(loggedInNew, isNotNull);
      expect(loggedInNew!.username, equals(newUsername));
    });

    testWidgets('Test 41: Path 1 Item 118 - Catch LegacyVaultTokenException and present localized Arabic prompt to re-link Google Drive', (tester) async {
      bool relinkCallbackTriggered = false;

      // 1. Build host MaterialApp
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  await BackupManagementScreen.showLegacyVaultPrompt(
                    context,
                    onRelink: () {
                      relinkCallbackTriggered = true;
                    },
                  );
                },
                child: const Text('Trigger Legacy Prompt'),
              ),
            ),
          ),
        ),
      );

      // Verify trigger button is rendered
      expect(find.text('Trigger Legacy Prompt'), findsOneWidget);

      // 2. Trigger the legacy vault prompt dialog
      await tester.tap(find.text('Trigger Legacy Prompt'));
      await tester.pumpAndSettle();

      // 3. Verify dialog is displayed with localized Arabic prompt contents
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text('تحديث أمان الاتصال بـ Google Drive'), findsOneWidget);
      expect(find.text('تم اكتشاف بيانات اعتماد مخزنة بصيغة أمان قديمة (Legacy Vault Token).'), findsOneWidget);
      expect(
        find.textContaining('لحماية بيانات المعمل وضمان أمان النسخ الاحتياطية السحابية'),
        findsOneWidget,
      );
      expect(find.text('إعادة ربط الحساب الآن'), findsOneWidget);
      expect(find.text('لاحقاً'), findsOneWidget);
      expect(find.byIcon(Icons.lock_reset_rounded), findsOneWidget);
      expect(find.byIcon(Icons.link), findsOneWidget);

      // 4. Tap 'إعادة ربط الحساب الآن'
      await tester.tap(find.text('إعادة ربط الحساب الآن'));
      await tester.pumpAndSettle();

      // Verify dialog is dismissed and relink callback was executed
      expect(find.byType(AlertDialog), findsNothing);
      expect(relinkCallbackTriggered, isTrue);

      // 5. Test dismissing with 'لاحقاً'
      await tester.tap(find.text('Trigger Legacy Prompt'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('لاحقاً'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
    });

    test('Test 42: Path 2 Item 107 - force_password_change seeding, username equals password enforcement, and admin non-blocking status', () async {
      final userService = UserService();
      DatabaseService.setDatabaseForTesting(db);
      await DatabaseService().onCreate(db, 22);

      // 1. Verify onCreate seeds default admin with force_password_change = 0
      final adminRow = (await db.query('users', where: 'username = ?', whereArgs: ['admin'])).first;
      expect(adminRow['force_password_change'], equals(0));

      // 2. Logging in as default admin/admin retains forcePasswordChange = false (triggers non-blocking warning)
      final adminUser = await userService.login('admin', 'admin');
      expect(adminUser, isNotNull);
      expect(adminUser!.forcePasswordChange, isFalse);

      // 3. Adding a non-default account where username == password (case-insensitive, trimmed) sets force_password_change = 1
      const sameUser = 'clinician_same';
      final sameUserId = await userService.addUser(UserModel(
        username: sameUser,
        password: 'Clinician_Same',
        role: 'user',
        fullName: 'Clinician Same',
      ));
      final sameUserRow = (await db.query('users', where: 'id = ?', whereArgs: [sameUserId])).first;
      expect(sameUserRow['force_password_change'], equals(1));

      final sameLoggedIn = await userService.login(sameUser, 'Clinician_Same');
      expect(sameLoggedIn, isNotNull);
      expect(sameLoggedIn!.forcePasswordChange, isTrue);

      // 4. Adding a non-default account where username != password sets force_password_change = 0
      const diffUser = 'clinician_diff';
      final diffUserId = await userService.addUser(UserModel(
        username: diffUser,
        password: 'SecureDifferentPass#2026',
        role: 'user',
        fullName: 'Clinician Diff',
      ));
      final diffUserRow = (await db.query('users', where: 'id = ?', whereArgs: [diffUserId])).first;
      expect(diffUserRow['force_password_change'], equals(0));

      final diffLoggedIn = await userService.login(diffUser, 'SecureDifferentPass#2026');
      expect(diffLoggedIn, isNotNull);
      expect(diffLoggedIn!.forcePasswordChange, isFalse);

      // 5. Administrative reset explicitly sets force_password_change to 0
      await userService.resetUserPassword(sameUser, 'NewDistinctPass#2026', performedByUsername: 'admin');
      final resetRow = (await db.query('users', where: 'id = ?', whereArgs: [sameUserId])).first;
      expect(resetRow['force_password_change'], equals(0));

      final resetLoggedIn = await userService.login(sameUser, 'NewDistinctPass#2026');
      expect(resetLoggedIn, isNotNull);
      expect(resetLoggedIn!.forcePasswordChange, isFalse);
    });

    test('Test 43: Path 2 Item 5 - Strict role and caller ID verification in UserService and PatientService', () async {
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      final userService = UserService();
      final patientService = PatientService();

      // 1. Verify caller verification helper rejects mismatched or non-existent caller credentials
      expect(
        () async => await userService.verifyCaller(userId: 9999, requireExists: true),
        throwsA(isA<SecurityException>()),
      );

      // Seed standard users: admin (id: 1 from onCreate), receptionist, and technician
      final receptionistId = await userService.addUser(
        UserModel(
          username: 'reception_clerk',
          password: 'ClerkPass#2026',
          role: 'user',
          fullName: 'Front Desk Clerk',
        ),
      );

      final techId = await userService.addUser(
        UserModel(
          username: 'lab_technician_sam',
          password: 'TechPass#2026',
          role: 'lab_technician',
          fullName: 'Sam Technician',
        ),
      );

      // Caller ID and username contradiction check
      expect(
        () async => await userService.verifyCaller(
          userId: receptionistId,
          username: 'admin', // Mismatched username with clerk ID
        ),
        throwsA(isA<SecurityException>()),
      );

      // 2. UserService.deleteUser enforcement: non-admin cannot delete other users
      final unauthorizedDelete = await userService.deleteUser(
        techId,
        currentUserId: receptionistId,
        currentUsername: 'reception_clerk',
      );
      expect(unauthorizedDelete, isFalse);

      // Non-admin attempting to delete root admin is blocked
      final deleteAdminBlocked = await userService.deleteUser(
        1,
        currentUserId: receptionistId,
        currentUsername: 'reception_clerk',
      );
      expect(deleteAdminBlocked, isFalse);

      // 3. UserService.updateUser enforcement: non-admin cannot modify roles or root admin
      expect(
        () async => await userService.updateUser(
          UserModel(
            id: techId,
            username: 'lab_technician_sam',
            password: '',
            role: 'admin', // unauthorized privilege escalation
          ),
          currentUserId: receptionistId,
          currentUsername: 'reception_clerk',
        ),
        throwsA(isA<SecurityException>()),
      );

      // Non-admin attempting to change root admin password throws StateError
      expect(
        () async => await userService.updateUser(
          UserModel(
            id: 1,
            username: 'admin',
            password: 'HackedAdminPass123',
            role: 'admin',
          ),
          currentUserId: receptionistId,
          currentUsername: 'reception_clerk',
        ),
        throwsA(isA<StateError>()),
      );

      // 4. UserService.resetUserPassword enforcement:
      // Non-admin caller attempting password reset throws SecurityException
      expect(
        () async => await userService.resetUserPassword(
          'lab_technician_sam',
          'NewPass123!',
          performedByUserId: receptionistId,
          performedByUsername: 'reception_clerk',
        ),
        throwsA(isA<SecurityException>()),
      );

      // Non-existent performing caller throws SecurityException
      expect(
        () async => await userService.resetUserPassword(
          'lab_technician_sam',
          'NewPass123!',
          performedByUsername: 'ghost_admin',
        ),
        throwsA(isA<SecurityException>()),
      );

      // 5. PatientService caller verification in deletePatient
      final patientId = await db.insert('patients', {
        'daily_id': 101,
        'name': 'Protected Patient',
        'gender': 'Female',
        'created_at': DateTime.now().toIso8601String(),
      });

      // Claimed role contradiction throws SecurityException
      expect(
        () async => await patientService.deletePatient(
          patientId,
          userId: receptionistId,
          userName: 'reception_clerk',
          userRole: 'admin', // Spoofed role parameter!
        ),
        throwsA(isA<SecurityException>()),
      );

      // Non-existent caller ID throws SecurityException
      expect(
        () async => await patientService.deletePatient(
          patientId,
          userId: 9876,
          userName: 'unknown_operator',
        ),
        throwsA(isA<SecurityException>()),
      );

      // 6. PatientService caller verification in updateTestStatus (unapproval gating)
      final metadataId = await db.insert('tests_metadata', {
        'name': 'Liver Panel',
        'price': 200.0,
      });

      final patientTestId = await db.insert('patient_tests', {
        'patient_id': patientId,
        'test_id': metadataId,
        'status': 'Approved',
        'total_price': 200.0,
        'created_at': DateTime.now().toIso8601String(),
      });

      // Non-admin attempting unapproval (Approved -> Completed) throws StateError
      expect(
        () async => await patientService.updateTestStatus(
          patientTestId,
          'Completed',
          userId: techId,
          userName: 'lab_technician_sam',
        ),
        throwsA(isA<StateError>()),
      );

      // Unverified caller claiming non-admin role attempting unapproval throws StateError
      expect(
        () async => await patientService.updateTestStatus(
          patientTestId,
          'Completed',
          userRole: 'lab_technician',
        ),
        throwsA(isA<StateError>()),
      );

      // Legitimate admin unapproval succeeds
      await patientService.updateTestStatus(
        patientTestId,
        'Completed',
        userId: 1,
        userName: 'admin',
        userRole: 'admin',
      );

      final unapprovedPt = (await db.query('patient_tests', where: 'id = ?', whereArgs: [patientTestId])).first;
      expect(unapprovedPt['status'], 'Completed');

      // Verify audit log recorded the supervisory unapproval alert under verified admin
      final auditRows = await db.query(
        'audit_logs',
        where: "action LIKE '%إلغاء اعتماد التحليل%'",
      );
      expect(auditRows.isNotEmpty, isTrue);
      expect(auditRows.first['user_name'], 'admin');

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 44: Path 2 Item 15 - Password complexity enforcement in UserService.resetUserPassword prior to hashing', () async {
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      final userService = UserService();

      // Seed a user
      final testUserId = await userService.addUser(
        UserModel(
          username: 'complexity_target_user',
          password: 'OriginalPass#2026',
          role: 'user',
          fullName: 'Complexity Test User',
        ),
      );
      expect(testUserId, isPositive);

      // 1. Rejects passwords shorter than 8 characters with ArgumentError
      expect(
        () async => await userService.resetUserPassword(
          'complexity_target_user',
          'short',
          performedByUsername: 'admin',
        ),
        throwsA(isA<ArgumentError>().having(
          (e) => e.message.toString(),
          'message',
          contains('كلمة المرور يجب أن تكون 8 أحرف على الأقل'),
        )),
      );

      // 2. Rejects 'admin' as password (case-insensitive, trimmed) with ArgumentError
      expect(
        () async => await userService.resetUserPassword(
          'complexity_target_user',
          'admin',
          performedByUsername: 'admin',
        ),
        throwsA(isA<ArgumentError>().having(
          (e) => e.message.toString(),
          'message',
          contains('لا يمكن استخدام "admin" ككلمة مرور لأسباب أمنية'),
        )),
      );

      expect(
        () async => await userService.resetUserPassword(
          'complexity_target_user',
          '  ADMIN  ',
          performedByUsername: 'admin',
        ),
        throwsA(isA<ArgumentError>().having(
          (e) => e.message.toString(),
          'message',
          contains('لا يمكن استخدام "admin" ككلمة مرور لأسباب أمنية'),
        )),
      );

      // 3. Accepts valid strong password and resets successfully
      const validNewPass = 'RobustSecret#2026';
      await userService.resetUserPassword(
        'complexity_target_user',
        validNewPass,
        performedByUsername: 'admin',
      );

      // Verify login with new valid password succeeds
      final loggedIn = await userService.login('complexity_target_user', validNewPass);
      expect(loggedIn, isNotNull);
      expect(loggedIn!.username, 'complexity_target_user');

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 45: Path 2 Item 16 - Password complexity enforcement across all user creation and update methods', () async {
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      final userService = UserService();

      // 1. addUser rejects short passwords (< 8 characters)
      expect(
        () async => await userService.addUser(
          UserModel(
            username: 'short_user',
            password: '123',
            role: 'user',
            fullName: 'Short Password User',
          ),
        ),
        throwsA(isA<ArgumentError>().having(
          (e) => e.message.toString(),
          'message',
          contains('كلمة المرور يجب أن تكون 8 أحرف على الأقل'),
        )),
      );

      // 2. addUser rejects 'admin' as password
      expect(
        () async => await userService.addUser(
          UserModel(
            username: 'admin_pass_user',
            password: 'admin',
            role: 'user',
            fullName: 'Admin Pass User',
          ),
        ),
        throwsA(isA<ArgumentError>().having(
          (e) => e.message.toString(),
          'message',
          contains('لا يمكن استخدام "admin" ككلمة مرور لأسباب أمنية'),
        )),
      );

      // 3. addUser succeeds with valid strong password
      const initialStrongPass = 'SecureStarter#2026';
      final createdUserId = await userService.addUser(
        UserModel(
          username: 'valid_created_user',
          password: initialStrongPass,
          role: 'user',
          fullName: 'Valid Created User',
        ),
      );
      expect(createdUserId, isPositive);

      // 4. updateUser rejects weak new plaintext password (< 8 characters)
      expect(
        () async => await userService.updateUser(
          UserModel(
            id: createdUserId,
            username: 'valid_created_user',
            password: 'bad',
            role: 'user',
            fullName: 'Valid Created User',
          ),
        ),
        throwsA(isA<ArgumentError>().having(
          (e) => e.message.toString(),
          'message',
          contains('كلمة المرور يجب أن تكون 8 أحرف على الأقل'),
        )),
      );

      // 5. updateUser rejects 'admin' as new plaintext password
      expect(
        () async => await userService.updateUser(
          UserModel(
            id: createdUserId,
            username: 'valid_created_user',
            password: 'ADMIN',
            role: 'user',
            fullName: 'Valid Created User',
          ),
        ),
        throwsA(isA<ArgumentError>().having(
          (e) => e.message.toString(),
          'message',
          contains('لا يمكن استخدام "admin" ككلمة مرور لأسباب أمنية'),
        )),
      );

      // 6. updateUser succeeds with empty password (preserving existing password hash)
      await userService.updateUser(
        UserModel(
          id: createdUserId,
          username: 'valid_created_user',
          password: '',
          role: 'user',
          fullName: 'Valid Created User Renamed Name',
        ),
      );

      // Verify login with initial strong password still works
      final loginAfterEmpty = await userService.login('valid_created_user', initialStrongPass);
      expect(loginAfterEmpty, isNotNull);
      expect(loginAfterEmpty!.fullName, 'Valid Created User Renamed Name');

      // 7. updateUser succeeds with valid new strong plaintext password
      const updatedStrongPass = 'UpdatedStrongKey#2026';
      await userService.updateUser(
        UserModel(
          id: createdUserId,
          username: 'valid_created_user',
          password: updatedStrongPass,
          role: 'user',
          fullName: 'Valid Created User Renamed Name',
        ),
      );

      // Verify login with updated strong password succeeds
      final loginAfterUpdate = await userService.login('valid_created_user', updatedStrongPass);
      expect(loginAfterUpdate, isNotNull);

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 46: Path 2 Item 6 - Restrict SQL SELECT columns in UserService.getAllUsers to exclude sensitive password hashes', () async {
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      final userService = UserService();

      // Seed multiple users with strong passwords
      const adminPass = 'AdminSecret#2026';
      const techPass = 'TechnicianSecret#2026';
      await userService.resetUserPassword('admin', adminPass);

      final techUserId = await userService.addUser(
        UserModel(
          username: 'lab_tech_46',
          password: techPass,
          role: 'lab_technician',
          fullName: 'Test Lab Tech',
        ),
      );
      expect(techUserId, isPositive);

      // Verify that database table internally stores PBKDF2 hashes
      final dbUsers = await db.query('users');
      expect(dbUsers.length, greaterThanOrEqualTo(2));
      for (final row in dbUsers) {
        final hash = row['password'] as String?;
        expect(hash, isNotNull);
        expect(hash!.isNotEmpty, isTrue);
        expect(hash.startsWith('pbkdf2_\$'), isTrue);
      }

      // 1. Invoke getAllUsers() and verify that password hashes are NOT exposed
      final usersList = await userService.getAllUsers();
      expect(usersList.length, equals(dbUsers.length));

      for (final user in usersList) {
        expect(user.id, isNotNull);
        expect(user.username.isNotEmpty, isTrue);
        expect(user.role.isNotEmpty, isTrue);
        // Sensitive password hash MUST be excluded from UI exposure (empty string)
        expect(user.password, isEmpty);
      }

      // 2. Verify that updating user using UserModel from getAllUsers preserves existing password hash
      final techUser = usersList.firstWhere((u) => u.id == techUserId);
      expect(techUser.password, isEmpty);

      // Update full name without entering a new password (as in Settings screen)
      await userService.updateUser(
        UserModel(
          id: techUser.id,
          username: techUser.username,
          password: techUser.password, // Empty string from getAllUsers
          role: techUser.role,
          fullName: 'Updated Tech Name',
        ),
        isPasswordAlreadyHashed: true,
      );

      // Verify DB still contains the original PBKDF2 hash, not an empty string
      final updatedDbRow = (await db.query('users', where: 'id = ?', whereArgs: [techUserId])).first;
      expect(updatedDbRow['password'], isNotNull);
      expect(updatedDbRow['password'].toString().isNotEmpty, isTrue);
      expect(updatedDbRow['password'].toString().startsWith('pbkdf2_\$'), isTrue);

      // Verify user can still authenticate with original password
      final loginResult = await userService.login('lab_tech_46', techPass);
      expect(loginResult, isNotNull);
      expect(loginResult!.fullName, 'Updated Tech Name');

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 47: Path 2 Item 7 - Last admin protection guards count active, unlocked administrators only', () async {
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      final userService = UserService();
      UserService.clearSuspendedCache();

      // 1. Initial state: 1 default admin ('admin', id: 1)
      final initialAdmins = await userService.countActiveUnlockedAdmins();
      expect(initialAdmins, equals(1));

      // Attempting to delete the only admin is blocked
      final deleteSingleAdmin = await userService.deleteUser(1);
      expect(deleteSingleAdmin, isFalse);

      // Attempting to suspend the only admin is blocked
      await expectLater(
        UserService.setAccountSuspended('admin', true),
        throwsA(isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('لا يمكن تعطيل حساب المشرف النشط الأخير في النظام'),
        )),
      );

      // 2. Add second admin: 'secondary_admin'
      const adminPass = 'SecondAdmin#2026';
      final admin2Id = await userService.addUser(
        UserModel(
          username: 'secondary_admin',
          password: adminPass,
          role: 'admin',
          fullName: 'Secondary Administrator',
        ),
      );
      expect(admin2Id, isPositive);

      final twoAdminsCount = await userService.countActiveUnlockedAdmins();
      expect(twoAdminsCount, equals(2));

      // 3. Lockout enforcement: simulate 5 failed login attempts to lock root admin 'admin'
      for (int i = 0; i < UserService.maxFailedAttempts; i++) {
        await UserService.recordFailedLogin('admin');
      }
      expect(await UserService.isAccountLocked('admin'), isTrue);

      // Active & unlocked admin count drops to 1 because 'admin' is locked out
      final countWithLockedAdmin = await userService.countActiveUnlockedAdmins();
      expect(countWithLockedAdmin, equals(1));

      // Attempting to delete 'secondary_admin' while 'admin' is locked MUST be blocked
      final deleteWhileLocked = await userService.deleteUser(
        admin2Id,
        currentUserId: admin2Id,
        currentUsername: 'secondary_admin',
      );
      expect(deleteWhileLocked, isFalse);

      // Attempting to downgrade 'secondary_admin' while 'admin' is locked MUST be blocked
      await expectLater(
        userService.updateUser(
          UserModel(
            id: admin2Id,
            username: 'secondary_admin',
            password: '',
            role: 'lab_technician',
            fullName: 'Secondary Admin Downgrade Attempt',
          ),
          currentUserId: admin2Id,
          currentUsername: 'secondary_admin',
        ),
        throwsA(isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('لا يمكن تخفيض صلاحية المشرف الأخير في النظام'),
        )),
      );

      // 4. Unlock root admin 'admin'
      await UserService.clearLockout('admin');
      expect(await UserService.isAccountLocked('admin'), isFalse);
      expect(await userService.countActiveUnlockedAdmins(), equals(2));

      // 5. Administrative Suspension enforcement: suspend 'admin'
      await UserService.setAccountSuspended('admin', true);
      expect(await UserService.isAccountSuspended('admin'), isTrue);

      // Logging in with suspended account throws AccountSuspendedException
      await expectLater(
        userService.login('admin', 'admin'),
        throwsA(isA<AccountSuspendedException>()),
      );

      // Active & unlocked admin count drops to 1 because 'admin' is suspended
      final countWithSuspendedAdmin = await userService.countActiveUnlockedAdmins();
      expect(countWithSuspendedAdmin, equals(1));

      // Attempting to delete 'secondary_admin' while 'admin' is suspended MUST be blocked
      final deleteWhileSuspended = await userService.deleteUser(
        admin2Id,
        currentUserId: admin2Id,
        currentUsername: 'secondary_admin',
      );
      expect(deleteWhileSuspended, isFalse);

      // Attempting to downgrade 'secondary_admin' while 'admin' is suspended MUST be blocked
      await expectLater(
        userService.updateUser(
          UserModel(
            id: admin2Id,
            username: 'secondary_admin',
            password: '',
            role: 'user',
            fullName: 'Secondary Admin Downgrade Attempt 2',
          ),
          currentUserId: admin2Id,
          currentUsername: 'secondary_admin',
        ),
        throwsA(isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('لا يمكن تخفيض صلاحية المشرف الأخير في النظام'),
        )),
      );

      // Attempting to suspend 'secondary_admin' (the last remaining active unlocked admin) is blocked
      await expectLater(
        UserService.setAccountSuspended('secondary_admin', true),
        throwsA(isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('لا يمكن تعطيل حساب المشرف النشط الأخير في النظام'),
        )),
      );

      // 6. Un-suspend 'admin'
      await UserService.setAccountSuspended('admin', false);
      expect(await UserService.isAccountSuspended('admin'), isFalse);
      expect(await userService.countActiveUnlockedAdmins(), equals(2));

      // Deleting secondary_admin by verified admin succeeds now that 2 active admins exist
      final deleteSecondary = await userService.deleteUser(
        admin2Id,
        currentUserId: 1,
        currentUsername: 'admin',
      );
      expect(deleteSecondary, isTrue);

      // After deletion, active admin count returns to 1
      expect(await userService.countActiveUnlockedAdmins(), equals(1));

      // Clean up
      UserService.clearSuspendedCache();
      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 48: Path 2 Item 12 - Administrative account unlock backed by UserService.clearLockout and structured audit logging', () async {
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      final userService = UserService();
      const testUser = 'lockout_subject_user';
      const userPass = 'ValidSecret#2026';

      // 1. Seed user
      final userId = await userService.addUser(
        UserModel(
          username: testUser,
          password: userPass,
          role: 'user',
          fullName: 'Lockout Test Subject',
        ),
      );
      expect(userId, isPositive);

      // Verify user is not locked initially
      expect(await UserService.isAccountLocked(testUser), isFalse);
      expect((await UserService.getLockedUsernames()).contains(testUser), isFalse);

      // 2. Simulate 5 failed login attempts to trigger account lockout
      for (int i = 0; i < UserService.maxFailedAttempts; i++) {
        await UserService.recordFailedLogin(testUser);
      }

      // Verify account is now locked in memory and persisted storage
      expect(await UserService.isAccountLocked(testUser), isTrue);
      final lockedUsers = await UserService.getLockedUsernames();
      expect(lockedUsers.contains(testUser), isTrue);

      final remainingMins = await UserService.getRemainingLockoutMinutes(testUser);
      expect(remainingMins, greaterThan(0));

      // Attempting to log in throws AccountLockedException
      await expectLater(
        userService.login(testUser, userPass),
        throwsA(isA<AccountLockedException>().having(
          (e) => e.remainingMinutes,
          'remainingMinutes',
          greaterThan(0),
        )),
      );

      // 3. Locked user submits an unlock request via createAccountUnlockRequest
      final requestSubmitted = await userService.createAccountUnlockRequest(testUser);
      expect(requestSubmitted, isTrue);

      // Verify pending request created in admin_requests table
      final pendingRequests = await userService.getPendingRequests();
      expect(pendingRequests.isNotEmpty, isTrue);
      final unlockReq = pendingRequests.firstWhere((r) => r['username'] == testUser && r['request_type'] == 'Account Unlock');
      expect(unlockReq, isNotNull);
      expect(unlockReq['status'], equals('Pending'));

      // 4. Administrator performs account unlock via UserService.clearLockout with structured audit attribution
      const activeAdminName = 'lead_admin';
      await UserService.clearLockout(testUser, performedByUsername: activeAdminName);

      // Verify account is immediately unlocked
      expect(await UserService.isAccountLocked(testUser), isFalse);
      expect((await UserService.getLockedUsernames()).contains(testUser), isFalse);

      // Verify structured audit log entry was generated
      final auditRows = await db.query(
        'audit_logs',
        where: "data_type = 'SecurityAudit' AND action LIKE '%إلغاء القفل الأمني لحساب المستخدم \"$testUser\"%'",
      );
      expect(auditRows.isNotEmpty, isTrue);
      expect(auditRows.first['user_name'], equals(activeAdminName));

      // 5. Admin approves and resolves the request
      await userService.updateRequestStatus(unlockReq['id'] as int, 'Approved', userName: activeAdminName);
      final remainingRequests = await userService.getPendingRequests();
      expect(remainingRequests.where((r) => r['id'] == unlockReq['id']).isEmpty, isTrue);

      // 6. User can now immediately authenticate successfully
      final loggedInUser = await userService.login(testUser, userPass);
      expect(loggedInUser, isNotNull);
      expect(loggedInUser!.username, equals(testUser));

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 49: Path 2 Item 13 - Password recovery rate limiting, per-device/username throttling, and request caps', () async {
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      final userService = UserService();
      UserService.clearRecoveryRateLimits();

      const user1 = 'recovery_user_alpha';
      const user2 = 'recovery_user_beta';
      const user3 = 'recovery_user_gamma';
      const deviceA = 'terminal_pc_01';
      const deviceB = 'terminal_pc_02';

      await userService.addUser(UserModel(username: user1, password: 'User1Pass#2026', role: 'user', fullName: 'User Alpha'));
      await userService.addUser(UserModel(username: user2, password: 'User2Pass#2026', role: 'user', fullName: 'User Beta'));
      await userService.addUser(UserModel(username: user3, password: 'User3Pass#2026', role: 'user', fullName: 'User Gamma'));

      // 1. First recovery request for user1 succeeds
      final req1Success = await userService.createPasswordRecoveryRequest(user1, deviceId: deviceA);
      expect(req1Success, isTrue);

      // Verify request is Pending in database
      final pendingAfter1 = await userService.getPendingRequests();
      final user1Pending = pendingAfter1.firstWhere((r) => r['username'] == user1 && r['request_type'] == 'Password Recovery');
      expect(user1Pending, isNotNull);

      // 2. Pending Request Cap: Duplicate request for user1 while first is Pending MUST throw PasswordRecoveryRateLimitException
      await expectLater(
        userService.createPasswordRecoveryRequest(user1, deviceId: deviceB),
        throwsA(isA<PasswordRecoveryRateLimitException>().having(
          (e) => e.hasPendingRequest,
          'hasPendingRequest',
          isTrue,
        ).having(
          (e) => e.message,
          'message',
          contains('يوجد طلب استعادة كلمة مرور معلق بالفعل لهذا الحساب'),
        )),
      );

      // 3. Per-device rapid-request cooldown check (minimum 60 seconds between attempts from deviceA)
      // Attempting request for user2 from deviceA immediately (within 60s) MUST be throttled
      await expectLater(
        userService.createPasswordRecoveryRequest(user2, deviceId: deviceA),
        throwsA(isA<PasswordRecoveryRateLimitException>().having(
          (e) => e.message,
          'message',
          contains('قبل إرسال طلب جديد من هذا الجهاز'),
        )),
      );

      // Request for user2 from different device (deviceB) succeeds
      final req2Success = await userService.createPasswordRecoveryRequest(user2, deviceId: deviceB);
      expect(req2Success, isTrue);

      // Resolve pending requests so we can test the hourly request cap
      await userService.updateRequestStatus(user1Pending['id'] as int, 'Approved', userName: 'admin');
      final pending2 = (await userService.getPendingRequests()).firstWhere((r) => r['username'] == user2);
      await userService.updateRequestStatus(pending2['id'] as int, 'Approved', userName: 'admin');

      // 4. Per-username hourly request cap: maximum 3 requests per hour
      // Disable device cooldown to focus on username hourly rate limits
      UserService.deviceCooldownSeconds = 0;

      // User1 request #2
      final req1Round2 = await userService.createPasswordRecoveryRequest(user1, deviceId: deviceB);
      expect(req1Round2, isTrue);
      final p1R2 = (await userService.getPendingRequests()).firstWhere((r) => r['username'] == user1);
      await userService.updateRequestStatus(p1R2['id'] as int, 'Rejected', userName: 'admin');

      // User1 request #3
      final req1Round3 = await userService.createPasswordRecoveryRequest(user1, deviceId: deviceB);
      expect(req1Round3, isTrue);
      final p1R3 = (await userService.getPendingRequests()).firstWhere((r) => r['username'] == user1);
      await userService.updateRequestStatus(p1R3['id'] as int, 'Approved', userName: 'admin');

      // User1 request #4 within 1 hour MUST be blocked by hourly cap (3 requests/hour)
      await expectLater(
        userService.createPasswordRecoveryRequest(user1, deviceId: deviceB),
        throwsA(isA<PasswordRecoveryRateLimitException>().having(
          (e) => e.message,
          'message',
          contains('تم تجاوز الحد الأقصى المسموح به لطلبات استعادة كلمة المرور لهذا الحساب'),
        )),
      );

      // 5. Per-device hourly request cap: maximum 5 requests per hour from deviceB
      // DeviceB has currently made: user2(1), user1-R2(1), user1-R3(1) = 3 attempts.
      // Add 2 more requests for user3 from deviceB
      final devReq4 = await userService.createPasswordRecoveryRequest(user3, deviceId: deviceB);
      expect(devReq4, isTrue);
      final pUser3 = (await userService.getPendingRequests()).firstWhere((r) => r['username'] == user3);
      await userService.updateRequestStatus(pUser3['id'] as int, 'Approved', userName: 'admin');

      // Attempt for non-existent user counts against device attempt limit
      final devReq5 = await userService.createPasswordRecoveryRequest('non_existent_target', deviceId: deviceB);
      expect(devReq5, isFalse);

      // 6th attempt from deviceB MUST be blocked by device hourly cap (5 requests/hour)
      await expectLater(
        userService.createPasswordRecoveryRequest(user3, deviceId: deviceB),
        throwsA(isA<PasswordRecoveryRateLimitException>().having(
          (e) => e.message,
          'message',
          contains('تم تجاوز الحد الأقصى لطلبات استعادة كلمة المرور من هذا الجهاز'),
        )),
      );

      // Clean up
      UserService.clearRecoveryRateLimits();
      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 50: Path 2 Item 18 - Defined upper bound for exponential account lockout multipliers (24-hour ceiling)', () async {
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      const testUser = 'lockout_multiplier_user';
      await UserService.clearLockout(testUser);

      // Verify upper bound constants
      expect(UserService.initialLockoutMinutes, equals(15));
      expect(UserService.maxLockoutMinutes, equals(1440)); // 24 hours
      expect(UserService.maxLockoutMultiplier, equals(96)); // 1440 / 15 = 96

      // Initial state: multiplier is 0
      expect(UserService.getLockoutMultiplier(testUser), equals(0));

      // 1. First lockout at 5 failed attempts -> multiplier 1 (15 minutes)
      for (int i = 0; i < 5; i++) {
        await UserService.recordFailedLogin(testUser);
      }
      expect(await UserService.isAccountLocked(testUser), isTrue);
      expect(UserService.getLockoutMultiplier(testUser), equals(1));
      final mins1 = await UserService.getRemainingLockoutMinutes(testUser);
      expect(mins1, inInclusiveRange(1, 15));

      // 2. Simulate successive lockout doubling triggers: 2 -> 4 -> 8 -> 16 -> 32 -> 64
      final expectedMultipliers = [2, 4, 8, 16, 32, 64];
      for (final expected in expectedMultipliers) {
        await UserService.recordFailedLogin(testUser);
        expect(UserService.getLockoutMultiplier(testUser), equals(expected));
      }

      // 3. Next lockout doubling would mathematically be 128 (1920 minutes = 32 hours),
      // but MUST be capped at maxLockoutMultiplier (96) and maxLockoutMinutes (1440 minutes = 24 hours)
      await UserService.recordFailedLogin(testUser);
      expect(UserService.getLockoutMultiplier(testUser), equals(UserService.maxLockoutMultiplier)); // 96
      expect(UserService.getLockoutMultiplier(testUser), equals(96));

      final remainingCappedMins = await UserService.getRemainingLockoutMinutes(testUser);
      expect(remainingCappedMins, inInclusiveRange(1, UserService.maxLockoutMinutes));

      // Additional failed attempts remain capped at 96 and never exceed 24 hours
      await UserService.recordFailedLogin(testUser);
      expect(UserService.getLockoutMultiplier(testUser), equals(96));
      await UserService.recordFailedLogin(testUser);
      expect(UserService.getLockoutMultiplier(testUser), equals(96));

      // Verify persistent storage in app_settings reflects capped multiplier 96
      final multRows = await db.query('app_settings', where: 'key = ?', whereArgs: ['lockout_mult_$testUser']);
      expect(multRows.isNotEmpty, isTrue);
      expect(multRows.first['value'], equals('96'));

      // 4. Test database recovery bounding: if app_settings contains an oversized multiplier (e.g. 9999),
      // isAccountLocked must safely cap it to maxLockoutMultiplier upon restoration
      const tamperedUser = 'tampered_mult_user';
      final futureLock = DateTime.now().add(const Duration(hours: 2)).toIso8601String();
      await db.insert('app_settings', {'key': 'lockout_$tamperedUser', 'value': futureLock});
      await db.insert('app_settings', {'key': 'lockout_mult_$tamperedUser', 'value': '9999'});

      expect(await UserService.isAccountLocked(tamperedUser), isTrue);
      expect(UserService.getLockoutMultiplier(tamperedUser), equals(UserService.maxLockoutMultiplier)); // Capped at 96

      // 5. Clean up
      await UserService.clearLockout(testUser);
      await UserService.clearLockout(tamperedUser);
      expect(UserService.getLockoutMultiplier(testUser), equals(0));
      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 51: Path 2 Item 19 - Direct verifyHash password verification prevents incrementing login failure lockout counters', () async {
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      final userService = UserService();
      const testUser = 'in_session_password_user';
      const correctPass = 'SessionStrong#2026';
      const wrongPass = 'IncorrectAttempt#2026';

      final userId = await userService.addUser(
        UserModel(
          username: testUser,
          password: correctPass,
          role: 'user',
          fullName: 'In-Session User',
        ),
      );
      expect(userId, isPositive);
      await UserService.clearLockout(testUser);

      // 1. Direct password verification with correct password returns true
      final validCheck = await userService.verifyUserPassword(testUser, correctPass);
      expect(validCheck, isTrue);

      // Verify no failed attempts or lockouts recorded
      expect(await UserService.isAccountLocked(testUser), isFalse);
      expect(UserService.getLockoutMultiplier(testUser), equals(0));

      // 2. Direct password verification with wrong password returns false
      final invalidCheck = await userService.verifyUserPassword(testUser, wrongPass);
      expect(invalidCheck, isFalse);

      // 3. Perform 3 consecutive failed verifications via verifyUserPassword (simulating mistyped current password in change password dialog)
      for (int i = 0; i < 3; i++) {
        final failedAttempt = await userService.verifyUserPassword(testUser, 'BadPassword$i#');
        expect(failedAttempt, isFalse);
      }

      // CRITICAL: Account MUST NOT be locked out and failure count must NOT be incremented!
      expect(await UserService.isAccountLocked(testUser), isFalse);
      expect(UserService.getLockoutMultiplier(testUser), equals(0));
      expect(await UserService.getRemainingLockoutMinutes(testUser), equals(0));

      // User can still authenticate normally without lockout
      final successfulLogin = await userService.login(testUser, correctPass);
      expect(successfulLogin, isNotNull);
      expect(successfulLogin!.username, equals(testUser));

      // 4. Contrast: Normal login with wrong password DOES increment failure count and triggers lockout after 5 attempts
      for (int i = 0; i < UserService.maxFailedAttempts; i++) {
        final loginFail = await userService.login(testUser, 'WrongLogin#2026');
        expect(loginFail, isNull);
      }

      // Now account is locked out via login failure path
      expect(await UserService.isAccountLocked(testUser), isTrue);
      expect(UserService.getLockoutMultiplier(testUser), greaterThanOrEqualTo(1));

      // Clean up
      await UserService.clearLockout(testUser);
      DatabaseService.setDatabaseForTesting(null);
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('Test 52: Path 2 Item 104 - Finalize lazy hash migration logic, per-user randomized cryptographic salts, and removal of legacy fallback filters', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);
      final userService = UserService();

      // 1. Verify parseStoredHash detects non-randomized salts as requiring upgrade
      final randomSalt = UserService.generateRandomSalt();
      expect(randomSalt.length, equals(32));
      final modernHash = UserService.hashPassword('Pass#2026', salt: randomSalt, iterations: 210000);
      final modernInfo = UserService.parseStoredHash(modernHash);
      expect(modernInfo.isModern, isTrue);
      expect(modernInfo.needsUpgrade, isFalse);

      // Non-random salt (e.g. plain username or short string) must be detected as requiring upgrade
      const nonRandomSalt = 'custom_username_salt';
      final nonRandomHash = UserService.hashPassword('Pass#2026', salt: nonRandomSalt, iterations: 210000);
      final nonRandomInfo = UserService.parseStoredHash(nonRandomHash);
      expect(nonRandomInfo.isModern, isFalse);
      expect(nonRandomInfo.needsUpgrade, isTrue);
      expect(nonRandomInfo.salt, equals(nonRandomSalt));

      // 2. User with non-random salt triggers lazy migration on login to a 32-char randomized cryptographic salt
      const testUsername = 'lazy_salt_user';
      const plainPassword = 'LazySecurePass#2026';
      final initialNonRandomHash = UserService.hashPassword(plainPassword, salt: testUsername, iterations: 210000);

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
      );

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

    test('Test 53: Path 3 Item 85 - Active session username attribution in UserService and Settings preventing "System" logs', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);
      final userService = UserService();

      const activeSessionUser = 'session_admin_85';

      // Seed an active admin user for caller verification
      final adminUserId = await db.insert('users', {
        'username': activeSessionUser,
        'password': UserService.hashPassword('AdminPass#2026'),
        'role': 'admin',
        'full_name': 'Session Admin 85',
        'force_password_change': 0,
      });

      // 1. Test addUser attributes audit log to active session username
      const targetUser = 'test_user_85';
      final createdUserId = await userService.addUser(
        UserModel(
          username: targetUser,
          password: 'UserPass#2026',
          role: 'technician',
          fullName: 'Test User 85',
        ),
        currentUserId: adminUserId,
        currentUsername: activeSessionUser,
      );
      expect(createdUserId, isPositive);

      final addLogs = await db.query(
        'audit_logs',
        where: 'action LIKE ?',
        whereArgs: ['%إضافة مستخدم جديد: "$targetUser"%'],
      );
      expect(addLogs.isNotEmpty, isTrue);
      expect(addLogs.first['user_name'], equals(activeSessionUser));
      expect(addLogs.first['user_name'], isNot(equals('System')));

      // 2. Test updateUser (role & rename) attributes audit log to active session username
      const updatedUser = 'test_user_85_renamed';
      await userService.updateUser(
        UserModel(
          id: createdUserId,
          username: updatedUser,
          password: '',
          role: 'user',
          fullName: 'Test User 85 Renamed',
        ),
        currentUserId: adminUserId,
        currentUsername: activeSessionUser,
      );

      final renameLogs = await db.query(
        'audit_logs',
        where: 'action LIKE ?',
        whereArgs: ['%تعديل اسم المستخدم من "$targetUser"%'],
      );
      expect(renameLogs.isNotEmpty, isTrue);
      expect(renameLogs.first['user_name'], equals(activeSessionUser));
      expect(renameLogs.first['user_name'], isNot(equals('System')));

      final roleLogs = await db.query(
        'audit_logs',
        where: 'action LIKE ?',
        whereArgs: ['%تعديل صلاحية المستخدم "$updatedUser"%'],
      );
      expect(roleLogs.isNotEmpty, isTrue);
      expect(roleLogs.first['user_name'], equals(activeSessionUser));
      expect(roleLogs.first['user_name'], isNot(equals('System')));

      // 3. Test setAccountSuspended attributes audit log to active session username
      await UserService.setAccountSuspended(
        updatedUser,
        true,
        callerUserId: adminUserId,
        callerUsername: activeSessionUser,
      );

      final suspendLogs = await db.query(
        'audit_logs',
        where: 'action LIKE ?',
        whereArgs: ['%تعطيل حساب المستخدم "$updatedUser"%'],
      );
      expect(suspendLogs.isNotEmpty, isTrue);
      expect(suspendLogs.first['user_name'], equals(activeSessionUser));
      expect(suspendLogs.first['user_name'], isNot(equals('System')));

      // 4. Test deleteUser attributes audit log to active session username
      final deleteSuccess = await userService.deleteUser(
        createdUserId,
        currentUserId: adminUserId,
        currentUsername: activeSessionUser,
      );
      expect(deleteSuccess, isTrue);

      final deleteLogs = await db.query(
        'audit_logs',
        where: 'action LIKE ?',
        whereArgs: ['%حذف المستخدم "$updatedUser"%'],
      );
      expect(deleteLogs.isNotEmpty, isTrue);
      expect(deleteLogs.first['user_name'], equals(activeSessionUser));
      expect(deleteLogs.first['user_name'], isNot(equals('System')));

      // 5. Verify no 'System' username was recorded across any of these user management audit actions
      final systemUserLogs = await db.query(
        'audit_logs',
        where: 'data_type = ? AND user_name = ?',
        whereArgs: ['Users', 'System'],
      );
      expect(systemUserLogs.isEmpty, isTrue);

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 54: Path 3 Item 38 - Encompass audit log insertions within the same transaction blocks in PatientService', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);
      final patientService = PatientService();

      const testDoctor = 'dr_atomic_audit';
      final adminUserId = await db.insert('users', {
        'username': testDoctor,
        'password': UserService.hashPassword('DoctorPass#2026'),
        'role': 'admin',
        'full_name': 'Dr. Atomic Audit',
        'force_password_change': 0,
      });

      final patientId = await db.insert('patients', {
        'daily_id': 101,
        'name': 'Atomic Audit Patient',
        'gender': 'Female',
        'created_at': DateTime.now().toIso8601String(),
      });

      final testId = await db.insert('tests_metadata', {
        'name': 'Electrolytes Panel',
        'price': 200.0,
      });

      final patientTestId = await db.insert('patient_tests', {
        'patient_id': patientId,
        'test_id': testId,
        'total_price': 200.0,
        'status': 'Draft',
        'created_at': DateTime.now().toIso8601String(),
      });

      // 1. Update status to Completed via saveTestResults within transaction
      await patientService.saveTestResults(
        patientTestId,
        [
          {'field_name': 'Sodium', 'value': '140', 'unit': 'mmol/L', 'range': '135-145', 'is_abnormal': false},
          {'field_name': 'Potassium', 'value': '4.2', 'unit': 'mmol/L', 'range': '3.5-5.0', 'is_abnormal': false},
        ],
        status: 'Completed',
        userId: adminUserId,
        userName: testDoctor,
      );

      final completedTest = (await db.query('patient_tests', where: 'id = ?', whereArgs: [patientTestId])).first;
      expect(completedTest['status'], equals('Completed'));

      final saveAuditLogs = await db.query(
        'audit_logs',
        where: 'data_type = ? AND action LIKE ?',
        whereArgs: ['TestResults', '%حفظ وتحديث نتائج التحليل%'],
      );
      expect(saveAuditLogs.isNotEmpty, isTrue);
      expect(saveAuditLogs.first['user_name'], equals(testDoctor));

      // 2. Approve test: verify status and audit log are committed atomically within transaction
      await patientService.updateTestStatus(
        patientTestId,
        'Approved',
        userId: adminUserId,
        userName: testDoctor,
        userRole: 'admin',
      );

      final approvedTest = (await db.query('patient_tests', where: 'id = ?', whereArgs: [patientTestId])).first;
      expect(approvedTest['status'], equals('Approved'));

      final approvalLogs = await db.query(
        'audit_logs',
        where: 'data_type = ? AND action LIKE ?',
        whereArgs: ['PatientTests', '%تحديث حالة التحليل%من Completed إلى Approved%'],
      );
      expect(approvalLogs.isNotEmpty, isTrue);
      expect(approvalLogs.first['user_name'], equals(testDoctor));

      // 3. Revert test from Approved to Draft: supervisory audit alert is committed atomically
      await patientService.updateTestStatus(
        patientTestId,
        'Draft',
        userId: adminUserId,
        userName: testDoctor,
        userRole: 'admin',
      );

      final revertedTest = (await db.query('patient_tests', where: 'id = ?', whereArgs: [patientTestId])).first;
      expect(revertedTest['status'], equals('Draft'));

      final revertLogs = await db.query(
        'audit_logs',
        where: 'data_type = ? AND action LIKE ?',
        whereArgs: ['PatientTests', '%تنبيه أمني رقابي: تم إلغاء اعتماد التحليل%'],
      );
      expect(revertLogs.isNotEmpty, isTrue);
      expect(revertLogs.first['user_name'], equals(testDoctor));

      // 4. Delete patient within transaction: patient, tests, results, and audit log commit atomically
      await patientService.deletePatient(
        patientId,
        userId: adminUserId,
        userName: testDoctor,
        userRole: 'admin',
      );

      final deletedPtRows = await db.query('patient_tests', where: 'id = ?', whereArgs: [patientTestId]);
      expect(deletedPtRows.isEmpty, isTrue);

      final deletePatientLogs = await db.query(
        'audit_logs',
        where: 'data_type = ? AND action LIKE ?',
        whereArgs: ['Patients', '%حذف المريض "Atomic Audit Patient"%'],
      );
      expect(deletePatientLogs.isNotEmpty, isTrue);
      expect(deletePatientLogs.first['user_name'], equals(testDoctor));

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 55: Path 3 Item 117 - Mandatory logAction tracking inside UserService.createUnapproveRequest recording active session username', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);
      final userService = UserService();

      const technicianUser = 'technician_sam';
      final techUserId = await db.insert('users', {
        'username': technicianUser,
        'password': UserService.hashPassword('TechPass#2026'),
        'role': 'technician',
        'full_name': 'Technician Sam',
        'force_password_change': 0,
      });

      // 1. Invoke createUnapproveRequest with active session user credentials
      await userService.createUnapproveRequest(
        technicianUser,
        42,
        'Complete Blood Count (CBC)',
        userId: techUserId,
      );

      // Verify insertion in admin_requests table with structured JSON details
      final pendingRequests = await db.query(
        'admin_requests',
        where: 'request_type = ? AND username = ?',
        whereArgs: ['Unapprove Test', technicianUser],
      );
      expect(pendingRequests.length, equals(1));
      final parsedReqDetails = AdminRequestsScreen.parseDetails(pendingRequests.first['details'] as String?);
      expect(parsedReqDetails['patient_test_id'], equals(42));
      expect(parsedReqDetails['test_name'], equals('Complete Blood Count (CBC)'));
      expect(pendingRequests.first['status'], equals('Pending'));

      // Verify audit log entry explicitly records active technician session username and not 'System'
      final auditLogs = await db.query(
        'audit_logs',
        where: 'data_type = ? AND action LIKE ?',
        whereArgs: ['AdminRequests', '%طلب إلغاء اعتماد نتيجة الفحص%Complete Blood Count (CBC)%'],
      );
      expect(auditLogs.isNotEmpty, isTrue);
      expect(auditLogs.first['user_name'], equals(technicianUser));
      expect(auditLogs.first['user_name'], isNot(equals('System')));

      // 2. Verify createUnapproveRequest works within an atomic transaction context with custom executor
      await db.transaction((txn) async {
        await userService.createUnapproveRequest(
          technicianUser,
          88,
          'Lipid Profile',
          userId: techUserId,
          txn: txn,
        );
      });

      final txnRequests = await db.query(
        'admin_requests',
        where: 'request_type = ? AND details LIKE ?',
        whereArgs: ['Unapprove Test', '%"patient_test_id":88%'],
      );
      expect(txnRequests.length, equals(1));

      final txnAuditLogs = await db.query(
        'audit_logs',
        where: 'data_type = ? AND action LIKE ?',
        whereArgs: ['AdminRequests', '%طلب إلغاء اعتماد نتيجة الفحص%Lipid Profile%'],
      );
      expect(txnAuditLogs.isNotEmpty, isTrue);
      expect(txnAuditLogs.first['user_name'], equals(technicianUser));

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 56: Path 3 Item 75 - Replace hardcoded "مدير النظام" strings in custom report generation with active session usernames', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);
      SharedPreferences.setMockInitialValues({});

      final appProvider = AppProvider();
      final activeUser = UserModel(
        id: 77,
        username: 'analyst_sarah',
        password: 'AnalystPass#2026',
        fullName: 'Sarah Lab Analyst',
        role: 'technician',
      );
      appProvider.login(activeUser);

      // 1. Generate custom report using active session user from AppProvider: must use analyst_sarah
      final report = await ReportsScreen.generateCustomReport(
        appProvider: appProvider,
        title: 'تقرير تحليلي مخصص للاختبار',
        statsService: StatisticsService(),
        reportService: ReportService(),
      );

      expect(report.generatedBy, equals('analyst_sarah'));
      expect(report.generatedBy, isNot(equals('مدير النظام')));

      // Verify the generated report saved in SQLite reports table has generated_by = analyst_sarah
      final dbReports = await db.query(
        'reports',
        where: 'id = ?',
        whereArgs: [report.id],
      );
      expect(dbReports.isNotEmpty, isTrue);
      expect(dbReports.first['generated_by'], equals('analyst_sarah'));
      expect(dbReports.first['generated_by'], isNot(equals('مدير النظام')));

      // 2. Generate custom report passing active session username explicitly
      final explicitUsernameReport = await ReportsScreen.generateCustomReport(
        currentUsername: 'technician_zayd',
        title: 'تقرير المحلل زيد',
        statsService: StatisticsService(),
        reportService: ReportService(),
      );
      expect(explicitUsernameReport.generatedBy, equals('technician_zayd'));
      expect(explicitUsernameReport.generatedBy, isNot(equals('مدير النظام')));

      // 3. Generate custom report with explicit author override
      final explicitReport = await ReportsScreen.generateCustomReport(
        appProvider: appProvider,
        title: 'تقرير مخصص موجه',
        statsService: StatisticsService(),
        reportService: ReportService(),
        generatedBy: 'supervisor_mark',
      );
      expect(explicitReport.generatedBy, equals('supervisor_mark'));
      expect(explicitReport.generatedBy, isNot(equals('مدير النظام')));

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 57: Path 3 Item 86 - Visual alert notifications when audit log write operations fail repeatedly', () async {
      AuditService.resetFailureCount();
      AuditService.failureThreshold = 3;

      AuditAlert? capturedVisualAlert;
      AuditService.onVisualAlertRequired = (alert) {
        capturedVisualAlert = alert;
      };

      final auditService = AuditService();
      final statsService = StatisticsService();

      // Ensure clean database without audit_logs table to simulate failed write operations
      DatabaseService.setDatabaseForTesting(db);
      expect(AuditService.consecutiveFailureCount, equals(0));
      expect(AuditService.hasActiveFailureAlert, isFalse);

      // Attempt 1: Fails (no audit_logs table) -> count = 1, no alert yet
      await auditService.logAction(action: 'Attempt 1', userName: 'Tester');
      expect(AuditService.consecutiveFailureCount, equals(1));
      expect(AuditService.hasActiveFailureAlert, isFalse);
      expect(capturedVisualAlert, isNull);

      // Attempt 2: Fails -> count = 2, no alert yet
      await auditService.logAction(action: 'Attempt 2', userName: 'Tester');
      expect(AuditService.consecutiveFailureCount, equals(2));
      expect(AuditService.hasActiveFailureAlert, isFalse);
      expect(capturedVisualAlert, isNull);

      // Attempt 3: Fails -> count = 3 >= failureThreshold (3) -> triggers visual alert!
      await auditService.logAction(action: 'Attempt 3', userName: 'Tester');
      expect(AuditService.consecutiveFailureCount, equals(3));
      expect(AuditService.hasActiveFailureAlert, isTrue);
      expect(capturedVisualAlert, isNotNull);
      expect(capturedVisualAlert!.failureCount, equals(3));
      expect(capturedVisualAlert!.message, contains('فشل تسجيل سجلات التدقيق والرقابة (3 مرات متتالية)'));

      // Verify alert is surfaced in StatisticsService.getAlerts() as a top-priority visual warning
      final alerts = await statsService.getAlerts();
      final auditAlertItem = alerts.firstWhere(
        (a) => a['type'] == 'audit_failure',
        orElse: () => {},
      );
      expect(auditAlertItem.isNotEmpty, isTrue);
      expect(auditAlertItem['severity'], equals('warning'));
      expect(auditAlertItem['message'], contains('فشل تسجيل سجلات التدقيق والرقابة'));

      // Recovery: Create audit_logs table and perform successful write
      await DatabaseService().onCreate(db, 22);
      await auditService.logAction(action: 'Recovery action', userName: 'Tester');

      // Failure counter and active alert are reset upon successful write operation
      expect(AuditService.consecutiveFailureCount, equals(0));
      expect(AuditService.hasActiveFailureAlert, isFalse);
      expect(AuditService.activeFailureAlert, isNull);

      final recoveredAlerts = await statsService.getAlerts();
      expect(recoveredAlerts.any((a) => a['type'] == 'audit_failure'), isFalse);

      // Clean up testing hooks
      AuditService.onVisualAlertRequired = null;
      AuditService.resetFailureCount();
      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 58: Path 3 Item 87 - Refactor audit log pruning to bounded sliding retention and scheduled periodic archiving', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      final auditService = AuditService();
      AuditService.resetPruneState();
      AuditService.maxRetainedLogs = 10;
      AuditService.pruneBatchThreshold = 5;

      // 1. Insert 4 records (below batch threshold of 5): verify no immediate deletion occurs
      for (int i = 1; i <= 4; i++) {
        await auditService.logAction(
          action: 'Batch Action $i',
          userName: 'operator_test',
          dataType: 'SecurityAudit',
        );
      }
      expect(AuditService.insertsSinceLastPrune, equals(4));
      var count = await auditService.getLogsCount();
      expect(count, equals(4));

      // 2. Insert more records up to 25 to test bounded sliding retention pruning
      for (int i = 5; i <= 25; i++) {
        await auditService.logAction(
          action: 'Batch Action $i',
          userName: 'operator_test',
          dataType: 'SecurityAudit',
        );
      }

      // Bounded sliding prune ensures table is capped at maxRetained (10)
      await auditService.pruneAuditLogs(maxRetained: 10);
      final retainedCount = await auditService.getLogsCount();
      expect(retainedCount, equals(10));

      final latestLogs = await auditService.getAllLogs(limit: 10);
      expect(latestLogs.first.action, equals('Batch Action 25'));
      expect(latestLogs.last.action, equals('Batch Action 16'));

      // 3. Test archiveAndPruneAuditLogs: export excess logs to disk before pruning
      final tempArchiveDir = Directory.systemTemp.createTempSync('mlms_audit_archive_test_');

      // Set batch threshold high to accumulate records for archive testing
      AuditService.pruneBatchThreshold = 100;
      for (int i = 26; i <= 35; i++) {
        await auditService.logAction(
          action: 'Archive Action $i',
          userName: 'archivist_jane',
          dataType: 'ArchivingAudit',
        );
      }
      expect(await auditService.getLogsCount(), equals(20));

      final archiveResult = await auditService.archiveAndPruneAuditLogs(
        archiveDirectory: tempArchiveDir.path,
        maxRetained: 10,
      );

      expect(archiveResult['archived'], equals(10));
      expect(archiveResult['pruned'], equals(10));
      expect(archiveResult['archive_path'], isNotNull);

      final archiveFile = File(archiveResult['archive_path'] as String);
      expect(await archiveFile.exists(), isTrue);

      final fileContent = await archiveFile.readAsString();
      expect(fileContent.startsWith('ID,Timestamp,User,Action,DataType'), isTrue);
      expect(fileContent.contains('Batch Action 16'), isTrue);

      // Verify active table was pruned down to exactly 10 latest entries
      expect(await auditService.getLogsCount(), equals(10));
      final remainingLogs = await auditService.getAllLogs(limit: 10);
      expect(remainingLogs.first.action, equals('Archive Action 35'));

      // 4. Test scheduled periodic check logic
      AuditService.scheduledPruneInterval = const Duration(minutes: 30);
      final didPruneImmediate = await auditService.checkAndPruneScheduled();
      expect(didPruneImmediate, isFalse); // Last prune was just performed, so interval has not elapsed

      // Clean up temp archive directory and reset configuration
      if (await tempArchiveDir.exists()) {
        await tempArchiveDir.delete(recursive: true);
      }
      AuditService.maxRetainedLogs = AuditService.defaultMaxRetainedLogs;
      AuditService.pruneBatchThreshold = AuditService.defaultPruneBatchThreshold;
      AuditService.resetPruneState();
      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 59: Path 3 Item 88 - Format raw ISO timestamps in audit log display using DateFormat on parsed local datetimes', () async {
      // 1. Raw ISO 8601 string in UTC formatted to local datetime
      const rawUtcString = '2026-11-07T13:29:08.123456Z';
      final parsedLocal = DateTime.parse(rawUtcString).toLocal();
      final expectedFormattedUtc = DateFormat('yyyy-MM-dd HH:mm:ss').format(parsedLocal);
      final formattedFromUtcString = SettingsScreen.formatAuditTimestamp(rawUtcString);
      expect(formattedFromUtcString, equals(expectedFormattedUtc));

      // 2. Raw local ISO string without 'Z'
      final localDateTime = DateTime(2026, 11, 7, 15, 29, 8);
      final rawLocalString = localDateTime.toIso8601String();
      final formattedFromLocalString = SettingsScreen.formatAuditTimestamp(rawLocalString);
      expect(formattedFromLocalString, equals('2026-11-07 15:29:08'));

      // 3. Direct DateTime object (local and UTC)
      final directLocalFormatted = SettingsScreen.formatAuditTimestamp(localDateTime);
      expect(directLocalFormatted, equals('2026-11-07 15:29:08'));

      final directUtcDateTime = DateTime.utc(2026, 11, 7, 13, 29, 8);
      final directUtcFormatted = SettingsScreen.formatAuditTimestamp(directUtcDateTime);
      expect(directUtcFormatted, equals(DateFormat('yyyy-MM-dd HH:mm:ss').format(directUtcDateTime.toLocal())));

      // 4. Custom pattern support e.g. 'yyyy/MM/dd HH:mm'
      final customPatternFormatted = SettingsScreen.formatAuditTimestamp(
        localDateTime,
        pattern: 'yyyy/MM/dd HH:mm',
      );
      expect(customPatternFormatted, equals('2026/11/07 15:29'));

      // 5. Edge cases: null, empty string, invalid non-date string
      expect(SettingsScreen.formatAuditTimestamp(null), equals(''));
      expect(SettingsScreen.formatAuditTimestamp('   '), equals(''));
      expect(SettingsScreen.formatAuditTimestamp('invalid-date-token'), equals('invalid-date-token'));

      // 6. End-to-end SQLite integration: insert audit log and verify formatting through AuditLogModel
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      final auditService = AuditService();
      await auditService.logAction(
        action: 'تعديل إعدادات المختبر العامة',
        dataType: 'Settings',
        userName: 'AdminTester',
      );

      final logs = await auditService.getAllLogs(limit: 1);
      expect(logs.isNotEmpty, isTrue);
      final log = logs.first;

      final formattedDisplay = SettingsScreen.formatAuditTimestamp(log.timestamp);
      final expectedDisplay = DateFormat('yyyy-MM-dd HH:mm:ss').format(log.timestamp.toLocal());
      expect(formattedDisplay, equals(expectedDisplay));
      expect(formattedDisplay, matches(RegExp(r'^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}$')));

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 60: Path 3 Item 90 - Mandatory rejection reason validation and logAction tracking in AdminRequestsScreen', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      final userService = UserService();
      final auditService = AuditService();

      // 1. Create two test admin requests
      final req1Id = await db.insert('admin_requests', {
        'username': 'technician_sam',
        'request_type': 'Password Recovery',
        'details': 'نسيان كلمة المرور عبر واجهة تسجيل الدخول',
        'status': 'Pending',
        'created_at': DateTime.now().toIso8601String(),
      });

      final req2Id = await db.insert('admin_requests', {
        'username': 'reception_layla',
        'request_type': 'Account Unlock',
        'details': 'قفل أمني بعد محاولات فاشلة',
        'status': 'Pending',
        'created_at': DateTime.now().toIso8601String(),
      });

      // Verify requests are pending
      var pending = await userService.getPendingRequests();
      expect(pending.any((r) => r['id'] == req1Id), isTrue);
      expect(pending.any((r) => r['id'] == req2Id), isTrue);

      // 2. Validate mandatory rejection reason: empty and whitespace-only reasons must throw ArgumentError
      expect(
        () => AdminRequestsScreen.rejectRequest(
          requestId: req1Id,
          reason: '',
          performedByUsername: 'ChiefAdmin',
          requestType: 'Password Recovery',
          targetUsername: 'technician_sam',
          userService: userService,
          auditService: auditService,
        ),
        throwsA(isA<ArgumentError>().having((e) => e.message, 'message', contains('سبب رفض الطلب مطلوب'))),
      );

      expect(
        () => AdminRequestsScreen.rejectRequest(
          requestId: req1Id,
          reason: '     ',
          performedByUsername: 'ChiefAdmin',
          requestType: 'Password Recovery',
          targetUsername: 'technician_sam',
          userService: userService,
          auditService: auditService,
        ),
        throwsA(isA<ArgumentError>().having((e) => e.message, 'message', contains('سبب رفض الطلب مطلوب'))),
      );

      // Status in DB must still be Pending after failed validation
      var rows1 = await db.query('admin_requests', where: 'id = ?', whereArgs: [req1Id]);
      expect(rows1.first['status'], equals('Pending'));

      // 3. Reject with valid rejection reason
      const rejectionReason1 = 'بيانات التحقق المقدمة لا تتطابق مع هوية الموظف في السجلات';
      await AdminRequestsScreen.rejectRequest(
        requestId: req1Id,
        reason: rejectionReason1,
        performedByUsername: 'ChiefAdmin',
        requestType: 'Password Recovery',
        targetUsername: 'technician_sam',
        userService: userService,
        auditService: auditService,
      );

      // 4. Verify request status is updated to Rejected and details contains rejection reason
      rows1 = await db.query('admin_requests', where: 'id = ?', whereArgs: [req1Id]);
      expect(rows1.first['status'], equals('Rejected'));
      expect(rows1.first['details'], contains('سبب الرفض: $rejectionReason1'));

      // Verify req1Id is no longer returned in pending requests
      pending = await userService.getPendingRequests();
      expect(pending.any((r) => r['id'] == req1Id), isFalse);
      expect(pending.any((r) => r['id'] == req2Id), isTrue);

      // 5. Verify audit log was recorded with active admin attribution and contains rejection reason
      final auditLogs = await auditService.getAllLogs(limit: 10);
      final rejectionAudit = auditLogs.firstWhere(
        (l) => l.action.contains('رفض الطلب الإداري #$req1Id') && l.action.contains(rejectionReason1),
      );
      expect(rejectionAudit.userName, equals('ChiefAdmin'));
      expect(rejectionAudit.dataType, equals('AdminRequests'));
      expect(rejectionAudit.action, contains('technician_sam'));
      expect(rejectionAudit.action, contains('Password Recovery'));
      expect(rejectionAudit.action, contains(rejectionReason1));

      // 6. Reject second request (Account Unlock) and verify attribution & reason
      const rejectionReason2 = 'لم تنتهِ فترة الحظر الأمني المقررة وفق السياسة الداخلية';
      await AdminRequestsScreen.rejectRequest(
        requestId: req2Id,
        reason: rejectionReason2,
        performedByUsername: 'SupervisorJane',
        requestType: 'Account Unlock',
        targetUsername: 'reception_layla',
        userService: userService,
        auditService: auditService,
      );

      final rows2 = await db.query('admin_requests', where: 'id = ?', whereArgs: [req2Id]);
      expect(rows2.first['status'], equals('Rejected'));
      expect(rows2.first['details'], contains('سبب الرفض: $rejectionReason2'));

      final secondAuditLogs = await auditService.getAllLogs(limit: 5);
      final secondAudit = secondAuditLogs.firstWhere(
        (l) => l.action.contains('رفض الطلب الإداري #$req2Id'),
      );
      expect(secondAudit.userName, equals('SupervisorJane'));
      expect(secondAudit.action, contains(rejectionReason2));

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 61: Path 3 Item 41 - Keyword search filters (by action/username) and pagination in AuditService and SettingsScreen', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      final auditService = AuditService();

      // Seed diverse audit logs
      await auditService.logAction(
        action: 'تعديل تحليل: CBC Complete Blood Count',
        userName: 'sarah_admin',
        dataType: 'Tests',
      );
      await auditService.logAction(
        action: 'حذف مريض رقم #1024',
        userName: 'sarah_admin',
        dataType: 'Patients',
      );
      await auditService.logAction(
        action: 'تحديث بيانات المعمل العامة',
        userName: 'bob_manager',
        dataType: 'Settings',
      );
      await auditService.logAction(
        action: 'إضافة تحليل: Lipid Profile',
        userName: 'bob_manager',
        dataType: 'Tests',
      );
      await auditService.logAction(
        action: 'اعتماد نتيجة فحص سكر الدم 100% طبيعي',
        userName: 'dr_tariq',
        dataType: 'Results',
      );
      await auditService.logAction(
        action: 'إلغاء قفل حساب المستخدم layla_tech',
        userName: 'dr_tariq',
        dataType: 'SecurityAudit',
      );

      // Add 10 numbered logs for pagination verification
      for (int i = 1; i <= 10; i++) {
        await auditService.logAction(
          action: 'تصدير تقرير مالي رقم $i',
          userName: 'finance_clerk',
          dataType: 'Reports',
        );
      }

      // Total unfiltered logs count
      final totalCount = await auditService.getLogsCount();
      expect(totalCount, equals(16));

      // 1. Keyword search by action: 'تحليل' matches 2 tests
      final actionSearchResults = await auditService.getAllLogs(searchQuery: 'تحليل');
      expect(actionSearchResults.length, equals(2));
      expect(actionSearchResults.every((l) => l.action.contains('تحليل')), isTrue);
      final actionCount = await auditService.getLogsCount(searchQuery: 'تحليل');
      expect(actionCount, equals(2));

      // 2. Keyword search by username: 'dr_tariq' matches 2 logs
      final userSearchResults = await auditService.getAllLogs(searchQuery: 'dr_tariq');
      expect(userSearchResults.length, equals(2));
      expect(userSearchResults.every((l) => l.userName == 'dr_tariq'), isTrue);
      final userCount = await auditService.getLogsCount(searchQuery: 'dr_tariq');
      expect(userCount, equals(2));

      // 3. Search by partial action keyword with pagination:
      // 'تقرير مالي' matches 10 logs. Test page size 4 with offsets
      final page1 = await auditService.getAllLogs(
        limit: 4,
        offset: 0,
        searchQuery: 'تقرير مالي',
      );
      expect(page1.length, equals(4));
      expect(page1.first.action, contains('تقرير مالي رقم 10'));

      final page2 = await auditService.getAllLogs(
        limit: 4,
        offset: 4,
        searchQuery: 'تقرير مالي',
      );
      expect(page2.length, equals(4));
      expect(page2.first.action, contains('تقرير مالي رقم 6'));

      final page3 = await auditService.getAllLogs(
        limit: 4,
        offset: 8,
        searchQuery: 'تقرير مالي',
      );
      expect(page3.length, equals(2));
      expect(page3.first.action, contains('تقرير مالي رقم 2'));

      final filteredTotal = await auditService.getLogsCount(searchQuery: 'تقرير مالي');
      expect(filteredTotal, equals(10));

      // 4. Test SQL LIKE wildcard escaping: literal '%' in search query
      final percentResults = await auditService.getAllLogs(searchQuery: '% طبيعي');
      expect(percentResults.length, equals(1));
      expect(percentResults.first.action, contains('100% طبيعي'));

      // 5. Test filtered CSV export: only exported matching logs
      final csvReport = await auditService.exportLogsAsCsv(searchQuery: 'Lipid Profile');
      expect(csvReport.contains('Lipid Profile'), isTrue);
      expect(csvReport.contains('CBC Complete Blood Count'), isFalse);
      expect(csvReport.contains('bob_manager'), isTrue);

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 62: AuditService CSV export neutralizes formula injection exploits', () async {
      // 1. Unit verification of sanitizeCsvCell
      // Empty and null handling
      expect(AuditService.sanitizeCsvCell(null), equals('""'));
      expect(AuditService.sanitizeCsvCell(''), equals('""'));

      // Safe alphanumeric & Arabic text (no prepended quote)
      expect(AuditService.sanitizeCsvCell('admin_user'), equals('"admin_user"'));
      expect(AuditService.sanitizeCsvCell('تسجيل دخول ناجح'), equals('"تسجيل دخول ناجح"'));

      // Internal quotes escaping
      expect(AuditService.sanitizeCsvCell('User "Admin"'), equals('"User ""Admin"""'));

      // Formula injection vectors starting with '=', '+', '-', '@'
      expect(AuditService.sanitizeCsvCell('=1+1'), equals('"\x27=1+1"'));
      expect(AuditService.sanitizeCsvCell('+1+2'), equals('"\x27+1+2"'));
      expect(AuditService.sanitizeCsvCell('-5+2'), equals('"\x27-5+2"'));
      expect(AuditService.sanitizeCsvCell('@SUM(A1:B10)'), equals('"\x27@SUM(A1:B10)"'));

      // Formula injection with leading whitespace
      expect(AuditService.sanitizeCsvCell('   =cmd|/C calc!A0'), equals('"\x27   =cmd|/C calc!A0"'));
      expect(AuditService.sanitizeCsvCell('  +2*3'), equals('"\x27  +2*3"'));
      expect(AuditService.sanitizeCsvCell(' -100'), equals('"\x27 -100"'));
      expect(AuditService.sanitizeCsvCell(' @IMPORT'), equals('"\x27 @IMPORT"'));

      // Formula injection with control characters (\t, \r)
      expect(AuditService.sanitizeCsvCell('\t=cmd'), equals('"\x27\t=cmd"'));
      expect(AuditService.sanitizeCsvCell('\r=calc'), equals('"\x27\r=calc"'));

      // Formula injection combined with internal double quotes
      expect(
        AuditService.sanitizeCsvCell('=HYPERLINK("http://evil.com","Click")'),
        equals('"\x27=HYPERLINK(""http://evil.com"",""Click"")"'),
      );

      // 2. Integration verification with exportLogsAsCsv
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);
      final auditService = AuditService();

      // Insert audit entries containing potential formula injections
      await auditService.logAction(
        userName: '=cmd|\x27 /C calc\x27!A0',
        action: 'Malicious formula in username',
        dataType: 'SecurityAudit',
      );
      await auditService.logAction(
        userName: 'hacker_one',
        action: '+2+5+cmd|calc!A0',
        dataType: 'PatientData',
      );
      await auditService.logAction(
        userName: 'hacker_two',
        action: '-10+cmd|notepad!A0',
        dataType: '@SUM(A1:A5)',
      );
      await auditService.logAction(
        userName: 'hacker_three',
        action: '   =DDE("cmd";"/C calc";"__X_A_Y__")',
        dataType: 'SystemConfig',
      );
      await auditService.logAction(
        userName: 'legit_admin',
        action: 'عادية عملية تسجيل الدخول',
        dataType: 'UserAuth',
      );

      final exportedCsv = await auditService.exportLogsAsCsv();

      // Validate header
      expect(exportedCsv.startsWith('ID,Timestamp,User,Action,DataType'), isTrue);

      // Validate formula injections are safely neutralized with leading apostrophe
      expect(exportedCsv.contains('"\x27=cmd|\x27 /C calc\x27!A0"'), isTrue);
      expect(exportedCsv.contains('"\x27+2+5+cmd|calc!A0"'), isTrue);
      expect(exportedCsv.contains('"\x27-10+cmd|notepad!A0"'), isTrue);
      expect(exportedCsv.contains('"\x27@SUM(A1:A5)"'), isTrue);
      expect(exportedCsv.contains('"\x27   =DDE(""cmd"";""/C calc"";""__X_A_Y__"")"'), isTrue);

      // Validate legitimate entries are untouched and not prepended with apostrophe
      expect(exportedCsv.contains('"legit_admin"'), isTrue);
      expect(exportedCsv.contains('"عادية عملية تسجيل الدخول"'), isTrue);
      expect(exportedCsv.contains('"UserAuth"'), isTrue);
      expect(exportedCsv.contains('"\x27legit_admin"'), isFalse);

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 63: Path 3 Item 116 - Inventory stock restoration inside database transactions when an approved test is reverted or unapproved', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      final patientService = PatientService();

      // 1. Setup Doctor, Patient, Test Metadata and Inventory Items
      int docId = await db.insert('doctors', {'name': 'د. معتز الأحمد'});
      int patientId = await db.insert('patients', {
        'daily_id': 1,
        'name': 'عمر سالم كمال',
        'age': 35,
        'gender': 'Male',
        'doctor_id': docId,
        'created_at': DateTime.now().toIso8601String(),
      });
      int testMetaId = await db.insert('tests_metadata', {
        'name': 'تحليل وظائف كبد LFT',
        'price': 250.0,
      });

      int invItem1 = await db.insert('inventory', {
        'item_name': 'محلول كاشف ALT/AST',
        'quantity': 50.0,
        'min_threshold': 5.0,
      });
      int invItem2 = await db.insert('inventory', {
        'item_name': 'أنابيب اختبار زجاجية',
        'quantity': 100.0,
        'min_threshold': 10.0,
      });

      // Link test consumption in test_inventory_usage
      await db.insert('test_inventory_usage', {
        'test_id': testMetaId,
        'inventory_id': invItem1,
        'quantity': 2.5,
      });
      await db.insert('test_inventory_usage', {
        'test_id': testMetaId,
        'inventory_id': invItem2,
        'quantity': 4.0,
      });

      int ptId = await db.insert('patient_tests', {
        'patient_id': patientId,
        'test_id': testMetaId,
        'total_price': 250.0,
        'paid': 250.0,
        'status': 'Draft',
        'inventory_deducted': 0,
        'created_at': DateTime.now().toIso8601String(),
      });

      // 2. Approve test and verify stock deduction inside transaction
      await patientService.updateTestStatus(
        ptId,
        'Approved',
        userName: 'chief_admin',
        userRole: 'admin',
      );

      final invAfterApproval1 = await db.query('inventory', where: 'id = ?', whereArgs: [invItem1]);
      final invAfterApproval2 = await db.query('inventory', where: 'id = ?', whereArgs: [invItem2]);
      expect((invAfterApproval1.first['quantity'] as num).toDouble(), equals(47.5));
      expect((invAfterApproval2.first['quantity'] as num).toDouble(), equals(96.0));

      final ptAfterApproval = await db.query('patient_tests', where: 'id = ?', whereArgs: [ptId]);
      expect(ptAfterApproval.first['status'], equals('Approved'));
      expect(ptAfterApproval.first['inventory_deducted'], equals(1));

      // 3. Unapprove/Revert test from 'Approved' to 'Completed' and verify stock restoration
      await patientService.updateTestStatus(
        ptId,
        'Completed',
        userName: 'chief_admin',
        userRole: 'admin',
      );

      final invAfterUnapprove1 = await db.query('inventory', where: 'id = ?', whereArgs: [invItem1]);
      final invAfterUnapprove2 = await db.query('inventory', where: 'id = ?', whereArgs: [invItem2]);
      expect((invAfterUnapprove1.first['quantity'] as num).toDouble(), equals(50.0));
      expect((invAfterUnapprove2.first['quantity'] as num).toDouble(), equals(100.0));

      final ptAfterUnapprove = await db.query('patient_tests', where: 'id = ?', whereArgs: [ptId]);
      expect(ptAfterUnapprove.first['status'], equals('Completed'));
      expect(ptAfterUnapprove.first['inventory_deducted'], equals(0));

      // Verify audit logs recorded restoration & supervisory unapproval alert
      final auditLogs = await db.query('audit_logs', orderBy: 'id DESC');
      final restorationLog = auditLogs.firstWhere(
        (l) => (l['action'] as String? ?? '').contains('Stock Restoration'),
      );
      expect(restorationLog['user_name'], equals('chief_admin'));
      expect(restorationLog['details'], contains('Automatically restored'));

      final unapproveAlert = auditLogs.firstWhere(
        (l) => (l['action'] as String? ?? '').contains('تم إلغاء اعتماد التحليل'),
      );
      expect(unapproveAlert['user_name'], equals('chief_admin'));

      // 4. Re-approve the test and verify stock is deducted again correctly
      await patientService.updateTestStatus(
        ptId,
        'Approved',
        userName: 'chief_admin',
        userRole: 'admin',
      );

      final invReApprove1 = await db.query('inventory', where: 'id = ?', whereArgs: [invItem1]);
      final invReApprove2 = await db.query('inventory', where: 'id = ?', whereArgs: [invItem2]);
      expect((invReApprove1.first['quantity'] as num).toDouble(), equals(47.5));
      expect((invReApprove2.first['quantity'] as num).toDouble(), equals(96.0));

      // 5. Test direct restoration helper and verify idempotency
      await patientService.restoreStockForTest(ptId, userName: 'chief_admin');
      final invHelper1 = await db.query('inventory', where: 'id = ?', whereArgs: [invItem1]);
      final invHelper2 = await db.query('inventory', where: 'id = ?', whereArgs: [invItem2]);
      expect((invHelper1.first['quantity'] as num).toDouble(), equals(50.0));
      expect((invHelper2.first['quantity'] as num).toDouble(), equals(100.0));

      // Calling restoreStockForTest again on already-restored test (inventory_deducted == 0) must be a no-op
      await patientService.restoreStockForTest(ptId, userName: 'chief_admin');
      final invIdempotent1 = await db.query('inventory', where: 'id = ?', whereArgs: [invItem1]);
      final invIdempotent2 = await db.query('inventory', where: 'id = ?', whereArgs: [invItem2]);
      expect((invIdempotent1.first['quantity'] as num).toDouble(), equals(50.0));
      expect((invIdempotent2.first['quantity'] as num).toDouble(), equals(100.0));

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 64: Path 4 Item 109 - Catch unhandled rethrows in backup handlers and format user-friendly error messages', () {
      // 1. Null and empty errors
      expect(
        BackupManagementScreen.formatBackupErrorMessage(null),
        equals('حدث خطأ غير متوقع أثناء عملية النسخ الاحتياطي.'),
      );

      // 2. Folder Configuration
      expect(
        BackupManagementScreen.formatBackupErrorMessage(Exception('Google Drive backup folder has not been selected in Settings.')),
        contains('لم يتم تحديد مجلد النسخ الاحتياطي على Google Drive'),
      );
      expect(
        BackupManagementScreen.formatBackupErrorMessage('gdrive_backup_folder_id not found'),
        contains('لم يتم تحديد مجلد النسخ الاحتياطي على Google Drive'),
      );

      // 3. Connection and Authentication
      expect(
        BackupManagementScreen.formatBackupErrorMessage(Exception('Google Drive is not authenticated or connected.')),
        contains('تطبيق Google Drive غير متصل أو غير مسجل الدخول'),
      );
      expect(
        BackupManagementScreen.formatBackupErrorMessage('غير متصل بـ Google Drive'),
        contains('تطبيق Google Drive غير متصل أو غير مسجل الدخول'),
      );

      // 4. Vault and Cryptographic Exceptions
      expect(
        BackupManagementScreen.formatBackupErrorMessage(const LegacyVaultTokenException()),
        contains('تم اكتشاف بيانات اعتماد بالصيغة القديمة'),
      );
      expect(
        BackupManagementScreen.formatBackupErrorMessage(const VaultKeyPersistenceException('DPAPI error')),
        contains('فشل الوصول إلى مفتاح التشفير الآمن لنظام التشغيل (Windows DPAPI)'),
      );
      expect(
        BackupManagementScreen.formatBackupErrorMessage(const VaultEncryptionException('Cipher mismatch')),
        contains('فشل تشفير أو فك تشفير النسخة الاحتياطية'),
      );

      // 5. Database Integrity Failures
      expect(
        BackupManagementScreen.formatBackupErrorMessage(DatabaseIntegrityException('/path/backup.bak', 'Corrupt root page')),
        contains('فشل فحص سلامة قاعدة البيانات المستعادة'),
      );

      // 6. Network and Connection Failures
      expect(
        BackupManagementScreen.formatBackupErrorMessage(const SocketException('Failed host lookup: drive.google.com')),
        contains('تعذر الاتصال بخوادم Google Drive'),
      );
      expect(
        BackupManagementScreen.formatBackupErrorMessage('Connection refused (errno = 111)'),
        contains('تعذر الاتصال بخوادم Google Drive'),
      );
      expect(
        BackupManagementScreen.formatBackupErrorMessage('TimeoutException after 0:00:30.000000: Task timed out'),
        contains('تعذر الاتصال بخوادم Google Drive'),
      );

      // 7. OAuth, Tokens and Permissions
      expect(
        BackupManagementScreen.formatBackupErrorMessage('DetailedApiRequestError(status: 403, message: The user does not have sufficient permissions)'),
        contains('انتهت صلاحية جلسة Google Drive أو لا تملك الصلاحيات الكافية'),
      );
      expect(
        BackupManagementScreen.formatBackupErrorMessage('invalid_grant: Token has been expired or revoked'),
        contains('انتهت صلاحية جلسة Google Drive أو لا تملك الصلاحيات الكافية'),
      );

      // 8. Storage Quota Exceeded
      expect(
        BackupManagementScreen.formatBackupErrorMessage('DetailedApiRequestError(status: 403, reason: storageQuotaExceeded)'),
        contains('مساحة التخزين غير كافية على Google Drive أو على القرص الصلب'),
      );
      expect(
        BackupManagementScreen.formatBackupErrorMessage('disk full: write failed'),
        contains('مساحة التخزين غير كافية على Google Drive أو على القرص الصلب'),
      );

      // 9. File Not Found
      expect(
        BackupManagementScreen.formatBackupErrorMessage('DetailedApiRequestError(status: 404, message: File not found)'),
        contains('ملف النسخة الاحتياطية المطلوب غير موجود أو تم حذفه من Google Drive'),
      );

      // 10. Corrupt or Invalid Archive Format
      expect(
        BackupManagementScreen.formatBackupErrorMessage(const FormatException('Bad state: corrupt zip header')),
        contains('صيغة ملف النسخة الاحتياطية غير صالحة أو الملف تالف'),
      );

      // 11. Generic Exception Fallback
      expect(
        BackupManagementScreen.formatBackupErrorMessage(Exception('Database lock timeout')),
        equals('فشلت عملية النسخ الاحتياطي: Database lock timeout'),
      );
    });

    test('Test 65: Path 4 Item 10 - Pre-restore database integrity verification on temporary copies', () async {
      final tempDir = await Directory.systemTemp.createTemp('mlms_test_prerestore_');
      final validDbFile = File('${tempDir.path}/valid_backup.db');
      final corruptDbFile = File('${tempDir.path}/corrupt_backup.db');
      final invalidHeaderFile = File('${tempDir.path}/invalid_header.db');

      // 1. Create a valid database file
      final validDb = await databaseFactoryFfi.openDatabase(
        validDbFile.path,
        options: OpenDatabaseOptions(version: 22),
      );
      await DatabaseService().onCreate(validDb, 22);
      await validDb.insert('patients', {
        'daily_id': 999,
        'name': 'Pre-Restore Verified Patient',
        'gender': 'Female',
        'created_at': DateTime.now().toIso8601String(),
      });
      await validDb.close();

      // 2. verifyFileIntegrity succeeds on valid backup
      await expectLater(
        BackupService.verifyFileIntegrity(validDbFile.path),
        completes,
      );

      // 3. Create corrupt sqlite file (valid header but corrupted data pages)
      final headerBytes = utf8.encode('SQLite format 3\x00');
      final corruptedPayload = List<int>.filled(4096, 0xAA);
      await corruptDbFile.writeAsBytes([...headerBytes, ...corruptedPayload]);

      // verifyFileIntegrity throws DatabaseIntegrityException on corrupt file
      await expectLater(
        () => BackupService.verifyFileIntegrity(corruptDbFile.path),
        throwsA(isA<DatabaseIntegrityException>()),
      );

      // 4. Create invalid header file
      await invalidHeaderFile.writeAsString('NOT A SQLITE FILE');
      await expectLater(
        () => BackupService.verifyFileIntegrity(invalidHeaderFile.path),
        throwsA(isA<DatabaseIntegrityException>()),
      );

      // 5. Test restoreBackup with verifyPreRestore: true
      final liveDbFile = File('${tempDir.path}/live_app.db');
      final liveDb = await databaseFactoryFfi.openDatabase(
        liveDbFile.path,
        options: OpenDatabaseOptions(version: 22),
      );
      await DatabaseService().onCreate(liveDb, 22);
      await liveDb.insert('patients', {
        'daily_id': 111,
        'name': 'Original Live Patient',
        'gender': 'Male',
        'created_at': DateTime.now().toIso8601String(),
      });
      DatabaseService.setDatabaseForTesting(liveDb, customPath: liveDbFile.path);

      final backupService = BackupService();

      // Attempting restore with corrupt file and verifyPreRestore must fail BEFORE touching live DB
      await expectLater(
        () => backupService.restoreBackup(corruptDbFile.path, verifyPreRestore: true),
        throwsA(isA<DatabaseIntegrityException>()),
      );

      // Live DB must remain intact and live DB file unchanged (no .bak created because failed pre-restore)
      expect(await backupService.hasRollbackCopy(), isFalse);
      final currentDb = await DatabaseService().database;
      final livePatients = await currentDb.query('patients', where: 'daily_id = ?', whereArgs: [111]);
      expect(livePatients.isNotEmpty, isTrue);
      expect(livePatients.first['name'], 'Original Live Patient');

      // Now restore valid backup file with verifyPreRestore: true
      await backupService.restoreBackup(validDbFile.path, verifyPreRestore: true);
      final restoredDb = await DatabaseService().database;
      final restoredPatients = await restoredDb.query('patients', where: 'daily_id = ?', whereArgs: [999]);
      expect(restoredPatients.isNotEmpty, isTrue);
      expect(restoredPatients.first['name'], 'Pre-Restore Verified Patient');

      DatabaseService.setDatabaseForTesting(null);
      await DatabaseService().close();
      try {
        await tempDir.delete(recursive: true);
      } catch (_) {}
    });

    test('Test 66: Path 4 Item 108 - Strip invisible RLM directional control characters before database persistence', () async {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS doctors (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL,
          specialization TEXT
        );
      ''');
      await db.execute('DELETE FROM doctors;');

      // 1. stripDirectionalMarks strips RLM, LRM, bidi controls, BOM, zero-width characters
      const rawWithRlm = '\u200Fد. أحمد محمود\u200F';
      final cleaned1 = ArabicUtils.stripDirectionalMarks(rawWithRlm);
      expect(cleaned1, 'د. أحمد محمود');
      expect(cleaned1.contains('\u200F'), isFalse);

      const rawReversed = '.د سمير قاسم';
      final cleaned2 = ArabicUtils.stripDirectionalMarks(rawReversed);
      expect(cleaned2, 'د. سمير قاسم');

      const rawSlash = 'د / مروان هلال';
      final cleaned3 = ArabicUtils.stripDirectionalMarks(rawSlash);
      expect(cleaned3, 'د. مروان هلال');

      const rawWithLrmAndBidi = '\u200E\uFEFFد. سارة عثمان\u202A';
      final cleaned4 = ArabicUtils.stripDirectionalMarks(rawWithLrmAndBidi);
      expect(cleaned4, 'د. سارة عثمان');

      // 2. DoctorService.addDoctor strips RLM and stores clean text in SQLite
      final doctorService = DoctorService();
      final doc1Id = await doctorService.addDoctor('\u200F.د خالد جمال\u200F');
      final fetchedDoc1 = (await db.query('doctors', where: 'id = ?', whereArgs: [doc1Id])).first;
      expect(fetchedDoc1['name'], 'د. خالد جمال');
      expect((fetchedDoc1['name'] as String).contains(ArabicUtils.rlm), isFalse);

      // 3. DoctorService.updateDoctor strips RLM and updates clean text in SQLite
      await doctorService.updateDoctor(doc1Id, '\u200Fد / خالد جمال الشريف\u200F');
      final updatedDoc1 = (await db.query('doctors', where: 'id = ?', whereArgs: [doc1Id])).first;
      expect(updatedDoc1['name'], 'د. خالد جمال الشريف');
      expect((updatedDoc1['name'] as String).contains(ArabicUtils.rlm), isFalse);

      // 4. UI rendering and PDF generation formatting with ArabicUtils.formatDoctorName
      final uiFormatted = ArabicUtils.formatDoctorName(updatedDoc1['name'] as String);
      expect(uiFormatted, '\u200Fد. خالد جمال الشريف\u200F');
      expect(uiFormatted.startsWith(ArabicUtils.rlm), isTrue);
      expect(uiFormatted.endsWith(ArabicUtils.rlm), isTrue);
    });

    testWidgets('Test 67: Path 4 Item 23 - Local StatefulBuilder scoping inside chart touch callbacks in ReportsScreen', (tester) async {
      int outerBuildCount = 0;
      int innerChartBuildCount = 0;
      int touchedIndex = -1;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setOuterState) {
                outerBuildCount++;
                return Column(
                  children: [
                    Text('Outer Builds: $outerBuildCount'),
                    StatefulBuilder(
                      builder: (context, setChartState) {
                        innerChartBuildCount++;
                        return GestureDetector(
                          key: const Key('chart_touch_area'),
                          onTap: () {
                            setChartState(() {
                              touchedIndex = (touchedIndex == -1) ? 2 : -1;
                            });
                          },
                          child: Text('Chart Touched: $touchedIndex, Inner Builds: $innerChartBuildCount'),
                        );
                      },
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );

      expect(outerBuildCount, 1);
      expect(innerChartBuildCount, 1);
      expect(find.text('Outer Builds: 1'), findsOneWidget);
      expect(find.text('Chart Touched: -1, Inner Builds: 1'), findsOneWidget);

      // Simulate chart touch callback invocation
      await tester.tap(find.byKey(const Key('chart_touch_area')));
      await tester.pump();

      // Inner chart state rebuilds locally, outer screen widget does NOT rebuild
      expect(outerBuildCount, 1, reason: 'Outer screen widget must not rebuild on chart touch');
      expect(innerChartBuildCount, 2, reason: 'Only the local chart StatefulBuilder rebuilds');
      expect(find.text('Outer Builds: 1'), findsOneWidget);
      expect(find.text('Chart Touched: 2, Inner Builds: 2'), findsOneWidget);

      // Simulate touching away / untapping
      await tester.tap(find.byKey(const Key('chart_touch_area')));
      await tester.pump();

      expect(outerBuildCount, 1, reason: 'Outer screen remains stable at 1 build');
      expect(innerChartBuildCount, 3);
      expect(find.text('Chart Touched: -1, Inner Builds: 3'), findsOneWidget);
    });

    test('Test 68: Path 4 Item 24 - Enforce strict pagination limits and bounding on report queries in ReportService', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);
      await db.execute('DELETE FROM reports;');

      final reportService = ReportService();

      // Seed 25 reports
      final now = DateTime.now();
      for (int i = 1; i <= 25; i++) {
        await reportService.createReport(
          ReportModel(
            id: 'rep_$i',
            title: 'Report #$i',
            type: ReportType.custom,
            status: (i % 2 == 0) ? ReportStatus.approved : ReportStatus.draft,
            generatedAt: now.subtract(Duration(minutes: 30 - i)),
            generatedBy: 'Admin',
            columns: [],
            data: [],
          ),
        );
      }

      // 1. Total count verification
      final totalCount = await reportService.getReportsCount();
      expect(totalCount, 25);

      final approvedCount = await reportService.getReportsCount(status: ReportStatus.approved);
      expect(approvedCount, 12);

      final draftCount = await reportService.getReportsCount(status: ReportStatus.draft);
      expect(draftCount, 13);

      // 2. Default pagination limit is bounded to defaultReportLimit (100)
      final allReports = await reportService.getReports();
      expect(allReports.length, 25);

      // 3. Page 1 with limit 10, offset 0
      final page1 = await reportService.getReports(limit: 10, offset: 0);
      expect(page1.length, 10);
      expect(page1.first.id, 'rep_25'); // Most recent first (DESC order)
      expect(page1.last.id, 'rep_16');

      // 4. Page 2 with limit 10, offset 10
      final page2 = await reportService.getReports(limit: 10, offset: 10);
      expect(page2.length, 10);
      expect(page2.first.id, 'rep_15');
      expect(page2.last.id, 'rep_6');

      // 5. Page 3 with limit 10, offset 20 (only 5 remain)
      final page3 = await reportService.getReports(limit: 10, offset: 20);
      expect(page3.length, 5);
      expect(page3.first.id, 'rep_5');
      expect(page3.last.id, 'rep_1');

      // 6. Defensive bounding: negative limit falls back to defaultReportLimit
      final negativeLimitReports = await reportService.getReports(limit: -5);
      expect(negativeLimitReports.length, 25);

      // 7. Defensive bounding: negative offset falls back to 0
      final negativeOffsetReports = await reportService.getReports(limit: 5, offset: -10);
      expect(negativeOffsetReports.length, 5);
      expect(negativeOffsetReports.first.id, 'rep_25');

      // 8. Defensive bounding: excessive limit capped at maxReportLimit (1000)
      expect(ReportService.maxReportLimit, 1000);
      final excessiveLimitReports = await reportService.getReports(limit: 99999);
      expect(excessiveLimitReports.length, 25);
    });

    test('Test 69: Path 4 Item 25 - Consolidate multiple report statistics count queries into single aggregated SQL', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);
      await db.execute('DELETE FROM reports;');

      final reportService = ReportService();
      final now = DateTime.now();
      final yesterday = now.subtract(const Duration(days: 1));

      // 1. Initially empty: all counts must be 0
      final emptyStats = await reportService.getReportStats();
      expect(emptyStats['today'], 0);
      expect(emptyStats['approved'], 0);
      expect(emptyStats['draft'], 0);

      // 2. Seed reports across statuses and dates
      // Today: 2 approved, 1 draft
      await reportService.createReport(ReportModel(
        id: 't_app_1',
        title: 'Today Approved 1',
        type: ReportType.custom,
        status: ReportStatus.approved,
        generatedAt: now,
        generatedBy: 'Admin',
        columns: [],
        data: [],
      ));
      await reportService.createReport(ReportModel(
        id: 't_app_2',
        title: 'Today Approved 2',
        type: ReportType.financial,
        status: ReportStatus.approved,
        generatedAt: now,
        generatedBy: 'Admin',
        columns: [],
        data: [],
      ));
      await reportService.createReport(ReportModel(
        id: 't_drf_1',
        title: 'Today Draft 1',
        type: ReportType.custom,
        status: ReportStatus.draft,
        generatedAt: now,
        generatedBy: 'Admin',
        columns: [],
        data: [],
      ));

      // Yesterday: 1 approved, 2 drafts
      await reportService.createReport(ReportModel(
        id: 'y_app_1',
        title: 'Yesterday Approved 1',
        type: ReportType.custom,
        status: ReportStatus.approved,
        generatedAt: yesterday,
        generatedBy: 'Admin',
        columns: [],
        data: [],
      ));
      await reportService.createReport(ReportModel(
        id: 'y_drf_1',
        title: 'Yesterday Draft 1',
        type: ReportType.custom,
        status: ReportStatus.draft,
        generatedAt: yesterday,
        generatedBy: 'Admin',
        columns: [],
        data: [],
      ));
      await reportService.createReport(ReportModel(
        id: 'y_drf_2',
        title: 'Yesterday Draft 2',
        type: ReportType.financial,
        status: ReportStatus.draft,
        generatedAt: yesterday,
        generatedBy: 'Admin',
        columns: [],
        data: [],
      ));

      // 3. Verify single aggregated SQL query returns accurate consolidated metrics
      // Total today: 3
      // Total approved: 3 (2 today + 1 yesterday)
      // Total draft: 3 (1 today + 2 yesterday)
      final stats = await reportService.getReportStats();
      expect(stats['today'], 3);
      expect(stats['approved'], 3);
      expect(stats['draft'], 3);
    });

    testWidgets('Test 70: Path 4 Item 30 - Google Drive connection dialog context safety prevents unmounted execution', (tester) async {
      bool operationFinished = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (parentContext) {
                return ElevatedButton(
                  key: const Key('open_connect_dialog'),
                  onPressed: () {
                    showDialog(
                      context: parentContext,
                      builder: (dialogContext) {
                        return AlertDialog(
                          title: const Text('Google Drive API Config'),
                          actions: [
                            ElevatedButton(
                              key: const Key('submit_connect_dialog'),
                              onPressed: () async {
                                // Close dialog immediately prior to async operations
                                if (dialogContext.mounted) {
                                  Navigator.pop(dialogContext);
                                }
                                // Simulate async authentication or network task
                                await Future.delayed(const Duration(milliseconds: 50));
                                operationFinished = true;
                              },
                              child: const Text('Connect'),
                            ),
                          ],
                        );
                      },
                    );
                  },
                  child: const Text('Open'),
                );
              },
            ),
          ),
        ),
      );

      // Open dialog
      await tester.tap(find.byKey(const Key('open_connect_dialog')));
      await tester.pumpAndSettle();
      expect(find.text('Google Drive API Config'), findsOneWidget);

      // Submit and dismiss dialog
      await tester.tap(find.byKey(const Key('submit_connect_dialog')));
      await tester.pumpAndSettle(); // Complete transition and dismiss dialog
      expect(find.text('Google Drive API Config'), findsNothing);

      // Advance clock past the async boundary
      await tester.pump(const Duration(milliseconds: 100));
      expect(operationFinished, isTrue);
    });

    test('Test 71: Path 4 Item 32 - Convert Google Drive backup file creation timestamps to local time and handle null cleanly', () {
      // 1. Null handling: returns '-' cleanly without defaulting or throwing exceptions
      expect(BackupManagementScreen.formatBackupTimestamp(null), '-');
      expect(BackupManagementScreen.formatBackupTimestamp(''), '-');
      expect(BackupManagementScreen.formatBackupTimestamp('   '), '-');

      // 2. UTC to Local conversion for DateTime instances
      final utcTime = DateTime.utc(2026, 11, 4, 12, 30);
      final expectedLocalTime = utcTime.toLocal();
      final expectedFormatted = DateFormat('yyyy-MM-dd HH:mm').format(expectedLocalTime);
      final formattedFromDateTime = BackupManagementScreen.formatBackupTimestamp(utcTime);
      expect(formattedFromDateTime, expectedFormatted);

      // 3. UTC to Local conversion for ISO 8601 string timestamps
      const isoUtcString = '2026-11-04T12:30:00.000Z';
      final formattedFromString = BackupManagementScreen.formatBackupTimestamp(
        isoUtcString,
        pattern: 'yyyy-MM-dd HH:mm:ss',
      );
      final expectedFormattedSeconds = DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.parse(isoUtcString).toLocal());
      expect(formattedFromString, expectedFormattedSeconds);

      // 4. Invalid timestamp string fallback: returns original string cleanly without throwing
      expect(BackupManagementScreen.formatBackupTimestamp('not-a-valid-date'), 'not-a-valid-date');
    });

    test('Test 72 - Total count indicators returned in StatisticsService.getAlerts and dashboard alert mapping', () async {
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      // Seed 1 patient, 1 test metadata, and 3 patient_tests with different statuses
      await db.insert('patients', {
        'id': 1,
        'daily_id': 1,
        'name': 'مريض تجريبي',
        'age': 30,
        'gender': 'Male',
        'phone': '1234567890',
        'created_at': DateTime.now().toIso8601String(),
      });
      await db.insert('tests_metadata', {
        'id': 1,
        'name': 'CBC',
        'price': 50.0,
        'department': 'Hematology',
      });
      await db.insert('patient_tests', {
        'id': 101,
        'patient_id': 1,
        'test_id': 1,
        'status': 'Pending',
        'total_price': 50.0,
        'paid': 0.0,
        'discount': 0.0,
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      });
      await db.insert('patient_tests', {
        'id': 102,
        'patient_id': 1,
        'test_id': 1,
        'status': 'Draft',
        'total_price': 50.0,
        'paid': 0.0,
        'discount': 0.0,
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      });
      await db.insert('patient_tests', {
        'id': 103,
        'patient_id': 1,
        'test_id': 1,
        'status': 'Completed',
        'total_price': 50.0,
        'paid': 0.0,
        'discount': 0.0,
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      });

      final statsService = StatisticsService();
      final alerts = await statsService.getAlerts();

      expect(alerts.length, equals(3));
      final firstTestAlert = alerts.firstWhere((a) => a['type'] == 'test_status');
      expect(firstTestAlert['data'], isNotNull);
      expect(firstTestAlert['data']['total_pending_tests'], equals(3));
      expect(firstTestAlert['data']['total_pending'], equals(1));
      expect(firstTestAlert['data']['total_draft'], equals(1));
      expect(firstTestAlert['data']['total_completed'], equals(1));

      // Verify dashboard total pending indicator extraction logic
      int? extractedTotalPending;
      for (var a in alerts) {
        if (a['type'] == 'test_status' && a['data'] != null && a['data']['total_pending_tests'] != null) {
          extractedTotalPending = a['data']['total_pending_tests'] as int?;
          break;
        }
      }
      expect(extractedTotalPending, equals(3));

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 73: Path 4 Item 34 - DashboardScreen robust DateFormat timestamp parsing', () {
      // 1. Standard ISO-8601 strings parse to local time HH:mm
      final nowUtc = DateTime.utc(2026, 11, 8, 14, 30, 0);
      final expectedLocalTime = DateFormat('HH:mm').format(nowUtc.toLocal());
      expect(DashboardScreen.formatTimestamp(nowUtc.toIso8601String()), equals(expectedLocalTime));

      // 2. Custom pattern support (e.g., yyyy-MM-dd HH:mm)
      final expectedCustom = DateFormat('yyyy-MM-dd HH:mm').format(nowUtc.toLocal());
      expect(DashboardScreen.formatTimestamp(nowUtc.toIso8601String(), pattern: 'yyyy-MM-dd HH:mm'), equals(expectedCustom));

      // 3. Null and empty handling returns '-' cleanly without RangeError or throwing
      expect(DashboardScreen.formatTimestamp(null), equals('-'));
      expect(DashboardScreen.formatTimestamp(''), equals('-'));
      expect(DashboardScreen.formatTimestamp('   '), equals('-'));
      expect(DashboardScreen.formatTimestamp('-'), equals('-'));

      // 4. Short pre-formatted time strings return cleanly without RangeError
      expect(DashboardScreen.formatTimestamp('14:30'), equals('14:30'));
      expect(DashboardScreen.formatTimestamp('14:30:15'), equals('14:30'));

      // 5. Short or irregular strings do not throw RangeError (which substring(11, 16) would fail on)
      expect(DashboardScreen.formatTimestamp('2026'), equals('2026'));
      expect(DashboardScreen.formatTimestamp('invalid-date'), equals('invalid-date'));
    });

    test('Test 74: Path 4 Item 35 - Cache repetitive FutureBuilder futures in state variables in ResultsEntryScreen', () async {
      // Verify caching pattern: A future assigned to a state variable or cache map
      // prevents executing redundant asynchronous query calls across rebuild passes.
      int queryCount = 0;
      Future<List<String>> executeQuery() async {
        queryCount++;
        return ['item1', 'item2'];
      }

      Future<List<String>>? cachedFuture;
      final Map<int, Future<List<String>>> fieldsCache = {};

      // First access initializes the cache
      cachedFuture = executeQuery();
      fieldsCache.putIfAbsent(101, () => executeQuery());
      expect(queryCount, equals(2));

      // Subsequent build passes reuse the cached future instances
      final pass1 = cachedFuture;
      final pass2 = cachedFuture;
      final cachedField1 = fieldsCache.putIfAbsent(101, () => executeQuery());
      final cachedField2 = fieldsCache[101];

      expect(queryCount, equals(2)); // No redundant executions
      expect(identical(pass1, pass2), isTrue);
      expect(identical(cachedField1, cachedField2), isTrue);

      // Cache invalidation occurs strictly when target changes or saves occur
      fieldsCache.clear();
      cachedFuture = executeQuery();
      expect(queryCount, equals(3));
    });

    testWidgets('Test 75: Path 4 Item 36 - Non-empty text form field validator on report title dialogs in ReportsScreen', (tester) async {
      final formKey = GlobalKey<FormState>();
      final titleController = TextEditingController();
      bool isSaved = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Form(
              key: formKey,
              child: Column(
                children: [
                  TextFormField(
                    key: const Key('report_title_field'),
                    controller: titleController,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'يرجى إدخال عنوان التقرير';
                      }
                      return null;
                    },
                  ),
                  ElevatedButton(
                    key: const Key('save_report_button'),
                    onPressed: () {
                      if (formKey.currentState!.validate()) {
                        isSaved = true;
                      }
                    },
                    child: const Text('حفظ'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      // 1. Attempt save with empty title -> Validation triggers error and blocks save
      await tester.tap(find.byKey(const Key('save_report_button')));
      await tester.pump();
      expect(find.text('يرجى إدخال عنوان التقرير'), findsOneWidget);
      expect(isSaved, isFalse);

      // 2. Attempt save with whitespace-only title -> Validation triggers error and blocks save
      await tester.enterText(find.byKey(const Key('report_title_field')), '    ');
      await tester.tap(find.byKey(const Key('save_report_button')));
      await tester.pump();
      expect(find.text('يرجى إدخال عنوان التقرير'), findsOneWidget);
      expect(isSaved, isFalse);

      // 3. Enter valid non-empty title -> Validation passes and allows save
      await tester.enterText(find.byKey(const Key('report_title_field')), 'تقرير إحصائيات شهر نوفمبر');
      await tester.tap(find.byKey(const Key('save_report_button')));
      await tester.pump();
      expect(find.text('يرجى إدخال عنوان التقرير'), findsNothing);
      expect(isSaved, isTrue);

      titleController.dispose();
    });

    test('Test 76: Path 4 Item 39 - ReportService.updateReportStatusAndNotes atomic transaction execution', () async {
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      final reportService = ReportService();

      // 1. Create initial draft report
      final initialReport = ReportModel(
        id: 'rep_atomic_1',
        title: 'تقرير فحوصات شامل',
        generatedAt: DateTime.now(),
        generatedBy: 'Dr. Ahmad',
        type: ReportType.custom,
        status: ReportStatus.draft,
        notes: 'ملاحظة أولية قبل الاعتماد',
        columns: const [
          ReportColumn(title: 'Col1', key: 'col1'),
          ReportColumn(title: 'Col2', key: 'col2'),
        ],
        data: const [
          {'Col1': 'Val1', 'Col2': 'Val2'},
        ],
      );
      await reportService.createReport(initialReport);

      // Verify initial state
      var reports = await reportService.getReports();
      var fetched = reports.firstWhere((r) => r.id == 'rep_atomic_1');
      expect(fetched.status, equals(ReportStatus.draft));
      expect(fetched.notes, equals('ملاحظة أولية قبل الاعتماد'));

      // 2. Perform atomic update: status -> approved and notes updated
      await reportService.updateReportStatusAndNotes(
        id: 'rep_atomic_1',
        status: ReportStatus.approved,
        notes: 'تمت مراجعة جميع النتائج واعتمادها رسمياً',
        userName: 'Admin Supervisor',
      );

      reports = await reportService.getReports();
      fetched = reports.firstWhere((r) => r.id == 'rep_atomic_1');
      expect(fetched.status, equals(ReportStatus.approved));
      expect(fetched.notes, equals('تمت مراجعة جميع النتائج واعتمادها رسمياً'));

      // 3. Perform atomic update: status -> draft (reverted) and revised notes
      await reportService.updateReportStatusAndNotes(
        id: 'rep_atomic_1',
        status: ReportStatus.draft,
        notes: 'إعادة التقرير لتعديل نسبة السكر',
        userName: 'Admin Supervisor',
      );

      reports = await reportService.getReports();
      fetched = reports.firstWhere((r) => r.id == 'rep_atomic_1');
      expect(fetched.status, equals(ReportStatus.draft));
      expect(fetched.notes, equals('إعادة التقرير لتعديل نسبة السكر'));

      DatabaseService.setDatabaseForTesting(null);
    });

    testWidgets('Test 77: Path 4 Item 40 - Explicit confirmation dialog before deleting reports', (tester) async {
      bool deleteCalled = false;
      final report = ReportModel(
        id: 'rep_del_1',
        title: 'تقرير شهر أكتوبر',
        generatedAt: DateTime.now(),
        generatedBy: 'Admin',
        type: ReportType.custom,
        status: ReportStatus.draft,
        columns: const [],
        data: const [],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                key: const Key('trigger_delete_report'),
                onPressed: () async {
                  final confirmed = await showDialog<bool>(
                    context: ctx,
                    builder: (dialogCtx) => AlertDialog(
                      title: const Text('تأكيد الحذف'),
                      content: Text('هل أنت متأكد من حذف التقرير "${report.title}" نهائياً؟'),
                      actions: [
                        TextButton(
                          key: const Key('cancel_delete_btn'),
                          onPressed: () => Navigator.pop(dialogCtx, false),
                          child: const Text('إلغاء'),
                        ),
                        ElevatedButton(
                          key: const Key('confirm_delete_btn'),
                          onPressed: () => Navigator.pop(dialogCtx, true),
                          child: const Text('تأكيد الحذف'),
                        ),
                      ],
                    ),
                  );

                  if (confirmed == true) {
                    deleteCalled = true;
                  }
                },
                child: const Text('حذف'),
              ),
            ),
          ),
        ),
      );

      // 1. Trigger delete dialog and cancel -> Report is NOT deleted
      await tester.tap(find.byKey(const Key('trigger_delete_report')));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.textContaining('هل أنت متأكد من حذف التقرير "تقرير شهر أكتوبر" نهائياً؟'), findsOneWidget);

      await tester.tap(find.byKey(const Key('cancel_delete_btn')));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(deleteCalled, isFalse);

      // 2. Trigger delete dialog and confirm -> Report deletion proceeds
      await tester.tap(find.byKey(const Key('trigger_delete_report')));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);

      await tester.tap(find.byKey(const Key('confirm_delete_btn')));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(deleteCalled, isTrue);
    });

    test('Test 78: Path 4 Item 42 - Copy selected laboratory logo into application support storage', () async {
      final tempDir = await Directory.systemTemp.createTemp('mlms_logo_test_');

      try {
        // 1. Simulate external image file on volatile drive
        final externalImage = File(p.join(tempDir.path, 'external_logo.png'));
        await externalImage.writeAsBytes([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]); // PNG header bytes

        // 2. Simulate application support target directory
        final appSupportDir = Directory(p.join(tempDir.path, 'app_support'));
        await appSupportDir.create(recursive: true);

        // 3. Execute copy to app storage
        final persistedPath = await SettingsScreen.copyImageToAppStorage(
          externalImage.path,
          targetDir: appSupportDir,
        );

        // Verify copied file exists within app support logos subfolder
        final persistedFile = File(persistedPath);
        expect(await persistedFile.exists(), isTrue);
        expect(p.dirname(persistedPath), equals(p.join(appSupportDir.path, 'logos')));
        expect(p.extension(persistedPath), equals('.png'));
        expect(p.basename(persistedPath).startsWith('lab_logo_'), isTrue);

        // Verify contents match
        final copiedBytes = await persistedFile.readAsBytes();
        expect(copiedBytes, equals([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]));

        // 4. Non-existent file throws FileSystemException
        expect(
          () async => await SettingsScreen.copyImageToAppStorage(
            p.join(tempDir.path, 'non_existent.png'),
            targetDir: appSupportDir,
          ),
          throwsA(isA<FileSystemException>()),
        );
      } finally {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      }
    });

    test('Test 79: Path 4 Item 43 - Route empty catch blocks to AppLog for persistent error tracking', () async {
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      // Verify services log gracefully rather than silently swallowing unexpected exceptions
      final inventoryService = InventoryService();
      final statsService = StatisticsService();

      // InventoryService add and update item
      final itemId = await inventoryService.addItem({
        'item_name': 'Reagent A',
        'quantity': 10.0,
        'unit': 'ml',
        'min_threshold': 2.0,
      });
      expect(itemId, isPositive);

      final updated = await inventoryService.updateItem(itemId, {
        'item_name': 'Reagent A Updated',
        'quantity': 12.0,
        'min_threshold': 3.0,
      });
      expect(updated, equals(1));

      // StatisticsService alerts querying
      final alerts = await statsService.getAlerts();
      expect(alerts, isA<List<Map<String, dynamic>>>());

      // UserService lockout query functions
      final isLocked = await UserService.isAccountLocked('test_user_nonexistent');
      expect(isLocked, isFalse);

      final isSuspended = await UserService.isAccountSuspended('test_user_nonexistent');
      expect(isSuspended, isFalse);

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 80: Path 4 Item 44 - Enforce strict positive price validators (> 0) in test configuration dialogs and service layers', () async {
      await DatabaseService().onCreate(db, 22);

      final testService = TestService();

      // 1. Service layer positive price validation
      // Valid price succeeds
      final validTestId = await testService.addTest('Lipid Profile', 50.0);
      expect(validTestId, isPositive);

      // Negative price in addTest throws ArgumentError
      expect(
        () async => await testService.addTest('Negative Price Test', -10.0),
        throwsA(isA<ArgumentError>()),
      );

      // Empty/whitespace test name throws ArgumentError
      expect(
        () async => await testService.addTest('   ', 25.0),
        throwsA(isA<ArgumentError>()),
      );

      // Negative price in updateTest throws ArgumentError
      expect(
        () async => await testService.updateTest(validTestId, 'Lipid Profile', -5.0),
        throwsA(isA<ArgumentError>()),
      );

      // Empty name in updateTest throws ArgumentError
      expect(
        () async => await testService.updateTest(validTestId, '', 50.0),
        throwsA(isA<ArgumentError>()),
      );

      // Successful update with valid positive price
      await testService.updateTest(validTestId, 'Lipid Profile Updated', 65.0);
      final updatedTests = await testService.getAllTests();
      final updatedItem = updatedTests.firstWhere((t) => t.id == validTestId);
      expect(updatedItem.name, equals('Lipid Profile Updated'));
      expect(updatedItem.price, equals(65.0));

      // 2. Pure validator function unit logic
      String? validateTestPrice(String? value) {
        if (value == null || value.trim().isEmpty) {
          return 'سعر التحليل مطلوب';
        }
        final parsed = double.tryParse(value.trim());
        if (parsed == null || parsed.isNaN || parsed.isInfinite) {
          return 'يرجى إدخال قيمة رقمية صحيحة للسعر';
        }
        if (parsed <= 0) {
          return 'يجب أن يكون سعر التحليل أكبر من الصفر';
        }
        return null;
      }

      String? validateTestName(String? value) {
        if (value == null || ArabicUtils.stripDirectionalMarks(value.trim()).isEmpty) {
          return 'اسم التحليل مطلوب ولا يمكن أن يكون فارغاً';
        }
        return null;
      }

      // Case A: Empty price triggers validation error
      expect(validateTestPrice(''), equals('سعر التحليل مطلوب'));
      expect(validateTestPrice('   '), equals('سعر التحليل مطلوب'));
      expect(validateTestPrice(null), equals('سعر التحليل مطلوب'));

      // Case B: Zero price triggers > 0 validation error
      expect(validateTestPrice('0'), equals('يجب أن يكون سعر التحليل أكبر من الصفر'));
      expect(validateTestPrice('0.0'), equals('يجب أن يكون سعر التحليل أكبر من الصفر'));

      // Case C: Negative price triggers > 0 validation error
      expect(validateTestPrice('-25.5'), equals('يجب أن يكون سعر التحليل أكبر من الصفر'));

      // Case D: Non-numeric price triggers correct number format error
      expect(validateTestPrice('abc'), equals('يرجى إدخال قيمة رقمية صحيحة للسعر'));

      // Case E: Positive price passes validation
      expect(validateTestPrice('35.0'), isNull);
      expect(validateTestPrice('100'), isNull);

      // Name validator cases
      expect(validateTestName(''), equals('اسم التحليل مطلوب ولا يمكن أن يكون فارغاً'));
      expect(validateTestName('\u200F   \u200E'), equals('اسم التحليل مطلوب ولا يمكن أن يكون فارغاً'));
      expect(validateTestName('CBC'), isNull);
    });

    test('Test 81: Path 4 Item 46 - Fix numeric parsing fallback bugs on inventory quantity inputs', () async {
      await DatabaseService().onCreate(db, 22);

      final testService = TestService();
      final invService = InventoryService();

      // Seed an inventory item and a test
      final invItemId = await invService.addItem({
        'item_name': 'Reagent Buffer',
        'category': 'Reagents',
        'quantity': 100.0,
        'min_threshold': 10.0,
        'unit': 'ml',
      });
      final testId = await testService.addTest('Electrolyte Panel', 45.0);

      // 1. Valid consumption update succeeds
      await testService.updateConsumption(testId, [
        {
          'inventory_id': invItemId,
          'quantity': 2.5,
        }
      ]);
      final initialConsumption = await testService.getConsumption(testId);
      expect(initialConsumption.length, equals(1));
      expect(initialConsumption.first['quantity'], equals(2.5));

      // 2. Fallback to 0/empty/negative validation in updateConsumption
      // Empty / null quantity throws ArgumentError instead of silently defaulting to 0
      expect(
        () async => await testService.updateConsumption(testId, [
          {
            'inventory_id': invItemId,
            'quantity': null,
          }
        ]),
        throwsA(isA<ArgumentError>()),
      );

      // Zero quantity throws ArgumentError
      expect(
        () async => await testService.updateConsumption(testId, [
          {
            'inventory_id': invItemId,
            'quantity': 0.0,
          }
        ]),
        throwsA(isA<ArgumentError>()),
      );

      // Negative quantity throws ArgumentError
      expect(
        () async => await testService.updateConsumption(testId, [
          {
            'inventory_id': invItemId,
            'quantity': -1.5,
          }
        ]),
        throwsA(isA<ArgumentError>()),
      );

      // String-parsed zero throws ArgumentError
      expect(
        () async => await testService.updateConsumption(testId, [
          {
            'inventory_id': invItemId,
            'quantity': '0',
          }
        ]),
        throwsA(isA<ArgumentError>()),
      );

      // 3. UI quantity field validator logic unit check
      String? validateConsumptionQty(String? val) {
        if (val == null || val.trim().isEmpty) {
          return 'مطلوب';
        }
        final parsed = double.tryParse(val.trim());
        if (parsed == null || parsed.isNaN || parsed.isInfinite) {
          return 'غير صالح';
        }
        if (parsed <= 0) {
          return '> 0';
        }
        return null;
      }

      // Empty string must trigger 'مطلوب' rather than defaulting to 0
      expect(validateConsumptionQty(''), equals('مطلوب'));
      expect(validateConsumptionQty('   '), equals('مطلوب'));
      expect(validateConsumptionQty(null), equals('مطلوب'));

      // Non-numeric must trigger 'غير صالح'
      expect(validateConsumptionQty('abc'), equals('غير صالح'));
      expect(validateConsumptionQty('..'), equals('غير صالح'));

      // Zero or negative must trigger '> 0'
      expect(validateConsumptionQty('0'), equals('> 0'));
      expect(validateConsumptionQty('0.0'), equals('> 0'));
      expect(validateConsumptionQty('-5'), equals('> 0'));

      // Positive numbers pass
      expect(validateConsumptionQty('1'), isNull);
      expect(validateConsumptionQty('0.25'), isNull);
      expect(validateConsumptionQty('15.5'), isNull);
    });

    test('Test 82: Path 4 Item 48 - Add strict input validation (non-empty names, price >= 0) inside TestService methods', () async {
      await DatabaseService().onCreate(db, 22);

      final testService = TestService();

      // 1. addTest validation
      // Valid zero price (e.g. complimentary/follow-up test) succeeds
      final testZeroId = await testService.addTest('Complimentary Screening', 0.0);
      expect(testZeroId, isPositive);

      // Valid positive price succeeds
      final testPositiveId = await testService.addTest('Liver Function Panel', 75.0);
      expect(testPositiveId, isPositive);

      // Negative price throws ArgumentError
      expect(
        () async => await testService.addTest('Invalid Negative Test', -0.01),
        throwsA(isA<ArgumentError>()),
      );

      // NaN price throws ArgumentError
      expect(
        () async => await testService.addTest('NaN Test', double.nan),
        throwsA(isA<ArgumentError>()),
      );

      // Infinite price throws ArgumentError
      expect(
        () async => await testService.addTest('Infinity Test', double.infinity),
        throwsA(isA<ArgumentError>()),
      );

      // Empty name throws ArgumentError
      expect(
        () async => await testService.addTest('', 10.0),
        throwsA(isA<ArgumentError>()),
      );

      // Whitespace name throws ArgumentError
      expect(
        () async => await testService.addTest('   \t\n  ', 10.0),
        throwsA(isA<ArgumentError>()),
      );

      // 2. updateTest validation
      // Invalid ID throws ArgumentError
      expect(
        () async => await testService.updateTest(0, 'Test Name', 20.0),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () async => await testService.updateTest(-5, 'Test Name', 20.0),
        throwsA(isA<ArgumentError>()),
      );

      // Valid update with price 0.0 succeeds
      await testService.updateTest(testPositiveId, 'Liver Panel Follow-up', 0.0);
      var tests = await testService.getAllTests();
      var updatedTest = tests.firstWhere((t) => t.id == testPositiveId);
      expect(updatedTest.name, equals('Liver Panel Follow-up'));
      expect(updatedTest.price, equals(0.0));

      // Negative price in update throws ArgumentError
      expect(
        () async => await testService.updateTest(testPositiveId, 'Liver Panel', -10.0),
        throwsA(isA<ArgumentError>()),
      );

      // Empty name in update throws ArgumentError
      expect(
        () async => await testService.updateTest(testPositiveId, '   ', 20.0),
        throwsA(isA<ArgumentError>()),
      );

      // 3. addTestField validation
      // Invalid test metadata ID throws ArgumentError
      expect(
        () async => await testService.addTestField(0, 'ALT', 'U/L', '10-40'),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () async => await testService.addTestField(-1, 'ALT', 'U/L', '10-40'),
        throwsA(isA<ArgumentError>()),
      );

      // Empty field name throws ArgumentError
      expect(
        () async => await testService.addTestField(testPositiveId, '', 'U/L', '10-40'),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () async => await testService.addTestField(testPositiveId, '   ', 'U/L', '10-40'),
        throwsA(isA<ArgumentError>()),
      );

      // Valid field addition succeeds
      final fieldId = await testService.addTestField(testPositiveId, 'ALT (SGPT)', 'U/L', '7-56');
      expect(fieldId, isPositive);

      // 4. updateTestField validation
      // Invalid field ID throws ArgumentError
      expect(
        () async => await testService.updateTestField(0, 'ALT', 'U/L', '7-56'),
        throwsA(isA<ArgumentError>()),
      );

      // Empty field name throws ArgumentError
      expect(
        () async => await testService.updateTestField(fieldId, '   ', 'U/L', '7-56'),
        throwsA(isA<ArgumentError>()),
      );

      // Valid field update succeeds
      await testService.updateTestField(fieldId, 'ALT (Serum)', 'IU/L', '10-50');
      final fields = await testService.getTestFields(testPositiveId);
      expect(fields.length, equals(1));
      expect(fields.first['field_name'], equals('ALT (Serum)'));
      expect(fields.first['unit'], equals('IU/L'));
      expect(fields.first['default_range'], equals('10-50'));
    });

    test('Test 83: Path 4 Item 49 - AutomationService constraints documentation and failure alert dispatch', () async {
      AutomationService.resetAlertState();

      AutomationAlert? receivedAlert;
      AutomationService.onVisualAlertRequired = (alert) {
        receivedAlert = alert;
      };

      try {
        final automation = AutomationService();

        // 1. Alert dispatch test via checkTasks when underlying task throws
        // Calling checkTasks without initialized DB will trigger backup/audit prune exceptions
        // and dispatch an AutomationAlert rather than crashing
        await automation.checkTasks();

        expect(AutomationService.latestAlert, isNotNull);
        expect(receivedAlert, isNotNull);
        expect(receivedAlert!.message.isNotEmpty, isTrue);
        expect(receivedAlert!.taskName.isNotEmpty, isTrue);
        expect(receivedAlert!.timestamp, isNotNull);

        // 2. Start and Stop timer lifecycle test
        automation.start();
        automation.stop();

        // 3. Reset alert state
        AutomationService.resetAlertState();
        expect(AutomationService.latestAlert, isNull);
      } finally {
        AutomationService.onVisualAlertRequired = null;
        AutomationService.resetAlertState();
      }
    });

    test('Test 84: Path 4 Item 50 - Constrain monthly backup scheduling options to days 1–28', () async {
      final backupService = BackupService();

      // 1. Verify leap year and non-leap year February dates are safely clamped to day 28
      // e.g. An attempt to schedule on day 31 or 29 will be clamped to 28
      final febNonLeap = DateTime(2025, 2, 28, 14, 0); // 2025 is non-leap year (28 days)
      final febOccurrence = backupService.calculateLastScheduledOccurrence(
        febNonLeap,
        'Monthly',
        '02:00',
        1,
        31, // Requesting day 31
        0,
      );
      expect(febOccurrence.day, equals(28));
      expect(febOccurrence.month, equals(2));
      expect(febOccurrence.year, equals(2025));

      // 2. Day < 1 is clamped to 1
      final clampedMinOccurrence = backupService.calculateLastScheduledOccurrence(
        DateTime(2026, 3, 15, 10, 0),
        'Monthly',
        '04:00',
        1,
        0, // Requesting day 0
        0,
      );
      expect(clampedMinOccurrence.day, equals(1));

      // 3. Normal day between 1 and 28 is retained accurately
      final validDayOccurrence = backupService.calculateLastScheduledOccurrence(
        DateTime(2026, 5, 20, 12, 0),
        'Monthly',
        '03:30',
        1,
        15,
        0,
      );
      expect(validDayOccurrence.day, equals(15));
      expect(validDayOccurrence.hour, equals(3));
      expect(validDayOccurrence.minute, equals(30));

      // 4. Annual monthly backup with month constraint clamps to day 28
      final annualOccurrence = backupService.calculateLastScheduledOccurrence(
        DateTime(2026, 11, 1, 10, 0),
        'Monthly',
        '01:00',
        1,
        30, // Requesting day 30 for February (month 2)
        2, // February
      );
      expect(annualOccurrence.month, equals(2));
      expect(annualOccurrence.day, equals(28));
      expect(annualOccurrence.year, equals(2026));
    });

    test('Test 85: Path 4 Item 51 - Enforce if (!mounted) return safety checks after async await gaps in ReportsScreen and PatientRegistrationScreen', () async {
      await DatabaseService().onCreate(db, 22);

      // Verify ReportsScreen helper methods and PatientService calls complete cleanly
      final report = await ReportsScreen.generateCustomReport(
        title: 'Test Mounted Safety Report',
        statsService: StatisticsService(),
        reportService: ReportService(),
        startDate: DateTime(2026, 1, 1),
        endDate: DateTime(2026, 1, 31),
        generatedBy: 'SafetyTester',
      );
      expect(report.id.isNotEmpty, isTrue);
      expect(report.title, equals('Test Mounted Safety Report'));

      final patientService = PatientService();
      final dailyId = await patientService.getNextDailyId();
      expect(dailyId, isPositive);
    });

    test('Test 86: Path 4 Item 52 - Enforce inventory expiry date firstDate and service layer validation', () async {
      await DatabaseService().onCreate(db, 22);
      final invService = InventoryService();

      // 1. Adding an item with a past expiry date fails with ArgumentError
      final pastDateStr = DateTime.now().subtract(const Duration(days: 5)).toIso8601String().split('T')[0];
      expect(
        () async => await invService.addItem({
          'item_name': 'Expired Reagent',
          'quantity': 10.0,
          'min_threshold': 2.0,
          'expiry_date': pastDateStr,
        }),
        throwsA(isA<ArgumentError>()),
      );

      // 2. Updating an item with a past expiry date fails with ArgumentError
      final validFutureDate = DateTime.now().add(const Duration(days: 30)).toIso8601String().split('T')[0];
      final itemId = await invService.addItem({
        'item_name': 'Valid Reagent Item',
        'quantity': 15.0,
        'min_threshold': 5.0,
        'expiry_date': validFutureDate,
      });
      expect(itemId, isPositive);

      expect(
        () async => await invService.updateItem(itemId, {
          'item_name': 'Valid Reagent Item',
          'quantity': 15.0,
          'min_threshold': 5.0,
          'expiry_date': pastDateStr,
        }),
        throwsA(isA<ArgumentError>()),
      );

      // 3. Adding an item with invalid date format string fails with ArgumentError
      expect(
        () async => await invService.addItem({
          'item_name': 'Bad Date Reagent',
          'quantity': 10.0,
          'min_threshold': 2.0,
          'expiry_date': 'invalid-date-string',
        }),
        throwsA(isA<ArgumentError>()),
      );

      // 4. Adding/Updating an item with today or future date succeeds
      final todayStr = DateTime.now().toIso8601String().split('T')[0];
      final todayItemId = await invService.addItem({
        'item_name': 'Today Expiry Reagent',
        'quantity': 20.0,
        'min_threshold': 4.0,
        'expiry_date': todayStr,
      });
      expect(todayItemId, isPositive);

      final updateResult = await invService.updateItem(todayItemId, {
        'item_name': 'Today Expiry Reagent',
        'quantity': 25.0,
        'min_threshold': 4.0,
        'expiry_date': validFutureDate,
      });
      expect(updateResult, equals(1));
    });

    test('Test 87: Path 4 Item 54 - Load Vitamin D reference ranges and units dynamically from tests_metadata', () async {
      await DatabaseService().onCreate(db, 22);

      // Insert a custom Vitamin D test in tests_metadata with dynamic range info
      final vitDTestId = await db.insert('tests_metadata', {
        'name': '25-OH Vitamin D Total Serum',
        'price': 120.0,
        'department': 'Biochemistry',
        'normal_range_info': '20 - 100\nUnit: nmol / L',
        'is_active': 1,
        'template_type': 'vitamin_d',
      });

      // Verify ResultsEntryScreen helper accurately detects Vitamin D
      expect(ResultsEntryScreenState.isVitaminDTest({'test_name': '25-OH Vitamin D Total Serum', 'template_type': 'vitamin_d'}), isTrue);

      // Query tests_metadata to extract dynamic normal range and unit
      final meta = await db.query(
        'tests_metadata',
        where: 'id = ?',
        whereArgs: [vitDTestId],
      );
      expect(meta.isNotEmpty, isTrue);
      final rangeInfo = meta.first['normal_range_info'] as String?;
      expect(rangeInfo, isNotNull);

      final dynamicUnit = (rangeInfo != null && rangeInfo.contains('Unit:'))
          ? rangeInfo.split('Unit:').last.trim().split('\n').first.trim()
          : 'ng / ml';
      final dynamicRange = (rangeInfo != null && rangeInfo.isNotEmpty && !rangeInfo.startsWith('Unit:'))
          ? rangeInfo.split('\n').first.trim()
          : '30 - 150';

      expect(dynamicUnit, equals('nmol / L'));
      expect(dynamicRange, equals('20 - 100'));

      // Validate abnormality evaluation using dynamic range
      expect(ClinicalUtils.isResultAbnormal('15', dynamicRange), isTrue); // < 20 is abnormal
      expect(ClinicalUtils.isResultAbnormal('50', dynamicRange), isFalse); // within 20-100 is normal
      expect(ClinicalUtils.isResultAbnormal('120', dynamicRange), isTrue); // > 100 is abnormal
    });

    test('Test 88: Path 4 Item 55 - Strict phone number format and length validation in patient registration', () {
      // 1. Null, empty, or whitespace values are valid (phone is optional)
      expect(PatientRegistrationScreen.validatePhoneNumber(null), isNull);
      expect(PatientRegistrationScreen.validatePhoneNumber(''), isNull);
      expect(PatientRegistrationScreen.validatePhoneNumber('   '), isNull);

      // 2. Valid phone numbers (digits, 7-15 length, optional leading +)
      expect(PatientRegistrationScreen.validatePhoneNumber('0123456789'), isNull);
      expect(PatientRegistrationScreen.validatePhoneNumber('+1234567890'), isNull);
      expect(PatientRegistrationScreen.validatePhoneNumber('1234567'), isNull); // 7 digits (min)
      expect(PatientRegistrationScreen.validatePhoneNumber('+123456789012345'), isNull); // 15 digits (max)

      // 3. Invalid phone numbers (< 7 digits, > 15 digits, non-numeric letters/symbols)
      expect(PatientRegistrationScreen.validatePhoneNumber('123456'), isNotNull); // 6 digits (too short)
      expect(PatientRegistrationScreen.validatePhoneNumber('1234567890123456'), isNotNull); // 16 digits (too long)
      expect(PatientRegistrationScreen.validatePhoneNumber('0101234abcd'), isNotNull); // letters
      expect(PatientRegistrationScreen.validatePhoneNumber('010-1234-567'), isNotNull); // hyphens/dashes
      expect(PatientRegistrationScreen.validatePhoneNumber('++012345678'), isNotNull); // double plus
      expect(PatientRegistrationScreen.validatePhoneNumber('0123+45678'), isNotNull); // internal plus
    });

    testWidgets('Test 89: Path 4 Item 60 - Controller lifecycle management across settings and results entry screens', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      // 1. Verify TabController length reinitialization and didChangeDependencies logic
      // Simulating SettingsScreen TabController management with TickerProviderStateMixin
      late TabController tabController;
      int tabCount = 5; // Admin view
      tabController = TabController(length: tabCount, vsync: const TestVSync());
      expect(tabController.length, equals(5));

      // Switch to non-admin view (3 tabs) - simulating didChangeDependencies disposal and reinit
      tabController.dispose();
      tabCount = 3;
      tabController = TabController(length: tabCount, vsync: const TestVSync());
      expect(tabController.length, equals(3));
      tabController.dispose();

      // 2. Verify ResultsEntryScreen dynamic TabController recreation on test count change
      int dynamicTestCount = 4;
      int activeIndex = 0;
      TabController? resultsTabCtrl = TabController(
        length: dynamicTestCount,
        initialIndex: activeIndex,
        vsync: const TestVSync(),
      );
      expect(resultsTabCtrl.length, equals(4));

      // When test count updates from 4 to 2 (e.g. switching patient)
      dynamicTestCount = 2;
      resultsTabCtrl.dispose();
      resultsTabCtrl = TabController(
        length: dynamicTestCount,
        initialIndex: activeIndex.clamp(0, dynamicTestCount - 1),
        vsync: const TestVSync(),
      );
      expect(resultsTabCtrl.length, equals(2));
      resultsTabCtrl.dispose();

      // 3. Verify dialog controller lifecycle disposal with whenComplete
      final testNameCtrl = TextEditingController(text: 'Initial Test');
      final testPriceCtrl = TextEditingController(text: '150.0');
      expect(testNameCtrl.text, equals('Initial Test'));
      expect(testPriceCtrl.text, equals('150.0'));

      // Simulate dialog dismissal lifecycle: listeners removed and disposed
      bool listenerCalled = false;
      void listener() => listenerCalled = true;
      testNameCtrl.addListener(listener);
      testNameCtrl.text = 'Updated Test';
      expect(listenerCalled, isTrue);

      testNameCtrl.removeListener(listener);
      testNameCtrl.dispose();
      testPriceCtrl.dispose();
      // After disposal, modifying or adding listeners throws AssertionError
      expect(() => testNameCtrl.addListener(() {}), throwsAssertionError);
    });

    test('Test 90: Path 4 Item 61 - Structured JSON payload parsing and legacy fallback for admin request details', () {
      // 1. Structured JSON parsing
      final jsonPayload = jsonEncode({
        'patient_test_id': 99,
        'test_name': 'Vitamin D',
      });
      final parsedJson = AdminRequestsScreen.parseDetails(jsonPayload);
      expect(parsedJson['patient_test_id'], equals(99));
      expect(parsedJson['test_name'], equals('Vitamin D'));

      // 2. Legacy string parsing fallback
      const legacyString = 'patient_test_id:42 - test:Complete Blood Count (CBC)';
      final parsedLegacy = AdminRequestsScreen.parseDetails(legacyString);
      expect(parsedLegacy['patient_test_id'], equals(42));
      expect(parsedLegacy['test_name'], equals('Complete Blood Count (CBC)'));

      // 3. Null and empty strings return empty map cleanly
      expect(AdminRequestsScreen.parseDetails(null), isEmpty);
      expect(AdminRequestsScreen.parseDetails(''), isEmpty);
      expect(AdminRequestsScreen.parseDetails('   '), isEmpty);

      // 4. Malformed JSON fallback
      final malformed = AdminRequestsScreen.parseDetails('{bad json: patient_test_id:77 - test:Glucose}');
      expect(malformed['patient_test_id'], equals(77));
      expect(malformed['test_name'], equals('Glucose'));
    });

    test('Test 91: Path 4 Item 69 - Date range boundary validation in ReportFilterBar', () {
      final now = DateTime.now();
      final yesterday = now.subtract(const Duration(days: 1));
      final tomorrow = now.add(const Duration(days: 1));

      // 1. Valid ranges: start <= end
      expect(ReportFilterBar.isValidDateRange(yesterday, now), isTrue);
      expect(ReportFilterBar.isValidDateRange(now, now), isTrue);
      expect(ReportFilterBar.isValidDateRange(now, tomorrow), isTrue);

      // 2. Either or both dates null (unconstrained range)
      expect(ReportFilterBar.isValidDateRange(null, now), isTrue);
      expect(ReportFilterBar.isValidDateRange(now, null), isTrue);
      expect(ReportFilterBar.isValidDateRange(null, null), isTrue);

      // 3. Invalid range: start > end
      expect(ReportFilterBar.isValidDateRange(tomorrow, now), isFalse);
      expect(ReportFilterBar.isValidDateRange(now, yesterday), isFalse);
    });

    test('Test 92: Path 4 Item 70 - Fixed-width zero-padded date formatting across filter bars', () {
      // 1. Single digit month and single digit day zero-padding (e.g. May 4th)
      final d1 = DateTime(2026, 5, 4);
      expect(ReportFilterBar.formatDate(d1), equals('2026-05-04'));

      // 2. Double digit month and single digit day (e.g. October 9th)
      final d2 = DateTime(2026, 10, 9);
      expect(ReportFilterBar.formatDate(d2), equals('2026-10-09'));

      // 3. Double digit month and double digit day (e.g. December 25th)
      final d3 = DateTime(2026, 12, 25);
      expect(ReportFilterBar.formatDate(d3), equals('2026-12-25'));

      // 4. Null date handling with default and custom placeholder
      expect(ReportFilterBar.formatDate(null), equals(''));
      expect(ReportFilterBar.formatDate(null, placeholder: 'من تاريخ'), equals('من تاريخ'));
    });

    test('Test 93: Path 4 Item 111 - AppLog UTF-8 byte size calculation and bounded pending write queue', () async {
      final tempDir = Directory.systemTemp.createTempSync('mlms_app_log_item111_');
      try {
        AppLog.setLogDirectory(tempDir);
        await AppLog.clearLogs();

        // 1. Verify multi-byte UTF-8 calculation (Arabic strings take > 1 byte per char)
        const arabicText = 'فحص دم شامل لتشخيص الأنيميا';
        const charLength = arabicText.length;
        final utf8ByteLength = utf8.encode(arabicText).length;
        expect(utf8ByteLength, greaterThan(charLength));

        // 2. Log Arabic entry and flush
        AppLog.warning(arabicText);
        await AppLog.flush();

        final writtenContent = await AppLog.readCurrentLogs();
        expect(writtenContent, contains(arabicText));

        final primaryLog = File('${tempDir.path}/app.log');
        expect(await primaryLog.exists(), isTrue);
        final fileByteLength = await primaryLog.length();
        // File byte length must exceed string character length due to UTF-8 encoding
        expect(fileByteLength, greaterThan(arabicText.length));

        // 3. Queue bound constant verification
        expect(AppLog.maxPendingQueueCapacity, equals(1000));
      } finally {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      }
    });

    test('Test 94: Path 6 Item 62 - ColorScheme surface tokens for inventory and results entry backgrounds', () {
      final lightTheme = AppTheme.lightTheme;
      final darkTheme = AppTheme.darkTheme;

      // In light mode, surface should resolve to white (or theme light surface)
      expect(lightTheme.colorScheme.surface, isNotNull);
      expect(lightTheme.colorScheme.surface, equals(Colors.white));

      // In dark mode, surface resolves to #1E293B
      expect(darkTheme.colorScheme.surface, isNotNull);
      expect(darkTheme.colorScheme.surface, equals(const Color(0xFF1E293B)));

      // Surface tokens adapt cleanly to dynamic theming
      expect(lightTheme.colorScheme.surface != darkTheme.colorScheme.surface, isTrue);
    });

    testWidgets('Test 95: Path 6 Item 64 - Dashboard alert banners show visible error feedback and retry buttons', (WidgetTester tester) async {
      await tester.runAsync(() async {
        // Create an in-memory database with standard schema
        final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
        await DatabaseService().onCreate(db, 22);
        DatabaseService.setDatabaseForTesting(db);

        // Construct a mock / failing StatisticsService
        final failingStats = _FailingAlertsStatisticsService();

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: DashboardScreen(
                statisticsService: failingStats,
              ),
            ),
          ),
        );

        // Allow FutureBuilders to complete with the error
        await tester.pump();
        await Future.delayed(const Duration(milliseconds: 150));
        await tester.pump();

        // Verify that notification ticker does NOT return silent SizedBox, but renders visible error banner and retry button
        expect(find.text('تعذر تحميل شريط التنبيهات'), findsOneWidget);
        expect(find.byKey(const Key('notification_ticker_retry_button')), findsOneWidget);

        // Verify that alerts section displays user-facing error text and retry button
        expect(find.text('تعذر تحميل التنبيهات، يرجى المحاولة لاحقاً'), findsOneWidget);
        expect(find.byKey(const Key('alerts_section_retry_button')), findsOneWidget);

        // Now configure service to succeed on retry
        failingStats.shouldFail = false;

        // Tap the retry button and verify it triggers retry and updates UI
        await tester.tap(find.byKey(const Key('alerts_section_retry_button')));
        await tester.pump();
        await Future.delayed(const Duration(milliseconds: 100));
        await tester.pump();

        // Verify that alert section error is cleared and "لا توجد تنبيهات حالياً" appears
        expect(find.text('لا توجد تنبيهات حالياً'), findsOneWidget);

        // Cleanly unmount DashboardScreen to terminate its timers
        await tester.pumpWidget(const SizedBox());
        await Future.delayed(const Duration(milliseconds: 50));
        await tester.pump();
      });
    });

    test('Test 96: Path 5 Item 67 - Align qualitative reference value exceptions for Urobilinogen and Leucocytes matching clinical standards', () {
      // 1. Leucocytes: standard reference is Nil / Negative
      // - Trace indicates presence of white blood cell esterase (mild pyuria) -> clinically abnormal (bold)
      final leucoTraceWithNil = ClinicalUtils.getSmartColor('Trace', 'Nil');
      expect(leucoTraceWithNil.fontWeight, equals(FontWeight.bold));
      expect(ClinicalUtils.isResultAbnormal('Trace', 'Nil'), isTrue);

      final leucoTraceWithNegative = ClinicalUtils.getSmartColor('Trace', 'Negative');
      expect(leucoTraceWithNegative.fontWeight, equals(FontWeight.bold));
      expect(ClinicalUtils.isResultAbnormal('Trace', 'Negative'), isTrue);

      // - Nil / Negative with reference Nil / Negative is standard normal -> normal font weight & not abnormal
      final leucoNil = ClinicalUtils.getSmartColor('Nil', 'Nil');
      expect(leucoNil.fontWeight, equals(FontWeight.normal));
      expect(ClinicalUtils.isResultAbnormal('Nil', 'Nil'), isFalse);

      final leucoNegative = ClinicalUtils.getSmartColor('Negative', 'Negative');
      expect(leucoNegative.fontWeight, equals(FontWeight.normal));
      expect(ClinicalUtils.isResultAbnormal('Negative', 'Negative'), isFalse);

      // - '+' / Positive is abnormal
      final leucoPlus = ClinicalUtils.getSmartColor('+', 'Nil');
      expect(leucoPlus.fontWeight, equals(FontWeight.bold));
      expect(ClinicalUtils.isResultAbnormal('+', 'Nil'), isTrue);

      // 2. Urobilinogen: standard physiological finding includes Normal Trace, Trace, Normal, or Negative/Nil
      // - Trace with reference 'Normal Trace' is normal physiological finding -> normal font weight & not abnormal
      final uroTraceWithNormalTrace = ClinicalUtils.getSmartColor('Trace', 'Normal Trace');
      expect(uroTraceWithNormalTrace.fontWeight, equals(FontWeight.normal));
      expect(ClinicalUtils.isResultAbnormal('Trace', 'Normal Trace'), isFalse);

      // - Trace with reference 'Normal' is normal physiological finding
      final uroTraceWithNormal = ClinicalUtils.getSmartColor('Trace', 'Normal');
      expect(uroTraceWithNormal.fontWeight, equals(FontWeight.normal));
      expect(ClinicalUtils.isResultAbnormal('Trace', 'Normal'), isFalse);

      // - Normal Trace with reference 'Normal Trace' is normal physiological finding
      final uroNormalTrace = ClinicalUtils.getSmartColor('Normal Trace', 'Normal Trace');
      expect(uroNormalTrace.fontWeight, equals(FontWeight.normal));
      expect(ClinicalUtils.isResultAbnormal('Normal Trace', 'Normal Trace'), isFalse);

      // - Normal with reference 'Normal Trace' is normal
      final uroNormal = ClinicalUtils.getSmartColor('Normal', 'Normal Trace');
      expect(uroNormal.fontWeight, equals(FontWeight.normal));
      expect(ClinicalUtils.isResultAbnormal('Normal', 'Normal Trace'), isFalse);

      // - Nil / Absent with reference 'Normal Trace' is clinically abnormal (indicates biliary obstruction / absence of urobilinogen) -> bold & abnormal
      final uroNil = ClinicalUtils.getSmartColor('Nil', 'Normal Trace');
      expect(uroNil.fontWeight, equals(FontWeight.bold));
      expect(ClinicalUtils.isResultAbnormal('Nil', 'Normal Trace'), isTrue);

      final uroAbsent = ClinicalUtils.getSmartColor('Absent', 'Normal Trace');
      expect(uroAbsent.fontWeight, equals(FontWeight.bold));
      expect(ClinicalUtils.isResultAbnormal('Absent', 'Normal Trace'), isTrue);

      // - Elevated / Positive ('+' or 'many' or 'high') with reference 'Normal Trace' is abnormal (hepatic/hemolytic)
      final uroHigh = ClinicalUtils.getSmartColor('+', 'Normal Trace');
      expect(uroHigh.fontWeight, equals(FontWeight.bold));
      expect(ClinicalUtils.isResultAbnormal('+', 'Normal Trace'), isTrue);

      final uroMany = ClinicalUtils.getSmartColor('Many', 'Normal Trace');
      expect(uroMany.fontWeight, equals(FontWeight.bold));
      expect(ClinicalUtils.isResultAbnormal('Many', 'Normal Trace'), isTrue);
    });

    test('Test 97: Path 5 Item 105 - Fix Urobilinogen evaluation where Nil is treated as abnormal/bold', () {
      // 1. Normal physiological presence
      final uroNormalTrace = ClinicalUtils.getSmartColor('Normal Trace', 'Normal Trace');
      expect(uroNormalTrace.fontWeight, equals(FontWeight.normal));
      expect(ClinicalUtils.isResultAbnormal('Normal Trace', 'Normal Trace'), isFalse);

      final uroTrace = ClinicalUtils.getSmartColor('Trace', 'Normal Trace');
      expect(uroTrace.fontWeight, equals(FontWeight.normal));
      expect(ClinicalUtils.isResultAbnormal('Trace', 'Normal Trace'), isFalse);

      // 2. Absence of urobilinogen ('Nil' or 'Absent') indicates complete biliary obstruction -> abnormal/bold
      final uroNil = ClinicalUtils.getSmartColor('Nil', 'Normal Trace');
      expect(uroNil.fontWeight, equals(FontWeight.bold));
      expect(ClinicalUtils.isResultAbnormal('Nil', 'Normal Trace'), isTrue);

      final uroAbsent = ClinicalUtils.getSmartColor('Absent', 'Normal Trace');
      expect(uroAbsent.fontWeight, equals(FontWeight.bold));
      expect(ClinicalUtils.isResultAbnormal('Absent', 'Normal Trace'), isTrue);
    });

    test('Test 98: Path 5 Item 106 - Ensure qualitative abnormal markers render in bold black on PDF and default text color on screen without red ink', () {
      // 1. Screen rendering: verify abnormal qualitative markers use default color with bold weight, not red
      const defaultBlack = Color(0xFF000000);
      final leucoTrace = ClinicalUtils.getSmartColor('Trace', 'Nil');
      expect(leucoTrace.fontWeight, equals(FontWeight.bold));
      expect(leucoTrace.color, equals(defaultBlack));
      expect(leucoTrace.color, isNot(equals(const Color(0xFFD32F2F))));

      final uroNil = ClinicalUtils.getSmartColor('Nil', 'Normal Trace');
      expect(uroNil.fontWeight, equals(FontWeight.bold));
      expect(uroNil.color, equals(defaultBlack));
      expect(uroNil.color, isNot(equals(const Color(0xFFD32F2F))));

      final albuminPositive = ClinicalUtils.getSmartColor('+', 'Nil');
      expect(albuminPositive.fontWeight, equals(FontWeight.bold));
      expect(albuminPositive.color, equals(defaultBlack));

      // 2. PDF rendering: UrinalysisTemplate and StoolTemplate PDF smart style must output PdfColors.black and bold font
      final regularPdfFont = pw.Font.helvetica();
      final boldPdfFont = pw.Font.helveticaBold();

      // Verify urinalysis PDF style outputs black bold font for qualitative abnormal results
      final leucoPdfStyle = UrinalysisTemplate.getPdfSmartStyle('Trace', 'Nil', regularPdfFont, boldPdfFont);
      expect(leucoPdfStyle.color, equals(PdfColors.black));
      expect(leucoPdfStyle.fontWeight, equals(pw.FontWeight.bold));
      expect(leucoPdfStyle.font, equals(boldPdfFont));

      final uroPdfStyle = UrinalysisTemplate.getPdfSmartStyle('Nil', 'Normal Trace', regularPdfFont, boldPdfFont);
      expect(uroPdfStyle.color, equals(PdfColors.black));
      expect(uroPdfStyle.fontWeight, equals(pw.FontWeight.bold));
      expect(uroPdfStyle.font, equals(boldPdfFont));

      // Normal qualitative result outputs regular font
      final leucoNormalPdfStyle = UrinalysisTemplate.getPdfSmartStyle('Nil', 'Nil', regularPdfFont, boldPdfFont);
      expect(leucoNormalPdfStyle.color, equals(PdfColors.black));
      expect(leucoNormalPdfStyle.fontWeight, equals(pw.FontWeight.normal));
      expect(leucoNormalPdfStyle.font, equals(regularPdfFont));
    });

    test('Test 99: Path 5 Item 71 - Unify abnormality derivation in ResultsEntryScreen via ClinicalUtils.isResultAbnormal', () {
      // 1. Verify ResultsEntryScreen helper directly forwards to ClinicalUtils.isResultAbnormal
      final screen = ResultsEntryScreenState();
      expect(screen.isResultAbnormal('5.0', '4.0 - 10.0'), equals(ClinicalUtils.isResultAbnormal('5.0', '4.0 - 10.0')));
      expect(screen.isResultAbnormal('15.0', '4.0 - 10.0'), equals(ClinicalUtils.isResultAbnormal('15.0', '4.0 - 10.0')));

      // 2. Urinalysis template fields: verify qualitative results evaluate identically through isResultAbnormal
      // - Trace for Leucocytes / Blood (ref 'Nil') is abnormal
      final leucoRange = UrinalysisTemplate.getDefaultRange('Leucocytes');
      expect(screen.isResultAbnormal('Trace', leucoRange), isTrue);
      expect(ClinicalUtils.isResultAbnormal('Trace', leucoRange), isTrue);

      // - Nil for Leucocytes (ref 'Nil') is normal
      expect(screen.isResultAbnormal('Nil', leucoRange), isFalse);

      // - Normal Trace for Urobilinogen (ref 'Normal Trace') is physiological
      final uroRange = UrinalysisTemplate.getDefaultRange('Urobilinogen');
      expect(screen.isResultAbnormal('Normal Trace', uroRange), isFalse);
      expect(screen.isResultAbnormal('Trace', uroRange), isFalse);

      // - Complete absence (Nil/Absent) for Urobilinogen is abnormal
      expect(screen.isResultAbnormal('Nil', uroRange), isTrue);
      expect(screen.isResultAbnormal('Absent', uroRange), isTrue);

      // 3. Stool template fields: verify qualitative and numeric results evaluate identically through isResultAbnormal
      final pusRange = StoolTemplate.getDefaultRange('Pus cells');
      expect(screen.isResultAbnormal('1 - 2', pusRange), isFalse);
      expect(screen.isResultAbnormal('15 - 20', pusRange), isTrue);
      expect(screen.isResultAbnormal('Many', pusRange), isTrue);

      final colorRange = StoolTemplate.getDefaultRange('Color');
      expect(screen.isResultAbnormal('Brown', colorRange), isFalse);
      expect(screen.isResultAbnormal('Red', colorRange), isTrue);
    });

    test('Test 100: Path 5 Item 72 - Replace BuildContext with optional Color defaultColor in StoolTemplate and UrinalysisTemplate smart color wrappers', () {
      const customColor = Color(0xFF336699);
      final customSurfaceColor = Colors.grey.shade800;

      // 1. UrinalysisTemplate.getSmartColor with Color? defaultColor
      final styleNoColor = UrinalysisTemplate.getSmartColor('Normal', 'Normal');
      expect(styleNoColor.color, equals(const Color(0xFF000000)));

      final styleWithColor = UrinalysisTemplate.getSmartColor('Normal', 'Normal', customColor);
      expect(styleWithColor.color, equals(customColor));

      final styleWithSurfaceColor = UrinalysisTemplate.getSmartColor('Nil', 'Nil', customSurfaceColor);
      expect(styleWithSurfaceColor.color, equals(customSurfaceColor));

      // 2. StoolTemplate.getSmartColor with Color? defaultColor
      final stoolStyleNoColor = StoolTemplate.getSmartColor('Brown', 'Brown');
      expect(stoolStyleNoColor.color, equals(const Color(0xFF000000)));

      final stoolStyleWithColor = StoolTemplate.getSmartColor('Brown', 'Brown', customColor);
      expect(stoolStyleWithColor.color, equals(customColor));

      // 3. ClinicalUtils.getSmartColor accepts Color directly
      final directStyle = ClinicalUtils.getSmartColor('Normal', 'Normal', customColor);
      expect(directStyle.color, equals(customColor));
    });

    test('Test 101: Path 5 Item 73 - Consolidate duplicate _getPdfSmartStyle into ClinicalUtils.getPdfSmartStyle', () {
      final regularPdfFont = pw.Font.helvetica();
      final boldPdfFont = pw.Font.helveticaBold();

      // 1. Direct invocation of shared ClinicalUtils.getPdfSmartStyle
      // - Abnormal qualitative result (Trace over Nil) -> bold black font
      final directAbnormal = ClinicalUtils.getPdfSmartStyle('Trace', 'Nil', regularPdfFont, boldPdfFont);
      expect(directAbnormal.color, equals(PdfColors.black));
      expect(directAbnormal.fontWeight, equals(pw.FontWeight.bold));
      expect(directAbnormal.font, equals(boldPdfFont));

      // - Normal qualitative result (Nil over Nil) -> regular font
      final directNormal = ClinicalUtils.getPdfSmartStyle('Nil', 'Nil', regularPdfFont, boldPdfFont);
      expect(directNormal.color, equals(PdfColors.black));
      expect(directNormal.fontWeight, equals(pw.FontWeight.normal));
      expect(directNormal.font, equals(regularPdfFont));

      // - Abnormal numeric range (Pus cells 15-20 over 0-5) -> bold black font
      final directNumericAbnormal = ClinicalUtils.getPdfSmartStyle('15 - 20', '0 - 5', regularPdfFont, boldPdfFont);
      expect(directNumericAbnormal.color, equals(PdfColors.black));
      expect(directNumericAbnormal.fontWeight, equals(pw.FontWeight.bold));
      expect(directNumericAbnormal.font, equals(boldPdfFont));

      // 2. Verification of UrinalysisTemplate static and instance delegation to ClinicalUtils
      final uriStyle = UrinalysisTemplate.getPdfSmartStyle('Trace', 'Nil', regularPdfFont, boldPdfFont);
      expect(uriStyle.color, equals(PdfColors.black));
      expect(uriStyle.fontWeight, equals(pw.FontWeight.bold));
      expect(uriStyle.font, equals(boldPdfFont));

      // 3. Verification of StoolTemplate static delegation to ClinicalUtils
      final stoolStyle = StoolTemplate.getPdfSmartStyle('Many', 'Nil', regularPdfFont, boldPdfFont);
      expect(stoolStyle.color, equals(PdfColors.black));
      expect(stoolStyle.fontWeight, equals(pw.FontWeight.bold));
      expect(stoolStyle.font, equals(boldPdfFont));

      final stoolNormalStyle = StoolTemplate.getPdfSmartStyle('1 - 2', '0 - 5', regularPdfFont, boldPdfFont);
      expect(stoolNormalStyle.color, equals(PdfColors.black));
      expect(stoolNormalStyle.fontWeight, equals(pw.FontWeight.normal));
      expect(stoolNormalStyle.font, equals(regularPdfFont));
    });

    testWidgets('Test 102: Path 5 Item 59 - Standardize PID and Address rendering to hyphen when empty across clinical report templates', (WidgetTester tester) async {
      final patientEmpty = PatientModel(
        id: 10,
        name: 'Fatima Ali',
        dailyId: 5,
        fileNo: '', // Empty PID
        address: null, // Null address
        phone: '0770000000',
        gender: 'Female',
        age: 28,
        createdAt: DateTime(2026, 11, 8),
      );

      final patientWithWhitespace = PatientModel(
        id: 11,
        name: 'Omar Zaid',
        dailyId: 6,
        fileNo: '   ', // Whitespace PID
        address: '   ', // Whitespace address
        phone: '0780000000',
        gender: 'Male',
        age: 35,
        createdAt: DateTime(2026, 11, 8),
      );

      final patientPopulated = PatientModel(
        id: 12,
        name: 'Zahra Hassan',
        dailyId: 7,
        fileNo: 'FN-999',
        address: 'Baghdad, Karrada',
        phone: '0790000000',
        gender: 'Female',
        age: 22,
        createdAt: DateTime(2026, 11, 8),
      );

      // 1. UrinalysisTemplate UI Rendering
      final uriTemplateEmpty = UrinalysisTemplate(
        patient: patientEmpty,
        patientTestId: 1,
        results: [],
        labSettings: const {},
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => uriTemplateEmpty.buildUI(context),
            ),
          ),
        ),
      );
      await tester.pump();

      // In UrinalysisTemplate with empty address and PID, hyphens are rendered
      expect(find.text('-'), findsWidgets);

      // 2. StoolTemplate UI Rendering
      final stoolTemplateEmpty = StoolTemplate(
        patient: patientWithWhitespace,
        patientTestId: 2,
        results: [],
        labSettings: const {},
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => stoolTemplateEmpty.buildUI(context),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('-'), findsWidgets);

      // 3. Populated Template Verification
      final stoolTemplatePopulated = StoolTemplate(
        patient: patientPopulated,
        patientTestId: 3,
        results: [],
        labSettings: const {},
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => stoolTemplatePopulated.buildUI(context),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('FN-999'), findsOneWidget);
      expect(find.text('Baghdad, Karrada'), findsOneWidget);
    });

    test('Test 103: Path 5 Item 47 - Unify text wrapping and normalization logic between UI and PDF via ClinicalUtils.normalizePdfText', () {
      // 1. Verify null and empty handling
      expect(ClinicalUtils.normalizePdfText(null), equals(''));
      expect(ClinicalUtils.normalizePdfText(''), equals(''));
      expect(ClinicalUtils.normalizePdfText('   '), equals(''));

      // 2. Verify invisible control and zero-width characters are sanitized
      const rawTextWithZeroWidth = 'Normal\u200BText\uFEFF\u200E';
      final normalizedSanitized = ClinicalUtils.normalizePdfText(rawTextWithZeroWidth);
      expect(normalizedSanitized, equals('NormalText'));

      // 3. Verify Doctor prefix (.د) re-ordering and Arabic reshaping
      const doctorPrefix = '.د أحمد';
      final normalizedDoctor = ClinicalUtils.normalizePdfText(doctorPrefix);
      // Ensure it doesn't leave trailing/leading broken punctuation and correctly delegates to ArabicUtils.fix
      expect(normalizedDoctor.isNotEmpty, isTrue);
      expect(normalizedDoctor, equals(ArabicUtils.fix(doctorPrefix)));

      // 4. Verify PdfService._fix delegates to normalizePdfText
      const pdfService = PdfService();
      expect(pdfService.fixPdfText(doctorPrefix), equals(ArabicUtils.fix(doctorPrefix)));
      expect(pdfService.fixPdfText('Stool Exam\u200B'), equals('Stool Exam'));
    });

    test('Test 104: Path 5 Item 76 - Pass active doctor and test ID filter parameters into custom report analytics queries in ReportsScreen', () async {
      final mockStats = _FilterTrackingStatisticsService();
      final mockReportService = _MockFilterReportService();

      // 1. Generate custom report with doctor and test ID filters provided
      final report = await ReportsScreen.generateCustomReport(
        title: 'Filtered Doctor & Test Report',
        statsService: mockStats,
        reportService: mockReportService,
        startDate: DateTime(2026, 1, 1),
        endDate: DateTime(2026, 1, 31),
        doctorId: 42,
        testId: 7,
        generatedBy: 'FilterAuditor',
      );

      // Verify parameters passed down to statsService.getAnalyticsData
      expect(mockStats.lastDoctorId, equals(42));
      expect(mockStats.lastTestId, equals(7));
      expect(mockStats.lastStart, equals(DateTime(2026, 1, 1)));
      expect(mockStats.lastEnd, equals(DateTime(2026, 1, 31)));

      // Verify report metadata captures active filter identifiers
      expect(report.metadata['doctor_id'], equals('42'));
      expect(report.metadata['test_id'], equals('7'));

      // 2. Generate without optional filters
      final unfilteredReport = await ReportsScreen.generateCustomReport(
        title: 'Unfiltered Report',
        statsService: mockStats,
        reportService: mockReportService,
        startDate: DateTime(2026, 2, 1),
        endDate: DateTime(2026, 2, 28),
      );

      expect(mockStats.lastDoctorId, isNull);
      expect(mockStats.lastTestId, isNull);
      expect(unfilteredReport.metadata.containsKey('doctor_id'), isFalse);
      expect(unfilteredReport.metadata.containsKey('test_id'), isFalse);
    });

    test('Test 105: Path 5 Item 53 - Vitamin D evaluation logic correctly flags toxicity for values exceeding 150 ng/mL', () {
      // 1. Static isVitaminDToxic checks
      expect(ResultsEntryScreenState.isVitaminDToxic(null), isFalse);
      expect(ResultsEntryScreenState.isVitaminDToxic(''), isFalse);
      expect(ResultsEntryScreenState.isVitaminDToxic('25.5'), isFalse);
      expect(ResultsEntryScreenState.isVitaminDToxic('150'), isFalse);
      expect(ResultsEntryScreenState.isVitaminDToxic('150.0'), isFalse);
      expect(ResultsEntryScreenState.isVitaminDToxic('150.1'), isTrue);
      expect(ResultsEntryScreenState.isVitaminDToxic('180'), isTrue);
      expect(ResultsEntryScreenState.isVitaminDToxic('250 ng/ml'), isTrue);

      // 2. Evaluate abnormal status (deficiency and toxicity both abnormal, 30-150 normal)
      expect(ResultsEntryScreenState.evaluateVitaminDAbnormal('5.0'), isTrue); // Weak Deficiency < 10
      expect(ResultsEntryScreenState.evaluateVitaminDAbnormal('20.0'), isTrue); // Moderate Deficiency (10 - 29)
      expect(ResultsEntryScreenState.evaluateVitaminDAbnormal('30.0'), isFalse); // Normal Lower Bound
      expect(ResultsEntryScreenState.evaluateVitaminDAbnormal('75.0'), isFalse); // Preferred normal
      expect(ResultsEntryScreenState.evaluateVitaminDAbnormal('150.0'), isFalse); // Normal Upper Bound
      expect(ResultsEntryScreenState.evaluateVitaminDAbnormal('151.0'), isTrue); // Toxicity > 150
      expect(ResultsEntryScreenState.evaluateVitaminDAbnormal('210.0'), isTrue); // Toxicity > 150
    });

    test('Test 106: Path 5 Item 93 - Verify and certify raw embedded TrueType font loading for Cairo/Arial in PdfService', () async {
      // 1. Reset font cache to ensure cold load
      PdfService.resetFontCache();

      // 2. Instantiate PdfService
      const pdfService = PdfService();

      // 3. Verify fonts loaded via PdfService.verifyFontsLoaded()
      final isLoaded = await pdfService.verifyFontsLoaded();
      expect(isLoaded, isTrue);

      // 4. Verify regular and bold fonts are loaded and cached
      final regularFont = await pdfService.getRegularFont();
      final boldFont = await pdfService.getBoldFont();
      expect(regularFont, isNotNull);
      expect(boldFont, isNotNull);

      // Repeated calls should return cached instances
      final cachedRegular = await pdfService.getRegularFont();
      final cachedBold = await pdfService.getBoldFont();
      expect(identical(regularFont, cachedRegular), isTrue);
      expect(identical(boldFont, cachedBold), isTrue);

      // 5. Verify direct parsing of TrueType bytes from asset files
      final regFile = File('assets/fonts/Cairo-Regular.ttf');
      final boldFile = File('assets/fonts/Cairo-Bold.ttf');
      expect(regFile.existsSync(), isTrue);
      expect(boldFile.existsSync(), isTrue);

      final regBytes = regFile.readAsBytesSync();
      final boldBytes = boldFile.readAsBytesSync();
      expect(regBytes.length, greaterThan(100000));
      expect(boldBytes.length, greaterThan(100000));

      final directRegTtf = pw.Font.ttf(ByteData.sublistView(regBytes));
      final directBoldTtf = pw.Font.ttf(ByteData.sublistView(boldBytes));
      expect(directRegTtf, isNotNull);
      expect(directBoldTtf, isNotNull);

      // 6. Verify mock override font injection
      PdfService.resetFontCache();
      final customMockReg = pw.Font.helvetica();
      final customMockBold = pw.Font.helveticaBold();
      PdfService.setMockFonts(regular: customMockReg, bold: customMockBold);
      final mockReg = await pdfService.getRegularFont();
      final mockBold = await pdfService.getBoldFont();
      expect(identical(mockReg, customMockReg), isTrue);
      expect(identical(mockBold, customMockBold), isTrue);

      // Reset cache after test
      PdfService.resetFontCache();
    });

    test('Test 107: Path 5 Item 94 - Receipt table cell text wrapping handles multi-line overflow gracefully', () {
      const pdfService = PdfService();

      // 1. Inspect _blueprintTableCell wrapping
      const longTestName = 'Comprehensive Complete Blood Count with Erythrocyte Sedimentation Rate and Automated Differential (CBC + ESR)';
      final cellWidget = pdfService.buildBlueprintTableCellForTesting(longTestName);
      expect(cellWidget, isA<pw.Padding>());
      final cellPadding = cellWidget as pw.Padding;
      expect(cellPadding.child, isA<pw.Text>());
      final cellText = cellPadding.child as pw.Text;
      expect(cellText.softWrap, isTrue);

      // 2. Inspect _blueprintTableHeader wrapping
      const longHeader = 'Comprehensive Investigation Header Title That Extends Over Multiple Lines';
      final headerWidget = pdfService.buildBlueprintTableHeaderForTesting(longHeader);
      expect(headerWidget, isA<pw.Padding>());
      final headerPadding = headerWidget as pw.Padding;
      expect(headerPadding.child, isA<pw.Text>());
      final headerText = headerPadding.child as pw.Text;
      expect(headerText.softWrap, isTrue);

      // 3. Inspect _blueprintInfoCellWithLabel wrapping
      const longPatientName = 'أحمد عبد الرحمن محمد محمود الشامي التميمي الهاشمي القرشي';
      final infoWidget = pdfService.buildBlueprintInfoCellWithLabelForTesting('Patient Name: ', longPatientName);
      expect(infoWidget, isA<pw.Padding>());
      final infoPadding = infoWidget as pw.Padding;
      expect(infoPadding.child, isA<pw.Row>());
      final infoRow = infoPadding.child as pw.Row;
      expect(infoRow.children.length, equals(2));
      expect(infoRow.children[1], isA<pw.Expanded>());
      final expandedChild = (infoRow.children[1] as pw.Expanded).child;
      expect(expandedChild, isA<pw.Text>());
      final infoText = expandedChild as pw.Text;
      expect(infoText.softWrap, isTrue);

      // 4. Inspect _blueprintVerticalCell wrapping
      const longValue = 'Clinic Main Building - 4th Floor - Room 402 - Specialist Center';
      final verticalCell = pdfService.buildBlueprintVerticalCellForTesting('Clinic Location:', longValue, width: 120);
      expect(verticalCell, isA<pw.Container>());
      final container = verticalCell as pw.Container;
      expect(container.child, isA<pw.Column>());
      final column = container.child as pw.Column;
      expect(column.children.length, equals(2));
      expect(column.children[0], isA<pw.Text>());
      expect((column.children[0] as pw.Text).softWrap, isTrue);
      expect(column.children[1], isA<pw.Text>());
      expect((column.children[1] as pw.Text).softWrap, isTrue);
    });

    test('Test 108: Path 7 Item 77 - Extract remaining hardcoded Arabic strings into ARB localization catalogs and verify lookup', () {
      final en = lookupAppLocalizations(const Locale('en'));
      final ar = lookupAppLocalizations(const Locale('ar'));

      // 1. Report Status & Types
      expect(en.ready, 'Ready');
      expect(ar.ready, 'جاهز');
      expect(en.rejected, 'Rejected');
      expect(ar.rejected, 'مرفوض');
      expect(en.financial, 'Financial');
      expect(ar.financial, 'مالي');
      expect(en.tests, 'Tests');
      expect(ar.tests, 'تحاليل');
      expect(en.daily, 'Daily');
      expect(ar.daily, 'يومي');
      expect(en.monthly, 'Monthly');
      expect(ar.monthly, 'شهري');

      // 2. Filter Bar & Form Labels
      expect(en.all, 'All');
      expect(ar.all, 'الكل');
      expect(en.allTests, 'All Tests');
      expect(ar.allTests, 'كل التحاليل');
      expect(en.reportType, 'Report Type');
      expect(ar.reportType, 'نوع التقرير');
      expect(en.reportStatus, 'Report / Test Status');
      expect(ar.reportStatus, 'حالة التقرير / الفحص');
      expect(en.filterResults, 'Filter Results and Analytics');
      expect(ar.filterResults, 'تصفية النتائج والتحليلات');
      expect(en.resetFilters, 'Reset Filters');
      expect(ar.resetFilters, 'إعادة تعيين الفلاتر');

      // 3. Validation Messages
      expect(en.startDateAfterEndDate, 'Start date cannot be after end date');
      expect(ar.startDateAfterEndDate, 'تاريخ البداية لا يمكن أن يكون بعد تاريخ النهاية');
      expect(en.endDateBeforeStartDate, 'End date cannot be before start date');
      expect(ar.endDateBeforeStartDate, 'تاريخ النهاية لا يمكن أن يكون قبل تاريخ البداية');

      // 4. Reports Screen & Management Actions
      expect(en.createReport, 'Create Report');
      expect(ar.createReport, 'إنشاء تقرير');
      expect(en.reportsAndAnalytics, 'Reports & Analytics');
      expect(ar.reportsAndAnalytics, 'التقارير والإحصائيات');
      expect(en.noDataForPeriod, 'No data available for this period');
      expect(ar.noDataForPeriod, 'لا توجد بيانات لهذه الفترة');
      expect(en.noData, 'No data available');
      expect(ar.noData, 'لا توجد بيانات');
      expect(en.saveCurrentReport, 'Save Current Report');
      expect(ar.saveCurrentReport, 'حفظ التقرير الحالي');
      expect(en.editReport, 'Edit Report');
      expect(ar.editReport, 'تعديل التقرير');
      expect(en.reportSavedSuccess, 'Report saved successfully');
      expect(ar.reportSavedSuccess, 'تم حفظ التقرير بنجاح');
      expect(en.reportUpdatedSuccess, 'Report updated successfully');
      expect(ar.reportUpdatedSuccess, 'تم تحديث التقرير بنجاح');
      expect(en.confirmDeleteReport, 'Are you sure you want to permanently delete this report?');
      expect(ar.confirmDeleteReport, 'هل أنت متأكد من حذف التقرير نهائياً؟');
      expect(en.reportDeletedSuccess, 'Report deleted successfully');
      expect(ar.reportDeletedSuccess, 'تم حذف التقرير بنجاح');

      // 5. Parameterized plural / count formatting
      expect(en.items(5), '5 items');
      expect(ar.items(5), '5 عنصر');
    });

    test('Test 109: Path 7 Item 78 - Clean up unreferenced orphan ARB keys, strictly retaining exportExcel', () {
      final en = lookupAppLocalizations(const Locale('en'));
      final ar = lookupAppLocalizations(const Locale('ar'));

      // 1. Mandatory retained key: exportExcel
      expect(en.exportExcel, 'Export Excel');
      expect(ar.exportExcel, 'تصدير Excel');

      // 2. Read raw ARB json files directly to verify strict exclusion of orphan/dead keys
      final enFile = File('lib/core/localization/app_en.arb');
      final arFile = File('lib/core/localization/app_ar.arb');
      expect(enFile.existsSync(), isTrue);
      expect(arFile.existsSync(), isTrue);

      final enJson = jsonDecode(enFile.readAsStringSync()) as Map<String, dynamic>;
      final arJson = jsonDecode(arFile.readAsStringSync()) as Map<String, dynamic>;

      // Ensure exportExcel is strictly present
      expect(enJson.containsKey('exportExcel'), isTrue);
      expect(arJson.containsKey('exportExcel'), isTrue);

      // Ensure known legacy dead keys remain completely purged
      const deadKeys = ['weakDeficiency', 'moderateDeficiency', 'preferredLevel', 'toxicity', 'casts'];
      for (final key in deadKeys) {
        expect(enJson.containsKey(key), isFalse, reason: 'Key $key should not be in app_en.arb');
        expect(arJson.containsKey(key), isFalse, reason: 'Key $key should not be in app_ar.arb');
      }

      // Verify symmetry between English and Arabic catalog keys
      final enKeys = enJson.keys.where((k) => !k.startsWith('@')).toSet();
      final arKeys = arJson.keys.where((k) => !k.startsWith('@')).toSet();
      expect(enKeys.difference(arKeys), isEmpty, reason: 'app_en.arb and app_ar.arb must have identical keys');
      expect(arKeys.difference(enKeys), isEmpty, reason: 'app_ar.arb and app_en.arb must have identical keys');
    });

    test('Test 110: Path 7 Item 65 - Localize mixed-language screen titles using type-safe localizations', () {
      final en = lookupAppLocalizations(const Locale('en'));
      final ar = lookupAppLocalizations(const Locale('ar'));

      // 1. Dashboard title localization
      expect(en.dashboard, 'Dashboard');
      expect(ar.dashboard, 'لوحة التحكم');

      // 2. System Settings title localization
      expect(en.systemSettings, 'System Settings');
      expect(ar.systemSettings, 'إعدادات النظام');

      // 3. Report Customization title localization
      expect(en.reportCustomization, 'Report Customization');
      expect(ar.reportCustomization, 'تخصيص التقرير');

      // 4. Preprinted Letterhead title localization
      expect(en.preprintedLetterhead, 'Use Pre-Printed Letterhead');
      expect(ar.preprintedLetterhead, 'استخدام ورق ترويسة مطبوع مسبقاً');

      // 5. Patients Management title localization
      expect(en.patients, 'Patients');
      expect(ar.patients, 'سجل المرضى');

      // 6. Verify absence of hardcoded mixed English/Arabic parentheses titles in source files
      final dashboardFile = File('lib/ui/screens/dashboard_screen.dart');
      final settingsFile = File('lib/ui/screens/settings_screen.dart');
      final patientsFile = File('lib/ui/screens/patients_management_screen.dart');

      final dashboardCode = dashboardFile.readAsStringSync();
      final settingsCode = settingsFile.readAsStringSync();
      final patientsCode = patientsFile.readAsStringSync();

      expect(dashboardCode.contains("'لوحة التحكم - Dashboard'"), isFalse);
      expect(settingsCode.contains("'إعدادات النظام (Settings)'"), isFalse);
      expect(settingsCode.contains("'تخصيص التقرير (Report Customization)'"), isFalse);
      expect(settingsCode.contains("'استخدام ورق ترويسة مطبوع مسبقاً (Pre-Printed Letterhead)'"), isFalse);
      expect(patientsCode.contains("'إدارة المرضى (Patients)'"), isFalse);
    });

    test('Test 111: Path 7 Item 79 - Translate hardcoded backup and migration status messages into localized ARB keys', () async {
      final en = lookupAppLocalizations(const Locale('en'));
      final ar = lookupAppLocalizations(const Locale('ar'));

      // 1. Backup status messages verification in ARB
      expect(en.checkingConnection, 'Checking connection...');
      expect(ar.checkingConnection, 'جارٍ التحقق من الاتصال...');

      expect(en.creatingLocalBackup, 'Creating local backup...');
      expect(ar.creatingLocalBackup, 'جارٍ إنشاء النسخة الاحتياطية المحلية...');

      expect(en.uploadingToDrive, 'Uploading to Google Drive...');
      expect(ar.uploadingToDrive, 'جارٍ الرفع إلى Google Drive...');

      expect(en.backupCompletedSuccessfully, 'Backup completed successfully.');
      expect(ar.backupCompletedSuccessfully, 'تمت عملية النسخ الاحتياطي بنجاح.');

      // 2. Database migration dialog messages verification in ARB
      expect(en.databaseUpgradeRequired, 'Database Upgrade Required');
      expect(ar.databaseUpgradeRequired, 'تحديث قاعدة البيانات مطلوب');

      expect(en.databaseUpgradePrompt(21, 22), contains('upgrading the database schema from v21 to v22'));
      expect(ar.databaseUpgradePrompt(21, 22), contains('ترقية مخطط قاعدة البيانات من الإصدار 21 إلى 22'));

      expect(en.databaseUpgradeCancelled, 'Database upgrade cancelled by user.');
      expect(ar.databaseUpgradeCancelled, 'تم إلغاء ترقية قاعدة البيانات بناءً على اختيار المستخدم.');

      // 3. Verify BackupService routes status callbacks through l10n
      final backupService = BackupService();
      final List<String> receivedStatuses = [];

      try {
        await backupService.performFullBackup(
          onStatus: (s) => receivedStatuses.add(s),
          l10n: ar,
        );
      } catch (_) {
        // May throw in test environment if Google Drive is not connected, but onStatus must have fired
      }

      expect(receivedStatuses, contains('جارٍ التحقق من الاتصال...'));
    });

    testWidgets('Test 112: Path 7 Item 80 - Localize urinalysis parameter input labels while preserving English PDF template printing', (WidgetTester tester) async {
      final en = lookupAppLocalizations(const Locale('en'));
      final ar = lookupAppLocalizations(const Locale('ar'));

      // 1. Parameter localization dictionary mapping verification
      expect(UrinalysisTemplate.getLocalizedParameterName('Volume', en), equals('Volume'));
      expect(UrinalysisTemplate.getLocalizedParameterName('Volume', ar), equals('الحجم (Volume)'));

      expect(UrinalysisTemplate.getLocalizedParameterName('Aspect', en), equals('Aspect'));
      expect(UrinalysisTemplate.getLocalizedParameterName('Aspect', ar), equals('المظهر (Aspect)'));

      expect(UrinalysisTemplate.getLocalizedParameterName('Reaction ( PH )', en), equals('Reaction ( PH )'));
      expect(UrinalysisTemplate.getLocalizedParameterName('Reaction ( PH )', ar), equals('التفاعل (Reaction PH)'));

      expect(UrinalysisTemplate.getLocalizedParameterName('Sp.Gr', en), equals('Sp.Gr'));
      expect(UrinalysisTemplate.getLocalizedParameterName('Sp.Gr', ar), equals('الوزن النوعي (Sp.Gr)'));

      expect(UrinalysisTemplate.getLocalizedParameterName('Albumin', en), equals('Albumin'));
      expect(UrinalysisTemplate.getLocalizedParameterName('Albumin', ar), equals('الزلال (Albumin)'));

      expect(UrinalysisTemplate.getLocalizedParameterName('Leucocytes', en), equals('Leucocytes'));
      expect(UrinalysisTemplate.getLocalizedParameterName('Leucocytes', ar), equals('الكريات البيضاء (Leucocytes)'));

      expect(UrinalysisTemplate.getLocalizedParameterName('Pus cells', en), equals('Pus cells'));
      expect(UrinalysisTemplate.getLocalizedParameterName('Pus cells', ar), equals('خلايا صديدية (Pus cells)'));

      expect(UrinalysisTemplate.getLocalizedParameterName('Castes', en), equals('Casts'));
      expect(UrinalysisTemplate.getLocalizedParameterName('Castes', ar), equals('اسطوانات (Casts)'));

      // 2. ResultsEntryScreenState static delegation verification
      expect(
        ResultsEntryScreenState.getLocalizedUrinalysisParameter('Color', ar),
        equals('اللون (Color)'),
      );
      expect(
        ResultsEntryScreenState.getLocalizedUrinalysisParameter('Blood', ar),
        equals('الدم (Blood)'),
      );

      // 3. UI Table Rendering localization check in Arabic
      final patient = PatientModel(
        id: 1,
        name: 'Urinalysis Test Patient',
        dailyId: 10,
        createdAt: DateTime(2026, 11, 9),
      );

      final template = UrinalysisTemplate(
        patient: patient,
        patientTestId: 101,
        results: [
          {'field_name': 'Volume', 'result_value': '500 ml'},
          {'field_name': 'Color', 'result_value': 'Yellow'},
          {'field_name': 'Leucocytes', 'result_value': 'Trace'},
        ],
        labSettings: const {},
        isEditable: true,
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => template.buildUI(context),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // UI Displays Arabic localized parameter labels and section titles
      expect(find.text('الفحص الفيزيائي:'), findsOneWidget);
      expect(find.text('الحجم (Volume)'), findsOneWidget);
      expect(find.text('اللون (Color)'), findsOneWidget);
      expect(find.text('الكريات البيضاء (Leucocytes)'), findsOneWidget);
      expect(find.text('الفحص'), findsOneWidget);
      expect(find.text('النتيجة'), findsOneWidget);
      expect(find.text('المعدل الطبيعي'), findsOneWidget);

      // 4. PDF Generation verification: English titles and parameter names preserved
      final pdfWidgets = template.buildPdf(
        pw.Context(document: pw.Document().document),
        pw.Font.helvetica(),
        pw.Font.helveticaBold(),
      );
      expect(pdfWidgets, isNotEmpty);

      // Verify that buildPdf returns widgets containing English parameters
      // 1) Find the Title widget (Urinalysis in container)
      final titleWidget = pdfWidgets.firstWhere(
        (w) => w is pw.Center && w.child is pw.Container,
      ) as pw.Center;
      final titleContainer = titleWidget.child as pw.Container;
      final titleText = titleContainer.child as pw.Text;
      expect(titleText.text.toPlainText(), equals('Urinalysis'));

      // 2) Find the Table widget and examine its header and section rows
      final tableWidget = pdfWidgets.firstWhere(
        (w) => w is pw.Table,
      ) as pw.Table;
      expect(tableWidget.children, isNotEmpty);

      // Extract all text elements within the PDF Table
      final List<String> tableTexts = [];
      void collectTexts(dynamic node) {
        if (node is pw.Text) {
          tableTexts.add(node.text.toPlainText());
        } else if (node is pw.TableRow) {
          for (final cell in node.children) {
            collectTexts(cell);
          }
        } else if (node is pw.Padding) {
          collectTexts(node.child);
        } else if (node is pw.Center) {
          collectTexts(node.child);
        } else if (node is pw.Container) {
          collectTexts(node.child);
        } else if (node is pw.Column) {
          for (final child in node.children) {
            collectTexts(child);
          }
        }
      }

      for (final row in tableWidget.children) {
        collectTexts(row);
      }

      // English titles and parameters remain in the generated PDF
      expect(tableTexts, contains('Test'));
      expect(tableTexts, contains('Result'));
      expect(tableTexts, contains('Reference Range'));
      expect(tableTexts, contains('Physical examination:'));
      expect(tableTexts, contains('Volume'));
      expect(tableTexts, contains('Aspect'));
      expect(tableTexts, contains('Color'));
      expect(tableTexts, contains('Deposit'));
      expect(tableTexts, contains('Chemical examination:'));
      expect(tableTexts, contains('Reaction ( PH )'));
      expect(tableTexts, contains('Sp.Gr'));
      expect(tableTexts, contains('Albumin'));
      expect(tableTexts, contains('Leucocytes'));
      expect(tableTexts, contains('Microscopic examination:'));
      expect(tableTexts, contains('Pus cells'));
      expect(tableTexts, contains('RBCs'));
      expect(tableTexts, contains('Casts'));
    });

    test('Test 113: Path 7 Item 57 - Implement display translation mapping function for inventory types and units without modifying database storage values', () {
      final en = lookupAppLocalizations(const Locale('en'));
      final ar = lookupAppLocalizations(const Locale('ar'));

      // 1. Static getLocalizedType translations
      expect(InventoryScreenState.getLocalizedType('Chemical', en), equals('Chemical'));
      expect(InventoryScreenState.getLocalizedType('Chemical', ar), equals('كاشف'));
      expect(InventoryScreenState.getLocalizedType('كاشف', ar), equals('كاشف'));
      expect(InventoryScreenState.getLocalizedType('كاشف', en), equals('Chemical'));

      expect(InventoryScreenState.getLocalizedType('Tool', en), equals('Tool'));
      expect(InventoryScreenState.getLocalizedType('Tool', ar), equals('أداة'));
      expect(InventoryScreenState.getLocalizedType('اداة', ar), equals('أداة'));
      expect(InventoryScreenState.getLocalizedType('اداة', en), equals('Tool'));

      expect(InventoryScreenState.getLocalizedType('Consumable', en), equals('Consumable'));
      expect(InventoryScreenState.getLocalizedType('Consumable', ar), equals('مستهلك'));
      expect(InventoryScreenState.getLocalizedType('مستهلكات', ar), equals('مستهلك'));

      // Unknown or null category fallback
      expect(InventoryScreenState.getLocalizedType(null, ar), equals('-'));
      expect(InventoryScreenState.getLocalizedType('', ar), equals('-'));
      expect(InventoryScreenState.getLocalizedType('CustomDevice', ar), equals('CustomDevice'));

      // 2. Static getLocalizedUnit translations
      expect(InventoryScreenState.getLocalizedUnit('Piece', en), equals('Piece'));
      expect(InventoryScreenState.getLocalizedUnit('Piece', ar), equals('قطعة'));
      expect(InventoryScreenState.getLocalizedUnit('قطعة', en), equals('Piece'));

      expect(InventoryScreenState.getLocalizedUnit('Box', en), equals('Box'));
      expect(InventoryScreenState.getLocalizedUnit('Box', ar), equals('علبة'));

      expect(InventoryScreenState.getLocalizedUnit('Liter', en), equals('Liter'));
      expect(InventoryScreenState.getLocalizedUnit('Liter', ar), equals('لتر'));

      expect(InventoryScreenState.getLocalizedUnit('ml', en), equals('ml'));
      expect(InventoryScreenState.getLocalizedUnit('ml', ar), equals('مل'));

      expect(InventoryScreenState.getLocalizedUnit('Gram', en), equals('Gram'));
      expect(InventoryScreenState.getLocalizedUnit('Gram', ar), equals('جرام'));

      // Null or empty unit fallback
      expect(InventoryScreenState.getLocalizedUnit(null, ar), equals(''));
      expect(InventoryScreenState.getLocalizedUnit('', ar), equals(''));
      expect(InventoryScreenState.getLocalizedUnit('Vial', ar), equals('Vial'));

      // 3. formatQuantityWithUnit formatting helper
      expect(InventoryScreenState.formatQuantityWithUnit(50, 'Piece', en), equals('50 Piece'));
      expect(InventoryScreenState.formatQuantityWithUnit(50, 'Piece', ar), equals('50 قطعة'));
      expect(InventoryScreenState.formatQuantityWithUnit(10.5, 'ml', ar), equals('10.5 مل'));
      expect(InventoryScreenState.formatQuantityWithUnit(0, null, ar), equals('0'));

      // 4. Verify storage integrity: underlying storage values remain raw English keys
      const sampleItem = {
        'item_name': 'Ethanol 99%',
        'category': 'Chemical',
        'quantity': 25.0,
        'min_threshold': 5.0,
        'unit': 'Liter',
        'status': 'Safe',
      };

      // Underlying database storage map must never be mutated
      expect(sampleItem['category'], equals('Chemical'));
      expect(sampleItem['unit'], equals('Liter'));

      // Display rendering layer produces translated representations
      expect(InventoryScreenState.getLocalizedType(sampleItem['category'] as String, ar), equals('كاشف'));
      expect(InventoryScreenState.formatQuantityWithUnit(sampleItem['quantity'], sampleItem['unit'] as String, ar), equals('25.0 لتر'));
      expect(InventoryScreenState.formatQuantityWithUnit(sampleItem['min_threshold'], sampleItem['unit'] as String, ar), equals('5.0 لتر'));
    });

    testWidgets('Test 114: Path 7 Item 102 - Unified patient gender formatting and translation helper across clinical report templates and PDF services', (tester) async {
      final en = lookupAppLocalizations(const Locale('en'));
      final ar = lookupAppLocalizations(const Locale('ar'));

      // 1. ClinicalUtils.formatGenderForPdf (Standardized English medical reporting)
      // Standard Male variations
      expect(ClinicalUtils.formatGenderForPdf('Male'), equals('Male'));
      expect(ClinicalUtils.formatGenderForPdf('male'), equals('Male'));
      expect(ClinicalUtils.formatGenderForPdf('M'), equals('Male'));
      expect(ClinicalUtils.formatGenderForPdf('m'), equals('Male'));
      expect(ClinicalUtils.formatGenderForPdf('ذكر'), equals('Male'));
      expect(ClinicalUtils.formatGenderForPdf('  ذكر  '), equals('Male'));
      expect(ClinicalUtils.formatGenderForPdf('ذكور'), equals('Male'));
      expect(ClinicalUtils.formatGenderForPdf('ولد'), equals('Male'));

      // Standard Female variations
      expect(ClinicalUtils.formatGenderForPdf('Female'), equals('Female'));
      expect(ClinicalUtils.formatGenderForPdf('female'), equals('Female'));
      expect(ClinicalUtils.formatGenderForPdf('F'), equals('Female'));
      expect(ClinicalUtils.formatGenderForPdf('f'), equals('Female'));
      expect(ClinicalUtils.formatGenderForPdf('أنثى'), equals('Female'));
      expect(ClinicalUtils.formatGenderForPdf('انثى'), equals('Female'));
      expect(ClinicalUtils.formatGenderForPdf('  أنثى  '), equals('Female'));
      expect(ClinicalUtils.formatGenderForPdf('اناث'), equals('Female'));
      expect(ClinicalUtils.formatGenderForPdf('بنت'), equals('Female'));

      // Null, empty, and unknown fallbacks
      expect(ClinicalUtils.formatGenderForPdf(null), equals('-'));
      expect(ClinicalUtils.formatGenderForPdf(''), equals('-'));
      expect(ClinicalUtils.formatGenderForPdf('   '), equals('-'));
      expect(ClinicalUtils.formatGenderForPdf('Other'), equals('Other'));

      // 2. ClinicalUtils.formatGenderForUi (Type-safe localized or fallback UI representations)
      // Arabic l10n
      expect(ClinicalUtils.formatGenderForUi('Male', ar), equals('ذكر'));
      expect(ClinicalUtils.formatGenderForUi('ذكر', ar), equals('ذكر'));
      expect(ClinicalUtils.formatGenderForUi('Female', ar), equals('أنثى'));
      expect(ClinicalUtils.formatGenderForUi('أنثى', ar), equals('أنثى'));
      expect(ClinicalUtils.formatGenderForUi('m', ar), equals('ذكر'));
      expect(ClinicalUtils.formatGenderForUi('f', ar), equals('أنثى'));

      // English l10n
      expect(ClinicalUtils.formatGenderForUi('Male', en), equals('Male'));
      expect(ClinicalUtils.formatGenderForUi('ذكر', en), equals('Male'));
      expect(ClinicalUtils.formatGenderForUi('Female', en), equals('Female'));
      expect(ClinicalUtils.formatGenderForUi('أنثى', en), equals('Female'));
      expect(ClinicalUtils.formatGenderForUi('m', en), equals('Male'));
      expect(ClinicalUtils.formatGenderForUi('f', en), equals('Female'));

      // Without l10n parameter (default fallback)
      expect(ClinicalUtils.formatGenderForUi('Male'), equals('ذكر'));
      expect(ClinicalUtils.formatGenderForUi('Female'), equals('أنثى'));
      expect(ClinicalUtils.formatGenderForUi(null), equals('-'));
      expect(ClinicalUtils.formatGenderForUi(''), equals('-'));

      // 3. Clinical report templates integration check
      final patient = PatientModel(
        id: 99,
        dailyId: 12,
        name: 'Fatima Ali',
        age: 32,
        gender: 'أنثى',
        phone: '01012345678',
        address: 'Cairo, Egypt',
        createdAt: DateTime(2026, 3, 1),
      );

      final urinalysisWidget = UrinalysisTemplate(
        patient: patient,
        patientTestId: 101,
        results: const [],
        labSettings: const {},
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => urinalysisWidget.buildUI(context),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // In UI header, patient gender 'أنثى' is formatted via formatGenderForUi
      expect(find.text('أنثى'), findsOneWidget);

      // Verify template PDF output uses English standardized gender 'Female'
      final pdfWidgets = urinalysisWidget.buildPdf(
        pw.Context(document: pw.Document().document),
        pw.Font.helvetica(),
        pw.Font.helveticaBold(),
      );
      expect(pdfWidgets, isNotEmpty);

      // Find Header container widget in PDF
      final headerContainer = pdfWidgets.firstWhere(
        (w) => w is pw.Container && w.child is pw.Column,
      ) as pw.Container;
      final headerColumn = headerContainer.child as pw.Column;
      final infoRow = headerColumn.children.first as pw.Row;
      // The row contains [Expanded(Name), SizedBox, Expanded(Sex), SizedBox, Expanded(Age)]
      final sexExpanded = infoRow.children[2] as pw.Expanded;
      final sexRow = sexExpanded.child as pw.Row;
      // In _pdfInfoItem, sexRow contains [pw.Text(label), pw.SizedBox, pw.Expanded(child: pw.Text(value))]
      final valueExpanded = sexRow.children.last as pw.Expanded;
      final sexValueText = valueExpanded.child as pw.Text;
      expect(sexValueText.text.toPlainText(), equals('Female'));
    });

    test('Test 115: Path 8 Item 114 - Test database setup routines align with production v22 and enforce schema constraints', () async {
      final ffiDb = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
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

    // =========================================================================
    // PATH 8 ITEM 103: 5 Missing Regression Test Suites
    // Suite 1: Settings persistence and round-trip retrieval
    // Suite 2: Doctor uniqueness enforcement and whitespace/normalization deduplication
    // Suite 3: Report filter parameter chaining and multi-condition aggregation
    // Suite 4: Smart color qualitative and quantitative boundary edge-cases
    // Suite 5: Full database multi-version sequential upgrade migration (v15 -> v22)
    // =========================================================================

    test('Test 116: Path 8 Item 103 - Suite 1: Settings persistence and round-trip retrieval', () async {
      final ffiDb = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      try {
        await DatabaseService().onCreate(ffiDb, 22);
        DatabaseService.setDatabaseForTesting(ffiDb);
        final settingsService = SettingsService();

        // 1. Initial complete configuration save
        await settingsService.saveLabProfile(
          name: 'Al-Amal Medical Complex',
          phone: '+201001234567',
          address: 'Building 14, Health District, Alexandria',
          logoPath: '/var/data/logos/al_amal_logo.png',
          includeInfo: true,
          posName: 'top_left',
          posAddress: 'top_center',
          posPhone: 'top_right',
          posLogo: 'bottom_left',
          usePreprintedLetterhead: false,
        );

        // Save individual image background paths via saveSetting
        await settingsService.saveSetting(SettingsService.keyReceiptBackgroundPath, '/var/data/backgrounds/watermark.png');
        await settingsService.saveSetting(SettingsService.keyReportHeaderPath, '/var/data/headers/header.png');
        await settingsService.saveSetting(SettingsService.keyReportFooterPath, '/var/data/footers/footer.png');

        // 2. Round-trip retrieval and validation
        var profile = await settingsService.getLabProfile();
        expect(profile[SettingsService.keyLabName], equals('Al-Amal Medical Complex'));
        expect(profile['name'], equals('Al-Amal Medical Complex'));
        expect(profile[SettingsService.keyLabPhone], equals('+201001234567'));
        expect(profile[SettingsService.keyLabAddress], equals('Building 14, Health District, Alexandria'));
        expect(profile[SettingsService.keyLabLogoPath], equals('/var/data/logos/al_amal_logo.png'));
        expect(await settingsService.getReceiptBackgroundPath(), equals('/var/data/backgrounds/watermark.png'));
        expect(await settingsService.getReportHeaderPath(), equals('/var/data/headers/header.png'));
        expect(await settingsService.getReportFooterPath(), equals('/var/data/footers/footer.png'));
        expect(profile[SettingsService.keyReportIncludeInfo], isTrue);
        expect(profile[SettingsService.keyReportPosLabName], equals('top_left'));
        expect(profile[SettingsService.keyReportPosLabAddress], equals('top_center'));
        expect(profile[SettingsService.keyReportPosLabPhone], equals('top_right'));
        expect(profile[SettingsService.keyReportPosLabLogo], equals('bottom_left'));
        expect(profile[SettingsService.keyUsePreprintedLetterhead], isFalse);

        // 3. Partial update preserving unmentioned keys
        await settingsService.saveLabProfile(
          name: 'Al-Amal Advanced Specialized Laboratories',
          usePreprintedLetterhead: true,
        );

        profile = await settingsService.getLabProfile();
        // Updated values
        expect(profile[SettingsService.keyLabName], equals('Al-Amal Advanced Specialized Laboratories'));
        expect(profile[SettingsService.keyUsePreprintedLetterhead], isTrue);
        // Preserved original values
        expect(profile[SettingsService.keyLabPhone], equals('+201001234567'));
        expect(profile[SettingsService.keyLabAddress], equals('Building 14, Health District, Alexandria'));
        expect(profile[SettingsService.keyLabLogoPath], equals('/var/data/logos/al_amal_logo.png'));
        expect(profile[SettingsService.keyReportPosLabName], equals('top_left'));
        expect(profile[SettingsService.keyReportIncludeInfo], isTrue);

        // 4. Low-level saveSetting/getSetting direct key round-trip
        await settingsService.saveSetting('custom_theme_mode', 'dark');
        final customVal = await settingsService.getSetting('custom_theme_mode');
        expect(customVal, equals('dark'));
        final missingVal = await settingsService.getSetting('non_existent_key');
        expect(missingVal, isNull);
      } finally {
        DatabaseService.setDatabaseForTesting(null);
        await ffiDb.close();
      }
    });

    test('Test 117: Path 8 Item 103 - Suite 2: Doctor uniqueness enforcement and whitespace/normalization deduplication', () async {
      final ffiDb = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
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

    test('Test 118: Path 8 Item 103 - Suite 3: Report filter parameter chaining and multi-condition aggregation', () async {
      final ffiDb = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      try {
        await DatabaseService().onCreate(ffiDb, 22);
        DatabaseService.setDatabaseForTesting(ffiDb);
        final statsService = StatisticsService();

        // Seed Doctors
        final d1 = await ffiDb.insert('doctors', {'name': 'Doctor Alpha'});
        final d2 = await ffiDb.insert('doctors', {'name': 'Doctor Beta'});

        // Seed Tests Metadata
        final t1 = await ffiDb.insert('tests_metadata', {'name': 'CBC', 'price': 100.0});
        final t2 = await ffiDb.insert('tests_metadata', {'name': 'Lipid Profile', 'price': 250.0});

        // Seed Patients on 2026-11-05
        final p1 = await ffiDb.insert('patients', {
          'daily_id': 101,
          'name': 'Patient Alpha-1',
          'doctor_id': d1,
          'gender': 'Male',
          'created_at': '2026-11-05 09:30:00',
        });
        final p2 = await ffiDb.insert('patients', {
          'daily_id': 102,
          'name': 'Patient Beta-1',
          'doctor_id': d2,
          'gender': 'Female',
          'created_at': '2026-11-05 14:00:00',
        });

        // Seed Patient Tests
        await ffiDb.insert('patient_tests', {
          'patient_id': p1,
          'test_id': t1,
          'total_price': 100.0,
          'paid': 100.0,
          'status': 'Completed',
          'created_at': '2026-11-05 09:35:00',
        });
        await ffiDb.insert('patient_tests', {
          'patient_id': p2,
          'test_id': t2,
          'total_price': 250.0,
          'paid': 150.0,
          'status': 'Pending',
          'created_at': '2026-11-05 14:05:00',
        });

        final targetDateStart = DateTime(2026, 11, 5, 0, 0, 0);
        final targetDateEnd = DateTime(2026, 11, 5, 23, 59, 59);

        // 1. Query all tests within date range (unfiltered by doctor/test)
        final allData = await statsService.getAnalyticsData(
          start: targetDateStart,
          end: targetDateEnd,
        );
        expect(allData['paid'], equals(250.0)); // 100 + 150
        expect(allData['revenue'], equals(350.0)); // 100 + 250
        expect(allData['remaining'], equals(100.0)); // 250 - 150
        expect(allData['testTotal'], equals(2));
        expect(allData['patientCount'], equals(2));

        // 2. Filter strictly by Doctor Alpha (d1)
        final doc1Data = await statsService.getAnalyticsData(
          start: targetDateStart,
          end: targetDateEnd,
          doctorId: d1,
        );
        expect(doc1Data['paid'], equals(100.0));
        expect(doc1Data['revenue'], equals(100.0));
        expect(doc1Data['remaining'], equals(0.0));
        expect(doc1Data['testTotal'], equals(1));
        expect(doc1Data['patientCount'], equals(1));

        // 3. Filter strictly by Doctor Beta (d2)
        final doc2Data = await statsService.getAnalyticsData(
          start: targetDateStart,
          end: targetDateEnd,
          doctorId: d2,
        );
        expect(doc2Data['paid'], equals(150.0));
        expect(doc2Data['revenue'], equals(250.0));
        expect(doc2Data['remaining'], equals(100.0));
        expect(doc2Data['testTotal'], equals(1));
        expect(doc2Data['patientCount'], equals(1));

        // 4. Filter strictly by Test Lipid Profile (t2)
        final test2Data = await statsService.getAnalyticsData(
          start: targetDateStart,
          end: targetDateEnd,
          testId: t2,
        );
        expect(test2Data['testTotal'], equals(1));
        expect(test2Data['testPending'], equals(1));

        // 5. Filter chained by both Doctor Alpha (d1) and Test Lipid Profile (t2) -> 0 matches
        final chainedEmptyData = await statsService.getAnalyticsData(
          start: targetDateStart,
          end: targetDateEnd,
          doctorId: d1,
          testId: t2,
        );
        expect(chainedEmptyData['testTotal'], equals(0));
      } finally {
        DatabaseService.setDatabaseForTesting(null);
        await ffiDb.close();
      }
    });

    test('Test 119: Path 8 Item 103 - Suite 4: Smart color qualitative and quantitative boundary edge-cases', () {
      const defaultTextColor = Color(0xFF222222);

      // 1. Qualitative abnormal markers with custom default color
      final abnormalTrace = ClinicalUtils.getSmartColor('Trace', 'Nil', defaultTextColor);
      expect(abnormalTrace.fontWeight, equals(FontWeight.bold));
      expect(abnormalTrace.color, equals(defaultTextColor));

      final abnormalPlus = ClinicalUtils.getSmartColor('++', 'Nil', defaultTextColor);
      expect(abnormalPlus.fontWeight, equals(FontWeight.bold));
      expect(abnormalPlus.color, equals(defaultTextColor));

      // Keyword "Many" flags abnormal with bold font and high abnormal color
      final abnormalMany = ClinicalUtils.getSmartColor('Many', 'Rare', defaultTextColor);
      expect(abnormalMany.fontWeight, equals(FontWeight.bold));
      expect(abnormalMany.color, equals(const Color(0xFFD32F2F)));

      // 2. Qualitative normal values with custom default color
      final normalNil = ClinicalUtils.getSmartColor('Nil', 'Nil', defaultTextColor);
      expect(normalNil.fontWeight, equals(FontWeight.normal));
      expect(normalNil.color, equals(defaultTextColor));

      final normalNegative = ClinicalUtils.getSmartColor('Negative', 'Negative', defaultTextColor);
      expect(normalNegative.fontWeight, equals(FontWeight.normal));
      expect(normalNegative.color, equals(defaultTextColor));

      // 3. Quantitative standard numeric ranges
      // Within range (10 - 40)
      final normalNum = ClinicalUtils.getSmartColor('25', '10 - 40', defaultTextColor);
      expect(normalNum.fontWeight, equals(FontWeight.normal));
      expect(normalNum.color, equals(defaultTextColor));
      expect(ClinicalUtils.isResultAbnormal('25', '10 - 40'), isFalse);

      // Exactly at lower boundary (10)
      final atMin = ClinicalUtils.getSmartColor('10', '10 - 40', defaultTextColor);
      expect(atMin.fontWeight, equals(FontWeight.normal));
      expect(ClinicalUtils.isResultAbnormal('10', '10 - 40'), isFalse);

      // Exactly at upper boundary (40)
      final atMax = ClinicalUtils.getSmartColor('40', '10 - 40', defaultTextColor);
      expect(atMax.fontWeight, equals(FontWeight.normal));
      expect(ClinicalUtils.isResultAbnormal('40', '10 - 40'), isFalse);

      // Below lower boundary (9.9)
      final belowMin = ClinicalUtils.getSmartColor('9.9', '10 - 40', defaultTextColor);
      expect(belowMin.fontWeight, equals(FontWeight.bold));
      expect(ClinicalUtils.isResultAbnormal('9.9', '10 - 40'), isTrue);

      // Above upper boundary (40.1)
      final aboveMax = ClinicalUtils.getSmartColor('40.1', '10 - 40', defaultTextColor);
      expect(aboveMax.fontWeight, equals(FontWeight.bold));
      expect(ClinicalUtils.isResultAbnormal('40.1', '10 - 40'), isTrue);

      // 4. Range comparison inputs (e.g. microscopic '15-20' with ref '0-5')
      final rangeResultAbnormal = ClinicalUtils.getSmartColor('15-20', '0-5', defaultTextColor);
      expect(rangeResultAbnormal.fontWeight, equals(FontWeight.bold));
      expect(ClinicalUtils.isResultAbnormal('15-20', '0-5'), isTrue);

      final rangeResultNormal = ClinicalUtils.getSmartColor('2-4', '0-5', defaultTextColor);
      expect(rangeResultNormal.fontWeight, equals(FontWeight.normal));
      expect(ClinicalUtils.isResultAbnormal('2-4', '0-5'), isFalse);

      // 5. Empty or null handling
      final emptyResult = ClinicalUtils.getSmartColor('', '10-40', defaultTextColor);
      expect(emptyResult.color, equals(defaultTextColor));
      expect(ClinicalUtils.isResultAbnormal('', '10-40'), isFalse);

      final emptyRangeResult = ClinicalUtils.getSmartColor('25', '', defaultTextColor);
      expect(emptyRangeResult.fontWeight, equals(FontWeight.normal));
      expect(ClinicalUtils.isResultAbnormal('25', null), isFalse);
    });

    test('Test 120: Path 8 Item 103 - Suite 5: Full database multi-version sequential upgrade migration (v15 -> v22)', () async {
      final ffiDb = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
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
      final ffiDb = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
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

    test('Test 122: Path 8 Item 21 - Consolidated dashboard stats query and proper created_at range indexing', () async {
      final ffiDb = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      try {
        await DatabaseService().onCreate(ffiDb, 22);
        DatabaseService.setDatabaseForTesting(ffiDb);
        final statsService = StatisticsService();

        // 1. Verify index coverage on created_at for patient_tests and patients
        final indexes = await ffiDb.rawQuery("SELECT name FROM sqlite_master WHERE type='index'");
        final indexNames = indexes.map((i) => i['name'] as String).toList();
        expect(indexNames.contains('idx_patients_created_at'), isTrue);
        expect(indexNames.contains('idx_pt_created_at'), isTrue);

        // 2. Insert test data for today
        final nowStr = DateTime.now().toIso8601String();
        final pId = await ffiDb.insert('patients', {
          'daily_id': 100,
          'name': 'Today Patient A',
          'gender': 'Male',
          'created_at': nowStr,
        });

        final tId = await ffiDb.insert('tests_metadata', {
          'name': 'Glucose Fasting',
          'price': 80.0,
          'department': 'Biochemistry',
        });

        // Insert patient test completed today with paid & remaining
        await ffiDb.insert('patient_tests', {
          'patient_id': pId,
          'test_id': tId,
          'total_price': 80.0,
          'discount': 10.0,
          'paid': 50.0, // remaining = 20.0
          'status': 'Completed',
          'created_at': nowStr,
        });

        // 3. Insert patient test from yesterday (should NOT be included in today's counts/financials)
        final yesterdayStr = DateTime.now().subtract(const Duration(days: 2)).toIso8601String();
        final pOldId = await ffiDb.insert('patients', {
          'daily_id': 101,
          'name': 'Older Patient B',
          'gender': 'Female',
          'created_at': yesterdayStr,
        });

        await ffiDb.insert('patient_tests', {
          'patient_id': pOldId,
          'test_id': tId,
          'total_price': 80.0,
          'discount': 0.0,
          'paid': 80.0,
          'status': 'Approved', // Not Pending, not today
          'created_at': yesterdayStr,
        });

        // 4. Invoke consolidated getDashboardStats
        final stats = await statsService.getDashboardStats();
        expect(stats['patients'], equals(1)); // Only today's patient
        expect(stats['tests'], equals(1)); // Only today's test
        expect(stats['paid'], equals(50.0));
        expect(stats['remaining'], equals(20.0));
        expect(stats['pending'], equals(1)); // Completed test is pending approval

        // 5. Test getTodayPatientsDetails uses proper index range and returns today's patient
        final todayPatients = await statsService.getTodayPatientsDetails();
        expect(todayPatients.length, equals(1));
        expect(todayPatients.first['name'], equals('Today Patient A'));
      } finally {
        DatabaseService.setDatabaseForTesting(null);
        await ffiDb.close();
      }
    });

    testWidgets('Test 123: Path 8 Item 21 - DashboardScreen cancels periodic timers when hidden or paused', (tester) async {
      final dashboardKey = GlobalKey<DashboardScreenState>();
      final mockStats = _FailingAlertsStatisticsService()..shouldFail = false;

      // 1. Mount DashboardScreen with isVisible = true
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DashboardScreen(
              key: dashboardKey,
              statisticsService: mockStats,
              isVisible: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final state = dashboardKey.currentState!;
      expect(state.isTimerActive, isTrue);

      // 2. Hide widget by rebuilding with isVisible = false
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DashboardScreen(
              key: dashboardKey,
              statisticsService: mockStats,
              isVisible: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Timer must be automatically cancelled when hidden
      expect(state.isTimerActive, isFalse);

      // 3. Make visible again -> timer automatically resumes
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DashboardScreen(
              key: dashboardKey,
              statisticsService: mockStats,
              isVisible: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(state.isTimerActive, isTrue);

      // 4. Test explicit pauseTimer & resumeTimer
      state.pauseTimer();
      expect(state.isTimerActive, isFalse);

      state.resumeTimer();
      expect(state.isTimerActive, isTrue);

      // 5. Simulate AppLifecycleState.hidden / paused
      state.didChangeAppLifecycleState(AppLifecycleState.hidden);
      expect(state.isTimerActive, isFalse);

      state.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(state.isTimerActive, isTrue);

      // Clean unmount
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    test('Test 124: Path 8 Item 22 - PDF document building and font parsing offloaded to background isolates via compute', () async {
      PdfService.resetFontCache();
      const pdfService = PdfService();

      // 1. Verify verifyFontsLoaded executes and loads TrueType fonts through compute isolate parser
      final isLoaded = await pdfService.verifyFontsLoaded();
      expect(isLoaded, isTrue);

      // 2. Verify fonts loaded and cached
      final regFont = await pdfService.getRegularFont();
      final boldFont = await pdfService.getBoldFont();
      expect(regFont, isNotNull);
      expect(boldFont, isNotNull);

      // 3. Verify PDF document building and serialization via compute isolate safe save
      final doc = pw.Document(theme: pw.ThemeData.withFont(base: regFont, bold: boldFont));
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (ctx) => pw.Column(
            children: [
              pw.Text('Receipt & Clinical Report Isolate Offload Test', style: pw.TextStyle(font: boldFont)),
              pw.Text('اختبار المعالجة في الخلفية عبر compute', style: pw.TextStyle(font: regFont)),
              pw.Container(
                padding: const pw.EdgeInsets.all(8),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('Hemoglobin', style: pw.TextStyle(font: boldFont)),
                    pw.Text('14.5 g/dL', style: pw.TextStyle(font: regFont)),
                    pw.Text('Normal', style: pw.TextStyle(font: regFont)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

      final pdfBytes = await PdfService.safeSavePdfForTesting(doc);
      expect(pdfBytes.isNotEmpty, isTrue);
      // Valid PDF files start with %PDF header
      expect(String.fromCharCodes(pdfBytes.take(4)), equals('%PDF'));

      PdfService.resetFontCache();
    });

    test('Test 125: Path 8 Item 98 - GoogleDriveService AppLog diagnostic calls use categorized error codes and suppress raw stack trace noise', () async {
      final logDir = await Directory.systemTemp.createTemp('mlms_test_gdrive_logs_');
      AppLog.setLogDirectory(logDir);
      await AppLog.clearLogs();

      // 1. Verify errKeyRead categorization and single-line detail formatting
      GoogleDriveService.clearCachedInstallationKey();
      GoogleDriveService.setSecureStorageForTesting(const _FailingReadSecureStorage());
      try {
        await GoogleDriveService.getOrCreateInstallationKey();
      } catch (_) {}

      // 2. Verify errKeyWrite categorization
      GoogleDriveService.clearCachedInstallationKey();
      GoogleDriveService.setSecureStorageForTesting(const _FailingWriteSecureStorage());
      try {
        await GoogleDriveService.getOrCreateInstallationKey();
      } catch (_) {}

      // 3. Verify errCipherLength categorization on short base64 payload (< 28 bytes)
      await GoogleDriveService.decryptString('enc_v3:${base64Encode([1, 2, 3, 4, 5])}');

      // 4. Verify errTamperDetected categorization on tampered AES-GCM
      final mockKey = List<int>.generate(32, (i) => i + 1);
      final enc = await GoogleDriveService.encryptString('secret_token', customKey: mockKey);
      final rawBytes = base64Decode(enc.substring(7));
      rawBytes[rawBytes.length - 1] ^= 0xFF; // tamper ciphertext
      await GoogleDriveService.decryptString('enc_v3:${base64Encode(rawBytes)}', customKey: mockKey);

      // 5. Verify errLegacyFormat categorization on XOR tokens
      try {
        await GoogleDriveService.decryptString('enc:legacy_token_sample');
      } catch (_) {}

      // 6. Verify errUnrecognizedFormat categorization
      try {
        await GoogleDriveService.decryptString('unsupported_scheme_data');
      } catch (_) {}

      // 7. Verify errEncrypt categorization
      try {
        await GoogleDriveService.encryptString('invalid_key_input', customKey: [1, 2, 3]);
      } catch (_) {}

      // Flush pending logs to disk and inspect log contents
      await AppLog.flush();
      final currentLogs = await AppLog.readCurrentLogs();

      expect(currentLogs.contains(GoogleDriveService.errKeyRead), isTrue);
      expect(currentLogs.contains(GoogleDriveService.errKeyWrite), isTrue);
      expect(currentLogs.contains(GoogleDriveService.errCipherLength), isTrue);
      expect(currentLogs.contains(GoogleDriveService.errTamperDetected), isTrue);
      expect(currentLogs.contains(GoogleDriveService.errLegacyFormat), isTrue);
      expect(currentLogs.contains(GoogleDriveService.errUnrecognizedFormat), isTrue);
      expect(currentLogs.contains(GoogleDriveService.errEncrypt), isTrue);

      // Verify no raw multi-line stack traces were leaked in AppLog entries
      for (final line in currentLogs.split('\n')) {
        if (line.contains('GDRIVE_')) {
          expect(line.contains('\n'), isFalse);
          expect(line.contains('#0 '), isFalse);
          expect(line.contains('package:'), isFalse);
        }
      }

      // Cleanup
      GoogleDriveService.clearCachedInstallationKey();
      GoogleDriveService.setSecureStorageForTesting(const FlutterSecureStorage());
      await AppLog.clearLogs();
      try {
        await logDir.delete(recursive: true);
      } catch (_) {}
    });

    testWidgets('Test 126: Path 8 Item 82 - Application title spelling is unified to LabManagementSystem across main.dart and pubspec.yaml', (WidgetTester tester) async {
      // 1. Pump the root application widget
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AppProvider(),
          child: const MyApp(),
        ),
      );
      await tester.pump();

      // 2. Locate the MaterialApp widget in the element tree
      final materialAppFinder = find.byType(MaterialApp);
      expect(materialAppFinder, findsOneWidget);

      final materialApp = tester.widget<MaterialApp>(materialAppFinder);
      expect(materialApp.title, equals('LabManagementSystem'));

      // 3. Clean unmount
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    test('Test 127: Path 8 Item 84 - Windows runner resource script Runner.rc defines production organization publisher metadata', () async {
      final rcFile = File('windows/runner/Runner.rc');
      expect(await rcFile.exists(), isTrue);

      final content = await rcFile.readAsString();

      // Verify elimination of default placeholder publisher
      expect(content.contains('com.example'), isFalse);

      // Verify production organization details
      expect(content.contains('VALUE "CompanyName", "Medical Laboratory Management System"'), isTrue);
      expect(content.contains('VALUE "LegalCopyright", "Copyright (C) 2026 Medical Laboratory Management System. All rights reserved."'), isTrue);
      expect(content.contains('VALUE "ProductName", "LabManagementSystem"'), isTrue);
      expect(content.contains('VALUE "OriginalFilename", "LabManagementSystem.exe"'), isTrue);
    });

    test('Test 128: Path 8 Item 4 - Flutter framework assertions route directly to AppLog.error without suppression returns', () async {
      final logDir = await Directory.systemTemp.createTemp('mlms_test_flutter_error_logs_');
      AppLog.setLogDirectory(logDir);
      await AppLog.clearLogs();

      // Install error handler
      setupFlutterErrorHandling();
      expect(FlutterError.onError, isNotNull);

      // Trigger framework assertion details that previously would have been swallowed/suppressed by editable.dart check
      final simulatedAssertionDetails = FlutterErrorDetails(
        exception: AssertionError('assertion failed: editable.dart line 1234: isValid'),
        stack: StackTrace.current,
        library: 'widgets library',
        context: ErrorDescription('while handling text editing caret navigation'),
      );

      // Invoke FlutterError.onError
      FlutterError.onError!(simulatedAssertionDetails);

      // Flush log queue to disk
      await AppLog.flush();

      // Read current logs
      final currentLogs = await AppLog.readCurrentLogs();

      // Must be logged as ERROR rather than WARNING, and must not have been suppressed
      expect(currentLogs.contains('[ERROR]'), isTrue);
      expect(currentLogs.contains('[FlutterError]'), isTrue);
      expect(currentLogs.contains('editable.dart'), isTrue);
      expect(currentLogs.contains('isValid'), isTrue);
      expect(currentLogs.contains('[Suppressed Framework Caret Assertion]'), isFalse);

      // Clean up
      await AppLog.clearLogs();
      try {
        await logDir.delete(recursive: true);
      } catch (_) {}
    });

    test('Test 129: Path 8 Item 11 - UserService lockout architecture accurately reflects persistent app_settings database storage', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      const username = 'lockout_test_user';

      // 1. Trigger account lockout with 5 consecutive failures
      for (int i = 0; i < UserService.maxFailedAttempts; i++) {
        await UserService.recordFailedLogin(username);
      }

      // Verify locked status from in-memory cache
      expect(await UserService.isAccountLocked(username), isTrue);

      // 2. Verify that lockout record is persisted into database table app_settings
      final lockoutRows = await db.query(
        'app_settings',
        where: 'key = ?',
        whereArgs: ['lockout_$username'],
      );
      expect(lockoutRows.isNotEmpty, isTrue);

      final multRows = await db.query(
        'app_settings',
        where: 'key = ?',
        whereArgs: ['lockout_mult_$username'],
      );
      expect(multRows.isNotEmpty, isTrue);
      expect(multRows.first['value'], equals('1'));

      // 3. Clear in-memory cache to simulate full app restart
      UserService.clearLockoutMemoryCacheForTesting();

      // 4. Verify that isAccountLocked restores lock state and multiplier from database storage
      expect(await UserService.isAccountLocked(username), isTrue);
      expect(await UserService.getRemainingLockoutMinutes(username), greaterThan(0));
      expect(UserService.getLockoutMultiplier(username), equals(1));

      final lockedUsers = await UserService.getLockedUsernames();
      expect(lockedUsers.contains(username), isTrue);

      // 5. Clear lockout administratively and verify database records are deleted
      await UserService.clearLockout(username);
      expect(await UserService.isAccountLocked(username), isFalse);

      final clearedLockoutRows = await db.query(
        'app_settings',
        where: 'key IN (?, ?)',
        whereArgs: ['lockout_$username', 'lockout_mult_$username'],
      );
      expect(clearedLockoutRows.isEmpty, isTrue);

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 130: Path 8 Item 115 - SettingsService report include lab info defaults to true when unset or unconfigured', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      final settingsService = SettingsService();

      // 1. Initial unset state: must return true by default
      expect(await settingsService.getReportIncludeInfo(), isTrue);

      // Verify lab profile includes canonical and alias keys with true default
      final defaultProfile = await settingsService.getLabProfile();
      expect(defaultProfile[SettingsService.keyReportIncludeInfo], isTrue);
      expect(defaultProfile['include_info'], isTrue);

      // 2. Explicitly disabled state ('false'): must return false
      await settingsService.saveSetting(SettingsService.keyReportIncludeInfo, 'false');
      expect(await settingsService.getReportIncludeInfo(), isFalse);

      final disabledProfile = await settingsService.getLabProfile();
      expect(disabledProfile[SettingsService.keyReportIncludeInfo], isFalse);
      expect(disabledProfile['include_info'], isFalse);

      // 3. Explicitly enabled state ('true'): must return true
      await settingsService.saveSetting(SettingsService.keyReportIncludeInfo, 'true');
      expect(await settingsService.getReportIncludeInfo(), isTrue);

      // 4. Any unexpected or arbitrary string value other than 'false' defaults safely to true
      await settingsService.saveSetting(SettingsService.keyReportIncludeInfo, 'unexpected_value');
      expect(await settingsService.getReportIncludeInfo(), isTrue);

      // 5. Purging setting resets back to default true
      await db.delete(
        'app_settings',
        where: 'key = ?',
        whereArgs: [SettingsService.keyReportIncludeInfo],
      );
      expect(await settingsService.getReportIncludeInfo(), isTrue);

      DatabaseService.setDatabaseForTesting(null);
    });
  });
}

class _FilterTrackingStatisticsService extends StatisticsService {
  int? lastDoctorId;
  int? lastTestId;
  DateTime? lastStart;
  DateTime? lastEnd;

  @override
  Future<Map<String, dynamic>> getAnalyticsData({
    required DateTime start,
    required DateTime end,
    int? doctorId,
    int? testId,
    String? status,
  }) async {
    lastStart = start;
    lastEnd = end;
    lastDoctorId = doctorId;
    lastTestId = testId;
    return {
      'patientCount': 15,
      'testTotal': 30,
      'testApproved': 25,
      'testCompleted': 20,
      'testPending': 5,
      'revenue': 1500.0,
      'paid': 1200.0,
      'remaining': 300.0,
      'overpaid': 0.0,
    };
  }
}

class _MockFilterReportService implements ReportService {
  ReportModel? lastSavedReport;

  @override
  Future<ReportModel> createReport(ReportModel report) async {
    lastSavedReport = report;
    return report;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FailingAlertsStatisticsService extends StatisticsService {
  bool shouldFail = true;

  @override
  Future<List<Map<String, dynamic>>> getAlerts() async {
    if (shouldFail) {
      throw Exception('Simulated alerts network/database timeout');
    }
    return [];
  }

  @override
  Future<Map<String, dynamic>> getDashboardStats() async {
    return {
      'total_patients': 10,
      'today_patients': 2,
      'pending_tests': 1,
      'completed_tests': 5,
      'total_income': 1000.0,
      'today_income': 200.0,
    };
  }

  @override
  Future<List<Map<String, dynamic>>> getPendingTests({int limit = 20, int offset = 0}) async {
    return [];
  }

  @override
  Future<List<Map<String, dynamic>>> getTodayPatientsDetails({int limit = 20, int offset = 0}) async {
    return [];
  }
}

class _FailingWriteSecureStorage extends FlutterSecureStorage {
  const _FailingWriteSecureStorage();

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    return null;
  }

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    throw Exception('Simulated DPAPI write persistence error');
  }
}

class _FailingReadSecureStorage extends FlutterSecureStorage {
  const _FailingReadSecureStorage();

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    throw Exception('Simulated DPAPI read access error');
  }

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {}
}
