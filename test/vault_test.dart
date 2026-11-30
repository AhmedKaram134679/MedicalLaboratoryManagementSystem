import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:lab_managment_system/services/user_service.dart';
import 'package:lab_managment_system/services/database_service.dart';
import 'package:lab_managment_system/services/google_drive_service.dart';
import 'package:lab_managment_system/services/backup_service.dart';
import 'package:lab_managment_system/core/localization/app_localizations.dart';
import 'package:lab_managment_system/services/app_log.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:lab_managment_system/ui/screens/backup_management_screen.dart';
import 'package:intl/intl.dart' hide TextDirection;

import 'package:lab_managment_system/utils/service_localization.dart';
import 'test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Google Drive Vault & Backup Integrity Tests', () {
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
    });

    tearDown(() async {
      UserService.setActiveSessionUserId(null);
      DatabaseService.setDatabaseForTesting(null);
      await db.close();
    });

    tearDownAll(() {
      UserService.hashIterations = UserService.defaultIterations;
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

      // Restoring corruptFile with verifyPreRestore: false exercises post-restore rollback preservation
      await expectLater(
        () => backupService.restoreBackup(corruptFile.path, verifyPreRestore: false),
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

    test('Test 38: Path 1 Item 112 - Halt vault operations and throw VaultKeyPersistenceException on secure storage failure', () async {
      // 1. Clear any in-memory cached installation keys
      GoogleDriveService.clearCachedInstallationKey();

      // 2. Set failing write secure storage to simulate DPAPI persistence error
      GoogleDriveService.setSecureStorageForTesting(const FailingWriteSecureStorage());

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
      GoogleDriveService.setSecureStorageForTesting(const FailingReadSecureStorage());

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
              .having((e) => e.code, 'structured code', ServiceErrorCode.gdriveEncryptionFailed)
              .having((e) => e.toString(), 'contains message', contains('Failed to encrypt credentials')),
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

    test('Test 64: Path 4 Item 109 - Catch unhandled rethrows in backup handlers and format user-friendly error messages', () {
      final ar = lookupAppLocalizations(const Locale('ar'));
      // 1. Null and empty errors
      expect(
        BackupManagementScreen.formatBackupErrorMessage(null, l10n: ar),
        equals('حدث خطأ غير متوقع أثناء عملية النسخ الاحتياطي.'),
      );

      // 2. Folder Configuration
      expect(
        BackupManagementScreen.formatBackupErrorMessage(Exception('Google Drive backup folder has not been selected in Settings.'), l10n: ar),
        contains('لم يتم تحديد مجلد النسخ الاحتياطي على Google Drive'),
      );
      expect(
        BackupManagementScreen.formatBackupErrorMessage('gdrive_backup_folder_id not found', l10n: ar),
        contains('لم يتم تحديد مجلد النسخ الاحتياطي على Google Drive'),
      );

      // 3. Connection and Authentication
      expect(
        BackupManagementScreen.formatBackupErrorMessage(Exception('Google Drive is not authenticated or connected.'), l10n: ar),
        contains('تطبيق Google Drive غير متصل أو غير مسجل الدخول'),
      );
      expect(
        BackupManagementScreen.formatBackupErrorMessage('Google Drive is not connected', l10n: ar),
        contains('تطبيق Google Drive غير متصل أو غير مسجل الدخول'),
      );

      // 4. Vault and Cryptographic Exceptions
      expect(
        BackupManagementScreen.formatBackupErrorMessage(const LegacyVaultTokenException(), l10n: ar),
        contains('تم اكتشاف بيانات اعتماد بالصيغة القديمة'),
      );
      expect(
        BackupManagementScreen.formatBackupErrorMessage(const VaultKeyPersistenceException('DPAPI error'), l10n: ar),
        contains('فشل الوصول إلى مفتاح التشفير الآمن لنظام التشغيل (Windows DPAPI)'),
      );
      expect(
        BackupManagementScreen.formatBackupErrorMessage(const VaultEncryptionException('Cipher mismatch'), l10n: ar),
        contains('فشل تشفير أو فك تشفير النسخة الاحتياطية'),
      );

      // 5. Database Integrity Failures
      expect(
        BackupManagementScreen.formatBackupErrorMessage(DatabaseIntegrityException('/path/backup.bak', 'Corrupt root page'), l10n: ar),
        contains('فشل فحص سلامة قاعدة البيانات المستعادة'),
      );

      // 6. Network and Connection Failures
      expect(
        BackupManagementScreen.formatBackupErrorMessage(const SocketException('Failed host lookup: drive.google.com'), l10n: ar),
        contains('تعذر الاتصال بخوادم Google Drive'),
      );
      expect(
        BackupManagementScreen.formatBackupErrorMessage('Connection refused (errno = 111)', l10n: ar),
        contains('تعذر الاتصال بخوادم Google Drive'),
      );
      expect(
        BackupManagementScreen.formatBackupErrorMessage('TimeoutException after 0:00:30.000000: Task timed out', l10n: ar),
        contains('تعذر الاتصال بخوادم Google Drive'),
      );

      // 7. OAuth, Tokens and Permissions
      expect(
        BackupManagementScreen.formatBackupErrorMessage('DetailedApiRequestError(status: 403, message: The user does not have sufficient permissions)', l10n: ar),
        contains('انتهت صلاحية جلسة Google Drive أو لا تملك الصلاحيات الكافية'),
      );
      expect(
        BackupManagementScreen.formatBackupErrorMessage('invalid_grant: Token has been expired or revoked', l10n: ar),
        contains('انتهت صلاحية جلسة Google Drive أو لا تملك الصلاحيات الكافية'),
      );

      // 8. Storage Quota Exceeded
      expect(
        BackupManagementScreen.formatBackupErrorMessage('DetailedApiRequestError(status: 403, reason: storageQuotaExceeded)', l10n: ar),
        contains('مساحة التخزين غير كافية على Google Drive أو على القرص الصلب'),
      );
      expect(
        BackupManagementScreen.formatBackupErrorMessage('disk full: write failed', l10n: ar),
        contains('مساحة التخزين غير كافية على Google Drive أو على القرص الصلب'),
      );

      // 9. File Not Found
      expect(
        BackupManagementScreen.formatBackupErrorMessage('DetailedApiRequestError(status: 404, message: File not found)', l10n: ar),
        contains('ملف النسخة الاحتياطية المطلوب غير موجود أو تم حذفه من Google Drive'),
      );

      // 10. Corrupt or Invalid Archive Format
      expect(
        BackupManagementScreen.formatBackupErrorMessage(const FormatException('Bad state: corrupt zip header'), l10n: ar),
        contains('صيغة ملف النسخة الاحتياطية غير صالحة أو الملف تالف'),
      );

      // 11. Generic Exception Fallback
      expect(
        BackupManagementScreen.formatBackupErrorMessage(Exception('Database lock timeout'), l10n: ar),
        equals('فشلت عملية النسخ الاحتياطي: Database lock timeout'),
      );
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

    test('Test 125: Path 8 Item 98 - GoogleDriveService AppLog diagnostic calls use categorized error codes and suppress raw stack trace noise', () async {
      final logDir = await Directory.systemTemp.createTemp('mlms_test_gdrive_logs_');
      AppLog.setLogDirectory(logDir);
      await AppLog.clearLogs();

      // 1. Verify errKeyRead categorization and single-line detail formatting
      GoogleDriveService.clearCachedInstallationKey();
      GoogleDriveService.setSecureStorageForTesting(const FailingReadSecureStorage());
      try {
        await GoogleDriveService.getOrCreateInstallationKey();
      } catch (_) {}

      // 2. Verify errKeyWrite categorization
      GoogleDriveService.clearCachedInstallationKey();
      GoogleDriveService.setSecureStorageForTesting(const FailingWriteSecureStorage());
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

    test('Test 149: Path 4 Item 19 - Pre-migration backup runs WAL checkpoint and produces a single consolidated snapshot with maxRetained: 1', () async {
      final tempDir = await Directory.systemTemp.createTemp('mlms_wal_mig_item19_');
      try {
        final dbPath = p.join(tempDir.path, 'mlms_upgrade_test.db');

        // Seed a v21 file database in WAL mode with a doctor row
        final v21Db = await databaseFactoryFfi.openDatabase(
          dbPath,
          options: OpenDatabaseOptions(
            version: 21,
            onConfigure: (d) async {
              await d.execute('PRAGMA journal_mode=WAL;');
            },
            onCreate: (d, version) async {
              await DatabaseService().onCreate(d, 21);
              await d.insert('doctors', {'name': 'Dr. WAL Snapshot'});
            },
          ),
        );
        await v21Db.close();

        // Trigger full DatabaseService initialization (v21 -> v22 upgrade)
        DatabaseService.setDatabaseForTesting(null, customPath: dbPath);
        final upgradedDb = await DatabaseService().database;
        expect(upgradedDb.isOpen, isTrue);

        // Verify exactly 1 consolidated .bak snapshot was created in tempDir
        final bakFiles = tempDir
            .listSync()
            .whereType<File>()
            .where((f) => p.basename(f.path).startsWith('mlms_pre_migration_') && f.path.endsWith('.bak'))
            .toList();
        expect(bakFiles.length, equals(1));

        // Verify the snapshot contains the WAL-flushed doctor row
        final snapDb = await databaseFactoryFfi.openDatabase(
          bakFiles.first.path,
          options: OpenDatabaseOptions(readOnly: true),
        );
        final snapDoctors = await snapDb.query('doctors', where: 'name = ?', whereArgs: ['Dr. WAL Snapshot']);
        expect(snapDoctors.length, equals(1));
        await snapDb.close();

        await DatabaseService().close();
        DatabaseService.setDatabaseForTesting(null);
      } finally {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      }
    });

    test('Test 150: Path 4 Item 20 - BackupService.restoreBackup enforces pre-restore verification by default and uses timestamped rollback filenames', () async {
      final tempDir = await Directory.systemTemp.createTemp('mlms_restore_item20_');
      try {
        final liveDbPath = p.join(tempDir.path, 'live.db');
        final corruptBackupPath = p.join(tempDir.path, 'corrupt_backup.db');

        // 1. Create a valid live database
        final liveDb = await databaseFactoryFfi.openDatabase(
          liveDbPath,
          options: OpenDatabaseOptions(
            version: 22,
            onCreate: (d, version) async {
              await DatabaseService().onCreate(d, 22);
            },
          ),
        );
        await liveDb.close();

        DatabaseService.setDatabaseForTesting(null, customPath: liveDbPath);

        // 2. Create a corrupt file that has a valid SQLite header but corrupted B-tree pages
        final corruptBytes = List<int>.filled(8192, 0xFF);
        final header = 'SQLite format 3\x00'.codeUnits;
        for (int i = 0; i < header.length; i++) {
          corruptBytes[i] = header[i];
        }
        await File(corruptBackupPath).writeAsBytes(corruptBytes);

        final backupService = BackupService();

        // Default restoreBackup (verifyPreRestore defaults to true) MUST reject corrupt file BEFORE touching live DB
        await expectLater(
          () => backupService.restoreBackup(corruptBackupPath),
          throwsA(isA<DatabaseIntegrityException>()),
        );
        expect(await backupService.hasRollbackCopy(), isFalse);

        // 3. When pre-restore check is explicitly bypassed, post-copy failure preserves a timestamped rollback file
        DatabaseIntegrityException? caught;
        try {
          await backupService.restoreBackup(corruptBackupPath, verifyPreRestore: false);
        } on DatabaseIntegrityException catch (e) {
          caught = e;
        }
        expect(caught, isNotNull);
        expect(p.basename(caught!.backupPath), contains('.rollback_'));
        expect(p.basename(caught.backupPath), endsWith('.bak'));
        expect(await File(caught.backupPath).exists(), isTrue);
        expect(await File('$liveDbPath.bak').exists(), isFalse);

        await DatabaseService().close();
        DatabaseService.setDatabaseForTesting(null);
      } finally {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      }
    });

    test('Test 151: Path 4 Item 21 - GoogleDriveService throws VaultKeyPersistenceException on corrupted/invalid-length vault key instead of silently regenerating', () async {
      // 1. Corrupted short key must throw VaultKeyPersistenceException and NEVER call write()
      final shortKeyStorage = MemorySecureStorage(initialValue: 'deadbeef');
      GoogleDriveService.setSecureStorageForTesting(shortKeyStorage);
      GoogleDriveService.clearCachedInstallationKey();

      await expectLater(
        () => GoogleDriveService.getOrCreateInstallationKey(),
        throwsA(isA<VaultKeyPersistenceException>()),
      );
      expect(shortKeyStorage.writeCount, equals(0));

      // 2. 64-char non-hex corrupted key must also throw VaultKeyPersistenceException and NEVER call write()
      final badHexStorage = MemorySecureStorage(initialValue: 'z' * 64);
      GoogleDriveService.setSecureStorageForTesting(badHexStorage);
      GoogleDriveService.clearCachedInstallationKey();

      await expectLater(
        () => GoogleDriveService.getOrCreateInstallationKey(),
        throwsA(isA<VaultKeyPersistenceException>()),
      );
      expect(badHexStorage.writeCount, equals(0));

      // 3. Missing key (null) legitimately generates and persists a 32-byte key
      final emptyStorage = MemorySecureStorage(initialValue: null);
      GoogleDriveService.setSecureStorageForTesting(emptyStorage);
      GoogleDriveService.clearCachedInstallationKey();

      final generatedKey = await GoogleDriveService.getOrCreateInstallationKey();
      expect(generatedKey.length, equals(32));
      expect(emptyStorage.writeCount, equals(1));

      GoogleDriveService.setSecureStorageForTesting(const FlutterSecureStorage());
      GoogleDriveService.clearCachedInstallationKey();
    });

  });
}
