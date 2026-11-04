import 'app_log.dart';

import '../models/audit_log_model.dart';
import 'database_service.dart';

class AuditService {
  final DatabaseService _dbService = DatabaseService();

  Future<void> logAction({
    required String action,
    String? userName,
    String? dataType,
  }) async {
    try {
      final db = await _dbService.database;
      await db.insert('audit_logs', {
        'user_name': userName ?? 'System',
        'action': action,
        'data_type': dataType,
        'timestamp': DateTime.now().toIso8601String(),
      });

      // Prune audit_logs: retain latest 1000 logs to prevent unbounded database growth
      await db.execute('''
        DELETE FROM audit_logs 
        WHERE id NOT IN (
          SELECT id FROM audit_logs ORDER BY id DESC LIMIT 1000
        )
      ''');
    } catch (e) {
      AppLog.warning('[AuditService.logAction Warning] Failed to persist audit log: $e');
    }
  }

  Future<List<AuditLogModel>> getAllLogs({int limit = 1000, int offset = 0}) async {
    try {
      final db = await _dbService.database;
      final List<Map<String, dynamic>> maps = await db.query(
        'audit_logs',
        orderBy: 'timestamp DESC',
        limit: limit,
        offset: offset,
      );
      return List.generate(maps.length, (i) => AuditLogModel.fromMap(maps[i]));
    } catch (e) {
      AppLog.error('[AuditService.getAllLogs Error] Failed to retrieve logs: $e');
      rethrow;
    }
  }

  /// Retrieve the total count of stored audit logs for bounded pagination
  Future<int> getLogsCount() async {
    try {
      final db = await _dbService.database;
      final result = await db.rawQuery('SELECT COUNT(*) as count FROM audit_logs');
      return (result.first['count'] as int?) ?? 0;
    } catch (e) {
      AppLog.error('[AuditService.getLogsCount Error]: $e');
      return 0;
    }
  }

  /// Exports audit logs formatted as standard CSV
  Future<String> exportLogsAsCsv({int limit = 1000}) async {
    final logs = await getAllLogs(limit: limit);
    final buffer = StringBuffer();
    buffer.writeln('ID,Timestamp,User,Action,DataType');
    for (final log in logs) {
      final safeUser = '"${(log.userName ?? '').replaceAll('"', '""')}"';
      final safeAction = '"${log.action.replaceAll('"', '""')}"';
      final safeType = '"${(log.dataType ?? '').replaceAll('"', '""')}"';
      buffer.writeln('${log.id},"${log.timestamp}",$safeUser,$safeAction,$safeType');
    }
    return buffer.toString();
  }
}
