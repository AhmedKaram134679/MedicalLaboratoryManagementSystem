import 'package:flutter/foundation.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../models/user_model.dart';
import '../utils/service_localization.dart';
import 'app_log.dart';
import 'audit_service.dart';
import 'database_service.dart';
import 'lockout_service.dart';
import 'password_hasher.dart';
import 'recovery_request_service.dart';

export 'lockout_service.dart';
export 'password_hasher.dart';
export 'recovery_request_service.dart';

class UserService {
  final DatabaseService _dbService = DatabaseService();

  /// Service-side authenticated session user ID synced with [AppProvider] login/logout.
  /// Authoritative for role checks so untrusted caller names/parameters cannot bypass RBAC.
  static int? _activeSessionUserId;

  static int? get activeSessionUserId => _activeSessionUserId;

  static const String keyPendingLegacyHashesCount = 'pending_legacy_hash_migrations_count';
  static const String keyLegacyHashesRetired = 'legacy_hash_formats_retired';

  /// Counts accounts in `users` whose stored password hash is not modern PBKDF2
  /// (`!parseStoredHash(password).isModern`).
  Future<int> countAccountsNeedingHashUpgrade({DatabaseExecutor? txn}) async {
    final db = txn ?? await _dbService.database;
    final rows = await db.query('users', columns: ['password']);
    int pending = 0;
    for (final row in rows) {
      final stored = (row['password'] as String?) ?? '';
      if (!parseStoredHash(stored).isModern) {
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
      if (!parseStoredHash(stored).isModern) {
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
    } catch (_) {
      // Minimal test schema without app_settings
    }
    return false;
  }

  static void setActiveSessionUserId(int? userId) {
    _activeSessionUserId = userId;
  }

  // --- PasswordHasher compatibility delegates ---
  static const int defaultIterations = PasswordHasher.defaultIterations;
  static const int legacyDefaultIterations = PasswordHasher.legacyDefaultIterations;
  static int get hashIterations => PasswordHasher.hashIterations;
  static set hashIterations(int value) => PasswordHasher.hashIterations = value;

  static String generateRandomSalt([int length = 16]) =>
      PasswordHasher.generateRandomSalt(length);

  static String? validatePasswordComplexity(String password) =>
      PasswordHasher.validatePasswordComplexity(password);

  static StoredHashInfo parseStoredHash(String storedHash) =>
      PasswordHasher.parseStoredHash(storedHash);

  static String hashPassword(
    String password, {
    String? salt,
    int? iterations,
    bool embedSalt = true,
  }) =>
      PasswordHasher.hashPassword(
        password,
        salt: salt,
        iterations: iterations,
        embedSalt: embedSalt,
      );

  static Future<String> hashPasswordAsync(
    String password, {
    String? salt,
    int? iterations,
    bool embedSalt = true,
  }) =>
      PasswordHasher.hashPasswordAsync(
        password,
        salt: salt,
        iterations: iterations,
        embedSalt: embedSalt,
      );

  static bool verifyHash(String calculated, String stored) =>
      PasswordHasher.verifyHash(calculated, stored);

  static Future<bool> verifyPasswordDirectly(
    String password,
    String storedHash, {
    String? username,
    String? saltOverride,
  }) =>
      PasswordHasher.verifyPasswordDirectly(
        password,
        storedHash,
        username: username,
        saltOverride: saltOverride,
      );

  static String hashPasswordSingleIteration(String password, {String? salt}) =>
      PasswordHasher.hashPasswordSingleIteration(password, salt: salt);

  static String hashPasswordPseudoPbkdf2(
    String password, {
    String? salt,
    int iterations = legacyDefaultIterations,
  }) =>
      PasswordHasher.hashPasswordPseudoPbkdf2(password, salt: salt, iterations: iterations);

  static String hashPasswordLegacy(String password) =>
      PasswordHasher.hashPasswordLegacy(password);

  static String hashPasswordOldStatic(String password) =>
      PasswordHasher.hashPasswordOldStatic(password);

  static String hashPasswordLegacyNoDelimiter(String password, {String? salt}) =>
      PasswordHasher.hashPasswordLegacyNoDelimiter(password, salt: salt);

  // --- LockoutService compatibility delegates ---
  static const int maxFailedAttempts = LockoutService.maxFailedAttempts;
  static const int initialLockoutMinutes = LockoutService.initialLockoutMinutes;
  static const int maxLockoutMinutes = LockoutService.maxLockoutMinutes;
  static const int maxLockoutMultiplier = LockoutService.maxLockoutMultiplier;

  @visibleForTesting
  static void clearLockoutMemoryCacheForTesting() =>
      LockoutService.clearLockoutMemoryCacheForTesting();

  @visibleForTesting
  static void clearSuspendedCache() => LockoutService.clearSuspendedCache();

  static Future<bool> isAccountLocked(String username) =>
      LockoutService.isAccountLocked(username);

  static Future<int> getRemainingLockoutMinutes(String username) =>
      LockoutService.getRemainingLockoutMinutes(username);

  static Future<bool> isAccountSuspended(String username) =>
      LockoutService.isAccountSuspended(username);

  static Future<void> setAccountSuspended(
    String username,
    bool suspended, {
    int? callerUserId,
    String? callerUsername,
  }) =>
      LockoutService.setAccountSuspended(
        username,
        suspended,
        callerUserId: callerUserId,
        callerUsername: callerUsername,
      );

  static Future<void> recordFailedLogin(String username) =>
      LockoutService.recordFailedLogin(username);

  static int getLockoutMultiplier(String username) =>
      LockoutService.getLockoutMultiplier(username);

  static Future<void> clearLockout(String username, {String? performedByUsername}) =>
      LockoutService.clearLockout(username, performedByUsername: performedByUsername);

  static Future<Set<String>> getLockedUsernames() =>
      LockoutService.getLockedUsernames();

  // --- RecoveryRequestService compatibility delegates ---
  static int get maxRecoveryRequestsPerHour =>
      RecoveryRequestService.maxRecoveryRequestsPerHour;
  static set maxRecoveryRequestsPerHour(int value) =>
      RecoveryRequestService.maxRecoveryRequestsPerHour = value;

  static int get maxDeviceRecoveryRequestsPerHour =>
      RecoveryRequestService.maxDeviceRecoveryRequestsPerHour;
  static set maxDeviceRecoveryRequestsPerHour(int value) =>
      RecoveryRequestService.maxDeviceRecoveryRequestsPerHour = value;

  static int get deviceCooldownSeconds =>
      RecoveryRequestService.deviceCooldownSeconds;
  static set deviceCooldownSeconds(int value) =>
      RecoveryRequestService.deviceCooldownSeconds = value;

  static void clearRecoveryRateLimits() =>
      RecoveryRequestService.clearRecoveryRateLimits();

  final RecoveryRequestService _recoveryService = RecoveryRequestService();

  Future<bool> createAccountUnlockRequest(String username) =>
      _recoveryService.createAccountUnlockRequest(username);

  Future<bool> createPasswordRecoveryRequest(String username, {String? deviceId}) =>
      _recoveryService.createPasswordRecoveryRequest(username, deviceId: deviceId);

  Future<void> createUnapproveRequest(
    String username,
    int patientTestId,
    String testName, {
    int? userId,
    DatabaseExecutor? txn,
  }) =>
      _recoveryService.createUnapproveRequest(
        username,
        patientTestId,
        testName,
        userId: userId,
        txn: txn,
      );

  Future<List<Map<String, dynamic>>> getPendingRequests() =>
      _recoveryService.getPendingRequests();

  Future<void> updateRequestStatus(
    int requestId,
    String status, {
    String? userName,
    int? userId,
    String? rejectionReason,
  }) =>
      _recoveryService.updateRequestStatus(
        requestId,
        status,
        userName: userName,
        userId: userId,
        rejectionReason: rejectionReason,
      );

  /// accounts locked due to failed login attempts, or an optional excluded user ID.
  Future<int> countActiveUnlockedAdmins({int? excludingUserId}) async {
    final db = await _dbService.database;
    final List<Map<String, dynamic>> adminRows = await db.query(
      'users',
      where: excludingUserId != null ? "role = 'admin' AND id != ?" : "role = 'admin'",
      whereArgs: excludingUserId != null ? [excludingUserId] : null,
    );

    int activeCount = 0;
    for (final row in adminRows) {
      final username = (row['username'] as String?) ?? '';
      if (username.isEmpty) continue;

      // 1. Check if marked inactive / suspended in user row (if columns exist)
      if (row.containsKey('is_active') && (row['is_active'] == 0 || row['is_active'] == false)) {
        continue;
      }
      if (row.containsKey('is_suspended') && (row['is_suspended'] == 1 || row['is_suspended'] == true)) {
        continue;
      }
      if (row.containsKey('status') && (row['status'] == 'suspended' || row['status'] == 'inactive')) {
        continue;
      }

      // 2. Check suspension registry / app_settings
      if (await isAccountSuspended(username)) {
        continue;
      }

      // 3. Check lockout state (failed login attempts lockout)
      if (await isAccountLocked(username)) {
        continue;
      }

      activeCount++;
    }

    return activeCount;
  }



  /// Verifies a user's current password directly against their stored database hash using [verifyHash].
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
      await hashPasswordAsync(password, salt: cleanUsername);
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

    return await verifyPasswordDirectly(
      password,
      storedHash,
      username: canonicalUsername,
      saltOverride: saltOverride,
    );
  }


  Future<void> clearForcePasswordChange(int userId) async {
    final db = await _dbService.database;
    await db.update(
      'users',
      {'force_password_change': 0},
      where: 'id = ?',
      whereArgs: [userId],
    );
  }

  Future<List<UserModel>> getAllUsers() async {
    final db = await _dbService.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'users',
      columns: ['id', 'username', 'role', 'full_name', 'force_password_change'],
      orderBy: 'id ASC',
    );
    return List.generate(maps.length, (i) => UserModel.fromMap(maps[i]));
  }

  Future<int> addUser(
    UserModel user, {
    int? currentUserId,
    String? currentUsername,
    int? callerUserId,
    String? callerUsername,
  }) async {
    final effectiveCallerId = currentUserId ?? callerUserId;
    final effectiveCallerName = currentUsername ?? callerUsername;
    final db = await _dbService.database;
    final normalizedUsername = user.username.trim().toLowerCase();

    // Unconditional admin role verification against SQLite users by session/caller ID
    // (never skipped when caller info is omitted)
    final caller = await _requireAdmin(
      callerUserId: effectiveCallerId,
      callerUsername: effectiveCallerName,
      requireUserId: true,
    );
    final auditUser = caller['username'] as String? ?? 'Admin';

    // Check for case-insensitive duplicate username
    final existing = await db.query(
      'users',
      where: 'LOWER(username) = ?',
      whereArgs: [normalizedUsername],
    );
    if (existing.isNotEmpty) {
      throw ArgumentError('${ServiceErrorCode.duplicateUsername}: Username "${user.username}" already exists.');
    }

    // Enforce password complexity validation prior to hashing
    final complexityError = validatePasswordComplexity(user.password);
    if (complexityError != null) {
      throw ArgumentError(complexityError);
    }

    final userMap = user.toMap();
    // Derive password hash using compute() isolate with randomized salt and standardized iterations
    final randomSalt = generateRandomSalt();
    userMap['password'] = await hashPasswordAsync(user.password, salt: randomSalt, iterations: defaultIterations);

    // Enforce password change prompt ONLY when username equals password (case-insensitive, trimmed) for non-default accounts
    final isNonDefault = normalizedUsername != 'admin';
    final isUsernameEqualToPassword = normalizedUsername == user.password.trim().toLowerCase();
    userMap['force_password_change'] = (isNonDefault && isUsernameEqualToPassword) ? 1 : 0;

    final id = await db.insert('users', userMap);
    await AuditService().logAction(
      action: AuditActionCode.userAdded,
      actionCode: AuditActionCode.userAdded,
      params: {'username': user.username, 'role': user.role},
      dataType: 'Users',
      userName: auditUser,
    );
    return id;
  }

  /// Verifies caller identity against SQLite database.
  /// Prefers the service-side [_activeSessionUserId] when active and rejects mismatched caller IDs/names.
  /// Throws [SecurityException] if caller is not found (when [requireExists] is true) or if caller ID and username conflict.
  Future<Map<String, dynamic>?> verifyCaller({
    int? userId,
    String? username,
    bool requireExists = false,
    DatabaseExecutor? txn,
  }) async {
    final db = txn ?? await _dbService.database;
    Map<String, dynamic>? userRow;

    if (_activeSessionUserId != null && userId != null && userId != _activeSessionUserId) {
      throw SecurityException(
        'Caller userId ($userId) does not match active session ($_activeSessionUserId).', code: ServiceErrorCode.sessionUserMismatch,
      );
    }

    final effectiveUserId = _activeSessionUserId ?? userId;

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

  /// Strictly enforces that the active session (or verified caller in DB) holds the 'admin' role.
  /// Reads the caller's role directly from SQLite by session user ID and never exempts a passed 'admin' string.
  Future<Map<String, dynamic>> _requireAdmin({
    int? callerUserId,
    String? callerUsername,
    bool requireUserId = false,
    DatabaseExecutor? txn,
  }) async {
    if (requireUserId && _activeSessionUserId == null && callerUserId == null) {
      throw const SecurityException('Authenticated admin session ID is required.', code: ServiceErrorCode.adminSessionRequired);
    }

    final caller = await verifyCaller(
      userId: callerUserId,
      username: callerUsername,
      requireExists: true,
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

  Future<void> updateUser(
    UserModel user, {
    bool isPasswordAlreadyHashed = false,
    int? currentUserId,
    String? currentUsername,
    int? callerUserId,
    String? callerUsername,
  }) async {
    final effectiveCallerId = _activeSessionUserId ?? currentUserId ?? callerUserId;
    final effectiveCallerName = currentUsername ?? callerUsername;
    final db = await _dbService.database;
    final userMap = user.toMap();

    // Mandatory database identity & role verification (never skipped when caller is absent)
    if (effectiveCallerId == null) {
      throw const SecurityException('Authenticated user ID is required to update user data.', code: ServiceErrorCode.authenticatedUserRequired);
    }

    final caller = await verifyCaller(
      userId: currentUserId ?? callerUserId,
      username: effectiveCallerName,
      requireExists: true,
    );
    if (caller == null) {
      throw const SecurityException('Could not verify caller identity in database.', code: ServiceErrorCode.callerVerificationFailed);
    }

    final verifiedCallerId = caller['id'] as int?;
    final verifiedCallerUsername = caller['username'] as String?;
    final verifiedCallerRole = (caller['role'] as String?)?.trim().toLowerCase();

    // Updating another user strictly requires the 'admin' role verified from SQLite
    final isSelfUpdate = verifiedCallerId != null && user.id != null && verifiedCallerId == user.id;
    if (!isSelfUpdate && verifiedCallerRole != 'admin') {
      throw const SecurityException('Only administrators can modify other users.', code: ServiceErrorCode.adminRequiredToEditOthers);
    }

    // Enforce password complexity validation if a new plaintext password is provided
    if (user.password.isNotEmpty && !isPasswordAlreadyHashed) {
      final complexityError = validatePasswordComplexity(user.password);
      if (complexityError != null) {
        throw ArgumentError(complexityError);
      }
    }

    final existingUserList = await db.query('users', where: 'id = ?', whereArgs: [user.id]);
    if (existingUserList.isNotEmpty) {
      final existingUser = existingUserList.first;
      final existingUsername = (existingUser['username'] as String?) ?? '';
      final existingStoredHash = (existingUser['password'] as String?) ?? '';
      final existingRole = (existingUser['role'] as String?) ?? 'user';

      // Root default admin immutability guard
      final isDefaultAdmin = existingUsername.toLowerCase() == 'admin';
      if (isDefaultAdmin) {
        // Prevent renaming the root admin account
        if (user.username.toLowerCase().trim() != 'admin') {
          throw StateError('${ServiceErrorCode.cannotRenameRootAdmin}: Root admin username cannot be modified.');
        }
        // Prevent role downgrade of root admin
        if (user.role != 'admin') {
          throw StateError('${ServiceErrorCode.cannotDemoteRootAdmin}: Root admin role cannot be modified or demoted.');
        }
        // Prevent non-root admin from changing root admin password
        if (verifiedCallerUsername != null && verifiedCallerUsername.toLowerCase().trim() != 'admin') {
          if (user.password.isNotEmpty && !isPasswordAlreadyHashed) {
            throw StateError('${ServiceErrorCode.rootAdminSelfPasswordOnly}: Root admin password can only be changed by the root admin account.');
          }
        }
      }

      // Role modification guard: only admin can modify user roles
      if (verifiedCallerRole != 'admin' && existingRole != user.role) {
        throw const SecurityException('Unauthorized: Only administrators can modify user roles.', code: ServiceErrorCode.adminRequiredToChangeRole);
      }

      // Check if user is being downgraded from admin
      if (existingRole == 'admin' && user.role != 'admin') {
        if (verifiedCallerRole != 'admin') {
          throw const SecurityException('Only administrators can modify or demote admin accounts.', code: ServiceErrorCode.adminRequiredToDemoteAdmin);
        }
        final remainingActiveAdmins = await countActiveUnlockedAdmins(excludingUserId: user.id);
        if (remainingActiveAdmins < 1) {
          throw StateError('${ServiceErrorCode.cannotDemoteLastAdmin}: Cannot demote the last active administrator.');
        }
      }

      // Check case-insensitive uniqueness if username is being changed
      final bool isRenamed = existingUsername.isNotEmpty &&
          existingUsername.toLowerCase().trim() != user.username.toLowerCase().trim();

      if (isRenamed) {
        final existingWithNewName = await db.query(
          'users',
          where: 'LOWER(username) = ? AND id != ?',
          whereArgs: [user.username.trim().toLowerCase(), user.id],
        );
        if (existingWithNewName.isNotEmpty) {
          throw ArgumentError('${ServiceErrorCode.duplicateUsername}: Username "${user.username}" is already registered to another user.');
        }
      }

      // Handle password and username salt derivation

      if (user.password.isNotEmpty) {
        if (!isPasswordAlreadyHashed) {
          // New plaintext password provided: hash with fresh randomized salt and standardized iterations
          final randomSalt = generateRandomSalt();
          userMap['password'] = await hashPasswordAsync(user.password, salt: randomSalt, iterations: defaultIterations);
          if (isRenamed) {
            await db.delete('app_settings', where: 'key = ?', whereArgs: ['user_salt_${user.id}']);
          }
          final normUsername = user.username.trim().toLowerCase();
          final isNonDefault = normUsername != 'admin';
          final isUsernameEqualToPassword = normUsername == user.password.trim().toLowerCase();
          userMap['force_password_change'] = (isNonDefault && isUsernameEqualToPassword) ? 1 : 0;
        } else {
          // Password was already hashed
          if (isRenamed) {
            final existingHashInfo = parseStoredHash(existingStoredHash);
            if (!existingHashInfo.isModern || existingHashInfo.salt == null || existingHashInfo.salt!.length < 32) {
              await db.insert(
                'app_settings',
                {
                  'key': 'user_salt_${user.id}',
                  'value': existingUsername.toLowerCase().trim(),
                },
                conflictAlgorithm: ConflictAlgorithm.replace,
              );
            } else {
              await db.delete('app_settings', where: 'key = ?', whereArgs: ['user_salt_${user.id}']);
            }
            userMap['password'] = existingStoredHash;
          } else {
            userMap['password'] = user.password.isNotEmpty ? user.password : existingStoredHash;
          }
        }
      } else {
        // Password field was omitted: preserve existing hash and store salt override only if legacy
        if (isRenamed) {
          final existingHashInfo = parseStoredHash(existingStoredHash);
          if (!existingHashInfo.isModern || existingHashInfo.salt == null || existingHashInfo.salt!.length < 32) {
            await db.insert(
              'app_settings',
              {
                'key': 'user_salt_${user.id}',
                'value': existingUsername.toLowerCase().trim(),
              },
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          } else {
            await db.delete('app_settings', where: 'key = ?', whereArgs: ['user_salt_${user.id}']);
          }
        }
        userMap['password'] = existingStoredHash;
      }

      // Audit logs
      if (existingUsername.isNotEmpty && existingUsername != user.username) {
        await AuditService().logAction(
          action: AuditActionCode.userRenamed,
          actionCode: AuditActionCode.userRenamed,
          params: {'oldUsername': existingUsername, 'newUsername': user.username},
          dataType: 'Users',
          userName: verifiedCallerUsername ?? 'Admin',
        );
      }
      if (existingRole != user.role) {
        await AuditService().logAction(
          action: AuditActionCode.userRoleChanged,
          actionCode: AuditActionCode.userRoleChanged,
          params: {'username': user.username, 'oldRole': existingRole, 'newRole': user.role},
          dataType: 'Users',
          userName: verifiedCallerUsername ?? 'Admin',
        );
      }
    } else {
      if (user.password.isNotEmpty && !isPasswordAlreadyHashed) {
        final randomSalt = generateRandomSalt();
        userMap['password'] = await hashPasswordAsync(user.password, salt: randomSalt, iterations: defaultIterations);
      }
    }

    await db.update(
      'users',
      userMap,
      where: 'id = ?',
      whereArgs: [user.id],
    );
  }

  /// Deletes a user dynamically preventing self-deletion, non-admin deletion, or deletion of the last admin.
  /// Enforces an unconditional database admin role check strictly by session/caller user ID
  /// (never relies on passed caller names and never skips when caller ID is omitted).
  Future<bool> deleteUser(int id, {int? currentUserId, String? currentUsername}) async {
    final db = await _dbService.database;

    // Reject session/caller ID mismatch
    if (_activeSessionUserId != null &&
        currentUserId != null &&
        currentUserId != _activeSessionUserId) {
      return false;
    }

    final effectiveCallerId = _activeSessionUserId ?? currentUserId;
    if (effectiveCallerId == null) {
      return false;
    }

    // 1. Prevent self-deletion
    if (id == effectiveCallerId) {
      return false;
    }

    // Unconditional DB role lookup strictly by caller ID
    final callerRows = await db.query('users', where: 'id = ?', whereArgs: [effectiveCallerId]);
    if (callerRows.isEmpty) {
      return false;
    }
    final caller = callerRows.first;
    final callerRole = (caller['role'] as String?)?.trim().toLowerCase();
    if (callerRole != 'admin') {
      return false;
    }

    final targetUser = await db.query('users', where: 'id = ?', whereArgs: [id]);
    if (targetUser.isEmpty) return false;

    final targetUsername = (targetUser.first['username'] as String?) ?? '';
    final targetRole = targetUser.first['role'] as String?;

    // 2. Prevent deleting the last remaining active Administrator
    if (targetRole == 'admin') {
      final remainingActiveAdmins = await countActiveUnlockedAdmins(excludingUserId: id);
      if (remainingActiveAdmins < 1) {
        return false; // Cannot delete the only remaining active and unlocked administrator
      }
    }

    final deletedRows = await db.delete('users', where: 'id = ?', whereArgs: [id]);
    if (deletedRows > 0) {
      await clearLockout(targetUsername);
      await setAccountSuspended(targetUsername, false);
      final auditUserName = (caller['username'] as String?) ?? 'Admin';
      await AuditService().logAction(
        action: AuditActionCode.userDeleted,
        actionCode: AuditActionCode.userDeleted,
        params: {'username': targetUsername, 'role': targetRole},
        dataType: 'Users',
        userName: auditUserName,
      );
      return true;
    }
    return false;
  }

  Future<bool> isAdmin(int userId) async {
    final db = await _dbService.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'users',
      columns: ['role'],
      where: 'id = ?',
      whereArgs: [userId],
    );
    if (maps.isEmpty) return false;
    return maps.first['role'] == 'admin';
  }

  Future<UserModel?> login(String username, String password) async {
    final cleanUsername = username.trim();
    final lowerUsername = cleanUsername.toLowerCase();

    // 0. Check account suspended state
    if (await isAccountSuspended(cleanUsername)) {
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
    if (await isAccountLocked(cleanUsername)) {
      final remainingMins = await getRemainingLockoutMinutes(cleanUsername);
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
      await hashPasswordAsync(password, salt: cleanUsername);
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

    final hashInfo = parseStoredHash(storedHash);

    if (hashInfo.isPbkdf2) {
      if (hashInfo.salt != null && hashInfo.salt!.isNotEmpty) {
        // Modern 4-part format with embedded salt token
        final candidate = await hashPasswordAsync(
          password,
          salt: hashInfo.salt,
          iterations: hashInfo.iterations,
          embedSalt: true,
        );
        if (verifyHash(candidate, storedHash)) {
          isMatch = true;
          needsUpgrade = hashInfo.needsUpgrade || (renameOldSalt != null && renameOldSalt.isNotEmpty);
        }
      } else {
        // Legacy 3-part PBKDF2 format (no embedded salt): salt was username or renameOldSalt
        final candidate = await hashPasswordAsync(
          password,
          salt: cleanUsername,
          iterations: hashInfo.iterations,
          embedSalt: false,
        );
        if (verifyHash(candidate, storedHash)) {
          isMatch = true;
          needsUpgrade = true;
        } else if (renameOldSalt != null && renameOldSalt.isNotEmpty) {
          final candidateWithOldSalt = await hashPasswordAsync(
            password,
            salt: renameOldSalt,
            iterations: hashInfo.iterations,
            embedSalt: false,
          );
          if (verifyHash(candidateWithOldSalt, storedHash)) {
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
    await clearLockout(lowerUsername);

    final updatedRow = Map<String, dynamic>.from(userRow);
    if (needsUpgrade) {
      // Lazy migration: re-hash and transparently upgrade database record to modern standard PBKDF2 (210,000 iterations + unique randomized salt)
      final newSalt = generateRandomSalt();
      final newHash = await hashPasswordAsync(
        password,
        salt: newSalt,
        iterations: defaultIterations,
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
        params: {'username': cleanUsername, 'iterations': defaultIterations},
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



  Future<void> resetUserPassword(
    String username,
    String newPassword, {
    String? performedByUsername,
    int? performedByUserId,
    String? salt,
  }) async {
    // Enforce password complexity validation prior to hashing
    final complexityError = validatePasswordComplexity(newPassword);
    if (complexityError != null) {
      throw ArgumentError(complexityError);
    }

    final db = await _dbService.database;

    // Verify performing caller identity and admin role strictly against database (no 'admin' string bypass)
    Map<String, dynamic>? caller;
    if (_activeSessionUserId != null ||
        performedByUserId != null ||
        (performedByUsername != null && performedByUsername.isNotEmpty)) {
      caller = await _requireAdmin(
        callerUserId: performedByUserId,
        callerUsername: performedByUsername,
      );
    }

    final verifiedCallerName = caller?['username'] as String?;

    // Default admin protection guard: only root admin can reset root admin
    if (username.toLowerCase() == 'admin' &&
        verifiedCallerName != null &&
        verifiedCallerName.toLowerCase() != 'admin') {
      throw StateError('${ServiceErrorCode.rootAdminSelfPasswordOnly}: Root admin password can only be reset from their own account.');
    }

    final effectiveSalt = (salt != null && salt.isNotEmpty)
        ? salt
        : generateRandomSalt();
    final hashed = await hashPasswordAsync(newPassword, salt: effectiveSalt, iterations: defaultIterations);

    // Compute force_password_change using the username-equals-password rule (case-insensitive, trimmed)
    // matching addUser and updateUser for non-default accounts
    final normalizedUsername = username.trim().toLowerCase();
    final isNonDefault = normalizedUsername != 'admin';
    final isUsernameEqualToPassword = normalizedUsername == newPassword.trim().toLowerCase();
    final forceChange = (isNonDefault && isUsernameEqualToPassword) ? 1 : 0;

    final count = await db.update(
      'users',
      {
        'password': hashed,
        'force_password_change': forceChange,
      },
      where: 'LOWER(username) = ?',
      whereArgs: [normalizedUsername],
    );

    if (count > 0) {
      // Clear any obsolete user_salt override in app_settings
      try {
        final targetRows = await db.query('users', where: 'LOWER(username) = ?', whereArgs: [username.toLowerCase().trim()]);
        if (targetRows.isNotEmpty) {
          final targetId = targetRows.first['id'];
          await db.delete('app_settings', where: 'key = ?', whereArgs: ['user_salt_$targetId']);
        }
      } catch (e) {
        AppLog.warning('Failed to delete obsolete user_salt on password reset: $e');
      }

      // Clear any active lockout and reset counters on administrative password reset
      await clearLockout(username);
      await AuditService().logAction(
        action: AuditActionCode.passwordResetByAdmin,
        actionCode: AuditActionCode.passwordResetByAdmin,
        params: {'username': username},
        dataType: 'SecurityAudit',
        userName: verifiedCallerName ?? 'Admin',
      );
    }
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

