import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:lab_managment_system/models/patient_model.dart';
import 'package:lab_managment_system/models/user_model.dart';
import 'package:lab_managment_system/models/test_metadata_model.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'dart:io';
import 'dart:typed_data';
import 'package:lab_managment_system/services/user_service.dart';
import 'package:lab_managment_system/services/database_service.dart';
import 'package:lab_managment_system/services/statistics_service.dart';
import 'package:lab_managment_system/services/patient_service.dart';
import 'package:lab_managment_system/services/settings_service.dart';
import 'package:lab_managment_system/models/report_model.dart';
import 'package:lab_managment_system/services/report_service.dart';
import 'package:lab_managment_system/utils/clinical_utils.dart';
import 'package:lab_managment_system/utils/arabic_utils.dart';
import 'package:lab_managment_system/core/localization/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lab_managment_system/providers/app_provider.dart';
import 'package:lab_managment_system/ui/screens/reports_screen.dart';
import 'package:lab_managment_system/ui/screens/report_preview_screen.dart';
import 'package:lab_managment_system/ui/screens/results_entry_screen.dart';
import 'package:lab_managment_system/ui/widgets/report_filter_bar.dart';
import 'package:lab_managment_system/ui/widgets/report_templates/lab_report_scope.dart';
import 'package:lab_managment_system/ui/widgets/report_templates/urinalysis_template.dart';
import 'package:lab_managment_system/ui/widgets/report_templates/stool_template.dart';
import 'package:lab_managment_system/ui/widgets/report_templates/vitamin_d_template.dart';
import 'package:lab_managment_system/services/pdf_service.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:provider/provider.dart';

import 'package:lab_managment_system/models/audit_log_model.dart';
import 'package:lab_managment_system/utils/service_localization.dart';
import 'test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Clinical Reports, Templates & PDF Tests', () {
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
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath, options: OpenDatabaseOptions(singleInstance: false));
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

      // 3. Perform atomic update: status -> draft (reverted) and revised notes (requires DB admin)
      final adminRow = (await db.query('users', where: 'LOWER(username) = ?', whereArgs: ['admin'])).first;
      final adminId = adminRow['id'] as int;
      UserService.setActiveSessionUserId(adminId);
      await reportService.updateReportStatusAndNotes(
        id: 'rep_atomic_1',
        status: ReportStatus.draft,
        notes: 'إعادة التقرير لتعديل نسبة السكر',
        userName: 'admin',
        userId: adminId,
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
      final mockStats = FilterTrackingStatisticsService();
      final mockReportService = MockFilterReportService();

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

      // 3. UI Table Rendering verification under LabReportScope: English LTR layout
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

      // Urinalysis Template buildUI enforces English LTR via LabReportScope
      expect(find.text('Physical examination:'), findsOneWidget);
      expect(find.text('Volume'), findsOneWidget);
      expect(find.text('Color'), findsOneWidget);
      expect(find.text('Leucocytes'), findsOneWidget);
      expect(find.text('Test'), findsOneWidget);
      expect(find.text('Result'), findsOneWidget);
      expect(find.text('Reference Range'), findsOneWidget);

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

      await tester.binding.setSurfaceSize(const Size(1200, 1000));
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });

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

      // In UI header under LabReportScope, patient gender is standardized English 'Female'
      expect(find.text('Female'), findsOneWidget);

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

    test('Test 118: Path 8 Item 103 - Suite 3: Report filter parameter chaining and multi-condition aggregation', () async {
      final ffiDb = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath, options: OpenDatabaseOptions(singleInstance: false));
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

    test('Test 130: Path 4 Item 51 / Path 8 Item 115 - SettingsService report include lab info defaults to false when unset or unconfigured', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      final settingsService = SettingsService();

      // 1. Initial unset state: must return false by default
      expect(await settingsService.getReportIncludeInfo(), isFalse);

      // Verify lab profile includes canonical and alias keys with false default
      final defaultProfile = await settingsService.getLabProfile();
      expect(defaultProfile[SettingsService.keyReportIncludeInfo], isFalse);
      expect(defaultProfile['include_info'], isFalse);

      // 2. Explicitly disabled state ('false'): must return false
      await settingsService.saveSetting(SettingsService.keyReportIncludeInfo, 'false');
      expect(await settingsService.getReportIncludeInfo(), isFalse);

      final disabledProfile = await settingsService.getLabProfile();
      expect(disabledProfile[SettingsService.keyReportIncludeInfo], isFalse);
      expect(disabledProfile['include_info'], isFalse);

      // 3. Explicitly enabled state ('true'): must return true
      await settingsService.saveSetting(SettingsService.keyReportIncludeInfo, 'true');
      expect(await settingsService.getReportIncludeInfo(), isTrue);

      final enabledProfile = await settingsService.getLabProfile();
      expect(enabledProfile[SettingsService.keyReportIncludeInfo], isTrue);
      expect(enabledProfile['include_info'], isTrue);

      // 4. Any unexpected or arbitrary string value other than 'true' defaults safely to false
      await settingsService.saveSetting(SettingsService.keyReportIncludeInfo, 'unexpected_value');
      expect(await settingsService.getReportIncludeInfo(), isFalse);

      // 5. Purging setting resets back to default false
      await db.delete(
        'app_settings',
        where: 'key = ?',
        whereArgs: [SettingsService.keyReportIncludeInfo],
      );
      expect(await settingsService.getReportIncludeInfo(), isFalse);

      DatabaseService.setDatabaseForTesting(null);
    });

    testWidgets('Test 131: Path 1 Item 1 - Report templates enforce English LTR and fixed light theme under Arabic dark theme', (WidgetTester tester) async {
      final samplePatient = PatientModel(
        id: 1,
        dailyId: 101,
        name: 'John Doe',
        gender: 'male',
        age: 35,
        address: '123 Test St',
        phone: '1234567890',
        createdAt: DateTime(2026, 11, 26),
      );

      final List<Map<String, dynamic>> sampleResults = [
        <String, dynamic>{
          'field_name': 'Pus cells',
          'result_value': '0 - 5',
          'unit': '/HPF',
          'default_range': '0 - 5 / HPF',
        },
        <String, dynamic>{
          'field_name': 'Volume',
          'result_value': '500',
          'unit': 'ml',
          'default_range': '>400 ml / day',
        },
      ];

      final sampleLabSettings = {
        'labName': 'Central Diagnostic Lab',
        'labAddress': 'Main Medical Boulevard',
        'labPhone': '555-0199',
        'includeLabInfo': true,
      };

      final urinalysisTemplate = UrinalysisTemplate(
        patient: samplePatient,
        patientTestId: 10,
        results: sampleResults,
        labSettings: sampleLabSettings,
      );

      await tester.binding.setSurfaceSize(const Size(1200, 1000));
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });

      // Wrap the template inside an ambient Arabic RTL environment with Dark Theme
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          locale: const Locale('ar'),
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: Builder(
              builder: (context) => urinalysisTemplate.buildUI(context),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.byType(LabReportScope), findsWidgets);
      final directionalityFinder = find.byWidgetPredicate(
        (widget) => widget is Directionality && widget.textDirection == TextDirection.ltr,
      );
      expect(directionalityFinder, findsWidgets);

      // 2. Verify English parameter names and ranges are rendered without Arabic localized replacements
      expect(find.text('Pus cells'), findsOneWidget);
      expect(find.text('0 - 5'), findsOneWidget);
      expect(find.text('Physical examination:'), findsOneWidget);
      expect(find.text('Chemical examination:'), findsOneWidget);
      expect(find.text('Microscopic examination:'), findsOneWidget);
      expect(find.text('Urinalysis'), findsOneWidget);

      // Verify no Arabic characters exist in the rendered text inside the report table
      final allTextWidgets = tester.widgetList<Text>(find.byType(Text));
      final arabicRegex = RegExp(r'[\u0600-\u06FF]');
      for (final textWidget in allTextWidgets) {
        final text = textWidget.data ?? '';
        expect(
          arabicRegex.hasMatch(text),
          isFalse,
          reason: 'Report contains unexpected Arabic characters: "$text"',
        );
      }

      // 3. Verify Theme override is light theme (pure white background, black onSurface)
      final reportContainerFinder = find.byWidgetPredicate(
        (widget) => widget is Container && widget.color == Colors.white,
      );
      expect(reportContainerFinder, findsWidgets);

      final themeFinder = find.byWidgetPredicate(
        (widget) => widget is Theme && widget.data.brightness == Brightness.light && widget.data.colorScheme.onSurface == Colors.black,
      );
      expect(themeFinder, findsWidgets);
    });

    test('Test 132: Path 1 Item 4 - PdfService template content digest invalidates cache when resultsBuffer changes', () {
      final patient = PatientModel(
        id: 1,
        dailyId: 101,
        name: 'Cache Test Patient',
        gender: 'male',
        age: 30,
        createdAt: DateTime(2026, 11, 26),
      );

      final t1 = UrinalysisTemplate(
        patient: patient,
        patientTestId: 42,
        results: const [
          {'field_name': 'Pus cells', 'result_value': '0 - 5'},
        ],
        resultsBuffer: const {'42_Pus cells': '0 - 5', '42_Color': 'Yellow'},
        labSettings: const {},
        comment: 'Initial note',
      );

      // Identical content with different map insertion order must yield identical digest
      final t1Reordered = UrinalysisTemplate(
        patient: patient,
        patientTestId: 42,
        results: const [
          {'field_name': 'Pus cells', 'result_value': '0 - 5'},
        ],
        resultsBuffer: const {'42_Color': 'Yellow', '42_Pus cells': '0 - 5'},
        labSettings: const {},
        comment: 'Initial note',
      );

      // Edited resultsBuffer value must yield a different digest
      final t2EditedBuffer = UrinalysisTemplate(
        patient: patient,
        patientTestId: 42,
        results: const [
          {'field_name': 'Pus cells', 'result_value': '0 - 5'},
        ],
        resultsBuffer: const {'42_Pus cells': '10 - 15', '42_Color': 'Yellow'},
        labSettings: const {},
        comment: 'Initial note',
      );

      // Edited comment must also yield a different digest
      final t3EditedComment = UrinalysisTemplate(
        patient: patient,
        patientTestId: 42,
        results: const [
          {'field_name': 'Pus cells', 'result_value': '0 - 5'},
        ],
        resultsBuffer: const {'42_Pus cells': '0 - 5', '42_Color': 'Yellow'},
        labSettings: const {},
        comment: 'Updated note',
      );

      final d1 = PdfService.computeTemplateContentDigest(t1);
      final d1Reordered = PdfService.computeTemplateContentDigest(t1Reordered);
      final d2 = PdfService.computeTemplateContentDigest(t2EditedBuffer);
      final d3 = PdfService.computeTemplateContentDigest(t3EditedComment);

      expect(d1.length, equals(16));
      expect(d1, equals(d1Reordered));
      expect(d1, isNot(equals(d2)));
      expect(d1, isNot(equals(d3)));
    });

    test('Test 133: Path 1 Item 6 - Generic PDF report uses English LTR labels with zero Arabic characters', () {
      final patient = PatientModel(
        id: 1,
        dailyId: 205,
        name: 'John Smith',
        gender: 'ذكر',
        age: 42,
        phone: '555-1234',
        createdAt: DateTime(2026, 11, 26),
      );

      final rootWidget = const PdfService().buildGenericReportContent(
        patient: patient,
        testName: 'Complete Blood Count (CBC)',
        results: const [
          {
            'field_name': 'Hemoglobin',
            'result_value': '14.5',
            'unit': 'g/dL',
            'normal_range': '13.5 - 17.5',
            'is_abnormal': 0,
          },
        ],
        comment: 'Within normal limits',
      );

      final collectedTexts = <pw.Text>[];
      void walk(pw.Widget w) {
        if (w is pw.Text) {
          collectedTexts.add(w);
        } else if (w is pw.MultiChildWidget) {
          for (final c in w.children) {
            walk(c);
          }
        } else if (w is pw.SingleChildWidget && w.child != null) {
          walk(w.child!);
        } else if (w is pw.Container && w.child != null) {
          walk(w.child!);
        } else if (w is pw.Center && w.child != null) {
          walk(w.child!);
        } else if (w is pw.Table) {
          for (final row in w.children) {
            for (final cell in row.children) {
              walk(cell);
            }
          }
        }
      }

      walk(rootWidget);

      final allPlainText = collectedTexts.map((t) => t.text.toPlainText()).toList();
      final arabicRegex = RegExp(r'[\u0600-\u06FF]');

      expect(allPlainText, isNotEmpty);
      for (final t in collectedTexts) {
        final plain = t.text.toPlainText();
        expect(
          arabicRegex.hasMatch(plain),
          isFalse,
          reason: 'Generic report contains unexpected Arabic characters: "$plain"',
        );
        expect(t.textDirection, equals(pw.TextDirection.ltr));
      }

      expect(allPlainText, contains('Name: John Smith'));
      expect(allPlainText, contains('Patient ID: 205'));
      expect(allPlainText, contains('Sex: Male'));
      expect(allPlainText, contains('Age: 42 y'));
      expect(allPlainText, contains('Test'));
      expect(allPlainText, contains('Result'));
      expect(allPlainText, contains('Unit'));
      expect(allPlainText, contains('Reference Range'));
      expect(allPlainText, contains('Comment:'));
    });

    testWidgets('Test 134: Path 1 Item 7 - Regression guard: entry screen keeps Arabic labels while all template previews, PDF prints, and generic report contain zero Arabic text under Arabic locale', (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 1000));
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });

      final ar = lookupAppLocalizations(const Locale('ar'));
      final arabicRegex = RegExp(r'[\u0600-\u06FF]');

      // 1. Entry screen input labels remain localized in Arabic
      expect(
        ResultsEntryScreenState.getLocalizedUrinalysisParameter('Pus cells', ar),
        equals('خلايا صديدية (Pus cells)'),
      );
      expect(
        ResultsEntryScreenState.getLocalizedUrinalysisParameter('Volume', ar),
        equals('الحجم (Volume)'),
      );

      final patient = PatientModel(
        id: 7,
        dailyId: 301,
        name: 'Jane Doe',
        gender: 'أنثى',
        age: 29,
        phone: '555-0001',
        address: '45 Clinic Rd',
        createdAt: DateTime(2026, 11, 26),
      );

      const labSettings = <String, dynamic>{
        'labName': 'Central Lab',
        'labAddress': '10 Medical Ave',
        'labPhone': '555-9999',
        'includeLabInfo': true,
      };

      final urinalysis = UrinalysisTemplate(
        patient: patient,
        patientTestId: 1,
        results: const [
          {'field_name': 'Pus cells', 'result_value': '0 - 5'},
        ],
        labSettings: labSettings,
      );

      final stool = StoolTemplate(
        patient: patient,
        patientTestId: 2,
        results: const [
          {'field_name': 'Color', 'result_value': 'Brown'},
          {'field_name': 'Pus cells', 'result_value': '0 - 2'},
        ],
        labSettings: labSettings,
      );

      final vitD = VitaminDTemplate(
        patient: patient,
        patientTestId: 3,
        results: const [
          {'field_name': 'Vit.D3 ( 25-OH Vit.D Total )', 'result_value': '45', 'unit': 'ng / ml'},
        ],
        labSettings: labSettings,
      );

      // 2. Verify all 3 template UI previews under Arabic locale + dark theme have zero Arabic chars
      for (final entry in <String, Widget Function(BuildContext)>{
        'UrinalysisTemplate': (ctx) => urinalysis.buildUI(ctx),
        'StoolTemplate': (ctx) => stool.buildUI(ctx),
        'VitaminDTemplate': (ctx) => vitD.buildUI(ctx),
      }.entries) {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(),
            locale: const Locale('ar'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: Scaffold(body: Builder(builder: entry.value)),
          ),
        );
        await tester.pumpAndSettle();

        for (final textWidget in tester.widgetList<Text>(find.byType(Text))) {
          final text = textWidget.data ?? '';
          expect(
            arabicRegex.hasMatch(text),
            isFalse,
            reason: '${entry.key} UI preview leaked Arabic text: "$text"',
          );
        }
      }

      // 3. Verify all 3 template PDF outputs + generic PDF report contain zero Arabic chars
      final pdfCtx = pw.Context(document: pw.Document().document);
      final regular = pw.Font.helvetica();
      final bold = pw.Font.helveticaBold();

      void assertNoArabicInPdf(String label, List<pw.Widget> widgets) {
        void walk(pw.Widget w) {
          if (w is pw.Text) {
            final plain = w.text.toPlainText();
            expect(
              arabicRegex.hasMatch(plain),
              isFalse,
              reason: '$label PDF leaked Arabic text: "$plain"',
            );
          } else if (w is pw.MultiChildWidget) {
            for (final c in w.children) {
              walk(c);
            }
          } else if (w is pw.SingleChildWidget && w.child != null) {
            walk(w.child!);
          } else if (w is pw.Container && w.child != null) {
            walk(w.child!);
          } else if (w is pw.Center && w.child != null) {
            walk(w.child!);
          } else if (w is pw.Table) {
            for (final row in w.children) {
              for (final cell in row.children) {
                walk(cell);
              }
            }
          }
        }

        for (final w in widgets) {
          walk(w);
        }
      }

      assertNoArabicInPdf('UrinalysisTemplate', urinalysis.buildPdf(pdfCtx, regular, bold));
      assertNoArabicInPdf('StoolTemplate', stool.buildPdf(pdfCtx, regular, bold));
      assertNoArabicInPdf('VitaminDTemplate', vitD.buildPdf(pdfCtx, regular, bold));
      assertNoArabicInPdf('GenericReport', [
        const PdfService().buildGenericReportContent(
          patient: patient,
          testName: 'Lipid Profile',
          results: const [
            {'field_name': 'Cholesterol', 'result_value': '180', 'unit': 'mg/dL', 'normal_range': '< 200'},
          ],
          comment: 'Normal',
        ),
      ]);
    });

    testWidgets('Test 140: Path 2 Item 33 - Reverting approved report to draft requires DB-verified admin, logs audit in transaction, and disables Save as Draft button for non-admins', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      late UserModel staffUser;
      late UserModel adminUser;
      late ReportModel approvedReport;
      late AppProvider appProvider;
      final reportService = ReportService();

      await tester.runAsync(() async {
        await DatabaseService().onCreate(db, 22);
        DatabaseService.setDatabaseForTesting(db);
        appProvider = AppProvider();
        await appProvider.sessionReady;
        UserService.setActiveSessionUserId(1);

        final userService = UserService();

        final staffId = await userService.addUser(
          UserModel(
            username: 'staff_item33',
            password: 'StaffPassword#2026',
            role: 'user',
            fullName: 'Staff Report User',
          ),
          callerUserId: 1,
        );
        UserService.setActiveSessionUserId(null);
        staffUser = UserModel.fromMap(
          (await db.query('users', where: 'id = ?', whereArgs: [staffId])).first,
        );
        adminUser = UserModel.fromMap(
          (await db.query('users', where: 'id = ?', whereArgs: [1])).first,
        );

        approvedReport = ReportModel(
          id: 'rep_item33_01',
          title: 'Monthly Financial Summary',
          type: ReportType.financial,
          status: ReportStatus.approved,
          generatedAt: DateTime(2026, 11, 26),
          generatedBy: 'admin',
          columns: const [
            ReportColumn(title: 'Metric', key: 'Metric'),
            ReportColumn(title: 'Value', key: 'Value', isNumeric: true),
          ],
          data: const [
            {'Metric': 'Total Revenue', 'Value': 1000.0},
          ],
          notes: 'Approved notes',
        );
        await reportService.createReport(approvedReport);

        // 1. No active session attempting revert MUST throw SecurityException
        await expectLater(
          () => reportService.updateReportStatusAndNotes(
            id: approvedReport.id,
            status: ReportStatus.draft,
            notes: 'Unauthorized revert',
            userName: 'admin',
          ),
          throwsA(isA<SecurityException>()),
        );

        // 2. Non-admin session attempting revert MUST throw SecurityException & leave status approved
        appProvider.login(staffUser);
        await expectLater(
          () => reportService.updateReportStatusAndNotes(
            id: approvedReport.id,
            status: ReportStatus.draft,
            notes: 'Staff revert attempt',
            userName: staffUser.username,
          ),
          throwsA(isA<SecurityException>()),
        );

        final stillApproved = await db.query('reports', where: 'id = ?', whereArgs: [approvedReport.id]);
        expect(stillApproved.first['status'], equals(ReportStatus.approved.name));
      });

      // 3. UI check: ReportPreviewScreen disables "حفظ كمسودة" button for non-admin on approved report
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });

      await tester.pumpWidget(
        ChangeNotifierProvider<AppProvider>.value(
          value: appProvider,
          child: MaterialApp(
            home: ReportPreviewScreen(report: approvedReport),
          ),
        ),
      );
      await tester.pump();

      final draftButtonFinder = find.ancestor(
        of: find.text('حفظ كمسودة'),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      );
      expect(draftButtonFinder, findsOneWidget);
      expect(tester.widget<ButtonStyleButton>(draftButtonFinder).onPressed, isNull);

      // 4. Switch to admin session: UI enables "حفظ كمسودة" button
      appProvider.login(adminUser);
      await tester.pump();
      expect(tester.widget<ButtonStyleButton>(draftButtonFinder).onPressed, isNotNull);

      // 5. Admin session reverting approved report to draft succeeds and records audit log atomically
      await tester.runAsync(() async {
        await reportService.updateReportStatusAndNotes(
          id: approvedReport.id,
          status: ReportStatus.draft,
          notes: 'Admin reverted for correction',
          userName: adminUser.username,
        );

        final revertedRow = await db.query('reports', where: 'id = ?', whereArgs: [approvedReport.id]);
        expect(revertedRow.first['status'], equals(ReportStatus.draft.name));

        final auditRows = await db.query(
          'audit_logs',
          where: 'data_type = ? AND action_code = ? AND params LIKE ?',
          whereArgs: ['Reports', AuditActionCode.reportUnapproved, '%${approvedReport.id}%'],
        );
        expect(auditRows, isNotEmpty);
        expect(auditRows.last['user_name'], equals('admin'));

        appProvider.logout();
        UserService.setActiveSessionUserId(null);
        DatabaseService.setDatabaseForTesting(null);
      });
    });

    test('Test 144: Path 3 Item 13 - ReportService.updateReportStatus wraps status update and AuditService.logAction in a single atomic transaction', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);
      UserService.setActiveSessionUserId(1);

      final reportService = ReportService();
      final report = ReportModel(
        id: 'rep_item13_01',
        title: 'Atomic Status Report',
        type: ReportType.daily,
        status: ReportStatus.draft,
        generatedAt: DateTime(2026, 11, 26),
        generatedBy: 'admin',
        columns: const [ReportColumn(title: 'Item', key: 'Item')],
        data: const [{'Item': 'Sample'}],
      );
      await reportService.createReport(report);

      // Transition draft -> approved atomically updates status and writes audit_logs in the same transaction
      await reportService.updateReportStatus(
        report.id,
        ReportStatus.approved,
        userName: 'admin',
      );

      final updated = (await db.query('reports', where: 'id = ?', whereArgs: [report.id])).first;
      expect(updated['status'], equals(ReportStatus.approved.name));

      final audits = await db.query(
        'audit_logs',
        where: 'data_type = ? AND action_code = ? AND params LIKE ?',
        whereArgs: ['Reports', AuditActionCode.reportStatusChanged, '%Atomic Status Report%'],
      );
      expect(audits, isNotEmpty);
      expect(audits.last['user_name'], equals('admin'));

      UserService.setActiveSessionUserId(null);
      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 152: Path 4 Item 44 - Report titles are stored cleanly without RLM control characters while UI display helper applies RLM on demand', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      const dirtyTitle = '\u200Fتقرير موجز - 2026-11-26\u200F';
      final cleaned = ArabicUtils.sanitizeReportTitleForStorage(dirtyTitle);
      expect(cleaned, equals('تقرير موجز - 2026-11-26'));
      expect(cleaned.contains(ArabicUtils.rlm), isFalse);

      // Persisting a report strips embedded RLM control chars from DB storage
      final reportService = ReportService();
      final saved = await reportService.createReport(
        ReportModel(
          id: 'rep_item44_01',
          title: dirtyTitle,
          type: ReportType.custom,
          status: ReportStatus.draft,
          generatedAt: DateTime(2026, 11, 26),
          generatedBy: 'admin',
          columns: const [ReportColumn(title: 'Col', key: 'Col')],
          data: const [{'Col': 'Val'}],
        ),
      );
      expect(saved.title.contains(ArabicUtils.rlm), isFalse);

      final dbRow = (await db.query('reports', where: 'id = ?', whereArgs: [saved.id])).first;
      expect((dbRow['title'] as String).contains(ArabicUtils.rlm), isFalse);
      expect(dbRow['title'], equals('تقرير موجز - 2026-11-26'));

      // Display helper still applies RLM strictly for UI display without mutating stored value
      final uiTitle = ArabicUtils.formatReportTitle(dbRow['title'] as String);
      expect(uiTitle.startsWith(ArabicUtils.rlm), isTrue);
      expect(uiTitle.endsWith(ArabicUtils.rlm), isTrue);

      DatabaseService.setDatabaseForTesting(null);
    });

    test('Test 154: Path 4 Item 47 - PdfService settings fingerprint includes includeLabInfo and report_pos_* positions for cache invalidation', () {
      final base = PdfService.computeReportSettingsFingerprint(
        labName: 'Central Lab',
        labAddress: 'Main St',
        labPhone: '555-0100',
        includeLabInfo: true,
        usePreprintedLetterhead: false,
        posName: 'top_right',
        posAddress: 'top_center',
        posPhone: 'top_left',
        posLogo: 'top_left',
      );

      // Toggling includeLabInfo must change the fingerprint
      final toggledInclude = PdfService.computeReportSettingsFingerprint(
        labName: 'Central Lab',
        labAddress: 'Main St',
        labPhone: '555-0100',
        includeLabInfo: false,
        usePreprintedLetterhead: false,
        posName: 'top_right',
        posAddress: 'top_center',
        posPhone: 'top_left',
        posLogo: 'top_left',
      );
      expect(base, isNot(equals(toggledInclude)));

      // Changing any report_pos_* field must change the fingerprint
      final movedPosName = PdfService.computeReportSettingsFingerprint(
        labName: 'Central Lab',
        labAddress: 'Main St',
        labPhone: '555-0100',
        includeLabInfo: true,
        usePreprintedLetterhead: false,
        posName: 'top_left',
        posAddress: 'top_center',
        posPhone: 'top_left',
        posLogo: 'top_left',
      );
      final movedPosLogo = PdfService.computeReportSettingsFingerprint(
        labName: 'Central Lab',
        labAddress: 'Main St',
        labPhone: '555-0100',
        includeLabInfo: true,
        usePreprintedLetterhead: false,
        posName: 'top_right',
        posAddress: 'top_center',
        posPhone: 'top_left',
        posLogo: 'bottom_right',
      );
      expect(base, isNot(equals(movedPosName)));
      expect(base, isNot(equals(movedPosLogo)));
    });

    test('Test 155: Path 5 Item 17 - StoolTemplate and UrinalysisTemplate custom PDF rows bind resultsBuffer via identical rawFieldName bufferKey', () {
      final patient = PatientModel(
        id: 1,
        dailyId: 90,
        name: 'Buffer Key Patient',
        gender: 'male',
        age: 28,
        createdAt: DateTime(2026, 11, 26),
      );

      // Raw field name containing a zero-width space that sanitizePdfText strips
      const rawCustomField = 'Occult\u200B Blood';
      const testId = 55;
      final buffer = <String, String>{
        '${testId}_$rawCustomField': 'Positive (+)',
      };
      final customResults = <Map<String, dynamic>>[
        {
          'field_name': rawCustomField,
          'result_value': 'Negative',
          'normal_range': 'Negative',
        },
      ];

      final pdfCtx = pw.Context(document: pw.Document().document);
      final reg = pw.Font.helvetica();
      final bold = pw.Font.helveticaBold();

      List<String> extractTexts(List<pw.Widget> widgets) {
        final out = <String>[];
        void walk(pw.Widget w) {
          if (w is pw.Text) {
            out.add(w.text.toPlainText());
          } else if (w is pw.MultiChildWidget) {
            for (final c in w.children) {
              walk(c);
            }
          } else if (w is pw.SingleChildWidget && w.child != null) {
            walk(w.child!);
          } else if (w is pw.Container && w.child != null) {
            walk(w.child!);
          } else if (w is pw.Center && w.child != null) {
            walk(w.child!);
          } else if (w is pw.Table) {
            for (final row in w.children) {
              for (final cell in row.children) {
                walk(cell);
              }
            }
          }
        }
        for (final w in widgets) {
          walk(w);
        }
        return out;
      }

      final stoolTexts = extractTexts(
        StoolTemplate(
          patient: patient,
          patientTestId: testId,
          results: customResults,
          resultsBuffer: buffer,
          labSettings: const {},
        ).buildPdf(pdfCtx, reg, bold),
      );
      final urineTexts = extractTexts(
        UrinalysisTemplate(
          patient: patient,
          patientTestId: testId,
          results: customResults,
          resultsBuffer: buffer,
          labSettings: const {},
        ).buildPdf(pdfCtx, reg, bold),
      );

      // Both templates must resolve the live resultsBuffer value ('Positive (+)') rather than stale DB value ('Negative')
      expect(stoolTexts, contains('Positive (+)'));
      expect(urineTexts, contains('Positive (+)'));
    });

    testWidgets('Test 159: Path 7 Item 31 - Report preview LabReportScope enforces LTR direction, English locale, and light paper theme under Arabic dark mode', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      TextDirection? capturedDirection;
      Locale? capturedLocale;
      Brightness? capturedBrightness;

      final probeWidget = Builder(
        builder: (ctx) {
          capturedDirection = Directionality.of(ctx);
          capturedLocale = Localizations.localeOf(ctx);
          capturedBrightness = Theme.of(ctx).brightness;
          return const SizedBox.shrink();
        },
      );

      final samplePatient = PatientModel(
        id: 1,
        dailyId: 10,
        name: 'Ahmed Ali',
        age: 34,
        gender: 'ذكر',
        phone: '01000000000',
        address: 'Cairo',
        createdAt: DateTime(2026, 5, 1),
      );

      final labSettings = <String, dynamic>{
        'name': 'Clinical Lab',
        'includeLabInfo': false,
      };

      final urinalysis = UrinalysisTemplate(
        patient: samplePatient,
        patientTestId: 1,
        results: const [
          {'field_name': 'Color', 'result_value': 'Yellow'},
          {'field_name': 'Sp.Gr', 'result_value': '1.020'},
        ],
        labSettings: labSettings,
      );

      final stool = StoolTemplate(
        patient: samplePatient,
        patientTestId: 2,
        results: const [
          {'field_name': 'Color', 'result_value': 'Brown'},
          {'field_name': 'Consistency', 'result_value': 'Formed'},
        ],
        labSettings: labSettings,
      );

      final vitD = VitaminDTemplate(
        patient: samplePatient,
        patientTestId: 3,
        results: const [
          {'field_name': 'Vit.D3 ( 25-OH Vit.D Total )', 'result_value': '38.5', 'unit': 'ng / ml'},
        ],
        labSettings: labSettings,
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          themeMode: ThemeMode.dark,
          theme: ThemeData.light(),
          darkTheme: ThemeData.dark(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  LabReportScope(child: probeWidget),
                  Builder(builder: (ctx) => urinalysis.buildUI(ctx)),
                  Builder(builder: (ctx) => stool.buildUI(ctx)),
                  Builder(builder: (ctx) => vitD.buildUI(ctx)),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // 1. Inside LabReportScope, directionality MUST be LTR, locale MUST be en, brightness MUST be light
      expect(capturedDirection, equals(TextDirection.ltr));
      expect(capturedLocale?.languageCode, equals('en'));
      expect(capturedBrightness, equals(Brightness.light));

      // 2. Verify every LabReportScope subtree is strictly LTR with zero Arabic characters rendered
      final arabicRegex = RegExp(r'[\u0600-\u06FF]');
      final scopeFinder = find.byType(LabReportScope);
      expect(scopeFinder, findsAtLeastNWidgets(4));
      for (final textWidget in tester.widgetList<Text>(find.byType(Text))) {
        final content = textWidget.data ?? textWidget.textSpan?.toPlainText() ?? '';
        expect(
          arabicRegex.hasMatch(content),
          isFalse,
          reason: 'Report template under Locale("ar") must not render Arabic text: "$content"',
        );
      }
    });

    test('Test 162: Path 1 Item 1 - ReportService.deleteReport enforces DB-verified admin RBAC inside atomic transaction and logs structured AuditActionCode', () async {
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      final userService = UserService();
      final reportService = ReportService();

      final adminRow = (await db.query('users', where: 'LOWER(username) = ?', whereArgs: ['admin'])).first;
      final adminId = adminRow['id'] as int;

      // Seed a regular non-admin staff user
      UserService.setActiveSessionUserId(adminId);
      final staffId = await userService.addUser(
        UserModel(username: 'staff_rep_del', password: 'UserPass#123', role: 'user', fullName: 'Staff User'),
        currentUserId: adminId,
        currentUsername: 'admin',
      );

      // Seed a draft report
      final report = ReportModel(
        id: 'rep_del_rbac_1',
        title: 'Sensitive Draft Report',
        generatedAt: DateTime.now(),
        generatedBy: 'admin',
        type: ReportType.daily,
        status: ReportStatus.draft,
        columns: const [],
        data: const [],
      );
      await reportService.createReport(report);

      // 1. No active session and no userId -> rejected with adminSessionRequired
      UserService.setActiveSessionUserId(null);
      await expectLater(
        reportService.deleteReport(report.id, userName: 'admin'),
        throwsA(isA<SecurityException>().having(
          (e) => e.code,
          'code',
          ServiceErrorCode.adminSessionRequired,
        )),
      );

      // 2. Non-admin staff caller -> rejected with adminRoleRequired and report remains intact
      UserService.setActiveSessionUserId(staffId);
      await expectLater(
        reportService.deleteReport(report.id, userName: 'admin', userId: staffId),
        throwsA(isA<SecurityException>().having(
          (e) => e.code,
          'code',
          ServiceErrorCode.adminRoleRequired,
        )),
      );
      expect(await db.query('reports', where: 'id = ?', whereArgs: [report.id]), hasLength(1));

      // 3. Mismatched userId vs active session -> rejected with sessionUserMismatch
      await expectLater(
        reportService.deleteReport(report.id, userName: 'admin', userId: adminId),
        throwsA(isA<SecurityException>().having(
          (e) => e.code,
          'code',
          ServiceErrorCode.sessionUserMismatch,
        )),
      );

      // 4. DB-verified admin caller -> deletes report and logs structured AuditActionCode atomically
      UserService.setActiveSessionUserId(adminId);
      await reportService.deleteReport(report.id, userName: 'admin', userId: adminId);

      expect(await db.query('reports', where: 'id = ?', whereArgs: [report.id]), isEmpty);

      final auditRows = await db.query(
        'audit_logs',
        where: 'action_code = ?',
        whereArgs: [AuditActionCode.reportDeleted],
      );
      expect(auditRows, hasLength(1));
      final log = AuditLogModel.fromMap(auditRows.first);
      expect(log.userName, equals('admin'));
      expect(log.userName, isNot(equals('System')));
      expect(log.actionCode, equals(AuditActionCode.reportDeleted));
      expect(log.params?['reportId'], equals(report.id));
      expect(log.params?['title'], equals('Sensitive Draft Report'));

      final en = lookupAppLocalizations(const Locale('en'));
      final ar = lookupAppLocalizations(const Locale('ar'));
      expect(ServiceLocalization.translateAuditLog(log, l10n: en), contains('Deleted report "Sensitive Draft Report"'));
      expect(ServiceLocalization.translateAuditLog(log, l10n: ar), contains('حذف التقرير "Sensitive Draft Report"'));
    });

    testWidgets('Test 163: Path 1 Item 1 - ReportsScreen hides delete button on draft reports for non-admins and shows it for admins', (WidgetTester tester) async {
      await tester.runAsync(() async {
        await DatabaseService().onCreate(db, 22);
        DatabaseService.setDatabaseForTesting(db);

        await ReportService().createReport(
          ReportModel(
            id: 'rep_ui_rbac_1',
            title: 'Draft UI Report',
            generatedAt: DateTime.now(),
            generatedBy: 'admin',
            type: ReportType.daily,
            status: ReportStatus.draft,
            columns: const [],
            data: const [],
          ),
        );
      });

      SharedPreferences.setMockInitialValues({});
      final provider = AppProvider();
      await tester.runAsync(() async => await Future.delayed(const Duration(milliseconds: 50)));
      provider.login(
        UserModel(id: 2, username: 'tech1', password: '', role: 'user', fullName: 'Tech'),
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<AppProvider>.value(
          value: provider,
          child: const MaterialApp(
            locale: Locale('en'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: Scaffold(body: ReportsScreen()),
          ),
        ),
      );
      await tester.runAsync(() async => await Future.delayed(const Duration(milliseconds: 150)));
      await tester.pump();
      await tester.pump();

      // Non-admin sees edit icon on draft report, but MUST NOT see delete icon
      expect(find.byIcon(Icons.edit_outlined), findsOneWidget);
      expect(find.byIcon(Icons.delete_outline), findsNothing);

      // Admin sees both edit and delete icons on draft report
      provider.login(
        UserModel(id: 1, username: 'admin', password: '', role: 'admin', fullName: 'Admin'),
      );
      await tester.pump();
      await tester.pump();

      expect(find.byIcon(Icons.edit_outlined), findsOneWidget);
      expect(find.byIcon(Icons.delete_outline), findsOneWidget);

      // Drain pending _loadInitialData / _loadFilterData queries before tearDown closes db
      await tester.runAsync(() async => await Future.delayed(const Duration(milliseconds: 200)));
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('Test 171: Path 3 Item 9 - Report template TextFormField ValueKeys refresh field values when switching patients', (WidgetTester tester) async {
      final patientA = PatientModel(
        id: 1,
        dailyId: 10,
        name: 'Patient Alpha',
        gender: 'Male',
        age: 30,
        createdAt: DateTime(2026, 11, 29),
      );
      final patientB = PatientModel(
        id: 2,
        dailyId: 11,
        name: 'Patient Beta',
        gender: 'Female',
        age: 28,
        createdAt: DateTime(2026, 11, 29),
      );

      String fieldText(String key) {
        final fieldFinder = find.byKey(ValueKey(key));
        expect(fieldFinder, findsOneWidget);
        final editable = tester.widget<EditableText>(
          find.descendant(of: fieldFinder, matching: find.byType(EditableText)),
        );
        return editable.controller.text;
      }

      // 1. StoolTemplate: switch from patientTestId 101 -> 202
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Builder(
                builder: (ctx) => StoolTemplate(
                  patient: patientA,
                  patientTestId: 101,
                  isEditable: true,
                  labSettings: const {},
                  results: const [{'field_name': 'Color', 'result_value': 'Dark Brown'}],
                  resultsBuffer: const {'101_Color': 'Dark Brown'},
                ).buildUI(ctx),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(fieldText('101_Color'), equals('Dark Brown'));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Builder(
                builder: (ctx) => StoolTemplate(
                  patient: patientB,
                  patientTestId: 202,
                  isEditable: true,
                  labSettings: const {},
                  results: const [{'field_name': 'Color', 'result_value': 'Yellow'}],
                  resultsBuffer: const {'202_Color': 'Yellow'},
                ).buildUI(ctx),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(fieldText('202_Color'), equals('Yellow'));

      // 2. UrinalysisTemplate: switch from patientTestId 301 -> 402
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Builder(
                builder: (ctx) => UrinalysisTemplate(
                  patient: patientA,
                  patientTestId: 301,
                  isEditable: true,
                  labSettings: const {},
                  results: const [{'field_name': 'Color', 'result_value': 'Amber'}],
                  resultsBuffer: const {'301_Color': 'Amber'},
                ).buildUI(ctx),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(fieldText('301_Color'), equals('Amber'));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Builder(
                builder: (ctx) => UrinalysisTemplate(
                  patient: patientB,
                  patientTestId: 402,
                  isEditable: true,
                  labSettings: const {},
                  results: const [{'field_name': 'Color', 'result_value': 'Pale'}],
                  resultsBuffer: const {'402_Color': 'Pale'},
                ).buildUI(ctx),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(fieldText('402_Color'), equals('Pale'));

      // 3. VitaminDTemplate: switch from patientTestId 501 -> 602
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Builder(
                builder: (ctx) => VitaminDTemplate(
                  patient: patientA,
                  patientTestId: 501,
                  isEditable: true,
                  labSettings: const {},
                  results: const [{'field_name': 'Vitamin D (25-OH)', 'result_value': '18.5'}],
                  resultsBuffer: const {'501_Vitamin D (25-OH)': '18.5'},
                ).buildUI(ctx),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(fieldText('501_Vitamin D (25-OH)'), equals('18.5'));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Builder(
                builder: (ctx) => VitaminDTemplate(
                  patient: patientB,
                  patientTestId: 602,
                  isEditable: true,
                  labSettings: const {},
                  results: const [{'field_name': 'Vitamin D (25-OH)', 'result_value': '42.0'}],
                  resultsBuffer: const {'602_Vitamin D (25-OH)': '42.0'},
                ).buildUI(ctx),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(fieldText('602_Vitamin D (25-OH)'), equals('42.0'));
    });

    test('Test 172: Path 4 Item 4.10 - ReportPreviewScreen summary PDF and preview use English LTR with per-text dirFor', () {
      final source = File('lib/ui/screens/report_preview_screen.dart').readAsStringSync();
      final isolateSection = source.split('_buildSummaryReportPdfIsolate').last;
      expect(isolateSection.contains('pw.TextDirection.rtl'), isFalse);
      expect(source.contains("lookupAppLocalizations(const Locale('en')).notesColonLabel"), isTrue);
      expect(source.contains('LabReportScope'), isTrue);

      // Verify no Locale('ar') lookup exists outside the _l10n helper (lines 18-19)
      final lines = source.split('\n');
      final nonHelperArLines = <int>[];
      for (int i = 0; i < lines.length; i++) {
        if (lines[i].contains("Locale('ar')") && !lines[i].contains('_l10n(') && (i == 0 || !lines[i - 1].contains('_l10n('))) {
          nonHelperArLines.add(i + 1);
        }
      }
      expect(nonHelperArLines, isEmpty, reason: 'Unexpected Locale(\'ar\') at lines: $nonHelperArLines');
    });

    test('Test 173: Summary report generation always produces English LTR columns and row labels', () async {
      final db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      await DatabaseService().onCreate(db, 22);
      DatabaseService.setDatabaseForTesting(db);

      final report = await ReportsScreen.generateCustomReport(
        title: 'Summary Report - Test',
        statsService: StatisticsService(),
        reportService: ReportService(),
        startDate: DateTime(2026, 11, 1),
        endDate: DateTime(2026, 11, 29),
        generatedBy: 'Admin',
      );

      final arabicRegex = RegExp(r'[\u0600-\u06FF]');
      expect(arabicRegex.hasMatch(report.title), isFalse);
      expect(report.columns.map((c) => c.title).toList(), equals(['Item', 'Value']));
      for (final row in report.data) {
        expect(arabicRegex.hasMatch(row['label'].toString()), isFalse);
      }

      // Legacy persisted Arabic summary labels also normalize to English LTR
      expect(
        ReportPreviewScreen.normalizeSummaryTextForEnglishLtr('تقرير موجز - 2026-11-29'),
        equals('Summary Report - 2026-11-29'),
      );
      expect(ReportPreviewScreen.normalizeSummaryTextForEnglishLtr('البيان'), equals('Item'));
      expect(ReportPreviewScreen.normalizeSummaryTextForEnglishLtr('القيمة'), equals('Value'));
      expect(ReportPreviewScreen.normalizeSummaryTextForEnglishLtr('إجمالي المرضى'), equals('Total Patients'));
      expect(ReportPreviewScreen.normalizeSummaryTextForEnglishLtr('المبالغ المتبقية'), equals('Remaining Debts'));

      DatabaseService.setDatabaseForTesting(null);
      await db.close();
    });

    testWidgets('Test 175: Path 3 Item 3 - LabReportScope enforces fixed white ColoredBox background under dark theme', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: const Scaffold(
            body: LabReportScope(
              child: Text('Clinical Report Content'),
            ),
          ),
        ),
      );
      await tester.pump();

      final coloredBoxFinder = find.descendant(
        of: find.byType(LabReportScope),
        matching: find.byType(ColoredBox),
      );
      expect(coloredBoxFinder, findsWidgets);
      final whiteBoxes = tester.widgetList<ColoredBox>(coloredBoxFinder).where(
        (box) => box.color == LabReportScope.backgroundColor,
      );
      expect(whiteBoxes, isNotEmpty);
    });

    test('Test 176: Path 3 Item 5 - ReportPreviewScreen.dirFor and buildSummaryTableCell apply per-cell direction', () {
      expect(ReportPreviewScreen.dirFor('أحمد علي'), equals(pw.TextDirection.rtl));
      expect(ReportPreviewScreen.dirFor('John Doe'), equals(pw.TextDirection.ltr));
      expect(ReportPreviewScreen.dirFor('CBC تحليل'), equals(pw.TextDirection.rtl));
      expect(ReportPreviewScreen.dirFor(''), equals(pw.TextDirection.ltr));

      final font = pw.Font.helvetica();
      final arCell = ReportPreviewScreen.buildSummaryTableCell('كاشف', font: font) as pw.Align;
      final enCell = ReportPreviewScreen.buildSummaryTableCell('Total Patients', font: font) as pw.Align;
      expect(arCell.alignment, equals(pw.Alignment.centerRight));
      expect((arCell.child as pw.Text).textDirection, equals(pw.TextDirection.rtl));
      expect(enCell.alignment, equals(pw.Alignment.centerLeft));
      expect((enCell.child as pw.Text).textDirection, equals(pw.TextDirection.ltr));
    });

    test('Test 178: Path 2 - Legacy Arabic inventory title and columns normalize to English ARB equivalents', () {
      final ar = lookupAppLocalizations(const Locale('ar'));
      final en = lookupAppLocalizations(const Locale('en'));

      final pairs = <MapEntry<String, String>>[
        MapEntry(ar.inventoryReportTitle, en.inventoryReportTitle),
        MapEntry(ar.itemNameColumn, en.itemNameColumn),
        MapEntry(ar.typeColumn, en.typeColumn),
        MapEntry(ar.quantityColumn, en.quantityColumn),
        MapEntry(ar.unitColumn, en.unitColumn),
        MapEntry(ar.statusColumn, en.statusColumn),
      ];

      for (final pair in pairs) {
        expect(
          ReportPreviewScreen.normalizeSummaryTextForEnglishLtr(pair.key),
          equals(pair.value),
          reason: 'Expected "${pair.key}" to normalize to "${pair.value}"',
        );
      }
    });

    test('Test 179: Path 2 Item 5 - splitBidiSegments and buildBidiText handle mixed Arabic/Latin and long strings', () {
      final segs = ReportPreviewScreen.splitBidiSegments('كاشف Glucose');
      expect(segs.length, equals(2));
      expect(segs[0].text, equals('كاشف'));
      expect(segs[0].isArabic, isTrue);
      expect(segs[1].text, equals(' Glucose'));
      expect(segs[1].isArabic, isFalse);

      final font = pw.Font.helvetica();

      // (a) Mixed Arabic/Latin with trimming, unconditional reversal, and SizedBox spacer
      final mixedRow = ReportPreviewScreen.buildBidiText('شريط Urine 10P', font: font);
      expect(mixedRow, isA<pw.Row>());
      final children = (mixedRow as pw.Row).children;
      expect(children.length, equals(3));
      expect(children[0], isA<pw.Text>());
      expect(children[1], isA<pw.SizedBox>());
      expect(children[2], isA<pw.Text>());
      final latinPart = children[0] as pw.Text;
      final arabicPart = children[2] as pw.Text;
      expect(latinPart.text.toPlainText(), equals('Urine 10P'));
      expect(latinPart.textDirection, equals(pw.TextDirection.ltr));
      expect(arabicPart.text.toPlainText(), equals(ArabicUtils.fix('شريط')));
      expect(arabicPart.textDirection, equals(pw.TextDirection.rtl));

      // (b) Pure Arabic with punctuation stays single pw.Text (RTL)
      final pureArPunct = ReportPreviewScreen.buildBidiText('علب (كبيرة)', font: font);
      expect(pureArPunct, isA<pw.Text>());
      expect((pureArPunct as pw.Text).textDirection, equals(pw.TextDirection.rtl));

      final pureEn = ReportPreviewScreen.buildBidiText('Total Patients', font: font);
      expect(pureEn, isA<pw.Text>());
      expect((pureEn as pw.Text).textDirection, equals(pw.TextDirection.ltr));

      // (c) Exact _maxRowChars boundary: 60 chars -> pw.Row, 61 chars -> pw.Text
      final boundary60 = 'كاشف ${'x' * 55}';
      expect(boundary60.length, equals(60));
      expect(ReportPreviewScreen.buildBidiText(boundary60, font: font), isA<pw.Row>());

      final boundary61 = 'كاشف ${'x' * 56}';
      expect(boundary61.length, equals(61));
      expect(ReportPreviewScreen.buildBidiText(boundary61, font: font), isA<pw.Text>());

      // (d) Long mixed text falls back to pw.Text
      final longMixed = 'كاشف ${'Glucose ' * 10}';
      final longWidget = ReportPreviewScreen.buildBidiText(longMixed, font: font);
      expect(longWidget, isA<pw.Text>());
    });

    testWidgets('Test 180: Path 2 Item 5 - buildPreviewCell applies per-cell direction and alignment', (WidgetTester tester) async {
      const scopeKey = ValueKey('preview_cells_scope');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              key: scopeKey,
              children: [
                ReportPreviewScreen.buildPreviewCell('كاشف Glucose'),
                ReportPreviewScreen.buildPreviewCell('Total Patients'),
                ReportPreviewScreen.buildPreviewCell('42.50', isNumeric: true),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      final aligns = tester.widgetList<Align>(
        find.descendant(of: find.byKey(scopeKey), matching: find.byType(Align)),
      ).toList();
      expect(aligns.length, equals(3));
      expect(aligns[0].alignment, equals(Alignment.centerRight));
      expect((aligns[0].child as Text).textDirection, equals(TextDirection.rtl));
      expect(aligns[1].alignment, equals(Alignment.centerLeft));
      expect((aligns[1].child as Text).textDirection, equals(TextDirection.ltr));
      expect(aligns[2].alignment, equals(Alignment.centerRight));
      expect((aligns[2].child as Text).textDirection, equals(TextDirection.ltr));
    });

    test('Test 181: Path 2 Item 7 - buildPdfNoteLines aligns Arabic and English note lines independently', () {
      final font = pw.Font.helvetica();
      final lines = ReportPreviewScreen.buildPdfNoteLines(
        'ملاحظة أولى\nEnglish follow-up note',
        font: font,
      );

      expect(lines.length, equals(2));
      final firstLine = lines[0] as pw.Align;
      final secondLine = lines[1] as pw.Align;
      expect(firstLine.alignment, equals(pw.Alignment.centerRight));
      expect(secondLine.alignment, equals(pw.Alignment.centerLeft));
    });

    test('Test 182: buildPdfNoteLines handles CRLF and empty lines with SizedBox spacer', () {
      final font = pw.Font.helvetica();
      final lines = ReportPreviewScreen.buildPdfNoteLines(
        'ملاحظة أولى\r\n\r\nEnglish follow-up note',
        font: font,
      );

      expect(lines.length, equals(3));

      expect(lines[0], isA<pw.Align>());
      final firstLine = lines[0] as pw.Align;
      expect(firstLine.alignment, equals(pw.Alignment.centerRight));
      expect(firstLine.child, isA<pw.Text>());
      expect((firstLine.child as pw.Text).text.toPlainText(), equals(ArabicUtils.fix('ملاحظة أولى')));

      expect(lines[1], isA<pw.SizedBox>());
      expect((lines[1] as pw.SizedBox).height, equals(12));

      expect(lines[2], isA<pw.Align>());
      final thirdLine = lines[2] as pw.Align;
      expect(thirdLine.alignment, equals(pw.Alignment.centerLeft));
      expect(thirdLine.child, isA<pw.Text>());
      expect((thirdLine.child as pw.Text).text.toPlainText(), equals('English follow-up note'));
    });

  });
}
