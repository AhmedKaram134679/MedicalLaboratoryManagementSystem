import '../models/report_model.dart';
import '../utils/arabic_utils.dart';
import '../utils/clinical_utils.dart';
import 'audit_service.dart';
import 'database_service.dart';
import 'user_service.dart';

class ReportService {
  final DatabaseService _dbService = DatabaseService();

  // Singleton pattern
  static final ReportService _instance = ReportService._internal();
  factory ReportService() => _instance;
  ReportService._internal();

  /// Maximum query limit ceiling to prevent memory exhaustion
  static const int maxReportLimit = 1000;

  /// Default query limit for bounded pagination
  static const int defaultReportLimit = 100;

  Future<List<ReportModel>> getReports({
    ReportType? type,
    ReportStatus? status,
    String? searchQuery,
    DateTime? startDate,
    DateTime? endDate,
    int? doctorId,
    int? testId,
    int limit = defaultReportLimit,
    int offset = 0,
  }) async {
    final db = await _dbService.database;

    // Enforce strict bounding on limit and offset
    final boundedLimit = (limit <= 0)
        ? defaultReportLimit
        : (limit > maxReportLimit ? maxReportLimit : limit);
    final boundedOffset = (offset < 0) ? 0 : offset;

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
      limit: boundedLimit,
      offset: boundedOffset,
    );

    return List.generate(maps.length, (i) => ReportModel.fromMap(maps[i]));
  }

  /// Retrieves the total count of reports matching the given filters for pagination
  Future<int> getReportsCount({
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

    String whereSql = whereClauses.isEmpty ? '' : 'WHERE ${whereClauses.join(' AND ')}';
    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM reports $whereSql',
      whereArgs,
    );

    return (result.first['count'] as int?) ?? 0;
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
    final cleanReport = report.copyWith(
      title: ArabicUtils.sanitizeReportTitleForStorage(report.title),
    );
    await db.insert('reports', cleanReport.toMap());
    return cleanReport;
  }

  Future<void> updateReportStatus(
    String id,
    ReportStatus status, {
    String? userName,
    int? userId,
  }) async {
    final db = await _dbService.database;

    await db.transaction((txn) async {
      final existingRows = await txn.query('reports', where: 'id = ?', whereArgs: [id]);
      final oldStatusStr = existingRows.isNotEmpty ? (existingRows.first['status'] as String?) : null;
      final reportTitle = existingRows.isNotEmpty ? (existingRows.first['title'] as String?) : id;

      String? verifiedAuditUser = userName;

      // Enforce DB-backed admin check when reverting an approved report back to draft
      if (oldStatusStr == ReportStatus.approved.name && status == ReportStatus.draft) {
        final sessionUserId = UserService.activeSessionUserId;
        if (sessionUserId != null && userId != null && userId != sessionUserId) {
          throw SecurityException(
            'تعارض أمني: معرف المستخدم المتصل ($userId) لا يتطابق مع الجلسة النشطة ($sessionUserId).',
          );
        }

        final effectiveUserId = sessionUserId ?? userId;
        if (effectiveUserId == null) {
          throw const SecurityException('فقط المشرف (Admin) يمكنه إلغاء اعتماد التقرير وإعادته إلى مسودة.');
        }

        final callerRows = await txn.query('users', where: 'id = ?', whereArgs: [effectiveUserId]);
        if (callerRows.isEmpty ||
            (callerRows.first['role'] as String?)?.trim().toLowerCase() != 'admin') {
          throw const SecurityException('فقط المشرف (Admin) يمكنه إلغاء اعتماد التقرير وإعادته إلى مسودة.');
        }

        verifiedAuditUser = (callerRows.first['username'] as String?) ?? verifiedAuditUser;
      }

      await txn.update(
        'reports',
        {'status': status.name},
        where: 'id = ?',
        whereArgs: [id],
      );

      if (oldStatusStr != null && oldStatusStr != status.name) {
        final String auditAction = (oldStatusStr == ReportStatus.approved.name && status == ReportStatus.draft)
            ? 'تنبيه أمني رقابي: تم إلغاء اعتماد التقرير "$reportTitle" (ID: $id) وإعادته إلى مسودة'
            : 'تغيير حالة التقرير "$reportTitle" من $oldStatusStr إلى ${status.name}';

        // Atomic audit logging inside the same database transaction
        await AuditService().logAction(
          action: auditAction,
          dataType: 'Reports',
          userName: verifiedAuditUser ?? 'System',
          txn: txn,
        );
      }
    });
  }

  Future<void> updateReport(ReportModel report) async {
    final db = await _dbService.database;
    final cleanReport = report.copyWith(
      title: ArabicUtils.sanitizeReportTitleForStorage(report.title),
    );
    await db.update(
      'reports',
      cleanReport.toMap(),
      where: 'id = ?',
      whereArgs: [cleanReport.id],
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

  Future<void> updateReportStatusAndNotes({
    required String id,
    required ReportStatus status,
    required String notes,
    String? userName,
    int? userId,
  }) async {
    final db = await _dbService.database;

    await db.transaction((txn) async {
      final existingRows = await txn.query('reports', where: 'id = ?', whereArgs: [id]);
      final oldStatusStr = existingRows.isNotEmpty ? (existingRows.first['status'] as String?) : null;
      final reportTitle = existingRows.isNotEmpty ? (existingRows.first['title'] as String?) : id;

      String? verifiedAuditUser = userName;

      // Restrict reverting an approved report back to draft strictly to DB-verified admins
      if (oldStatusStr == ReportStatus.approved.name && status == ReportStatus.draft) {
        final sessionUserId = UserService.activeSessionUserId;
        if (sessionUserId != null && userId != null && userId != sessionUserId) {
          throw SecurityException(
            'تعارض أمني: معرف المستخدم المتصل ($userId) لا يتطابق مع الجلسة النشطة ($sessionUserId).',
          );
        }

        final effectiveUserId = sessionUserId ?? userId;
        if (effectiveUserId == null) {
          throw const SecurityException('فقط المشرف (Admin) يمكنه إلغاء اعتماد التقرير وإعادته إلى مسودة.');
        }

        final callerRows = await txn.query('users', where: 'id = ?', whereArgs: [effectiveUserId]);
        if (callerRows.isEmpty) {
          throw SecurityException('معرف المستخدم المتصل ($effectiveUserId) غير مسجل في قاعدة البيانات.');
        }

        final callerRole = (callerRows.first['role'] as String?)?.trim().toLowerCase();
        if (callerRole != 'admin') {
          throw const SecurityException('فقط المشرف (Admin) يمكنه إلغاء اعتماد التقرير وإعادته إلى مسودة.');
        }

        verifiedAuditUser = (callerRows.first['username'] as String?) ?? verifiedAuditUser;
      }

      await txn.update(
        'reports',
        {
          'status': status.name,
          'notes': notes,
        },
        where: 'id = ?',
        whereArgs: [id],
      );

      if (oldStatusStr != null && oldStatusStr != status.name) {
        final String auditAction;
        if (oldStatusStr == ReportStatus.approved.name && status == ReportStatus.draft) {
          auditAction = 'تنبيه أمني رقابي: تم إلغاء اعتماد التقرير "$reportTitle" (ID: $id) وإعادته إلى مسودة';
        } else {
          auditAction = 'تغيير حالة التقرير "$reportTitle" من $oldStatusStr إلى ${status.name}';
        }

        // Record audit log atomically inside the same database transaction
        await AuditService().logAction(
          action: auditAction,
          dataType: 'Reports',
          userName: verifiedAuditUser ?? 'System',
          txn: txn,
        );
      }
    });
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

    final res = await db.rawQuery(
      '''
      SELECT
        COUNT(CASE WHEN generated_at LIKE ? THEN 1 END) as today_count,
        COUNT(CASE WHEN status = 'approved' THEN 1 END) as approved_count,
        COUNT(CASE WHEN status = 'draft' THEN 1 END) as draft_count
      FROM reports
      ''',
      ['$today%'],
    );

    if (res.isNotEmpty) {
      final row = res.first;
      return {
        'today': (row['today_count'] as int?) ?? 0,
        'approved': (row['approved_count'] as int?) ?? 0,
        'draft': (row['draft_count'] as int?) ?? 0,
      };
    }

    return {
      'today': 0,
      'approved': 0,
      'draft': 0,
    };
  }
}
