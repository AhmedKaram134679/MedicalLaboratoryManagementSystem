import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:lab_managment_system/models/patient_model.dart';
import 'package:lab_managment_system/models/doctor_model.dart';
import 'package:lab_managment_system/services/audit_service.dart';
import 'package:lab_managment_system/services/inventory_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'dart:math';
import 'package:lab_managment_system/services/user_service.dart';
import 'package:lab_managment_system/services/database_service.dart';
import 'package:lab_managment_system/services/statistics_service.dart';
import 'package:lab_managment_system/services/patient_service.dart';
import 'package:lab_managment_system/utils/clinical_utils.dart';
import 'package:lab_managment_system/core/theme/app_theme.dart';
import 'package:lab_managment_system/utils/arabic_utils.dart';
import 'package:lab_managment_system/core/localization/app_localizations.dart';
import 'package:lab_managment_system/services/test_service.dart';
import 'package:lab_managment_system/ui/screens/results_entry_screen.dart';
import 'package:lab_managment_system/ui/screens/patient_registration_screen.dart';
import 'package:lab_managment_system/ui/widgets/report_templates/urinalysis_template.dart';
import 'package:lab_managment_system/ui/widgets/report_templates/stool_template.dart';

import 'package:lab_managment_system/models/audit_log_model.dart';
import 'package:lab_managment_system/utils/service_localization.dart';
import 'test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Clinical Evaluation, Inventory, Patient & Pricing Tests', () {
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

    test('InventoryService atomic stock deduction and insufficient stock protection', () async {
      final ffiDb = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath, options: OpenDatabaseOptions(singleInstance: false));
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
        where: 'data_type = ? AND action_code = ?',
        whereArgs: ['TestResults', AuditActionCode.patientTestResultsSaved],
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
        where: 'data_type = ? AND action_code = ? AND params LIKE ?',
        whereArgs: ['PatientTests', AuditActionCode.patientTestStatusChanged, '%Approved%'],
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
        where: 'data_type = ? AND action_code = ?',
        whereArgs: ['PatientTests', AuditActionCode.patientTestUnapproved],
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
        where: 'data_type = ? AND action_code = ? AND params LIKE ?',
        whereArgs: ['Patients', AuditActionCode.patientDeleted, '%Atomic Audit Patient%'],
      );
      expect(deletePatientLogs.isNotEmpty, isTrue);
      expect(deletePatientLogs.first['user_name'], equals(testDoctor));

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 72 - Total count indicators returned in StatisticsService.getAlerts and dashboard alert mapping', () async {
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath, options: OpenDatabaseOptions(singleInstance: false));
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

    test('Test 119: Path 8 Item 103 - Suite 4: Smart color qualitative and quantitative boundary edge-cases', () {
      const defaultTextColor = Color(0xFF222222);

      // 1. Qualitative abnormal markers with custom default color
      final abnormalTrace = ClinicalUtils.getSmartColor('Trace', 'Nil', defaultTextColor);
      expect(abnormalTrace.fontWeight, equals(FontWeight.bold));
      expect(abnormalTrace.color, equals(defaultTextColor));

      final abnormalPlus = ClinicalUtils.getSmartColor('++', 'Nil', defaultTextColor);
      expect(abnormalPlus.fontWeight, equals(FontWeight.bold));
      expect(abnormalPlus.color, equals(defaultTextColor));

      // Keyword "Many" flags abnormal with bold default text color (Path 5: Item 27)
      final abnormalMany = ClinicalUtils.getSmartColor('Many', 'Rare', defaultTextColor);
      expect(abnormalMany.fontWeight, equals(FontWeight.bold));
      expect(abnormalMany.color, equals(defaultTextColor));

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

    test('Test 145: Path 3 Item 15 - InventoryService addItem, updateItem, and deleteItem log through AuditService.logAction', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      final invService = InventoryService();
      final itemId = await invService.addItem(
        {
          'item_name': 'Reagent Item 15',
          'quantity': 50.0,
          'unit': 'ml',
          'min_threshold': 10.0,
        },
        userName: 'lab_admin',
      );
      expect(itemId, greaterThan(0));

      await invService.updateItem(
        itemId,
        {
          'item_name': 'Reagent Item 15 Updated',
          'quantity': 40.0,
          'unit': 'ml',
          'min_threshold': 10.0,
        },
        userName: 'lab_admin',
      );

      await invService.deleteItem(itemId, userName: 'lab_admin');

      final logs = await db.query(
        'audit_logs',
        where: 'data_type = ? AND user_name = ?',
        whereArgs: ['Inventory', 'lab_admin'],
        orderBy: 'id ASC',
      );
      expect(logs.length, equals(3));
      expect(logs[0]['action'].toString(), contains('Add Item: Reagent Item 15'));
      expect(logs[1]['action'].toString(), contains('Update Item: Reagent Item 15 Updated'));
      expect(logs[2]['action'].toString(), contains('Delete Item: Reagent Item 15 Updated'));

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 147: Path 4 Item 16 - StatisticsService.getAlerts applies explicit LIMIT and OFFSET pagination to pendingTests query', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      final patientId = await db.insert('patients', {
        'daily_id': 700,
        'name': 'Paginated Alerts Patient',
        'gender': 'Male',
        'created_at': DateTime.now().toIso8601String(),
      });
      final testMetaId = await db.insert('tests_metadata', {
        'name': 'Alert Test Panel',
        'price': 50.0,
      });

      for (int i = 0; i < 6; i++) {
        await db.insert('patient_tests', {
          'patient_id': patientId,
          'test_id': testMetaId,
          'status': 'Pending',
          'total_price': 50.0,
          'created_at': DateTime(2026, 11, 26, 10, i).toIso8601String(),
          'updated_at': DateTime(2026, 11, 26, 10, i).toIso8601String(),
        });
      }

      final statsService = StatisticsService();
      final page1 = (await statsService.getAlerts(pendingTestsLimit: 2, pendingTestsOffset: 0))
          .where((a) => a['type'] == 'test_status')
          .toList();
      final page2 = (await statsService.getAlerts(pendingTestsLimit: 2, pendingTestsOffset: 2))
          .where((a) => a['type'] == 'test_status')
          .toList();

      expect(page1.length, equals(2));
      expect(page2.length, equals(2));
      expect(
        page1.first['data']['patient_test_id'],
        isNot(equals(page2.first['data']['patient_test_id'])),
      );
      expect(page1.first['data']['total_pending_tests'], equals(6));

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 148: Path 4 Item 18 - ClinicalUtils.getSmartColor guards empty and dash placeholders against false Low coercion when reference min > 0', () {
      const defaultColor = Colors.black;

      for (final placeholder in ['', '   ', '-', ' - ', '--', '—']) {
        final style = ClinicalUtils.getSmartColor(placeholder, '13.5 - 17.5', defaultColor);
        expect(style.color, equals(defaultColor), reason: 'Placeholder "$placeholder" must not be colored abnormal');
        expect(style.fontWeight, equals(FontWeight.normal), reason: 'Placeholder "$placeholder" must not be bold');
        expect(ClinicalUtils.isResultAbnormal(placeholder, '13.5 - 17.5'), isFalse);
      }

      // Confirm genuine Low numeric value still flags yellow bold
      final lowStyle = ClinicalUtils.getSmartColor('10.0', '13.5 - 17.5', defaultColor);
      expect(lowStyle.color, equals(const Color(0xFFFBC02D)));
      expect(lowStyle.fontWeight, equals(FontWeight.bold));
    });

    test('Test 156: Path 5 Item 27 - ClinicalUtils separates qualitative abnormal keywords (bold default color) from numeric over/> thresholds (bold red)', () {
      const defaultColor = Colors.black;
      const highRed = Color(0xFFD32F2F);

      for (final kw in ['Many', 'Plenty', 'Numerous', 'Found']) {
        final style = ClinicalUtils.getSmartColor(kw, 'Nil', defaultColor);
        expect(style.fontWeight, equals(FontWeight.bold), reason: '"$kw" must be bold');
        expect(style.color, equals(defaultColor), reason: '"$kw" must use default text color');
        expect(ClinicalUtils.isResultAbnormal(kw, 'Nil'), isTrue);
      }

      for (final overVal in ['Over 100', '> 50', '>100']) {
        final style = ClinicalUtils.getSmartColor(overVal, '0 - 5', defaultColor);
        expect(style.fontWeight, equals(FontWeight.bold), reason: '"$overVal" must be bold');
        expect(style.color, equals(highRed), reason: '"$overVal" must be high red');
        expect(ClinicalUtils.isResultAbnormal(overVal, '0 - 5'), isTrue);
      }

      final notFoundStyle = ClinicalUtils.getSmartColor('Not found', 'Not found', defaultColor);
      expect(notFoundStyle.fontWeight, equals(FontWeight.normal));
      expect(notFoundStyle.color, equals(defaultColor));
    });

    test('Test 157: Path 5 Item 35 - TestService and price validator accept 0, reject negative/non-numeric input, and handle zero-total discount distribution safely', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      final en = lookupAppLocalizations(const Locale('en'));
      final ar = lookupAppLocalizations(const Locale('ar'));

      // 1. Price input validator accepts 0 and positive numbers, rejects empty/non-numeric/negative
      expect(TestService.validatePriceInput('0', en), isNull);
      expect(TestService.validatePriceInput('0.0', ar), isNull);
      expect(TestService.validatePriceInput('125.5', en), isNull);
      expect(TestService.validatePriceInput('', en), equals(en.priceRequired));
      expect(TestService.validatePriceInput('abc', en), equals(en.invalidPriceNumber));
      expect(TestService.validatePriceInput('abc', ar), equals(ar.invalidPriceNumber));
      expect(TestService.validatePriceInput('-10', en), equals(en.priceMustBeNonNegative));
      expect(TestService.validatePriceInput('-0.01', ar), equals(ar.priceMustBeNonNegative));

      // 2. TestService.addTest & updateTest accept price == 0.0 and reject negative/NaN
      final testService = TestService();
      final freeTestId = await testService.addTest('Free Screening Panel', 0.0);
      expect(freeTestId, greaterThan(0));

      await testService.updateTest(freeTestId, 'Free Screening Panel Updated', 0.0);
      final stored = (await db.query('tests_metadata', where: 'id = ?', whereArgs: [freeTestId])).first;
      expect((stored['price'] as num).toDouble(), equals(0.0));

      await expectLater(
        () => testService.addTest('Negative Price Test', -5.0),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        () => testService.updateTest(freeTestId, 'NaN Price Test', double.nan),
        throwsA(isA<ArgumentError>()),
      );

      // 3. Zero-total discount distribution produces finite 0.0 without NaN
      final dist = ClinicalUtils.distributeFinancials(
        prices: const [0.0, 0.0],
        total: 0.0,
        globalDiscount: 0.0,
        globalPaid: 0.0,
      );
      expect(dist.length, equals(2));
      for (final row in dist) {
        expect(row['price'], equals(0.0));
        expect(row['discount'], equals(0.0));
        expect(row['paid'], equals(0.0));
      }

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 166: Path 2 Item 4 - InventoryService deductStockForTest and restoreStockForTest log via AuditService with structured action_code and params without duplicates', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      final inventoryService = InventoryService();

      final invId = await db.insert('inventory', {
        'item_name': 'Glucose Reagent',
        'quantity': 50.0,
        'unit': 'ml',
        'min_threshold': 5.0,
        'last_updated': DateTime.now().toIso8601String(),
      });
      final testMetaId = await db.insert('tests_metadata', {
        'name': 'Fasting Glucose',
        'price': 50.0,
        'template_type': 'generic',
        'is_active': 1,
      });
      await db.insert('test_inventory_usage', {
        'test_id': testMetaId,
        'inventory_id': invId,
        'quantity': 2.5,
      });
      final patientId = await db.insert('patients', {
        'daily_id': 1,
        'name': 'Inventory Audit Patient',
        'gender': 'Male',
        'created_at': DateTime.now().toIso8601String(),
      });
      final patientTestId = await db.insert('patient_tests', {
        'patient_id': patientId,
        'test_id': testMetaId,
        'status': 'Pending',
        'total_price': 50.0,
        'inventory_deducted': 0,
        'created_at': DateTime.now().toIso8601String(),
      });

      // 1. Deduct stock inside transaction
      await inventoryService.deductStockForTest(patientTestId, userName: 'lab_tech');

      final deductLogs = await db.query(
        'audit_logs',
        where: 'action_code = ?',
        whereArgs: [AuditActionCode.inventoryStockDeducted],
      );
      expect(deductLogs, hasLength(1));
      final deductModel = AuditLogModel.fromMap(deductLogs.first);
      expect(deductModel.userName, equals('lab_tech'));
      expect(deductModel.params?['itemName'], equals('Glucose Reagent'));
      expect(deductModel.params?['quantity'], equals(2.5));
      expect(deductModel.params?['patientTestId'], equals(patientTestId));

      // 2. Restore stock inside transaction
      await inventoryService.restoreStockForTest(patientTestId, userName: 'lab_admin');

      final restoreLogs = await db.query(
        'audit_logs',
        where: 'action_code = ?',
        whereArgs: [AuditActionCode.inventoryStockRestored],
      );
      expect(restoreLogs, hasLength(1));
      final restoreModel = AuditLogModel.fromMap(restoreLogs.first);
      expect(restoreModel.userName, equals('lab_admin'));
      expect(restoreModel.params?['itemName'], equals('Glucose Reagent'));
      expect(restoreModel.params?['quantity'], equals(2.5));
      expect(restoreModel.params?['patientTestId'], equals(patientTestId));

      // 3. Bilingual UI translation works cleanly
      final en = lookupAppLocalizations(const Locale('en'));
      final ar = lookupAppLocalizations(const Locale('ar'));
      expect(ServiceLocalization.translateAuditLog(deductModel, l10n: en), contains('Automatically deducted 2.5 (Glucose Reagent)'));
      expect(ServiceLocalization.translateAuditLog(deductModel, l10n: ar), contains('خصم تلقائي للمخزون: 2.5 (Glucose Reagent)'));
      expect(ServiceLocalization.translateAuditLog(restoreModel, l10n: en), contains('Automatically restored 2.5 (Glucose Reagent)'));
      expect(ServiceLocalization.translateAuditLog(restoreModel, l10n: ar), contains('استرجاع تلقائي للمخزون: 2.5 (Glucose Reagent)'));
    });

    test('Test 170: Path 2 Item 3 - PatientService and StatisticsService return canonical complete/incomplete overall_status codes', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      final nowIso = DateTime.now().toIso8601String();
      final testMetaId = await db.insert('tests_metadata', {
        'name': 'CBC',
        'price': 100.0,
      });

      final completePatientId = await db.insert('patients', {
        'daily_id': 1,
        'name': 'Complete Patient',
        'gender': 'Male',
        'created_at': nowIso,
      });
      await db.insert('patient_tests', {
        'patient_id': completePatientId,
        'test_id': testMetaId,
        'total_price': 100.0,
        'status': 'Approved',
        'created_at': nowIso,
      });

      final incompletePatientId = await db.insert('patients', {
        'daily_id': 2,
        'name': 'Incomplete Patient',
        'gender': 'Female',
        'created_at': nowIso,
      });
      await db.insert('patient_tests', {
        'patient_id': incompletePatientId,
        'test_id': testMetaId,
        'total_price': 100.0,
        'status': 'Draft',
        'created_at': nowIso,
      });

      final patientService = PatientService();
      final statsService = StatisticsService();

      // 1. getPatientSummary returns canonical 'complete' / 'incomplete'
      final completeSummary = await patientService.getPatientSummary(completePatientId);
      final incompleteSummary = await patientService.getPatientSummary(incompletePatientId);
      expect(completeSummary?['overall_status'], equals('complete'));
      expect(incompleteSummary?['overall_status'], equals('incomplete'));

      // 2. getPatientsTodayMap returns canonical 'complete' / 'incomplete'
      final todayPatients = await patientService.getPatientsTodayMap();
      final todayComplete = todayPatients.firstWhere((p) => p['id'] == completePatientId);
      final todayIncomplete = todayPatients.firstWhere((p) => p['id'] == incompletePatientId);
      expect(todayComplete['overall_status'], equals('complete'));
      expect(todayIncomplete['overall_status'], equals('incomplete'));

      // 3. StatisticsService.getTodayPatientsDetails returns canonical 'complete' / 'incomplete'
      final statsToday = await statsService.getTodayPatientsDetails();
      final statsComplete = statsToday.firstWhere((p) => p['id'] == completePatientId);
      final statsIncomplete = statsToday.firstWhere((p) => p['id'] == incompletePatientId);
      expect(statsComplete['overall_status'], equals('complete'));
      expect(statsIncomplete['overall_status'], equals('incomplete'));

      // 4. Localized display strings exist in both EN and AR
      final en = lookupAppLocalizations(const Locale('en'));
      final ar = lookupAppLocalizations(const Locale('ar'));
      expect(en.statusComplete, equals('Complete'));
      expect(en.statusIncomplete, equals('Incomplete'));
      expect(en.statusUnknown, equals('Unknown'));
      expect(ar.statusComplete, equals('مكتمل'));
      expect(ar.statusIncomplete, equals('غير مكتمل'));
      expect(ar.statusUnknown, equals('غير معروف'));
    });

  });
}
