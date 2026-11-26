import 'dart:convert';
import 'dart:math';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../utils/service_localization.dart';
import 'audit_service.dart';
import 'database_service.dart';
import 'user_service.dart';

/// Manages password recovery rate limiting, unlock requests, unapproval requests, and admin request status updates.
class RecoveryRequestService {
  final DatabaseService _dbService = DatabaseService();

  // Password recovery rate limiting & throttling configuration
  static int maxRecoveryRequestsPerHour = 3;
  static int maxDeviceRecoveryRequestsPerHour = 5;
  static int deviceCooldownSeconds = 60;

  static final Map<String, List<DateTime>> _userRecoveryAttempts = {};
  static final Map<String, List<DateTime>> _deviceRecoveryAttempts = {};

  /// Resets password recovery rate limiting and throttling registries (for testing)
  static void clearRecoveryRateLimits() {
    _userRecoveryAttempts.clear();
    _deviceRecoveryAttempts.clear();
  }

  /// Creates an administrative account unlock request from a locked user
  Future<bool> createAccountUnlockRequest(String username) async {
    final db = await _dbService.database;
    final cleanUsername = username.trim();
    final userCheck = await db.query(
      'users',
      where: 'LOWER(username) = ?',
      whereArgs: [cleanUsername.toLowerCase()],
    );
    if (userCheck.isEmpty) {
      return false;
    }
    await db.insert('admin_requests', {
      'username': userCheck.first['username'] ?? cleanUsername,
      'request_type': 'Account Unlock',
      'created_at': DateTime.now().toIso8601String(),
      'status': 'Pending',
    });
    await AuditService().logAction(
      action: AuditActionCode.unlockRequested,
      actionCode: AuditActionCode.unlockRequested,
      params: {'username': cleanUsername},
      dataType: 'Authentication',
      userName: cleanUsername,
    );
    return true;
  }

  /// Creates a password recovery request imposing rate limiting, per-device/username throttling, and request caps.
  /// Throws [PasswordRecoveryRateLimitException] if rate limits or request caps are exceeded.
  Future<bool> createPasswordRecoveryRequest(String username, {String? deviceId}) async {
    final cleanUsername = username.trim();
    final normUser = cleanUsername.toLowerCase();
    final effectiveDevice = (deviceId != null && deviceId.isNotEmpty) ? deviceId.trim().toLowerCase() : 'local_device';
    final now = DateTime.now();

    // 1. Per-device rapid-request cooldown check (minimum deviceCooldownSeconds between attempts)
    final deviceAttempts = _deviceRecoveryAttempts[effectiveDevice] ?? [];
    deviceAttempts.removeWhere((t) => now.difference(t).inHours >= 1);
    if (deviceCooldownSeconds > 0 && deviceAttempts.isNotEmpty) {
      final lastDeviceAttempt = deviceAttempts.last;
      final diffSeconds = now.difference(lastDeviceAttempt).inSeconds;
      if (diffSeconds < deviceCooldownSeconds) {
        final waitSec = deviceCooldownSeconds - diffSeconds;
        throw PasswordRecoveryRateLimitException(
          'Please wait $waitSec second(s) before submitting another request from this device.',
          code: ServiceErrorCode.recoveryDeviceThrottle,
          params: {'waitSeconds': waitSec},
          remainingMinutes: (waitSec / 60).ceil(),
        );
      }
    }

    // 2. Per-device hourly request cap check
    if (deviceAttempts.length >= maxDeviceRecoveryRequestsPerHour) {
      final oldestAttempt = deviceAttempts.first;
      final remainingMins = 60 - now.difference(oldestAttempt).inMinutes;
      throw PasswordRecoveryRateLimitException(
        'Device password recovery hourly limit ($maxDeviceRecoveryRequestsPerHour/hr) exceeded. Retry in $remainingMins minute(s).',
        code: ServiceErrorCode.recoveryDeviceHourlyCap,
        params: {'limit': maxDeviceRecoveryRequestsPerHour},
        remainingMinutes: remainingMins > 0 ? remainingMins : 1,
      );
    }

    final db = await _dbService.database;
    final userCheck = await db.query(
      'users',
      where: 'LOWER(username) = ?',
      whereArgs: [normUser],
    );

    // If user does not exist, record device attempt to prevent user enumeration flooding, then return false
    if (userCheck.isEmpty) {
      deviceAttempts.add(now);
      _deviceRecoveryAttempts[effectiveDevice] = deviceAttempts;
      return false;
    }

    // 3. Per-username pending request cap: block duplicate pending recovery requests
    final pending = await db.query(
      'admin_requests',
      where: 'LOWER(username) = ? AND request_type = ? AND status = ?',
      whereArgs: [normUser, 'Password Recovery', 'Pending'],
    );
    if (pending.isNotEmpty) {
      throw const PasswordRecoveryRateLimitException(
        'A pending password recovery request already exists for this account.',
        code: ServiceErrorCode.recoveryPendingExists,
        hasPendingRequest: true,
      );
    }

    // 4. Per-username hourly request cap: maximum requests per rolling 1 hour
    final oneHourAgo = now.subtract(const Duration(hours: 1)).toIso8601String();
    final recentDbRequests = await db.query(
      'admin_requests',
      where: 'LOWER(username) = ? AND request_type = ? AND created_at >= ?',
      whereArgs: [normUser, 'Password Recovery', oneHourAgo],
      orderBy: 'created_at ASC',
    );

    final userAttempts = _userRecoveryAttempts[normUser] ?? [];
    userAttempts.removeWhere((t) => now.difference(t).inHours >= 1);

    final totalUserAttempts = max(recentDbRequests.length, userAttempts.length);
    if (totalUserAttempts >= maxRecoveryRequestsPerHour) {
      DateTime oldestTime = now;
      if (recentDbRequests.isNotEmpty) {
        oldestTime = DateTime.tryParse(recentDbRequests.first['created_at'] as String? ?? '') ?? now;
      } else if (userAttempts.isNotEmpty) {
        oldestTime = userAttempts.first;
      }
      final remainingMins = 60 - now.difference(oldestTime).inMinutes;
      throw PasswordRecoveryRateLimitException(
        'Account password recovery hourly limit ($maxRecoveryRequestsPerHour/hr) exceeded. Retry in $remainingMins minute(s).',
        code: ServiceErrorCode.recoveryAccountHourlyCap,
        params: {'limit': maxRecoveryRequestsPerHour},
        remainingMinutes: remainingMins > 0 ? remainingMins : 1,
      );
    }

    // Record success in throttle registries
    deviceAttempts.add(now);
    _deviceRecoveryAttempts[effectiveDevice] = deviceAttempts;
    userAttempts.add(now);
    _userRecoveryAttempts[normUser] = userAttempts;

    await db.insert('admin_requests', {
      'username': userCheck.first['username'] ?? cleanUsername,
      'request_type': 'Password Recovery',
      'created_at': now.toIso8601String(),
      'status': 'Pending',
    });
    await AuditService().logAction(
      action: AuditActionCode.passwordRecoveryRequested,
      actionCode: AuditActionCode.passwordRecoveryRequested,
      params: {'username': cleanUsername},
      dataType: 'Authentication',
      userName: cleanUsername,
    );
    return true;
  }

  Future<void> createUnapproveRequest(
    String username,
    int patientTestId,
    String testName, {
    int? userId,
    DatabaseExecutor? txn,
  }) async {
    final cleanUsername = username.trim();
    final cleanTestName = testName.trim();
    final executor = txn ?? await _dbService.database;

    final caller = await UserService().verifyCaller(
      userId: userId,
      username: cleanUsername,
      requireExists: false,
      txn: txn,
    );
    final verifiedUsername = caller?['username'] as String? ?? (cleanUsername.isNotEmpty ? cleanUsername : 'User');

    await executor.insert('admin_requests', {
      'username': verifiedUsername,
      'request_type': 'Unapprove Test',
      'details': jsonEncode({
        'patient_test_id': patientTestId,
        'test_name': cleanTestName,
      }),
      'created_at': DateTime.now().toIso8601String(),
      'status': 'Pending',
    });

    await AuditService().logAction(
      action: AuditActionCode.unapproveResultRequested,
      actionCode: AuditActionCode.unapproveResultRequested,
      params: {'testName': cleanTestName, 'patientTestId': patientTestId},
      dataType: 'AdminRequests',
      userName: verifiedUsername,
      txn: txn,
    );
  }

  Future<List<Map<String, dynamic>>> getPendingRequests() async {
    final db = await _dbService.database;
    return await db.query(
      'admin_requests',
      where: 'status = ?',
      whereArgs: ['Pending'],
      orderBy: 'created_at DESC',
    );
  }

  Future<void> updateRequestStatus(
    int requestId,
    String status, {
    String? userName,
    int? userId,
    String? rejectionReason,
  }) async {
    final caller = await UserService().verifyCaller(
      userId: userId,
      username: userName,
      requireExists: userId != null,
    );
    final verifiedUserName = caller?['username'] as String? ?? userName ?? 'Admin';

    final db = await _dbService.database;
    final requestRows = await db.query('admin_requests', where: 'id = ?', whereArgs: [requestId]);
    final requestInfo = requestRows.isNotEmpty ? requestRows.first : null;
    final reqType = requestInfo?['request_type'] ?? 'Request';
    final targetUser = requestInfo?['username'] ?? '';

    final updateData = <String, dynamic>{'status': status};
    if (rejectionReason != null && rejectionReason.trim().isNotEmpty) {
      final cleanReason = rejectionReason.trim();
      final existingDetails = requestInfo?['details'] as String?;
      updateData['details'] = (existingDetails != null && existingDetails.isNotEmpty)
          ? '$existingDetails | rejection_reason: $cleanReason'
          : 'rejection_reason: $cleanReason';
    }

    await db.update(
      'admin_requests',
      updateData,
      where: 'id = ?',
      whereArgs: [requestId],
    );

    await AuditService().logAction(
      action: AuditActionCode.adminRequestUpdated,
      actionCode: AuditActionCode.adminRequestUpdated,
      params: {
        'requestId': requestId,
        'requestType': reqType.toString(),
        'targetUser': targetUser.toString(),
        'status': status,
        if (rejectionReason != null && rejectionReason.trim().isNotEmpty)
          'rejectionReason': rejectionReason.trim(),
      },
      dataType: 'AdminRequests',
      userName: verifiedUserName,
    );
  }

}

/// Thrown when password recovery requests exceed rate limits, caps, or device throttle thresholds
class PasswordRecoveryRateLimitException implements Exception {
  final String code;
  final Map<String, dynamic> params;
  final String message;
  final int remainingMinutes;
  final bool hasPendingRequest;

  const PasswordRecoveryRateLimitException(
    this.message, {
    this.code = ServiceErrorCode.recoveryAccountHourlyCap,
    this.params = const {},
    this.remainingMinutes = 0,
    this.hasPendingRequest = false,
  });

  @override
  String toString() => message;
}

