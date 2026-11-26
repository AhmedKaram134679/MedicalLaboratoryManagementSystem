import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:lab_managment_system/models/report_model.dart';
import 'package:lab_managment_system/services/database_service.dart';
import 'package:lab_managment_system/services/report_service.dart';
import 'package:lab_managment_system/services/statistics_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Initializes sqflite FFI factory once for desktop unit/integration tests.
void initTestSqlite() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
}

/// Opens an isolated in-memory v22 database using production [DatabaseService.onCreate].
Future<Database> openFreshTestDb() async {
  return await databaseFactoryFfi.openDatabase(
    inMemoryDatabasePath,
    options: OpenDatabaseOptions(
      version: 22,
      singleInstance: false,
      onCreate: (db, version) async => await DatabaseService().onCreate(db, version),
    ),
  );
}

class FilterTrackingStatisticsService extends StatisticsService {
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

class MockFilterReportService implements ReportService {
  ReportModel? lastSavedReport;

  @override
  Future<ReportModel> createReport(ReportModel report) async {
    lastSavedReport = report;
    return report;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FailingAlertsStatisticsService extends StatisticsService {
  bool shouldFail = true;

  @override
  Future<List<Map<String, dynamic>>> getAlerts({
    int pendingTestsLimit = 50,
    int pendingTestsOffset = 0,
  }) async {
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

class FailingWriteSecureStorage extends FlutterSecureStorage {
  const FailingWriteSecureStorage();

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

class MemorySecureStorage extends FlutterSecureStorage {
  String? _stored;
  int writeCount = 0;

  MemorySecureStorage({String? initialValue}) : _stored = initialValue;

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
    return _stored;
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
    writeCount++;
    _stored = value;
  }
}

class FailingReadSecureStorage extends FlutterSecureStorage {
  const FailingReadSecureStorage();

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

