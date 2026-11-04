import '../models/report_model.dart';
import '../utils/clinical_utils.dart';
import 'audit_service.dart';
import 'database_service.dart';

class ReportService {
  final DatabaseService _dbService = DatabaseService();

  // Singleton pattern
  static final ReportService _instance = ReportService._internal();
  factory ReportService() => _instance;
  ReportService._internal();

  Future<List<ReportModel>> getReports({
    ReportType? type,
    ReportStatus? status,
    String? searchQuery,
    DateTime? startDate,
    DateTime? endDate,
    int? doctorId,
    int? testId,
  }) async {
    final db = await _dbService.database;

    List<String> whereClauses = [];
    List<dynamic> whereArgs = [];

    if (type != null) {
      whereClauses.add('type = ?');
      whereArgs.add(type.name);
    }
    if (status != null) {
      whereClauses.add('status = ?');
      whereArgs.add(status.name);
    }
    if (startDate != null) {
      whereClauses.add('generated_at >= ?');
      whereArgs.add(startDate.toIso8601String());
    }
    if (endDate != null) {
      final adjustedEndDate = DateTime(
        endDate.year,
        endDate.month,
        endDate.day,
        23,
        59,
        59,
        999,
      );
      whereClauses.add('generated_at <= ?');
      whereArgs.add(adjustedEndDate.toIso8601String());
    }
    if (doctorId != null) {
      _addBoundedIdFilter(whereClauses, whereArgs, ['doctor_id', 'doctorId'], doctorId);
    }
    if (testId != null) {
      _addBoundedIdFilter(whereClauses, whereArgs, ['test_id', 'testId'], testId);
    }
    if (searchQuery != null && searchQuery.isNotEmpty) {
      whereClauses.add("(title LIKE ? ESCAPE '\\' OR id LIKE ? ESCAPE '\\' OR generated_by LIKE ? ESCAPE '\\')");
      final escaped = ClinicalUtils.escapeLikePattern(searchQuery);
      String q = '%$escaped%';
      whereArgs.addAll([q, q, q]);
    }

    String? where = whereClauses.isEmpty ? null : whereClauses.join(' AND ');

    final List<Map<String, dynamic>> maps = await db.query(
      'reports',
      where: where,
      whereArgs: whereArgs,
      orderBy: 'generated_at DESC',
    );

    return List.generate(maps.length, (i) => ReportModel.fromMap(maps[i]));
  }

  void _addBoundedIdFilter(
    List<String> whereClauses,
    List<dynamic> whereArgs,
    List<String> keys,
    int id,
  ) {
    final subClauses = <String>[];
    final delimiters = [',', '}', ']', ' '];

    for (final key in keys) {
      // 1. Direct json_extract for valid JSON objects in metadata
      subClauses.add("(json_valid(metadata) = 1 AND json_extract(metadata, '\$.$key') = ?)");
      whereArgs.add(id);

      // 2. Bounded LIKE queries matching "key":<id><delim> or "key": <id><delim> across metadata & data
      for (final col in ['metadata', 'data']) {
        for (final delim in delimiters) {
          subClauses.add("$col LIKE ? ESCAPE '\\'");
          whereArgs.add('%"$key":$id$delim%');

          subClauses.add("$col LIKE ? ESCAPE '\\'");
          whereArgs.add('%"$key": $id$delim%');
        }
      }
    }

    whereClauses.add('(${subClauses.join(' OR ')})');
  }

  Future<ReportModel> createReport(ReportModel report) async {
    final db = await _dbService.database;
    await db.insert('reports', report.toMap());
    return report;
  }

  Future<void> updateReportStatus(String id, ReportStatus status, {String? userName}) async {
    final db = await _dbService.database;
    final existingRows = await db.query('reports', where: 'id = ?', whereArgs: [id]);
    final oldStatusStr = existingRows.isNotEmpty ? (existingRows.first['status'] as String?) : null;
    final reportTitle = existingRows.isNotEmpty ? (existingRows.first['title'] as String?) : id;

    await db.update(
      'reports',
      {'status': status.name},
      where: 'id = ?',
      whereArgs: [id],
    );

    if (oldStatusStr != null && oldStatusStr != status.name) {
      if (oldStatusStr == ReportStatus.approved.name && status == ReportStatus.draft) {
        await AuditService().logAction(
          action: 'تنبيه أمني رقابي: تم إلغاء اعتماد التقرير "$reportTitle" (ID: $id) وإعادته إلى مسودة',
          dataType: 'Reports',
          userName: userName ?? 'System',
        );
      } else {
        await AuditService().logAction(
          action: 'تغيير حالة التقرير "$reportTitle" من $oldStatusStr إلى ${status.name}',
          dataType: 'Reports',
          userName: userName ?? 'System',
        );
      }
    }
  }

  Future<void> updateReport(ReportModel report) async {
    final db = await _dbService.database;
    await db.update(
      'reports',
      report.toMap(),
      where: 'id = ?',
      whereArgs: [report.id],
    );
  }

  Future<void> updateReportNotes(String id, String notes) async {
    final db = await _dbService.database;
    await db.update(
      'reports',
      {'notes': notes},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteReport(String id, {String? userName}) async {
    final db = await _dbService.database;
    final existing = await db.query('reports', columns: ['title'], where: 'id = ?', whereArgs: [id]);
    final reportTitle = existing.isNotEmpty ? (existing.first['title'] as String? ?? id) : id;

    await db.delete('reports', where: 'id = ?', whereArgs: [id]);

    await AuditService().logAction(
      action: 'حذف التقرير "$reportTitle" (معرف: $id)',
      dataType: 'Reports',
      userName: userName ?? 'System',
    );
  }

  Future<Map<String, int>> getReportStats() async {
    final db = await _dbService.database;
    final today = DateTime.now().toIso8601String().split('T')[0];

    final todayRes = await db.rawQuery(
      'SELECT COUNT(*) as count FROM reports WHERE generated_at LIKE ?',
      ['$today%'],
    );
    final approvedRes = await db.rawQuery(
      "SELECT COUNT(*) as count FROM reports WHERE status = 'approved'",
    );
    final draftRes = await db.rawQuery(
      "SELECT COUNT(*) as count FROM reports WHERE status = 'draft'",
    );

    return {
      'today': todayRes.first['count'] as int? ?? 0,
      'approved': approvedRes.first['count'] as int? ?? 0,
      'draft': draftRes.first['count'] as int? ?? 0,
    };
  }
}
