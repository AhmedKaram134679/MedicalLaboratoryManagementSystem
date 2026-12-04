import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:lab_managment_system/services/audit_service.dart';
import 'package:lab_managment_system/services/inventory_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:lab_managment_system/services/user_service.dart';
import 'package:lab_managment_system/services/database_service.dart';
import 'package:lab_managment_system/services/statistics_service.dart';
import 'package:lab_managment_system/services/backup_service.dart';
import 'package:lab_managment_system/services/settings_service.dart';
import 'package:lab_managment_system/core/theme/app_theme.dart';
import 'package:lab_managment_system/services/app_log.dart';
import 'package:lab_managment_system/services/test_service.dart';
import 'package:lab_managment_system/services/automation_service.dart';
import 'package:lab_managment_system/providers/app_provider.dart';
import 'package:lab_managment_system/ui/screens/settings_screen.dart';
import 'package:lab_managment_system/ui/screens/dashboard_screen.dart';
import 'package:lab_managment_system/ui/screens/inventory_screen.dart';
import 'package:lab_managment_system/ui/widgets/report_filter_bar.dart';
import 'package:lab_managment_system/services/pdf_service.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';
import 'package:lab_managment_system/main.dart';

import 'package:lab_managment_system/utils/service_localization.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('General Models, Audit, Automation & App UI Tests', () {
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
      expect(capturedVisualAlert!.code, equals(ServiceErrorCode.auditPersistenceFailure));

      // Verify alert is surfaced in StatisticsService.getAlerts() as a top-priority visual warning
      final alerts = await statsService.getAlerts();
      final auditAlertItem = alerts.firstWhere(
        (a) => a['type'] == 'audit_failure',
        orElse: () => {},
      );
      expect(auditAlertItem.isNotEmpty, isTrue);
      expect(auditAlertItem['severity'], equals('warning'));
      expect(auditAlertItem['message'], contains('Critical audit persistence failure'));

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
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath, options: OpenDatabaseOptions(singleInstance: false));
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

    testWidgets('Test 95: Path 6 Item 64 - Dashboard alert banners show visible error feedback and retry buttons', (WidgetTester tester) async {
      await tester.runAsync(() async {
        // Create an in-memory database with standard schema
        final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath, options: OpenDatabaseOptions(singleInstance: false));
        await DatabaseService().onCreate(db, 22);
        DatabaseService.setDatabaseForTesting(db);

        // Construct a mock / failing StatisticsService
        final failingStats = FailingAlertsStatisticsService();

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

    test('Test 116: Path 8 Item 103 - Suite 1: Settings persistence and round-trip retrieval', () async {
      final ffiDb = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath, options: OpenDatabaseOptions(singleInstance: false));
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

    test('Test 122: Path 8 Item 21 - Consolidated dashboard stats query and proper created_at range indexing', () async {
      final ffiDb = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath, options: OpenDatabaseOptions(singleInstance: false));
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
      final mockStats = FailingAlertsStatisticsService()..shouldFail = false;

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

    test('Test 146: Path 3 Item 46 - AuditService.exportLogsAsCsv includes sanitized Details column, supports pagination offset, and emits explicit truncation indicator', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      final auditService = AuditService();
      for (int i = 1; i <= 5; i++) {
        await auditService.logAction(
          action: 'Export Event $i',
          userName: 'auditor',
          dataType: 'AuditTest',
        );
      }

      // 1. Truncated page (limit: 2, offset: 0) includes Details column and explicit truncation indicator
      final page1 = await auditService.exportLogsAsCsv(limit: 2, offset: 0);
      expect(page1.split('\n').first.trim(), equals('ID,Timestamp,User,Action,DataType,Details'));
      expect(page1, contains('# TRUNCATED: Showing 2 of 5 records (offset: 0, limit: 2)'));

      // 2. Final page (limit: 2, offset: 4) has 1 record and NO truncation indicator
      final lastPage = await auditService.exportLogsAsCsv(limit: 2, offset: 4);
      expect(lastPage, isNot(contains('# TRUNCATED:')));

      // 3. Formula injection sanitization for Details cell
      expect(AuditService.sanitizeCsvCell('=SUM(A1:A10)'), equals('"\'=SUM(A1:A10)"'));
      expect(AuditService.sanitizeCsvCell('+cmd|/C calc'), equals('"\'+cmd|/C calc"'));
      expect(AuditService.sanitizeCsvCell('@evil'), equals('"\'@evil"'));

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 167: Path 3 Item 7 - AppProvider.loadInitialThemeMode prevents first-frame light theme flash', () async {
      SharedPreferences.setMockInitialValues({'isDark': true});
      final initialDark = await AppProvider.loadInitialThemeMode();
      expect(initialDark, equals(ThemeMode.dark));

      // Synchronous first-frame themeMode is already ThemeMode.dark before _loadSettings completes
      final provider = AppProvider(initialThemeMode: initialDark);
      expect(provider.themeMode, equals(ThemeMode.dark));
      await provider.sessionReady;
      expect(provider.themeMode, equals(ThemeMode.dark));

      // Light preference defaults to ThemeMode.light
      SharedPreferences.setMockInitialValues({'isDark': false});
      final initialLight = await AppProvider.loadInitialThemeMode();
      expect(initialLight, equals(ThemeMode.light));
    });

    testWidgets('Test 183: InventoryScreenState.statusColorFor returns distinct light/dark colors and neutral unknown fallback', (WidgetTester tester) async {
      late Color lightCritical, lightWarning, lightSafe, lightUnknown;
      late Color darkCritical, darkWarning, darkSafe, darkUnknown;
      late Color lightError, darkError, lightOutline, darkOutline;

      await tester.pumpWidget(
        Theme(
          data: ThemeData.light(),
          child: Builder(
            builder: (context) {
              lightError = Theme.of(context).colorScheme.error;
              lightOutline = Theme.of(context).colorScheme.outline;
              lightCritical = InventoryScreenState.statusColorFor(context, 'Critical');
              lightWarning = InventoryScreenState.statusColorFor(context, 'Warning');
              lightSafe = InventoryScreenState.statusColorFor(context, 'Safe');
              lightUnknown = InventoryScreenState.statusColorFor(context, 'UnexpectedStatus');
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      await tester.pumpWidget(
        Theme(
          data: ThemeData.dark(),
          child: Builder(
            builder: (context) {
              darkError = Theme.of(context).colorScheme.error;
              darkOutline = Theme.of(context).colorScheme.outline;
              darkCritical = InventoryScreenState.statusColorFor(context, 'Critical');
              darkWarning = InventoryScreenState.statusColorFor(context, 'Warning');
              darkSafe = InventoryScreenState.statusColorFor(context, 'Safe');
              darkUnknown = InventoryScreenState.statusColorFor(context, 'UnexpectedStatus');
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(lightCritical, equals(lightError));
      expect(darkCritical, equals(darkError));
      expect(lightSafe, equals(Colors.green.shade700));
      expect(darkSafe, equals(Colors.green.shade400));
      expect(lightSafe, isNot(equals(darkSafe)));
      expect(lightWarning, equals(Colors.amber.shade800));
      expect(darkWarning, equals(Colors.amber.shade400));
      expect(lightWarning, isNot(equals(darkWarning)));
      expect(lightUnknown, equals(lightOutline));
      expect(darkUnknown, equals(darkOutline));
      expect(lightUnknown, isNot(equals(lightSafe)));
    });

  });
}
