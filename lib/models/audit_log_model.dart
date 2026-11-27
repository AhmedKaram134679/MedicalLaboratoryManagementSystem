import 'dart:convert';
import '../services/app_log.dart';

class AuditLogModel {
  final int? id;
  final String? userName;
  final String action;
  final String? actionCode;
  final Map<String, dynamic>? params;
  final String? dataType;
  final String? details;
  final DateTime timestamp;

  AuditLogModel({
    this.id,
    this.userName,
    required this.action,
    this.actionCode,
    this.params,
    this.dataType,
    this.details,
    required this.timestamp,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_name': userName,
      'action': action,
      if (actionCode != null) 'action_code': actionCode,
      if (params != null) 'params': jsonEncode(params),
      'data_type': dataType,
      if (details != null) 'details': details,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory AuditLogModel.fromMap(Map<String, dynamic> map) {
    Map<String, dynamic>? decodedParams;
    final rawParams = map['params'];
    if (rawParams is Map<String, dynamic>) {
      decodedParams = rawParams;
    } else if (rawParams is String && rawParams.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawParams);
        if (decoded is Map<String, dynamic>) {
          decodedParams = decoded;
        }
      } catch (e) {
        AppLog.debug('[AuditLogModel.fromMap] Failed to decode JSON params for audit log #${map['id']}: $e');
        decodedParams = null;
      }
    }
    return AuditLogModel(
      id: map['id'],
      userName: map['user_name'],
      action: map['action'],
      actionCode: map['action_code']?.toString(),
      params: decodedParams,
      dataType: map['data_type'],
      details: map['details']?.toString(),
      timestamp: DateTime.parse(map['timestamp']),
    );
  }
}
