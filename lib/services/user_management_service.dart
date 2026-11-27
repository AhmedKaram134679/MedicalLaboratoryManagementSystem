import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../models/user_model.dart';
import '../utils/service_localization.dart';
import 'app_log.dart';
import 'audit_service.dart';
import 'database_service.dart';
import 'lockout_service.dart';
import 'password_hasher.dart';
import 'user_auth_service.dart';

/// Handles user CRUD, admin role governance, active-admin counting, and administrative password resets.
class UserManagementService {
  final DatabaseService _dbService = DatabaseService();
  final UserAuthService _authService = UserAuthService();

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
      if (await LockoutService.isAccountSuspended(username)) {
        continue;
      }

      // 3. Check lockout state (failed login attempts lockout)
      if (await LockoutService.isAccountLocked(username)) {
        continue;
      }

      activeCount++;
    }

    return activeCount;
  }



  /// Verifies a user's current password directly against their stored database hash using [verifyHash].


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
    final caller = await _authService.requireAdmin(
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
    final complexityError = PasswordHasher.validatePasswordComplexity(user.password);
    if (complexityError != null) {
      throw ArgumentError(complexityError);
    }

    final userMap = user.toMap();
    // Derive password hash using compute() isolate with randomized salt and standardized iterations
    final randomSalt = PasswordHasher.generateRandomSalt();
    userMap['password'] = await PasswordHasher.hashPasswordAsync(user.password, salt: randomSalt, iterations: PasswordHasher.defaultIterations);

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



  Future<void> updateUser(
    UserModel user, {
    bool isPasswordAlreadyHashed = false,
    int? currentUserId,
    String? currentUsername,
    int? callerUserId,
    String? callerUsername,
  }) async {
    await UserAuthService.awaitSessionReady();

    // ignore: invalid_use_of_visible_for_testing_member
    if (UserAuthService.activeSessionUserId == null && !UserAuthService.allowCallerIdFallbackForTesting) {
      throw const SecurityException(
        'Authenticated user session is required to update user data.',
        code: ServiceErrorCode.authenticatedUserRequired,
      );
    }

    final effectiveCallerId = UserAuthService.activeSessionUserId ?? currentUserId ?? callerUserId;
    final effectiveCallerName = currentUsername ?? callerUsername;
    final db = await _dbService.database;
    final userMap = user.toMap();

    // Mandatory database identity & role verification (never skipped when caller is absent)
    if (effectiveCallerId == null) {
      throw const SecurityException('Authenticated user ID is required to update user data.', code: ServiceErrorCode.authenticatedUserRequired);
    }

    final caller = await _authService.verifyCaller(
      userId: currentUserId ?? callerUserId,
      username: effectiveCallerName,
      requireExists: true,
      requireActiveSession: true,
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
      final complexityError = PasswordHasher.validatePasswordComplexity(user.password);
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
          final randomSalt = PasswordHasher.generateRandomSalt();
          userMap['password'] = await PasswordHasher.hashPasswordAsync(user.password, salt: randomSalt, iterations: PasswordHasher.defaultIterations);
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
            final existingHashInfo = PasswordHasher.parseStoredHash(existingStoredHash);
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
          final existingHashInfo = PasswordHasher.parseStoredHash(existingStoredHash);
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
        final randomSalt = PasswordHasher.generateRandomSalt();
        userMap['password'] = await PasswordHasher.hashPasswordAsync(user.password, salt: randomSalt, iterations: PasswordHasher.defaultIterations);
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
    if (UserAuthService.activeSessionUserId != null &&
        currentUserId != null &&
        currentUserId != UserAuthService.activeSessionUserId) {
      return false;
    }

    final effectiveCallerId = UserAuthService.activeSessionUserId ?? currentUserId;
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
      await LockoutService.clearLockout(targetUsername);
      await LockoutService.setAccountSuspended(targetUsername, false);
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


  Future<void> resetUserPassword(
    String username,
    String newPassword, {
    String? performedByUsername,
    int? performedByUserId,
    String? salt,
  }) async {
    // Enforce password complexity validation prior to hashing
    final complexityError = PasswordHasher.validatePasswordComplexity(newPassword);
    if (complexityError != null) {
      throw ArgumentError(complexityError);
    }

    final db = await _dbService.database;

    // Verify performing caller identity and admin role strictly against database (no 'admin' string bypass)
    Map<String, dynamic>? caller;
    if (UserAuthService.activeSessionUserId != null ||
        performedByUserId != null ||
        (performedByUsername != null && performedByUsername.isNotEmpty)) {
      caller = await _authService.requireAdmin(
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
        : PasswordHasher.generateRandomSalt();
    final hashed = await PasswordHasher.hashPasswordAsync(newPassword, salt: effectiveSalt, iterations: PasswordHasher.defaultIterations);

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
      await LockoutService.clearLockout(username);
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
