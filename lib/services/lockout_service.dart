import 'dart:math';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../utils/service_localization.dart';
import 'app_log.dart';
import 'audit_service.dart';
import 'database_service.dart';
import 'user_service.dart';

/// Manages failed-login lockout escalation, persistent lockout records, and account suspension state.
class LockoutService {
  static const int maxFailedAttempts = 5;
  static const int initialLockoutMinutes = 15;
  static const int maxLockoutMinutes = 1440; // Upper bound ceiling: 24 hours (1,440 minutes)
  static const int maxLockoutMultiplier = maxLockoutMinutes ~/ initialLockoutMinutes; // 96x multiplier cap

  static final Map<String, _LockoutRecord> _lockoutRegistry = {};
  static final Set<String> _suspendedAccounts = {};

  static void clearLockoutMemoryCacheForTesting() {
    _lockoutRegistry.clear();
  }

  /// Check whether an account is currently locked out (evaluates in-memory cache and persistent app_settings database records)
  static Future<bool> isAccountLocked(String username) async {
    final key = username.toLowerCase().trim();
    final record = _lockoutRegistry[key];
    if (record?.lockoutUntil != null) {
      if (DateTime.now().isBefore(record!.lockoutUntil!)) {
        return true;
      } else {
        // Cooldown expired: reset lockout status but keep record clean
        _lockoutRegistry.remove(key);
        try {
          final db = await DatabaseService().database;
          await db.delete('app_settings', where: 'key = ?', whereArgs: ['lockout_$key']);
        } catch (e) {
          AppLog.warning('Failed to delete expired lockout setting for $key: $e');
        }
        return false;
      }
    }

    // Check persistent storage in app_settings
    try {
      final db = await DatabaseService().database;
      final rows = await db.query('app_settings', where: 'key = ?', whereArgs: ['lockout_$key']);
      if (rows.isNotEmpty) {
        final lockUntilStr = rows.first['value'] as String?;
        if (lockUntilStr != null) {
          final lockUntil = DateTime.tryParse(lockUntilStr);
          if (lockUntil != null && DateTime.now().isBefore(lockUntil)) {
            // Restore to memory cache along with persisted multiplier
            final multRows = await db.query('app_settings', where: 'key = ?', whereArgs: ['lockout_mult_$key']);
            int mult = 1;
            if (multRows.isNotEmpty) {
              final parsedMult = int.tryParse(multRows.first['value'] as String? ?? '1') ?? 1;
              mult = min(parsedMult, maxLockoutMultiplier);
            }
            final restored = _LockoutRecord();
            restored.failedAttempts = maxFailedAttempts;
            restored.lockoutMultiplier = mult;
            restored.lockoutUntil = lockUntil;
            _lockoutRegistry[key] = restored;
            return true;
          } else {
            await db.delete('app_settings', where: 'key IN (?, ?)', whereArgs: ['lockout_$key', 'lockout_mult_$key']);
          }
        }
      }
    } catch (e) {
      AppLog.warning('Failed to query lockout setting for $key: $e');
    }

    return false;
  }

  /// Gets remaining lockout duration for a locked account in minutes
  static Future<int> getRemainingLockoutMinutes(String username) async {
    final key = username.toLowerCase().trim();
    final record = _lockoutRegistry[key];
    if (record?.lockoutUntil != null) {
      final diffSeconds = record!.lockoutUntil!.difference(DateTime.now()).inSeconds;
      return diffSeconds > 0 ? (diffSeconds / 60).ceil() : 0;
    }

    // Fallback to checking persisted record
    try {
      final db = await DatabaseService().database;
      final rows = await db.query('app_settings', where: 'key = ?', whereArgs: ['lockout_$key']);
      if (rows.isNotEmpty) {
        final lockUntilStr = rows.first['value'] as String?;
        if (lockUntilStr != null) {
          final lockUntil = DateTime.tryParse(lockUntilStr);
          if (lockUntil != null) {
            final diffSeconds = lockUntil.difference(DateTime.now()).inSeconds;
            return diffSeconds > 0 ? (diffSeconds / 60).ceil() : 0;
          }
        }
      }
    } catch (e) {
      AppLog.warning('Failed to query remaining lockout duration for $key: $e');
    }

    return 0;
  }

  /// Checks whether an account is suspended administratively
  static Future<bool> isAccountSuspended(String username) async {
    final key = username.toLowerCase().trim();
    if (_suspendedAccounts.contains(key)) {
      return true;
    }

    try {
      final db = await DatabaseService().database;
      final rows = await db.query(
        'app_settings',
        where: 'key = ?',
        whereArgs: ['suspended_$key'],
      );
      if (rows.isNotEmpty && rows.first['value'] == 'true') {
        _suspendedAccounts.add(key);
        return true;
      }
    } catch (e) {
      AppLog.warning('Failed to query suspended status for $key: $e');
    }

    return false;
  }

  /// Sets administrative suspension status for an account.
  /// Throws [StateError] if attempting to suspend the last remaining active unlocked administrator.
  static Future<void> setAccountSuspended(
    String username,
    bool suspended, {
    int? callerUserId,
    String? callerUsername,
  }) async {
    final key = username.toLowerCase().trim();
    String? verifiedCaller = callerUsername;
    if (verifiedCaller == null && callerUserId != null) {
      try {
        final callerRow = await UserService().verifyCaller(userId: callerUserId);
        verifiedCaller = callerRow?['username'] as String?;
      } catch (e) {
        AppLog.warning('Failed to verify caller for setAccountSuspended: $e');
      }
    }
    final effectiveAuditUser = verifiedCaller ?? 'Admin';

    if (suspended) {
      final db = await DatabaseService().database;
      final targetUser = await db.query('users', where: 'LOWER(username) = ?', whereArgs: [key]);
      if (targetUser.isNotEmpty && targetUser.first['role'] == 'admin') {
        final targetId = targetUser.first['id'] as int?;
        final remaining = await UserService().countActiveUnlockedAdmins(excludingUserId: targetId);
        if (remaining < 1) {
          throw StateError('${ServiceErrorCode.cannotSuspendLastAdmin}: Cannot suspend the last active administrator account.');
        }
      }
      _suspendedAccounts.add(key);
      await db.insert(
        'app_settings',
        {'key': 'suspended_$key', 'value': 'true'},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await AuditService().logAction(
        action: AuditActionCode.userSuspended,
        actionCode: AuditActionCode.userSuspended,
        params: {'username': username},
        dataType: 'Authentication',
        userName: effectiveAuditUser,
      );
    } else {
      _suspendedAccounts.remove(key);
      try {
        final db = await DatabaseService().database;
        await db.delete('app_settings', where: 'key = ?', whereArgs: ['suspended_$key']);
      } catch (e) {
        AppLog.warning('Failed to delete suspended setting for $key: $e');
      }
      await AuditService().logAction(
        action: AuditActionCode.userUnsuspended,
        actionCode: AuditActionCode.userUnsuspended,
        params: {'username': username},
        dataType: 'Authentication',
        userName: effectiveAuditUser,
      );
    }
  }

  /// Clears in-memory suspended accounts cache (for testing)
  static void clearSuspendedCache() {
    _suspendedAccounts.clear();
  }

  /// Counts active and unlocked administrators, excluding suspended accounts,

  /// Records a failed login attempt (exposed for tests)
  static Future<void> recordFailedLogin(String username) => _recordFailedLoginAttempt(username);

  /// Returns the current lockout multiplier for an account (exposed for tests)
  static int getLockoutMultiplier(String username) {
    final key = username.toLowerCase().trim();
    return _lockoutRegistry[key]?.lockoutMultiplier ?? 0;
  }

  /// Records a failed login attempt, triggers lockout policy after 5 failures with exponential cooldown
  static Future<void> _recordFailedLoginAttempt(String username) async {
    final key = username.toLowerCase().trim();
    // Ensure existing persisted multiplier is considered if memory record was empty
    if (!_lockoutRegistry.containsKey(key)) {
      await isAccountLocked(key);
    }
    final record = _lockoutRegistry[key] ?? _LockoutRecord();
    record.failedAttempts += 1;
    record.lastFailureTime = DateTime.now();

    if (record.failedAttempts >= maxFailedAttempts) {
      final nextMultiplier = (record.lockoutMultiplier <= 0) ? 1 : record.lockoutMultiplier * 2;
      record.lockoutMultiplier = min(nextMultiplier, maxLockoutMultiplier);
      final durationMinutes = min(initialLockoutMinutes * record.lockoutMultiplier, maxLockoutMinutes);
      final lockoutDuration = Duration(minutes: durationMinutes);
      record.lockoutUntil = DateTime.now().add(lockoutDuration);

      await AuditService().logAction(
        action: AuditActionCode.accountLockedOut,
        actionCode: AuditActionCode.accountLockedOut,
        params: {'username': username, 'attempts': record.failedAttempts, 'durationMinutes': lockoutDuration.inMinutes},
        dataType: 'SecurityAudit',
        userName: username,
      );

      // Persist lockout timestamp and multiplier into app_settings to survive restarts
      try {
        final db = await DatabaseService().database;
        await db.insert('app_settings', {
          'key': 'lockout_$key',
          'value': record.lockoutUntil!.toIso8601String(),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        await db.insert('app_settings', {
          'key': 'lockout_mult_$key',
          'value': record.lockoutMultiplier.toString(),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      } catch (e) {
        AppLog.error('Lockout persistence error: $e');
      }
    } else {
      await AuditService().logAction(
        action: AuditActionCode.loginFailedAttempt,
        actionCode: AuditActionCode.loginFailedAttempt,
        params: {'username': username, 'attempt': record.failedAttempts, 'maxAttempts': maxFailedAttempts},
        dataType: 'SecurityAudit',
        userName: username,
      );
    }

    _lockoutRegistry[key] = record;
  }

  /// Reset lockout state for administrative overrides, unlocking, or testing.
  /// If [performedByUsername] is provided, records a structured security audit log entry.
  static Future<void> clearLockout(String username, {String? performedByUsername}) async {
    final key = username.toLowerCase().trim();
    _lockoutRegistry.remove(key);
    try {
      final db = await DatabaseService().database;
      await db.delete('app_settings', where: 'key IN (?, ?)', whereArgs: ['lockout_$key', 'lockout_mult_$key']);
    } catch (e) {
      AppLog.warning('Failed to delete lockout settings for $key: $e');
    }

    if (performedByUsername != null && performedByUsername.isNotEmpty) {
      await AuditService().logAction(
        action: AuditActionCode.accountLockoutCleared,
        actionCode: AuditActionCode.accountLockoutCleared,
        params: {'username': username},
        dataType: 'SecurityAudit',
        userName: performedByUsername,
      );
    }
  }

  /// Returns a set of all currently locked usernames (normalized to lowercase),
  /// merging both the in-memory cache and persistent app_settings database storage.
  static Future<Set<String>> getLockedUsernames() async {
    final locked = <String>{};
    final now = DateTime.now();

    // Check in-memory cache
    _lockoutRegistry.forEach((key, record) {
      if (record.lockoutUntil != null && now.isBefore(record.lockoutUntil!)) {
        locked.add(key);
      }
    });

    // Check persistent app_settings records in database
    try {
      final db = await DatabaseService().database;
      final rows = await db.query(
        'app_settings',
        where: "key LIKE 'lockout_%' AND key NOT LIKE 'lockout_mult_%'",
      );
      for (final row in rows) {
        final keyStr = row['key'] as String;
        final rawUser = keyStr.replaceFirst('lockout_', '');
        final lockUntilStr = row['value'] as String?;
        if (lockUntilStr != null) {
          final lockUntil = DateTime.tryParse(lockUntilStr);
          if (lockUntil != null && now.isBefore(lockUntil)) {
            locked.add(rawUser.toLowerCase().trim());
          }
        }
      }
    } catch (e) {
      AppLog.warning('Failed to query locked usernames from app_settings: $e');
    }

    return locked;
  }


}

/// Internal helper class tracking login attempts and lockout timestamps
class _LockoutRecord {
  int failedAttempts = 0;
  int lockoutMultiplier = 0;
  DateTime? lastFailureTime;
  DateTime? lockoutUntil;
}

/// Thrown when an account is temporarily locked due to excessive failed attempts
class AccountLockedException implements Exception {
  final String code;
  final String message;
  final int remainingMinutes;

  AccountLockedException(
    this.message, {
    required this.remainingMinutes,
    this.code = ServiceErrorCode.accountLocked,
  });

  @override
  String toString() => message;
}


/// Thrown when an account has been suspended administratively
class AccountSuspendedException implements Exception {
  final String code;
  final String message;
  const AccountSuspendedException([
    this.message = 'This account is currently suspended by administration.',
    this.code = ServiceErrorCode.accountSuspended,
  ]);

  @override
  String toString() => message;
}


