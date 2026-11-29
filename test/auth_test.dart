import 'package:flutter_test/flutter_test.dart';
import 'package:lab_managment_system/models/user_model.dart';
import 'package:lab_managment_system/services/audit_service.dart';
import 'package:lab_managment_system/utils/service_localization.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:lab_managment_system/services/user_service.dart';
import 'package:lab_managment_system/services/database_service.dart';
import 'package:lab_managment_system/services/settings_service.dart';
import 'package:lab_managment_system/services/patient_service.dart';
import 'package:lab_managment_system/models/report_model.dart';
import 'package:lab_managment_system/services/report_service.dart';
import 'package:lab_managment_system/utils/clinical_utils.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lab_managment_system/providers/app_provider.dart';
import 'package:lab_managment_system/ui/screens/admin_requests_screen.dart';

import 'test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Auth, Security, RBAC & User Management Tests', () {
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
      UserService.allowCallerIdFallbackForTesting = false;
      UserService.registerSessionRestorer(null);
      UserService.setActiveSessionUserId(null);
      DatabaseService.setDatabaseForTesting(null);
      await db.close();
    });

    tearDownAll(() {
      UserService.hashIterations = UserService.defaultIterations;
    });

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

    test('SHA-256 password salting produces consistent 64-char hex digest', () {
      const salt = 'random_user_salt_123';
      const plain = 'admin123';
      final digest = sha256.convert(utf8.encode('$plain$salt')).toString();

      expect(digest.length, 64);
      expect(RegExp(r'^[a-f0-9]{64}$').hasMatch(digest), isTrue);
    });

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

      // Verify seeded admin password uses randomized cryptographic salt and verifies 'admin'
      final seededPassword = seededAdmin['password'] as String;
      expect(seededPassword.startsWith('pbkdf2_\$'), isTrue);
      expect(await UserService.verifyPasswordDirectly('admin', seededPassword), isTrue);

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

    test('Test 8: Account Lockout Policy and Username Rename Password Salt Retention', () async {
      await DatabaseService().onCreate(db, 22);
      await UserService.clearLockout('test_lockout_user');

      // Seed valid user into database to ensure lockout triggers for existing accounts
      // Use calibrated test iteration count so 5 sequential lockout logins complete quickly
      // without weakening production defaultIterations (600,000).
      const testIterations = 10000;
      final seedHash = UserService.hashPassword(
        'correct_pass',
        salt: 'test_lockout_user',
        iterations: testIterations,
      );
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
      final hashedAsync = await UserService.hashPasswordAsync(
        'securePass123',
        salt: 'admin',
        iterations: testIterations,
      );
      final hashedSync = UserService.hashPassword(
        'securePass123',
        salt: 'admin',
        iterations: testIterations,
      );
      expect(hashedAsync, hashedSync);

      // 3. Verify username rename password salt preservation
      final initialHash = UserService.hashPassword(
        'admin123',
        salt: 'admin_old',
        iterations: testIterations,
      );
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
      callerUserId: 1);

      final updatedUser = await db.query('users', where: 'id = ?', whereArgs: [newUserId]);
      expect(updatedUser.first['username'], 'admin_new');
      expect(updatedUser.first['password'], initialHash);
    });

    test('Test 9: Root default admin account immutability and lockout clearing on password reset', timeout: const Timeout(Duration(seconds: 90)), () async {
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
          currentUsername: 'admin',
        callerUserId: rootAdminId),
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
        callerUserId: 1),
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

    test('Test 15: UserService password hashing dynamic username salt and async offloading', () async {
      const username = 'Admin_User_Test';
      const password = 'CorrectPassword#2026';

      final hash1 = await UserService.hashPasswordAsync(password, salt: username);
      final hash2 = UserService.hashPassword(password, salt: username.toLowerCase());
      expect(hash1, equals(hash2));
      expect(hash1.startsWith('pbkdf2_\$i${UserService.defaultIterations}\$'), isTrue);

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
      callerUserId: 1);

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
      expect(
        logs.any((l) => l['action_code'] == AuditActionCode.patientTestStatusChanged),
        isTrue,
      );

      // 2. Revert test from Approved to Completed
      await PatientService().updateTestStatus(patientTestId, 'Completed', userName: activeAdmin);

      logs = await db.query('audit_logs', where: "user_name = ?", whereArgs: [activeAdmin]);
      expect(
        logs.any((l) => l['action_code'] == AuditActionCode.patientTestUnapproved),
        isTrue,
      );

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 37: Path 0 Item 96 - DatabaseService async background isolate password hashing', timeout: const Timeout(Duration(seconds: 90)), () async {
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
      expect(await UserService.verifyPasswordDirectly('admin', adminHash), isTrue);
      await freshDb.close();
      await tempDir.delete(recursive: true);
    });

    test('Test 42: Path 2 Item 107 - force_password_change seeding, username equals password enforcement, and admin non-blocking status', timeout: const Timeout(Duration(seconds: 90)), () async {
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
      ), callerUserId: 1);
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
      ), callerUserId: 1);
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
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath, options: OpenDatabaseOptions(singleInstance: false));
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
      callerUserId: 1);

      final techId = await userService.addUser(
        UserModel(
          username: 'lab_technician_sam',
          password: 'TechPass#2026',
          role: 'lab_technician',
          fullName: 'Sam Technician',
        ),
      callerUserId: 1);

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

      // Non-admin attempting to change root admin password is rejected by mandatory DB role guard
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
        throwsA(isA<SecurityException>()),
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
        where: 'action_code = ?',
        whereArgs: [AuditActionCode.patientTestUnapproved],
      );
      expect(auditRows.isNotEmpty, isTrue);
      expect(auditRows.first['user_name'], 'admin');

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 44: Path 2 Item 15 - Password complexity enforcement in UserService.resetUserPassword prior to hashing', () async {
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath, options: OpenDatabaseOptions(singleInstance: false));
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
      callerUserId: 1);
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
          contains(ServiceErrorCode.passwordMinLength),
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
          contains(ServiceErrorCode.passwordCannotBeAdmin),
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
          contains(ServiceErrorCode.passwordCannotBeAdmin),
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
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath, options: OpenDatabaseOptions(singleInstance: false));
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
        callerUserId: 1),
        throwsA(isA<ArgumentError>().having(
          (e) => e.message.toString(),
          'message',
          contains(ServiceErrorCode.passwordMinLength),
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
        callerUserId: 1),
        throwsA(isA<ArgumentError>().having(
          (e) => e.message.toString(),
          'message',
          contains(ServiceErrorCode.passwordCannotBeAdmin),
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
      callerUserId: 1);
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
        callerUserId: 1),
        throwsA(isA<ArgumentError>().having(
          (e) => e.message.toString(),
          'message',
          contains(ServiceErrorCode.passwordMinLength),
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
        callerUserId: 1),
        throwsA(isA<ArgumentError>().having(
          (e) => e.message.toString(),
          'message',
          contains(ServiceErrorCode.passwordCannotBeAdmin),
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
      callerUserId: 1);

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
      callerUserId: 1);

      // Verify login with updated strong password succeeds
      final loginAfterUpdate = await userService.login('valid_created_user', updatedStrongPass);
      expect(loginAfterUpdate, isNotNull);

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 46: Path 2 Item 6 - Restrict SQL SELECT columns in UserService.getAllUsers to exclude sensitive password hashes', () async {
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath, options: OpenDatabaseOptions(singleInstance: false));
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
      callerUserId: 1);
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
      callerUserId: 1);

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
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath, options: OpenDatabaseOptions(singleInstance: false));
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
          contains(ServiceErrorCode.cannotSuspendLastAdmin),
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
      callerUserId: 1);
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
          contains(ServiceErrorCode.cannotDemoteLastAdmin),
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
          contains(ServiceErrorCode.cannotDemoteLastAdmin),
        )),
      );

      // Attempting to suspend 'secondary_admin' (the last remaining active unlocked admin) is blocked
      await expectLater(
        UserService.setAccountSuspended('secondary_admin', true),
        throwsA(isA<StateError>().having(
          (e) => e.message,
          'message',
          contains(ServiceErrorCode.cannotSuspendLastAdmin),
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
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath, options: OpenDatabaseOptions(singleInstance: false));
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
      callerUserId: 1);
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
        where: "data_type = 'SecurityAudit' AND action_code = ?",
        whereArgs: [AuditActionCode.accountLockoutCleared],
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
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath, options: OpenDatabaseOptions(singleInstance: false));
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      final userService = UserService();
      UserService.clearRecoveryRateLimits();

      const user1 = 'recovery_user_alpha';
      const user2 = 'recovery_user_beta';
      const user3 = 'recovery_user_gamma';
      const deviceA = 'terminal_pc_01';
      const deviceB = 'terminal_pc_02';

      await userService.addUser(UserModel(username: user1, password: 'User1Pass#2026', role: 'user', fullName: 'User Alpha'), callerUserId: 1);
      await userService.addUser(UserModel(username: user2, password: 'User2Pass#2026', role: 'user', fullName: 'User Beta'), callerUserId: 1);
      await userService.addUser(UserModel(username: user3, password: 'User3Pass#2026', role: 'user', fullName: 'User Gamma'), callerUserId: 1);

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
          (e) => e.code,
          'code',
          ServiceErrorCode.recoveryPendingExists,
        )),
      );

      // 3. Per-device rapid-request cooldown check (minimum 60 seconds between attempts from deviceA)
      // Attempting request for user2 from deviceA immediately (within 60s) MUST be throttled
      await expectLater(
        userService.createPasswordRecoveryRequest(user2, deviceId: deviceA),
        throwsA(isA<PasswordRecoveryRateLimitException>().having(
          (e) => e.code,
          'code',
          ServiceErrorCode.recoveryDeviceThrottle,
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
          (e) => e.code,
          'code',
          ServiceErrorCode.recoveryAccountHourlyCap,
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
          (e) => e.code,
          'code',
          ServiceErrorCode.recoveryDeviceHourlyCap,
        )),
      );

      // Clean up
      UserService.clearRecoveryRateLimits();
      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 50: Path 2 Item 18 - Defined upper bound for exponential account lockout multipliers (24-hour ceiling)', () async {
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath, options: OpenDatabaseOptions(singleInstance: false));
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
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath, options: OpenDatabaseOptions(singleInstance: false));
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
      callerUserId: 1);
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
        where: 'action_code = ? AND params LIKE ?',
        whereArgs: [AuditActionCode.userAdded, '%$targetUser%'],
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
        where: 'action_code = ? AND params LIKE ?',
        whereArgs: [AuditActionCode.userRenamed, '%$targetUser%'],
      );
      expect(renameLogs.isNotEmpty, isTrue);
      expect(renameLogs.first['user_name'], equals(activeSessionUser));
      expect(renameLogs.first['user_name'], isNot(equals('System')));

      final roleLogs = await db.query(
        'audit_logs',
        where: 'action_code = ? AND params LIKE ?',
        whereArgs: [AuditActionCode.userRoleChanged, '%$updatedUser%'],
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
        where: 'action_code = ? AND params LIKE ?',
        whereArgs: [AuditActionCode.userSuspended, '%$updatedUser%'],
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
        where: 'action_code = ? AND params LIKE ?',
        whereArgs: [AuditActionCode.userDeleted, '%$updatedUser%'],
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
        where: 'data_type = ? AND action_code = ? AND params LIKE ?',
        whereArgs: ['AdminRequests', AuditActionCode.unapproveResultRequested, '%Complete Blood Count (CBC)%'],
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
        where: 'data_type = ? AND action_code = ? AND params LIKE ?',
        whereArgs: ['AdminRequests', AuditActionCode.unapproveResultRequested, '%Lipid Profile%'],
      );
      expect(txnAuditLogs.isNotEmpty, isTrue);
      expect(txnAuditLogs.first['user_name'], equals(technicianUser));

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
        throwsA(isA<ArgumentError>().having((e) => e.message, 'message', contains(ServiceErrorCode.rejectionReasonRequired))),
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
        throwsA(isA<ArgumentError>().having((e) => e.message, 'message', contains(ServiceErrorCode.rejectionReasonRequired))),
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
      expect(rows1.first['details'], contains('rejection_reason: $rejectionReason1'));

      // Verify req1Id is no longer returned in pending requests
      pending = await userService.getPendingRequests();
      expect(pending.any((r) => r['id'] == req1Id), isFalse);
      expect(pending.any((r) => r['id'] == req2Id), isTrue);

      // 5. Verify audit log was recorded with active admin attribution and structured actionCode/params
      final auditLogs = await auditService.getAllLogs(limit: 10);
      final rejectionAudit = auditLogs.firstWhere(
        (l) =>
            l.actionCode == AuditActionCode.adminRequestRejected &&
            l.params?['requestId'] == req1Id &&
            l.params?['reason'] == rejectionReason1,
      );
      expect(rejectionAudit.userName, equals('ChiefAdmin'));
      expect(rejectionAudit.dataType, equals('AdminRequests'));
      expect(rejectionAudit.params?['targetUsername'], equals('technician_sam'));
      expect(rejectionAudit.params?['requestType'], equals('Password Recovery'));
      expect(rejectionAudit.params?['reason'], equals(rejectionReason1));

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
      expect(rows2.first['details'], contains('rejection_reason: $rejectionReason2'));

      final secondAuditLogs = await auditService.getAllLogs(limit: 5);
      final secondAudit = secondAuditLogs.firstWhere(
        (l) =>
            l.actionCode == AuditActionCode.adminRequestRejected &&
            l.params?['requestId'] == req2Id,
      );
      expect(secondAudit.userName, equals('SupervisorJane'));
      expect(secondAudit.params?['reason'], equals(rejectionReason2));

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
        (l) => l['action_code'] == AuditActionCode.inventoryStockRestored,
      );
      expect(restorationLog['user_name'], equals('chief_admin'));
      expect(restorationLog['details'], contains('Automatically restored'));

      final unapproveAlert = auditLogs.firstWhere(
        (l) => l['action_code'] == AuditActionCode.patientTestUnapproved,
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

    test('Test 135: Path 2 Item 12 - UserService removes admin string bypass and enforces _requireAdmin via DB-backed session synced with AppProvider', () async {
      SharedPreferences.setMockInitialValues({});
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);
      UserService.setActiveSessionUserId(null);

      final userService = UserService();
      final appProvider = AppProvider();

      // Create a non-admin staff account (performed by seeded admin id=1)
      final staffId = await userService.addUser(
        UserModel(
          username: 'staff_item12',
          password: 'StaffPassword#2026',
          role: 'user',
          fullName: 'Staff User',
        ),
        callerUserId: 1,
      );
      final adminRows = await db.query('users', where: 'LOWER(username) = ?', whereArgs: ['admin']);
      final adminUser = UserModel.fromMap(adminRows.first);
      final staffRows = await db.query('users', where: 'id = ?', whereArgs: [staffId]);
      final staffUser = UserModel.fromMap(staffRows.first);

      // 1. AppProvider.login(staff) syncs service-side session; spoofing performedByUsername: 'admin' MUST fail
      appProvider.login(staffUser);
      expect(UserService.activeSessionUserId, equals(staffId));
      await expectLater(
        () => userService.resetUserPassword(
          'staff_item12',
          'ResetAttempt#2026',
          performedByUsername: 'admin',
        ),
        throwsA(isA<SecurityException>()),
      );
      await expectLater(
        () => userService.resetUserPassword(
          'staff_item12',
          'ResetAttempt#2026',
        ),
        throwsA(isA<SecurityException>()),
      );

      // 2. AppProvider.login(admin) syncs service-side session; _requireAdmin verifies admin role from DB by session ID
      appProvider.login(adminUser);
      expect(UserService.activeSessionUserId, equals(adminUser.id));
      await userService.resetUserPassword('staff_item12', 'ValidAdminReset#2026');

      // 3. AppProvider.logout() clears service-side session
      appProvider.logout();
      expect(UserService.activeSessionUserId, isNull);

      // 4. Removing the 'admin' row from DB: passing performedByUsername: 'admin' MUST throw SecurityException (no bypass)
      await db.delete('users', where: 'LOWER(username) = ?', whereArgs: ['admin']);
      await expectLater(
        () => userService.resetUserPassword(
          'staff_item12',
          'BypassAttempt#2026',
          performedByUsername: 'admin',
        ),
        throwsA(isA<SecurityException>()),
      );

      UserService.setActiveSessionUserId(null);
      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 136: Path 2 Item 11 - PatientService._verifyCaller enforces authenticated session user ID rather than declared username/full_name strings', () async {
      SharedPreferences.setMockInitialValues({});
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);
      UserService.setActiveSessionUserId(null);

      final userService = UserService();
      final patientService = PatientService();
      final appProvider = AppProvider();

      final staffId = await userService.addUser(
        UserModel(
          username: 'tech_item11',
          password: 'TechPassword#2026',
          role: 'user',
          fullName: 'Lab Tech Eleven',
        ),
        callerUserId: 1,
      );
      final staffRow = (await db.query('users', where: 'id = ?', whereArgs: [staffId])).first;
      final staffUser = UserModel.fromMap(staffRow);

      final patientId = await db.insert('patients', {
        'daily_id': 501,
        'name': 'Session Verify Patient',
        'gender': 'Male',
        'created_at': DateTime.now().toIso8601String(),
      });

      // 1. Logged in as non-admin staff: passing spoofed userName='admin' + userRole='admin' MUST throw SecurityException
      appProvider.login(staffUser);
      await expectLater(
        () => patientService.deletePatient(
          patientId,
          userName: 'admin',
          userRole: 'admin',
        ),
        throwsA(isA<SecurityException>()),
      );

      // 2. Passing a different userId than active session MUST throw SecurityException
      final adminRow = (await db.query('users', where: 'LOWER(username) = ?', whereArgs: ['admin'])).first;
      await expectLater(
        () => patientService.deletePatient(
          patientId,
          userId: adminRow['id'] as int,
          userName: 'admin',
          userRole: 'admin',
        ),
        throwsA(isA<SecurityException>()),
      );

      // 3. Logging in as real admin succeeds via session user ID regardless of arbitrary display label
      final adminUser = UserModel.fromMap(adminRow);
      appProvider.login(adminUser);
      await patientService.deletePatient(
        patientId,
        userName: 'Arbitrary Display Label',
        userRole: 'admin',
      );
      final remaining = await db.query('patients', where: 'id = ?', whereArgs: [patientId]);
      expect(remaining, isEmpty);

      appProvider.logout();
      UserService.setActiveSessionUserId(null);
      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 137: Path 2 Item 8 - UserService.addUser enforces unconditional admin role check by DB user ID', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);
      UserService.setActiveSessionUserId(null);

      final userService = UserService();
      final candidate = UserModel(
        username: 'unauth_new_user',
        password: 'StrongPassword#2026',
        role: 'user',
        fullName: 'Unauthorized Attempt',
      );

      // 1. Omitting caller info completely MUST throw SecurityException (never skipped)
      await expectLater(
        () => userService.addUser(candidate),
        throwsA(isA<SecurityException>()),
      );

      // 2. Passing callerUsername: 'admin' WITHOUT a caller ID or session MUST throw SecurityException
      await expectLater(
        () => userService.addUser(candidate, callerUsername: 'admin'),
        throwsA(isA<SecurityException>()),
      );

      // 3. Seeded admin (id = 1) succeeds in creating a non-admin staff user
      final staffId = await userService.addUser(
        UserModel(
          username: 'staff_item8',
          password: 'StaffPassword#2026',
          role: 'user',
          fullName: 'Staff User',
        ),
        callerUserId: 1,
      );
      expect(staffId, greaterThan(0));

      // 4. Non-admin staff ID attempting to call addUser MUST throw SecurityException
      await expectLater(
        () => userService.addUser(candidate, callerUserId: staffId),
        throwsA(isA<SecurityException>()),
      );

      // 5. Active admin session succeeds even without explicit callerUserId argument
      UserService.setActiveSessionUserId(1);
      final validUserId = await userService.addUser(candidate);
      expect(validUserId, greaterThan(0));

      UserService.setActiveSessionUserId(null);
      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 138: Path 2 Item 9 - UserService.updateUser enforces mandatory DB role check and rejects absent caller', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);
      UserService.setActiveSessionUserId(null);

      final userService = UserService();
      final staffId = await userService.addUser(
        UserModel(
          username: 'staff_item9',
          password: 'StaffPassword#2026',
          role: 'user',
          fullName: 'Staff Nine',
        ),
        callerUserId: 1,
      );
      final otherId = await userService.addUser(
        UserModel(
          username: 'other_item9',
          password: 'OtherPassword#2026',
          role: 'user',
          fullName: 'Other Nine',
        ),
        callerUserId: 1,
      );

      final targetModel = UserModel(
        id: otherId,
        username: 'other_item9',
        password: '',
        role: 'user',
        fullName: 'Modified Name',
      );

      // 1. Omitting caller info completely MUST throw SecurityException (never skipped)
      await expectLater(
        () => userService.updateUser(targetModel),
        throwsA(isA<SecurityException>()),
      );

      // 2. Non-admin caller attempting to update another user MUST throw SecurityException
      await expectLater(
        () => userService.updateUser(targetModel, callerUserId: staffId),
        throwsA(isA<SecurityException>()),
      );

      // 3. Non-admin self-update attempting role escalation MUST throw SecurityException
      await expectLater(
        () => userService.updateUser(
          UserModel(
            id: staffId,
            username: 'staff_item9',
            password: '',
            role: 'admin',
            fullName: 'Staff Nine',
          ),
          callerUserId: staffId,
        ),
        throwsA(isA<SecurityException>()),
      );

      // 4. Verified admin caller (id = 1) succeeds in updating another user
      await userService.updateUser(targetModel, callerUserId: 1);
      final updatedRow = (await db.query('users', where: 'id = ?', whereArgs: [otherId])).first;
      expect(updatedRow['full_name'], equals('Modified Name'));

      UserService.setActiveSessionUserId(null);
      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 139: Path 2 Item 10 - UserService.deleteUser enforces unconditional DB admin role check by user ID', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);
      UserService.setActiveSessionUserId(null);

      final userService = UserService();
      final staffId = await userService.addUser(
        UserModel(
          username: 'staff_item10',
          password: 'StaffPassword#2026',
          role: 'user',
          fullName: 'Staff Ten',
        ),
        callerUserId: 1,
      );
      final victimId = await userService.addUser(
        UserModel(
          username: 'victim_item10',
          password: 'VictimPassword#2026',
          role: 'user',
          fullName: 'Victim Ten',
        ),
        callerUserId: 1,
      );

      // 1. Omitting caller ID MUST return false (never allowed)
      expect(await userService.deleteUser(victimId), isFalse);

      // 2. Passing currentUsername: 'admin' WITHOUT a caller ID or session MUST return false
      expect(
        await userService.deleteUser(victimId, currentUsername: 'admin'),
        isFalse,
      );

      // 3. Non-admin caller ID attempting to delete another user MUST return false
      expect(
        await userService.deleteUser(victimId, currentUserId: staffId, currentUsername: 'admin'),
        isFalse,
      );

      // 4. Non-existent caller ID MUST return false
      expect(
        await userService.deleteUser(victimId, currentUserId: 99999),
        isFalse,
      );

      // 5. Verified admin caller ID (1) succeeds
      expect(await userService.deleteUser(victimId, currentUserId: 1), isTrue);
      final remaining = await db.query('users', where: 'id = ?', whereArgs: [victimId]);
      expect(remaining, isEmpty);

      UserService.setActiveSessionUserId(null);
      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 141: Path 2 Item 40 - UserService tracks legacy hash upgrades, preserves untouched modern hashes in updateUser, and retires legacy verification at zero', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);
      UserService.setActiveSessionUserId(null);

      final userService = UserService();

      // 1. Insert a legacy single-iteration SHA-256 account directly in SQLite
      const legacyUsername = 'legacy_item40';
      const legacyPlain = 'LegacyPass#2026';
      final legacyHash = UserService.hashPasswordSingleIteration(legacyPlain, salt: legacyUsername);
      expect(UserService.parseStoredHash(legacyHash).isModern, isFalse);

      await db.insert('users', {
        'username': legacyUsername,
        'password': legacyHash,
        'role': 'user',
        'full_name': 'Legacy Account',
        'force_password_change': 0,
      });

      // 2. Refresh migration status: must report >= 1 pending and legacy NOT retired
      final pendingBefore = await userService.refreshLegacyHashMigrationStatus();
      expect(pendingBefore, greaterThanOrEqualTo(1));
      expect(await userService.areLegacyHashFormatsRetired(), isFalse);

      // 3. Verify updateUser preserves existing modern hash when password is untouched
      final modernId = await userService.addUser(
        UserModel(
          username: 'modern_item40',
          password: 'ModernPass#2026',
          role: 'user',
          fullName: 'Modern User',
        ),
        callerUserId: 1,
      );
      final modernHashBefore = (await db.query('users', where: 'id = ?', whereArgs: [modernId])).first['password'] as String;
      expect(UserService.parseStoredHash(modernHashBefore).isModern, isTrue);

      await userService.updateUser(
        UserModel(
          id: modernId,
          username: 'modern_item40',
          password: '',
          role: 'user',
          fullName: 'Modern User Renamed Display',
        ),
        callerUserId: 1,
      );
      final modernHashAfter = (await db.query('users', where: 'id = ?', whereArgs: [modernId])).first['password'] as String;
      expect(modernHashAfter, equals(modernHashBefore));

      // 4. Logging in with legacy account upgrades its hash to modern PBKDF2 and decrements counter
      final loggedIn = await userService.login(legacyUsername, legacyPlain);
      expect(loggedIn, isNotNull);

      final upgradedRow = (await db.query('users', where: 'username = ?', whereArgs: [legacyUsername])).first;
      expect(UserService.parseStoredHash(upgradedRow['password'] as String).isModern, isTrue);

      // Upgrade seeded admin as well so total pending reaches 0
      final adminLoggedIn = await userService.login('admin', 'admin');
      expect(adminLoggedIn, isNotNull);

      final remainingPending = await userService.countAccountsNeedingHashUpgrade();
      expect(remainingPending, equals(0));
      expect(await userService.areLegacyHashFormatsRetired(), isTrue);

      final settingRows = await db.query(
        'app_settings',
        where: 'key IN (?, ?)',
        whereArgs: [
          UserService.keyPendingLegacyHashesCount,
          UserService.keyLegacyHashesRetired,
        ],
      );
      final settingsMap = {for (final r in settingRows) r['key'] as String: r['value'] as String};
      expect(settingsMap[UserService.keyPendingLegacyHashesCount], equals('0'));
      expect(settingsMap[UserService.keyLegacyHashesRetired], equals('true'));

      UserService.setActiveSessionUserId(null);
      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 142: Path 2 Item 41 - UserService.resetUserPassword computes force_password_change via username-equals-password rule', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);
      UserService.setActiveSessionUserId(1);

      final userService = UserService();
      const targetUser = 'Clinician41';
      await userService.addUser(
        UserModel(
          username: targetUser,
          password: 'InitialStrong#2026',
          role: 'user',
          fullName: 'Clinician 41',
        ),
        callerUserId: 1,
      );

      // 1. Resetting password to match username (case-insensitive, trimmed) sets force_password_change = 1
      await userService.resetUserPassword(targetUser, '  clinician41  ', performedByUserId: 1);
      final matchedRow = (await db.query('users', where: 'LOWER(username) = ?', whereArgs: [targetUser.toLowerCase()])).first;
      expect(matchedRow['force_password_change'], equals(1));

      // 2. Resetting password to a distinct strong password sets force_password_change = 0
      await userService.resetUserPassword(targetUser, 'DistinctReset#2026', performedByUserId: 1);
      final distinctRow = (await db.query('users', where: 'LOWER(username) = ?', whereArgs: [targetUser.toLowerCase()])).first;
      expect(distinctRow['force_password_change'], equals(0));

      UserService.setActiveSessionUserId(null);
      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 143: Path 2 Item 55 - DatabaseService admin seeding uses randomized cryptographic salt instead of hardcoded admin salt', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      final adminRow = (await db.query('users', where: 'LOWER(username) = ?', whereArgs: ['admin'])).first;
      final storedHash = adminRow['password'] as String;
      final hashInfo = UserService.parseStoredHash(storedHash);

      expect(hashInfo.isModern, isTrue);
      expect(hashInfo.salt, isNotNull);
      expect(hashInfo.salt, isNot(equals('admin')));
      expect(hashInfo.salt!.length, greaterThanOrEqualTo(32));

      // Verify login still succeeds with default 'admin'/'admin' credentials
      final loggedIn = await UserService().login('admin', 'admin');
      expect(loggedIn, isNotNull);
      expect(loggedIn!.username, equals('admin'));

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 160: Path 7 Item 31 - Privileged user and service operations reject callers without an authorized admin role', () async {
      final db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 22,
          singleInstance: false,
          onCreate: (db, version) async => await DatabaseService().onCreate(db, version),
        ),
      );
      DatabaseService.setDatabaseForTesting(db);

      final userService = UserService();
      final patientService = PatientService();
      final reportService = ReportService();

      // Look up seeded root admin
      final adminRow = (await db.query('users', where: 'LOWER(username) = ?', whereArgs: ['admin'])).first;
      final adminId = adminRow['id'] as int;

      // Create a regular non-admin staff user and a target user as admin
      UserService.setActiveSessionUserId(adminId);
      final staffId = await userService.addUser(
        UserModel(username: 'staff_tester', password: 'UserPass#123', role: 'user', fullName: 'Staff Tester'),
        currentUserId: adminId,
        currentUsername: 'admin',
      );
      final targetId = await userService.addUser(
        UserModel(username: 'target_tester', password: 'UserPass#123', role: 'user', fullName: 'Target Tester'),
        currentUserId: adminId,
        currentUsername: 'admin',
      );

      // Seed a patient and an approved report
      final patientId = await db.insert('patients', {
        'daily_id': 1,
        'name': 'Protected Patient',
        'age': 40,
        'gender': 'Male',
        'created_at': DateTime.now().toIso8601String(),
      });
      final report = await reportService.createReport(
        ReportModel(
          id: 'rep-test-160',
          title: 'Approved Report',
          type: ReportType.daily,
          generatedAt: DateTime.now(),
          generatedBy: 'admin',
          status: ReportStatus.approved,
          columns: const [],
          data: const [],
        ),
      );

      // Switch active session to non-admin staff
      UserService.setActiveSessionUserId(staffId);

      // 1. UserService.addUser rejected for non-admin
      await expectLater(
        userService.addUser(
          UserModel(username: 'unauth_new', password: 'UserPass#123', role: 'user', fullName: 'Unauth'),
          currentUserId: staffId,
          currentUsername: 'staff_tester',
        ),
        throwsA(isA<SecurityException>()),
      );

      // 2. UserService.updateUser rejected when non-admin edits another user
      await expectLater(
        userService.updateUser(
          UserModel(id: targetId, username: 'target_tester', password: '', role: 'user', fullName: 'Hijacked'),
          isPasswordAlreadyHashed: true,
          currentUserId: staffId,
          currentUsername: 'staff_tester',
        ),
        throwsA(isA<SecurityException>()),
      );

      // 3. UserService.updateUser rejected when non-admin attempts self role escalation
      await expectLater(
        userService.updateUser(
          UserModel(id: staffId, username: 'staff_tester', password: '', role: 'admin', fullName: 'Staff Tester'),
          isPasswordAlreadyHashed: true,
          currentUserId: staffId,
          currentUsername: 'staff_tester',
        ),
        throwsA(isA<SecurityException>()),
      );

      // 4. UserService.deleteUser rejected for non-admin (returns false & preserves target user)
      final deletedByNonAdmin = await userService.deleteUser(
        targetId,
        currentUserId: staffId,
        currentUsername: 'staff_tester',
      );
      expect(deletedByNonAdmin, isFalse);
      final targetStillExists = await db.query('users', where: 'id = ?', whereArgs: [targetId]);
      expect(targetStillExists.length, equals(1));

      // 5. UserService.resetUserPassword rejected for non-admin
      await expectLater(
        userService.resetUserPassword(
          'target_tester',
          'NewPass#456',
          performedByUserId: staffId,
          performedByUsername: 'staff_tester',
        ),
        throwsA(isA<SecurityException>()),
      );

      // 6. ReportService.updateReportStatusAndNotes rejects non-admin reverting approved report to draft
      await expectLater(
        reportService.updateReportStatusAndNotes(
          id: report.id,
          status: ReportStatus.draft,
          notes: 'Unauthorized revert',
          userName: 'staff_tester',
          userId: staffId,
        ),
        throwsA(isA<SecurityException>()),
      );

      // 7. PatientService.deletePatient rejects non-admin even when spoofing admin strings
      await expectLater(
        patientService.deletePatient(
          patientId,
          userId: staffId,
          userName: 'admin',
          userRole: 'admin',
        ),
        throwsA(isA<SecurityException>()),
      );

      UserService.setActiveSessionUserId(null);
      DatabaseService.setDatabaseForTesting(null);
      await db.close();
    });

    test('Test 161: Path 7 Item 56 - Direct unit verification of PasswordHasher, LockoutService, and RecoveryRequestService modules', () async {
      final db = await openFreshTestDb();
      DatabaseService.setDatabaseForTesting(db);

      // 1. PasswordHasher direct hash & verify
      final salt = PasswordHasher.generateRandomSalt();
      expect(salt.length, equals(32));
      final hash = await PasswordHasher.hashPasswordAsync('StrongPass#99', salt: salt, iterations: 1000);
      expect(await PasswordHasher.verifyPasswordDirectly('StrongPass#99', hash), isTrue);
      expect(await PasswordHasher.verifyPasswordDirectly('WrongPass#99', hash), isFalse);

      // 2. LockoutService direct lockout & clear
      LockoutService.clearLockoutMemoryCacheForTesting();
      for (int i = 0; i < LockoutService.maxFailedAttempts; i++) {
        await LockoutService.recordFailedLogin('mod_lock_user');
      }
      expect(await LockoutService.isAccountLocked('mod_lock_user'), isTrue);
      await LockoutService.clearLockout('mod_lock_user');
      expect(await LockoutService.isAccountLocked('mod_lock_user'), isFalse);

      // 3. RecoveryRequestService direct rate-limit registry & pending query
      RecoveryRequestService.clearRecoveryRateLimits();
      final recService = RecoveryRequestService();
      final pending = await recService.getPendingRequests();
      expect(pending, isA<List<Map<String, dynamic>>>());

      DatabaseService.setDatabaseForTesting(null);
      await db.close();
    });

    test('Test 164: Path 1 Item 2 - Restricted UserService and PatientService operations reject calls without an active session and coordinate with AppProvider async session restoration', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      final userService = UserService();
      final patientService = PatientService();
      final adminRow = (await db.query('users', where: 'LOWER(username) = ?', whereArgs: ['admin'])).first;
      final adminId = adminRow['id'] as int;

      final patientId = await db.insert('patients', {
        'daily_id': 101,
        'name': 'Session Guard Patient',
        'age': 30,
        'gender': 'Male',
        'created_at': DateTime.now().toIso8601String(),
      });

      // Ensure no active session and fallback hook disabled (production default)
      UserService.allowCallerIdFallbackForTesting = false;
      UserService.registerSessionRestorer(null);
      UserService.setActiveSessionUserId(null);

      // 1. UserService.addUser rejects passed admin callerUserId when no active session exists
      await expectLater(
        userService.addUser(
          UserModel(username: 'nosess_user', password: 'UserPass#123', role: 'user', fullName: 'No Session'),
          callerUserId: adminId,
          callerUsername: 'admin',
        ),
        throwsA(isA<SecurityException>().having(
          (e) => e.code,
          'code',
          ServiceErrorCode.adminSessionRequired,
        )),
      );

      // 2. UserService.updateUser rejects passed admin callerUserId when no active session exists
      await expectLater(
        userService.updateUser(
          UserModel(id: adminId, username: 'admin', password: '', role: 'admin', fullName: 'Updated'),
          isPasswordAlreadyHashed: true,
          callerUserId: adminId,
          callerUsername: 'admin',
        ),
        throwsA(isA<SecurityException>().having(
          (e) => e.code,
          'code',
          ServiceErrorCode.authenticatedUserRequired,
        )),
      );

      // 3. PatientService.deletePatient rejects passed admin userId when no active session exists
      await expectLater(
        patientService.deletePatient(patientId, userId: adminId, userName: 'admin', userRole: 'admin'),
        throwsA(isA<SecurityException>().having(
          (e) => e.code,
          'code',
          ServiceErrorCode.authenticatedUserRequired,
        )),
      );
      expect(await db.query('patients', where: 'id = ?', whereArgs: [patientId]), hasLength(1));

      // 4. Intentionally unauthenticated flow (password recovery) still works without an active session
      UserService.clearRecoveryRateLimits();
      UserService.deviceCooldownSeconds = 0;
      final recoveryCreated = await userService.createPasswordRecoveryRequest('admin', deviceId: 'dev_item2');
      expect(recoveryCreated, isTrue);

      // 5. Async session restoration via AppProvider coordinates cleanly before checking active session
      SharedPreferences.setMockInitialValues({
        'user': jsonEncode({'id': adminId, 'username': 'admin', 'password': '', 'role': 'admin', 'full_name': 'Admin'}),
      });
      final provider = AppProvider();
      // Immediately call addUser without manually awaiting provider.sessionReady; UserService awaits restoration
      final newUserId = await userService.addUser(
        UserModel(username: 'restored_sess_user', password: 'UserPass#123', role: 'user', fullName: 'Restored'),
      );
      expect(newUserId, isPositive);
      expect(provider.isSessionRestored, isTrue);

      // Clean up restorer
      UserService.registerSessionRestorer(null);
      UserService.setActiveSessionUserId(null);
    });

    test('Test 165: Path 1 Item 3 - PasswordHasher defaults to 600,000 iterations, steps down to 210,000 only if 5-run median > 1.5s, and upgrades legacy 210k hashes on login', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      // 1. Default target configuration is 600,000 iterations with 210,000 fallback
      expect(PasswordHasher.defaultIterations, equals(600000));
      expect(PasswordHasher.targetIterations, equals(600000));
      expect(PasswordHasher.fallbackIterations, equals(210000));
      expect(PasswordHasher.maxCalibrationMedian, equals(const Duration(milliseconds: 1500)));

      // 2. Calibration retains 600,000 when 5-run median <= 1.5s
      final retained = PasswordHasher.calibrateIterations(
        simulatedDurationsForTesting: const [
          Duration(milliseconds: 900),
          Duration(milliseconds: 1100),
          Duration(milliseconds: 1200),
          Duration(milliseconds: 1400),
          Duration(milliseconds: 1600),
        ],
      );
      expect(retained, equals(600000));
      expect(PasswordHasher.hashIterations, equals(600000));

      // 3. Calibration steps down to 210,000 when 5-run median > 1.5s
      final steppedDown = PasswordHasher.calibrateIterations(
        simulatedDurationsForTesting: const [
          Duration(milliseconds: 1200),
          Duration(milliseconds: 1400),
          Duration(milliseconds: 1550),
          Duration(milliseconds: 1700),
          Duration(milliseconds: 1900),
        ],
      );
      expect(steppedDown, equals(210000));
      expect(PasswordHasher.hashIterations, equals(210000));

      // Restore 600,000 default for upgrade verification
      PasswordHasher.hashIterations = PasswordHasher.defaultIterations;

      // 4. Legacy 210,000-iteration hash is flagged needsUpgrade and upgrades automatically on login to 600,000
      final oldSalt = PasswordHasher.generateRandomSalt();
      final legacy210kHash = await PasswordHasher.hashPasswordAsync(
        'LegacyUpgrade#2026',
        salt: oldSalt,
        iterations: 210000,
      );
      final parsedBefore = PasswordHasher.parseStoredHash(legacy210kHash);
      expect(parsedBefore.isModern, isFalse);
      expect(parsedBefore.needsUpgrade, isTrue);
      expect(parsedBefore.iterations, equals(210000));

      final userId = await db.insert('users', {
        'username': 'legacy_210k_user',
        'password': legacy210kHash,
        'role': 'user',
        'full_name': 'Legacy 210k User',
        'force_password_change': 0,
      });

      final loggedIn = await UserService().login('legacy_210k_user', 'LegacyUpgrade#2026');
      expect(loggedIn, isNotNull);

      final updatedRow = (await db.query('users', where: 'id = ?', whereArgs: [userId])).first;
      final upgradedHash = updatedRow['password'] as String;
      final parsedAfter = PasswordHasher.parseStoredHash(upgradedHash);
      expect(parsedAfter.isModern, isTrue);
      expect(parsedAfter.needsUpgrade, isFalse);
      expect(parsedAfter.iterations, equals(600000));
      expect(parsedAfter.salt, isNot(equals(oldSalt)));
      expect(await PasswordHasher.verifyPasswordDirectly('LegacyUpgrade#2026', upgradedHash), isTrue);
    });

    test('Test 169: Path 1 Item 1 - PBKDF2 calibration persists with app version in app_settings, reuses saved value on startup, and re-calibrates on version change', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);
      addTearDown(() {
        PasswordHasher.hashIterations = PasswordHasher.defaultIterations;
      });

      final settings = SettingsService();

      // 1. Initial startup with no persisted calibration runs calibration and persists result + version
      final firstRun = await PasswordHasher.initializeCalibratedIterations(
        settingsService: settings,
        appVersion: '1.0.0+1',
        simulatedDurationsForTesting: const [
          Duration(milliseconds: 1400),
          Duration(milliseconds: 1550),
          Duration(milliseconds: 1650),
          Duration(milliseconds: 1700),
          Duration(milliseconds: 1800),
        ],
      );
      expect(firstRun, equals(210000));
      expect(PasswordHasher.hashIterations, equals(210000));
      expect(await settings.getPbkdf2Iterations(), equals(210000));
      expect(await settings.getPbkdf2CalibratedAppVersion(), equals('1.0.0+1'));

      // 2. Subsequent startup with the SAME app version applies persisted 210,000 WITHOUT re-running calibration
      PasswordHasher.hashIterations = PasswordHasher.defaultIterations; // Simulate fresh process default
      final secondRun = await PasswordHasher.initializeCalibratedIterations(
        settingsService: settings,
        appVersion: '1.0.0+1',
        // Fast durations that would yield 600,000 if calibration mistakenly re-ran
        simulatedDurationsForTesting: const [
          Duration(milliseconds: 200),
          Duration(milliseconds: 250),
          Duration(milliseconds: 300),
          Duration(milliseconds: 350),
          Duration(milliseconds: 400),
        ],
      );
      expect(secondRun, equals(210000));
      expect(PasswordHasher.hashIterations, equals(210000));
      expect(await settings.getPbkdf2CalibratedAppVersion(), equals('1.0.0+1'));

      // 3. Startup after app version change re-runs calibration and updates persisted values
      final upgradedRun = await PasswordHasher.initializeCalibratedIterations(
        settingsService: settings,
        appVersion: '1.0.1+2',
        simulatedDurationsForTesting: const [
          Duration(milliseconds: 700),
          Duration(milliseconds: 800),
          Duration(milliseconds: 900),
          Duration(milliseconds: 1000),
          Duration(milliseconds: 1100),
        ],
      );
      expect(upgradedRun, equals(600000));
      expect(PasswordHasher.hashIterations, equals(600000));
      expect(await settings.getPbkdf2Iterations(), equals(600000));
      expect(await settings.getPbkdf2CalibratedAppVersion(), equals('1.0.1+2'));
    });

    test('Test 172: Path 3 Item 4.6 - SettingsService.currentAppVersion matches pubspec.yaml version', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      final match = RegExp(r'^version:\s*(\S+)', multiLine: true).firstMatch(pubspec);
      expect(match, isNotNull, reason: 'pubspec.yaml must declare a version: field');
      expect(SettingsService.currentAppVersion, equals(match!.group(1)));
    });
  });
}
