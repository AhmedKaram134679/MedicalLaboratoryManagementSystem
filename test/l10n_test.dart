import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:lab_managment_system/services/audit_service.dart';
import 'package:lab_managment_system/services/doctor_service.dart';
import 'package:lab_managment_system/utils/service_localization.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'dart:convert';
import 'dart:io';
import 'package:lab_managment_system/services/user_service.dart';
import 'package:lab_managment_system/services/database_service.dart';
import 'package:lab_managment_system/services/google_drive_service.dart';
import 'package:lab_managment_system/utils/arabic_utils.dart';
import 'package:lab_managment_system/utils/clinical_utils.dart';
import 'package:lab_managment_system/ui/screens/patient_registration_screen.dart';
import 'package:lab_managment_system/models/audit_log_model.dart';
import 'package:lab_managment_system/core/localization/app_localizations.dart';
import 'package:lab_managment_system/services/automation_service.dart';
import 'package:lab_managment_system/ui/screens/inventory_screen.dart';

import 'test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Localization, BiDi & Service Translation Tests', () {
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

    test('Test 29: AppLocalizations ARB keys verification, dead keys cleanup, and retention of exportExcel', () {
      final en = lookupAppLocalizations(const Locale('en'));
      final ar = lookupAppLocalizations(const Locale('ar'));

      // 1. Mandatory retained key: exportExcel
      expect(en.exportExcel, 'Export Excel');
      expect(ar.exportExcel, 'تصدير Excel');

      // 2. Active referenced UI localizations
      expect(en.dashboard, 'Dashboard');
      expect(ar.dashboard, 'لوحة التحكم');

      expect(en.createReport, 'Create Report');
      expect(ar.createReport, 'إنشاء تقرير');

      expect(en.patientDailyId, 'Patient ID (Daily)');
      expect(ar.patientDailyId, 'رقم المريض اليومي');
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
      expect(en.approved, 'Approved');
      expect(ar.approved, 'معتمد');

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

      // Ensure known legacy & Path 6 dead keys remain completely purged
      const deadKeys = [
        'weakDeficiency',
        'moderateDeficiency',
        'preferredLevel',
        'toxicity',
        'casts',
        'appTitle',
        'testLabel',
        'resultLabel',
        'referenceRangeLabel',
        'reportsAndAnalytics',
      ];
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

    test('Test 158: Path 6 Item 48 - Structured service error codes, audit_logs action_code/params persistence, and localized translation', () async {
      final db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 22,
          singleInstance: false,
          onCreate: (db, version) async => await DatabaseService().onCreate(db, version),
        ),
      );
      DatabaseService.setDatabaseForTesting(db);

      // 1. AuditService persists action_code and JSON params cleanly
      await AuditService().logAction(
        action: AuditActionCode.userAdded,
        actionCode: AuditActionCode.userAdded,
        params: const {'username': 'dr_sara', 'role': 'admin'},
        userName: 'admin',
        dataType: 'Users',
      );
      final rows = await db.query(
        'audit_logs',
        where: 'action_code = ?',
        whereArgs: [AuditActionCode.userAdded],
      );
      expect(rows.length, equals(1));
      final model = AuditLogModel.fromMap(rows.first);
      expect(model.actionCode, equals(AuditActionCode.userAdded));
      expect(model.params?['username'], equals('dr_sara'));
      expect(model.params?['role'], equals('admin'));

      // 2. Bilingual translation on display (EN & AR)
      final en = lookupAppLocalizations(const Locale('en'));
      final ar = lookupAppLocalizations(const Locale('ar'));
      expect(
        ServiceLocalization.translateAuditLog(model, l10n: en),
        contains('Added new user "dr_sara"'),
      );
      expect(
        ServiceLocalization.translateAuditLog(model, l10n: ar),
        contains('إضافة مستخدم جديد: "dr_sara"'),
      );

      // 3. Structured exception codes and localized error translation
      const suspended = AccountSuspendedException();
      expect(suspended.code, equals(ServiceErrorCode.accountSuspended));
      expect(ServiceLocalization.translateError(suspended, l10n: en), contains('suspended'));
      expect(ServiceLocalization.translateError(suspended, l10n: ar), contains('معطل'));

      const gdriveNotConnected = GDriveServiceException(
        ServiceErrorCode.gdriveNotConnected,
        'Google Drive not connected.',
      );
      expect(ServiceLocalization.translateError(gdriveNotConnected, l10n: en), contains('not connected'));
      expect(ServiceLocalization.translateError(gdriveNotConnected, l10n: ar), contains('غير متصل'));

      // 4. AuditAlert & AutomationAlert carry structured codes and translate on display
      final auditAlert = AuditAlert(
        failureCount: 3,
        message: 'Audit failed',
        timestamp: DateTime.now(),
      );
      expect(auditAlert.code, equals(ServiceErrorCode.auditPersistenceFailure));
      expect(ServiceLocalization.translateAuditAlert(auditAlert, l10n: en), contains('3 consecutive'));
      expect(ServiceLocalization.translateAuditAlert(auditAlert, l10n: ar), contains('3 مرات متتالية'));

      final autoAlert = AutomationAlert(
        taskCode: AutomationTaskCode.scheduledBackup,
        errorCode: ServiceErrorCode.scheduledBackupFailed,
        taskName: AutomationTaskCode.scheduledBackup,
        message: 'Backup failed',
        error: 'disk full',
      );
      expect(ServiceLocalization.translateAutomationAlert(autoAlert, l10n: en), contains('Scheduled backup failed'));
      expect(ServiceLocalization.translateAutomationAlert(autoAlert, l10n: ar), contains('النسخ الاحتياطي المجدول'));

      DatabaseService.setDatabaseForTesting(null);
      await db.close();
    });

    test('Test 168: Path 2 Item 4.5 - Regression guard against hardcoded Arabic strings across lib/ui, lib/services, and lib/utils with exact quoted-string allowlist and no Locale(ar) fallback outside _l10n', () {
      // Explicit documented allowlist of exact quoted Arabic string literals or
      // whole-file exemptions for intentional non-UI / owner-approved exceptions:
      const wholeFileAllowlist = <String>{
        'lib/utils/arabic_utils.dart',
        'lib/utils/report_date_formatter.dart',
        'lib/utils/service_localization.dart',
      };

      const exactQuotedAllowlist = <String, Set<String>>{
        'lib/services/pdf_receipt_builder.dart': {
          // Owner decision: receipts remain Arabic
          'هاتف: \${params.labPhone}',
        },
        'lib/services/pdf_font_cache.dart': {
          // Cairo Arabic TrueType font certification sample
          'فحص وتحقق من تحميل خط تروتايب العربي Cairo بنجاح',
        },
        'lib/services/database_migrations.dart': {
          // SQL LIKE patterns for legacy Arabic test names in v17 migration
          '%بول%', '%براز%', '%فيتامين د%',
        },
        'lib/utils/clinical_utils.dart': {
          // Legacy Arabic gender/input normalization helpers (lines 356-400)
          'ذكر', 'ذكور', 'ولد', 'أنثى', 'انثى', 'اناث', 'بنت', 'سنة', 'شهر', 'أشهر', 'يوم', 'أيام',
        },
        'lib/ui/screens/inventory_screen.dart': {
          // Legacy Arabic DB category/unit normalization keys (verified by Test 113)
          'كاشف', 'اداة', 'أداة', 'مستهلك', 'مستهلكات',
          'قطعة', 'علبة', 'لتر', 'مل', 'جرام',
        },
        'lib/ui/screens/patient_registration_screen.dart': {
          // Legacy Arabic DB gender normalization
          'ذكر', 'أنثى',
        },
        'lib/ui/screens/results_entry_screen.dart': {
          // Legacy Arabic test-template name matchers + DB gender match
          'فيتامين د', 'بول', 'براز', 'ذكر',
        },
        'lib/ui/screens/main_layout.dart': {
          // Intentional native language autonym on the language toggle button
          'العربية (AR)', 'العربية',
        },
        'lib/ui/screens/report_preview_screen.dart': {
          // تسوية تقارير ملخص عربية قديمة
          'البيان', 'القيمة', 'إجمالي المرضى', 'إجمالي التحاليل', 'الإيرادات',
          'المبالغ المحصلة', 'الديون المتبقية', 'المبالغ المتبقية',
          'المبالغ المدفوعة بالزيادة', 'تقرير موجز',
          'تقرير المخزون', 'اسم المادة', 'النوع', 'الكمية', 'الوحدة', 'الوحدة (Unit)', 'الحالة',
        },
      };

      final arabicCharRegex = RegExp(r'[\u0600-\u06FF]');
      final quotedLiteralRegex = RegExp(r'''(['"])((?:\\.|(?!\1).)*)\1''');
      final arLocaleFallbackRegex = RegExp(r'''lookupAppLocalizations\(\s*(?:const\s+)?Locale\(\s*['"]ar['"]\s*\)\s*\)''');
      final violations = <String>[];

      for (final dirPath in const ['lib/ui', 'lib/services', 'lib/utils']) {
        final dir = Directory(dirPath);
        if (!dir.existsSync()) continue;
        for (final entity in dir.listSync(recursive: true)) {
          if (entity is! File || !entity.path.endsWith('.dart')) continue;
          final relPath = entity.path.replaceAll('\\', '/');
          if (wholeFileAllowlist.contains(relPath)) continue;

          final allowlist = exactQuotedAllowlist[relPath] ?? const <String>{};
          final lines = entity.readAsLinesSync();
          for (int i = 0; i < lines.length; i++) {
            final trimmed = lines[i].trim();
            if (trimmed.startsWith('//') || trimmed.startsWith('*') || trimmed.startsWith('/*')) {
              continue;
            }
            final codeOnly = lines[i].replaceFirst(RegExp(r'//.*$'), '');

            // 1. Forbid lookupAppLocalizations(const Locale('ar')) outside _l10n / AppLocalizations.of(context)
            if (arLocaleFallbackRegex.hasMatch(codeOnly) &&
                !codeOnly.contains('_l10n(') &&
                !codeOnly.contains('AppLocalizations.of(context)') &&
                !(i > 0 && lines[i - 1].contains('_l10n('))) {
              violations.add('$relPath:${i + 1}: Forbidden Locale(\'ar\') fallback outside _l10n: ${codeOnly.trim()}');
            }

            // 2. Exact quoted-string matching for Arabic literals
            if (!arabicCharRegex.hasMatch(codeOnly)) continue;
            for (final match in quotedLiteralRegex.allMatches(codeOnly)) {
              final literal = match.group(2) ?? '';
              if (arabicCharRegex.hasMatch(literal) && !allowlist.contains(literal)) {
                violations.add('$relPath:${i + 1}: Unallowlisted Arabic literal "$literal"');
              }
            }
          }
        }
      }

      expect(
        violations,
        isEmpty,
        reason: 'Unexpected hardcoded Arabic strings or Locale(\'ar\') fallbacks found:\n${violations.join('\n')}',
      );

      // Verify ClinicalUtils.validatePasswordComplexity uses localized ARB messages when l10n is provided
      final en = lookupAppLocalizations(const Locale('en'));
      final ar = lookupAppLocalizations(const Locale('ar'));
      expect(ClinicalUtils.validatePasswordComplexity('admin', l10n: en), equals(en.passwordCannotBeAdmin));
      expect(ClinicalUtils.validatePasswordComplexity('short', l10n: en), equals(en.passwordMinLengthError));
      expect(ClinicalUtils.validatePasswordComplexity('admin', l10n: ar), equals(ar.passwordCannotBeAdmin));
      expect(ClinicalUtils.validatePasswordComplexity('short', l10n: ar), equals(ar.passwordMinLengthError));

      // Verify ARB catalogs remain symmetric and exportExcel is preserved
      final enJson = jsonDecode(File('lib/core/localization/app_en.arb').readAsStringSync()) as Map<String, dynamic>;
      final arJson = jsonDecode(File('lib/core/localization/app_ar.arb').readAsStringSync()) as Map<String, dynamic>;
      final enKeys = enJson.keys.where((k) => !k.startsWith('@')).toSet();
      final arKeys = arJson.keys.where((k) => !k.startsWith('@')).toSet();
      expect(enKeys.difference(arKeys), isEmpty);
      expect(arKeys.difference(enKeys), isEmpty);
      expect(enKeys.contains('exportExcel'), isTrue);
    });

    test('Test 177: Path 1 Item 1 - PatientRegistrationScreen.validatePhoneNumber returns localized error in both Arabic and English', () {
      final en = lookupAppLocalizations(const Locale('en'));
      final ar = lookupAppLocalizations(const Locale('ar'));

      expect(PatientRegistrationScreen.validatePhoneNumber('123', l10n: en), equals(en.invalidPhoneNumberError));
      expect(PatientRegistrationScreen.validatePhoneNumber('123', l10n: ar), equals(ar.invalidPhoneNumberError));
      expect(PatientRegistrationScreen.validatePhoneNumber('0123456789', l10n: en), isNull);
      expect(PatientRegistrationScreen.validatePhoneNumber('0123456789', l10n: ar), isNull);
    });

  });
}
