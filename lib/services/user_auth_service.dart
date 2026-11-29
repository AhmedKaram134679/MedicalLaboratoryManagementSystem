import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../models/user_model.dart';
import '../utils/service_localization.dart';
import 'app_log.dart';
import 'audit_service.dart';
import 'database_service.dart';
import 'lockout_service.dart';
import 'password_hasher.dart';

/// Handles active session state, caller identity/RBAC verification (`verifyCaller`, `requireAdmin`),
/// authentication (`login`), and legacy hash migration status tracking.
class UserAuthService {
  final DatabaseService _dbService = DatabaseService();

  static int? _activeSessionUserId;

  static int? get activeSessionUserId => _activeSessionUserId;

  static Future<void> Function()? _sessionRestorer;

  /// Registers an async session restoration callback (from `AppProvider._loadSettings`)
  /// so restricted service operations await session restoration before evaluating auth state.
  static void registerSessionRestorer(Future<void> Function()? restorer) {
    _sessionRestorer = restorer;
  }

  /// Awaits any in-flight async session restoration before checking [_activeSessionUserId].
  static Future<void> awaitSessionReady() async {
    if (_activeSessionUserId == null && _sessionRestorer != null) {
      await _sessionRestorer!();
    }
  }

  static bool _allowCallerIdFallbackForTesting = false;

  /// Returns `true` only when executing inside a debug Flutter test environment.
  static bool get _isTestEnvironment =>
      kDebugMode &&
      !kReleaseMode &&
      !kProfileMode &&
      Platform.environment.containsKey('FLUTTER_TEST');

  /// Internal guarded accessor used by services; guaranteed `false` in release/profile
  /// builds and outside Flutter test execution.
  static bool get isCallerIdFallbackAllowed {
    if (!kDebugMode || kReleaseMode || kProfileMode) return false;
    var assertionsEnabled = false;
    assert(() {
      assertionsEnabled = true;
      return true;
    }());
    if (!assertionsEnabled || !Platform.environment.containsKey('FLUTTER_TEST')) {
      return false;
    }
    return _allowCallerIdFallbackForTesting;
  }

  /// Test-only hook allowing explicit caller ID fallback when no active session is set.
  /// Always `false` in production/release/non-test builds; attempting to enable it
  /// outside test execution trips an `assert` and is ignored.
  @visibleForTesting
  static bool get allowCallerIdFallbackForTesting => isCallerIdFallbackAllowed;

  @visibleForTesting
  static set allowCallerIdFallbackForTesting(bool value) {
    assert(
      !value || _isTestEnvironment,
      'allowCallerIdFallbackForTesting may only be enabled during Flutter test execution in debug mode.',
    );
    if (!value || !_isTestEnvironment) {
      _allowCallerIdFallbackForTesting = false;
      return;
    }
    _allowCallerIdFallbackForTesting = true;
  }

  static const String keyPendingLegacyHashesCount = 'pending_legacy_hash_migrations_count';
  static const String keyLegacyHashesRetired = 'legacy_hash_formats_retired';

  /// Counts accounts in `users` whose stored password hash is not modern PBKDF2
  /// (`!PasswordHasher.parseStoredHash(password).isModern`).
  Future<int> countAccountsNeedingHashUpgrade({DatabaseExecutor? txn}) async {
    final db = txn ?? await _dbService.database;
    final rows = await db.query('users', columns: ['password']);
    int pending = 0;
    for (final row in rows) {
      final stored = (row['password'] as String?) ?? '';
      if (!PasswordHasher.parseStoredHash(stored).isModern) {
        pending++;
      }
    }
    return pending;
  }

  /// Recalculates and persists the count of accounts needing hash upgrade in `app_settings`.
  /// Automatically marks legacy hash formats as retired (`legacy_hash_formats_retired = 'true'`)
  /// once at least one user exists and zero accounts require migration.
  Future<int> refreshLegacyHashMigrationStatus({DatabaseExecutor? txn}) async {
    final db = txn ?? await _dbService.database;
    final rows = await db.query('users', columns: ['password']);
    int pending = 0;
    for (final row in rows) {
      final stored = (row['password'] as String?) ?? '';
      if (!PasswordHasher.parseStoredHash(stored).isModern) {
        pending++;
      }
    }

    final bool shouldRetire = rows.isNotEmpty && pending == 0;
    try {
      await db.insert(
        'app_settings',
        {'key': keyPendingLegacyHashesCount, 'value': pending.toString()},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await db.insert(
        'app_settings',
        {'key': keyLegacyHashesRetired, 'value': shouldRetire ? 'true' : 'false'},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      AppLog.warning('Unable to persist legacy hash migration counter in app_settings: $e');
    }

    return pending;
  }

  /// Returns `true` when legacy hash formats have been retired (zero accounts need migration).
  Future<bool> areLegacyHashFormatsRetired({DatabaseExecutor? txn}) async {
    final pending = await countAccountsNeedingHashUpgrade(txn: txn);
    if (pending > 0) return false;
    final db = txn ?? await _dbService.database;
    try {
      final rows = await db.query(
        'app_settings',
        columns: ['value'],
        where: 'key = ?',
        whereArgs: [keyLegacyHashesRetired],
      );
      if (rows.isNotEmpty && rows.first['value'] == 'true') {
        return true;
      }
    } catch (e) {
      AppLog.debug('[UserService.areLegacyHashFormatsRetired] Unable to query app_settings for legacy hash retirement flag: $e');
    }
    return false;
  }

  static void setActiveSessionUserId(int? userId) {
    _activeSessionUserId = userId;
  }

  /// Completely bypasses login failure attempt counters and account lockout policies to prevent
  /// self-lockout during in-session password change operations.
  Future<bool> verifyUserPassword(String username, String password) async {
    final db = await _dbService.database;
    final cleanUsername = username.trim().toLowerCase();

    final rows = await db.query(
      'users',
      columns: ['id', 'username', 'password'],
      where: 'LOWER(username) = ?',
      whereArgs: [cleanUsername],
    );

    if (rows.isEmpty) {
      await PasswordHasher.hashPasswordAsync(password, salt: cleanUsername);
      return false;
    }

    final row = rows.first;
    final storedHash = (row['password'] as String?) ?? '';
    final canonicalUsername = (row['username'] as String?) ?? cleanUsername;

    String? saltOverride;
    try {
      final saltRows = await db.query(
        'app_settings',
        where: 'key = ?',
        whereArgs: ['user_salt_${row['id']}'],
      );
      if (saltRows.isNotEmpty) {
        saltOverride = saltRows.first['value'] as String?;
      }
    } catch (e) {
      AppLog.warning('Failed to query user_salt for ${row['id']}: $e');
    }

    return await PasswordHasher.verifyPasswordDirectly(
      password,
      storedHash,
      username: canonicalUsername,
      saltOverride: saltOverride,
    );
  }


  /// Verifies caller identity against SQLite database.
  /// Requires an active service-side session ([_activeSessionUserId]) for restricted operations
  /// instead of falling back to untrusted passed caller IDs (unless [requireActiveSession] is false
  /// for intentionally unauthenticated flows or [allowCallerIdFallbackForTesting] is enabled in tests).
  Future<Map<String, dynamic>?> verifyCaller({
    int? userId,
    String? username,
    bool requireExists = false,
    bool requireActiveSession = false,
    DatabaseExecutor? txn,
  }) async {
    await awaitSessionReady();
    final db = txn ?? await _dbService.database;
    Map<String, dynamic>? userRow;

    if (_activeSessionUserId != null && userId != null && userId != _activeSessionUserId) {
      throw SecurityException(
        'Caller userId ($userId) does not match active session ($_activeSessionUserId).',
        code: ServiceErrorCode.sessionUserMismatch,
      );
    }

    if (requireActiveSession && _activeSessionUserId == null && !isCallerIdFallbackAllowed) {
      throw const SecurityException(
        'Active authenticated session is required for this operation.',
        code: ServiceErrorCode.adminSessionRequired,
      );
    }

    final int? effectiveUserId = _activeSessionUserId ??
        ((!requireActiveSession || isCallerIdFallbackAllowed) ? userId : null);

    if (effectiveUserId != null) {
      final rows = await db.query('users', where: 'id = ?', whereArgs: [effectiveUserId]);
      if (rows.isNotEmpty) {
        userRow = rows.first;
      } else if (requireExists || _activeSessionUserId != null) {
        throw SecurityException('Caller userId ($effectiveUserId) not found in database.', code: ServiceErrorCode.callerIdNotFound);
      }
    }

    if (username != null && username.trim().isNotEmpty) {
      final cleanName = username.trim().toLowerCase();
      if (userRow != null) {
        final dbName = (userRow['username'] as String?)?.toLowerCase().trim();
        if (dbName != cleanName) {
          throw SecurityException('Caller userId ($effectiveUserId) does not match username ("$username").', code: ServiceErrorCode.callerIdentityMismatch);
        }
      } else {
        final rows = await db.query('users', where: 'LOWER(username) = ?', whereArgs: [cleanName]);
        if (rows.isNotEmpty) {
          userRow = rows.first;
        } else if (requireExists) {
          throw SecurityException('Caller username ("$username") not found in database.', code: ServiceErrorCode.callerUsernameNotFound);
        }
      }
    }

    return userRow;
  }

  /// Strictly enforces that an active authenticated session holds the 'admin' role in SQLite.
  /// Rejects calls when no active session is present instead of falling back to passed caller IDs.
  Future<Map<String, dynamic>> requireAdmin({
    int? callerUserId,
    String? callerUsername,
    bool requireUserId = false,
    DatabaseExecutor? txn,
  }) async {
    await awaitSessionReady();

    if (_activeSessionUserId == null && !isCallerIdFallbackAllowed) {
      throw const SecurityException(
        'Authenticated admin session ID is required.',
        code: ServiceErrorCode.adminSessionRequired,
      );
    }

    if (requireUserId && _activeSessionUserId == null && callerUserId == null) {
      throw const SecurityException('Authenticated admin session ID is required.', code: ServiceErrorCode.adminSessionRequired);
    }

    final caller = await verifyCaller(
      userId: callerUserId,
      username: callerUsername,
      requireExists: true,
      requireActiveSession: true,
      txn: txn,
    );

    if (caller == null) {
      throw const SecurityException('Admin login is required for this operation.', code: ServiceErrorCode.adminLoginRequired);
    }

    final callerRole = (caller['role'] as String?)?.trim().toLowerCase();
    if (callerRole != 'admin') {
      throw const SecurityException('Only administrators can perform this operation.', code: ServiceErrorCode.adminRoleRequired);
    }

    return caller;
  }


  Future<UserModel?> login(String username, String password) async {
    final cleanUsername = username.trim();
    final lowerUsername = cleanUsername.toLowerCase();

    // 0. Check account suspended state
    if (await LockoutService.isAccountSuspended(cleanUsername)) {
      await AuditService().logAction(
        action: AuditActionCode.loginRejectedSuspended,
        actionCode: AuditActionCode.loginRejectedSuspended,
        params: {'username': cleanUsername},
        dataType: 'Authentication',
        userName: cleanUsername,
      );
      throw const AccountSuspendedException();
    }

    // 1. Check account lockout state (persisted in DB/memory)
    if (await LockoutService.isAccountLocked(cleanUsername)) {
      final remainingMins = await LockoutService.getRemainingLockoutMinutes(cleanUsername);
      await AuditService().logAction(
        action: AuditActionCode.loginRejectedLocked,
        actionCode: AuditActionCode.loginRejectedLocked,
        params: {'username': cleanUsername, 'remainingMinutes': remainingMins},
        dataType: 'Authentication',
        userName: cleanUsername,
      );
      throw AccountLockedException(
        'Account is temporarily locked due to repeated failed login attempts. Retry in $remainingMins minute(s).',
        remainingMinutes: remainingMins,
      );
    }

    final db = await _dbService.database;
    final List<Map<String, dynamic>> users = await db.query(
      'users',
      where: 'LOWER(username) = ?',
      whereArgs: [lowerUsername],
    );

    // If username doesn't exist, execute dummy cryptographic derivation to eliminate timing enumeration side-channels
    if (users.isEmpty) {
      await PasswordHasher.hashPasswordAsync(password, salt: cleanUsername);
      return null;
    }

    final userRow = users.first;
    final String storedHash = (userRow['password'] as String?) ?? '';

    bool isMatch = false;
    bool needsUpgrade = false;

    // Check if user was renamed and has a prior username salt override in app_settings
    String? renameOldSalt;
    try {
      final saltOverrideRows = await db.query(
        'app_settings',
        where: 'key = ?',
        whereArgs: ['user_salt_${userRow['id']}'],
      );
      if (saltOverrideRows.isNotEmpty) {
        renameOldSalt = saltOverrideRows.first['value'] as String?;
      }
    } catch (e) {
      AppLog.warning('Failed to query rename salt override for ${userRow['id']}: $e');
    }

    final hashInfo = PasswordHasher.parseStoredHash(storedHash);

    if (hashInfo.isPbkdf2) {
      if (hashInfo.salt != null && hashInfo.salt!.isNotEmpty) {
        // Modern 4-part format with embedded salt token
        final candidate = await PasswordHasher.hashPasswordAsync(
          password,
          salt: hashInfo.salt,
          iterations: hashInfo.iterations,
          embedSalt: true,
        );
        if (PasswordHasher.verifyHash(candidate, storedHash)) {
          isMatch = true;
          needsUpgrade = hashInfo.needsUpgrade || (renameOldSalt != null && renameOldSalt.isNotEmpty);
        }
      } else {
        // Legacy 3-part PBKDF2 format (no embedded salt): salt was username or renameOldSalt
        final candidate = await PasswordHasher.hashPasswordAsync(
          password,
          salt: cleanUsername,
          iterations: hashInfo.iterations,
          embedSalt: false,
        );
        if (PasswordHasher.verifyHash(candidate, storedHash)) {
          isMatch = true;
          needsUpgrade = true;
        } else if (renameOldSalt != null && renameOldSalt.isNotEmpty) {
          final candidateWithOldSalt = await PasswordHasher.hashPasswordAsync(
            password,
            salt: renameOldSalt,
            iterations: hashInfo.iterations,
            embedSalt: false,
          );
          if (PasswordHasher.verifyHash(candidateWithOldSalt, storedHash)) {
            isMatch = true;
            needsUpgrade = true;
          }
        }
      }
    }

    if (!isMatch) {
      // Guard legacy format retirement: once zero accounts require migration and
      // legacy_hash_formats_retired == 'true', skip legacy hash fallback completely.
      final legacyRetired = await areLegacyHashFormatsRetired();
      if (!legacyRetired) {
        // Lazy-evaluation: offload pseudo-PBKDF2 and legacy candidates to background isolate worker
        final legacyMatch = await PasswordHasher.verifyLegacyHashAsync(
          password: password,
          salt: cleanUsername,
          storedHash: storedHash,
        );
        if (legacyMatch) {
          isMatch = true;
          needsUpgrade = true;
        } else if (renameOldSalt != null && renameOldSalt.isNotEmpty) {
          final legacyMatchOldSalt = await PasswordHasher.verifyLegacyHashAsync(
            password: password,
            salt: renameOldSalt,
            storedHash: storedHash,
          );
          if (legacyMatchOldSalt) {
            isMatch = true;
            needsUpgrade = true;
          }
        }
      }
    }

    if (!isMatch) {
      await LockoutService.recordFailedLogin(cleanUsername);
      return null;
    }

    // Login successful: reset lockout failed attempt counter
    await LockoutService.clearLockout(lowerUsername);

    final updatedRow = Map<String, dynamic>.from(userRow);
    if (needsUpgrade) {
      // Lazy migration: re-hash and transparently upgrade database record to active standard PBKDF2 iterations + unique randomized salt
      final targetIter = PasswordHasher.hashIterations;
      final newSalt = PasswordHasher.generateRandomSalt();
      final newHash = await PasswordHasher.hashPasswordAsync(
        password,
        salt: newSalt,
        iterations: targetIter,
        embedSalt: true,
      );
      await db.update(
        'users',
        {'password': newHash},
        where: 'id = ?',
        whereArgs: [userRow['id']],
      );
      try {
        await db.delete(
          'app_settings',
          where: 'key = ?',
          whereArgs: ['user_salt_${userRow['id']}'],
        );
      } catch (e) {
        AppLog.warning('Failed to delete obsolete user_salt for ${userRow['id']}: $e');
      }
      await AuditService().logAction(
        action: AuditActionCode.passwordHashUpgraded,
        actionCode: AuditActionCode.passwordHashUpgraded,
        params: {'username': cleanUsername, 'iterations': PasswordHasher.defaultIterations},
        dataType: 'SecurityAudit',
        userName: cleanUsername,
      );
      updatedRow['password'] = newHash;
    }

    // Track accounts needing hash upgrade and auto-retire legacy formats when count hits 0
    await refreshLegacyHashMigrationStatus();

    final isDefaultAdmin = lowerUsername == 'admin';
    final isUsernameEqualToPassword = lowerUsername == password.trim().toLowerCase();
    // Enforce password change prompt ONLY when username equals password (case-insensitive, trimmed) for non-default accounts
    final finalForceChange = isDefaultAdmin
        ? 0
        : (isUsernameEqualToPassword ? 1 : 0);

    if (userRow['force_password_change'] != finalForceChange) {
      try {
        await db.update(
          'users',
          {'force_password_change': finalForceChange},
          where: 'id = ?',
          whereArgs: [userRow['id']],
        );
      } catch (e) {
        AppLog.warning('Failed to update force_password_change for ${userRow['id']}: $e');
      }
      updatedRow['force_password_change'] = finalForceChange;
    }

    return UserModel.fromMap(updatedRow);
  }



}


/// Thrown when an unauthorized caller or identity spoofing is detected
class SecurityException implements Exception {
  final String code;
  final String message;
  const SecurityException(
    this.message, {
    this.code = ServiceErrorCode.adminRoleRequired,
  });

  @override
  String toString() => 'SecurityException [$code]: $message';
}


