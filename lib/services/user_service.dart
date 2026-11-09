import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:crypto/crypto.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../models/user_model.dart';
import '../utils/clinical_utils.dart';
import 'database_service.dart';
import 'audit_service.dart';
import 'app_log.dart';

/// Top-level parameter container for PBKDF2 compute isolate offloading
class _Pbkdf2HashParams {
  final String password;
  final String? salt;
  final int iterations;
  final bool embedSalt;

  const _Pbkdf2HashParams({
    required this.password,
    this.salt,
    required this.iterations,
    this.embedSalt = true,
  });
}

/// Pure top-level worker for compute() isolate execution
String _executePbkdf2Hash(_Pbkdf2HashParams params) {
  return UserService.hashPassword(
    params.password,
    salt: params.salt,
    iterations: params.iterations,
    embedSalt: params.embedSalt,
  );
}

class _LegacyCheckParams {
  final String password;
  final String salt;
  final String storedHash;

  const _LegacyCheckParams({
    required this.password,
    required this.salt,
    required this.storedHash,
  });
}

bool _executeLegacyHashCheck(_LegacyCheckParams params) {
  final p = params.password;
  final s = params.salt;
  final stored = params.storedHash;

  final candidatePseudo = UserService.hashPasswordPseudoPbkdf2(p, salt: s);
  if (UserService.verifyHash(candidatePseudo, stored)) return true;

  if (!stored.startsWith('pbkdf2_\$')) {
    final candidateSingleIteration = UserService.hashPasswordSingleIteration(p, salt: s);
    final candidateLegacyNoDelimiter = UserService.hashPasswordLegacyNoDelimiter(p, salt: s);
    final candidateLegacy = UserService.hashPasswordLegacy(p);
    final candidateOldStatic = UserService.hashPasswordOldStatic(p);
    final candidateOldStaticNoDelim = UserService.hashPasswordLegacyNoDelimiter(p);

    if (UserService.verifyHash(candidateSingleIteration, stored) ||
        UserService.verifyHash(candidateLegacyNoDelimiter, stored) ||
        UserService.verifyHash(candidateLegacy, stored) ||
        UserService.verifyHash(candidateOldStatic, stored) ||
        UserService.verifyHash(candidateOldStaticNoDelim, stored)) {
      return true;
    }
  }
  return false;
}

/// Structured inspection details of a stored password hash
class StoredHashInfo {
  final bool isModern;
  final bool isPbkdf2;
  final int iterations;
  final String? salt;
  final String digest;
  final bool needsUpgrade;

  const StoredHashInfo({
    required this.isModern,
    required this.isPbkdf2,
    required this.iterations,
    required this.salt,
    required this.digest,
    required this.needsUpgrade,
  });
}

class UserService {
  final DatabaseService _dbService = DatabaseService();

  static const int defaultIterations = 210000;
  static const int legacyDefaultIterations = 10000;
  static int hashIterations = defaultIterations;
  static const int _derivedKeyBytes = 32;

  // Account Lockout Policy
  static const int maxFailedAttempts = 5;
  static const int initialLockoutMinutes = 15;
  static const int maxLockoutMinutes = 1440; // Upper bound ceiling: 24 hours (1,440 minutes)
  static const int maxLockoutMultiplier = maxLockoutMinutes ~/ initialLockoutMinutes; // 96x multiplier ceiling
  // In-memory cache backed by persistent app_settings storage for restarts: username -> _LockoutRecord
  static final Map<String, _LockoutRecord> _lockoutRegistry = {};
  // In-memory suspended accounts cache backed by persistent app_settings storage: lowercase username
  static final Set<String> _suspendedAccounts = {};

  // Password Recovery Rate Limiting & Throttling Policy
  static int maxRecoveryRequestsPerHour = 3;
  static int maxDeviceRecoveryRequestsPerHour = 5;
  static int deviceCooldownSeconds = 60;
  // In-memory throttling registries
  static final Map<String, List<DateTime>> _userRecoveryAttempts = {};
  static final Map<String, List<DateTime>> _deviceRecoveryAttempts = {};

  /// Clears in-memory lockout cache to simulate fresh application restarts (for testing)
  @visibleForTesting
  static void clearLockoutMemoryCacheForTesting() {
    _lockoutRegistry.clear();
  }

  /// Clears in-memory recovery rate limits and restores default thresholds (for testing)
  @visibleForTesting
  static void clearRecoveryRateLimits() {
    _userRecoveryAttempts.clear();
    _deviceRecoveryAttempts.clear();
    maxRecoveryRequestsPerHour = 3;
    maxDeviceRecoveryRequestsPerHour = 5;
    deviceCooldownSeconds = 60;
  }

  /// Generates a cryptographically secure random salt of [length] bytes (default 16 bytes = 32 hex chars)
  static String generateRandomSalt([int length = 16]) {
    final random = Random.secure();
    final bytes = List<int>.generate(length, (_) => random.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  /// Validates password complexity against system policy:
  /// - Minimum 8 characters
  /// - Cannot be 'admin'
  static String? validatePasswordComplexity(String password) =>
      ClinicalUtils.validatePasswordComplexity(password);

  /// Parses and inspects stored hash format: modern 4-part, legacy 3-part PBKDF2, or legacy single-iteration
  static StoredHashInfo parseStoredHash(String storedHash) {
    if (storedHash.startsWith('pbkdf2_\$')) {
      final parts = storedHash.split('\$');
      // Format 1: Modern 4-part: ['pbkdf2_', 'i<iterations>', '<salt>', '<digest>']
      if (parts.length >= 4) {
        final iterStr = parts[1].startsWith('i') ? parts[1].substring(1) : parts[1];
        final iter = int.tryParse(iterStr) ?? defaultIterations;
        final salt = parts[2];
        final digest = parts[3];
        final isHexRandomSalt = salt.length >= 32 && RegExp(r'^[0-9a-fA-F]{32,}$').hasMatch(salt);
        final isModern = iter >= defaultIterations && isHexRandomSalt;
        return StoredHashInfo(
          isModern: isModern,
          isPbkdf2: true,
          iterations: iter,
          salt: salt,
          digest: digest,
          needsUpgrade: !isModern,
        );
      }
      // Format 2: Legacy 3-part: ['pbkdf2_', 'i<iterations>', '<digest>']
      if (parts.length == 3) {
        final iterStr = parts[1].startsWith('i') ? parts[1].substring(1) : parts[1];
        final iter = int.tryParse(iterStr) ?? legacyDefaultIterations;
        final digest = parts[2];
        return StoredHashInfo(
          isModern: false,
          isPbkdf2: true,
          iterations: iter,
          salt: null,
          digest: digest,
          needsUpgrade: true,
        );
      }
    }

    // Format 3: Legacy single-iteration (64-char hex) or pseudo-PBKDF2
    return StoredHashInfo(
      isModern: false,
      isPbkdf2: false,
      iterations: 1,
      salt: null,
      digest: storedHash,
      needsUpgrade: true,
    );
  }

  /// Standard PBKDF2-HMAC-SHA256 key derivation with per-user salt token (embedded in 4-part format by default)
  static String hashPassword(
    String password, {
    String? salt,
    int? iterations,
    bool embedSalt = true,
  }) {
    final effectiveIterations = iterations ?? hashIterations;
    final String effectiveSalt;
    if (salt != null && salt.isNotEmpty) {
      effectiveSalt = salt.toLowerCase().trim();
    } else {
      effectiveSalt = generateRandomSalt();
    }

    final saltBytes = utf8.encode(effectiveSalt);
    final passwordBytes = utf8.encode(password);

    // Standard PBKDF2-HMAC-SHA256 derivation:
    // U_1 = PRF(Password, Salt || INT_32_BE(1))
    // U_k = PRF(Password, U_{k-1})
    // F = U_1 ^ U_2 ^ ... ^ U_c
    final hmac = Hmac(sha256, passwordBytes);
    final initialBlock = <int>[...saltBytes, 0, 0, 0, 1];
    var u = hmac.convert(initialBlock).bytes;
    final f = List<int>.from(u);

    for (int i = 1; i < effectiveIterations; i++) {
      u = hmac.convert(u).bytes;
      for (int k = 0; k < f.length; k++) {
        f[k] ^= u[k];
      }
    }

    final derivedBytes = f.sublist(0, _derivedKeyBytes);
    final hexDigest = derivedBytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    if (embedSalt) {
      return 'pbkdf2_\$i$effectiveIterations\$$effectiveSalt\$$hexDigest';
    } else {
      return 'pbkdf2_\$i$effectiveIterations\$$hexDigest';
    }
  }

  /// Offload PBKDF2 cryptographic derivations via compute() to prevent UI thread freezing
  static Future<String> hashPasswordAsync(
    String password, {
    String? salt,
    int? iterations,
    bool embedSalt = true,
  }) async {
    return await compute(
      _executePbkdf2Hash,
      _Pbkdf2HashParams(
        password: password,
        salt: salt,
        iterations: iterations ?? hashIterations,
        embedSalt: embedSalt,
      ),
    );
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
          throw StateError('لا يمكن تعطيل حساب المشرف النشط الأخير في النظام');
        }
      }
      _suspendedAccounts.add(key);
      await db.insert(
        'app_settings',
        {'key': 'suspended_$key', 'value': 'true'},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await AuditService().logAction(
        action: 'تعطيل حساب المستخدم "$username"',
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
        action: 'إلغاء تعطيل حساب المستخدم "$username"',
        dataType: 'Authentication',
        userName: effectiveAuditUser,
      );
    }
  }

  /// Clears in-memory suspended accounts cache (for testing)
  @visibleForTesting
  static void clearSuspendedCache() {
    _suspendedAccounts.clear();
  }

  /// Counts active and unlocked administrators, excluding suspended accounts,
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

  /// Constant-time digest comparison to prevent timing attacks
  static bool verifyHash(String calculated, String stored) {
    if (calculated.length != stored.length) return false;
    int diff = 0;
    for (int i = 0; i < calculated.length; i++) {
      diff |= calculated.codeUnitAt(i) ^ stored.codeUnitAt(i);
    }
    return diff == 0;
  }

  /// Verifies a candidate plaintext [password] against a [storedHash] using constant-time [verifyHash].
  /// Does NOT increment failed login attempt counters or affect lockout state.
  static Future<bool> verifyPasswordDirectly(
    String password,
    String storedHash, {
    String? username,
    String? saltOverride,
  }) async {
    if (storedHash.isEmpty) return false;

    final hashInfo = parseStoredHash(storedHash);
    if (hashInfo.isPbkdf2) {
      if (hashInfo.salt != null && hashInfo.salt!.isNotEmpty) {
        final candidate = await hashPasswordAsync(
          password,
          salt: hashInfo.salt,
          iterations: hashInfo.iterations,
          embedSalt: true,
        );
        if (verifyHash(candidate, storedHash)) {
          return true;
        }
      } else if (username != null && username.isNotEmpty) {
        final candidate = await hashPasswordAsync(
          password,
          salt: username.trim(),
          iterations: hashInfo.iterations,
          embedSalt: false,
        );
        if (verifyHash(candidate, storedHash)) {
          return true;
        }
        if (saltOverride != null && saltOverride.isNotEmpty) {
          final candidateOverride = await hashPasswordAsync(
            password,
            salt: saltOverride,
            iterations: hashInfo.iterations,
            embedSalt: false,
          );
          if (verifyHash(candidateOverride, storedHash)) {
            return true;
          }
        }
      }
    }

    final legacyMatch = await compute(
      _executeLegacyHashCheck,
      _LegacyCheckParams(
        password: password,
        salt: username?.trim() ?? '',
        storedHash: storedHash,
      ),
    );
    if (legacyMatch) return true;

    if (saltOverride != null && saltOverride.trim().isNotEmpty) {
      final legacyMatchOverride = await compute(
        _executeLegacyHashCheck,
        _LegacyCheckParams(
          password: password,
          salt: saltOverride.trim(),
          storedHash: storedHash,
        ),
      );
      if (legacyMatchOverride) return true;
    }

    return false;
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

  /// Single iteration SHA-256 with delimiter (used in previous format)
  static String hashPasswordSingleIteration(String password, {String? salt}) {
    final effectiveSalt = (salt != null && salt.isNotEmpty)
        ? salt.toLowerCase().trim()
        : 'mlms_secure_salt_2026';
    final bytes = utf8.encode('$password::$effectiveSalt');
    return sha256.convert(bytes).toString();
  }

  /// Legacy pseudo-PBKDF2 format (sha256 initial + HMAC stretch with salt as key)
  static String hashPasswordPseudoPbkdf2(String password, {String? salt, int iterations = legacyDefaultIterations}) {
    final effectiveSalt = (salt != null && salt.isNotEmpty)
        ? salt.toLowerCase().trim()
        : 'mlms_secure_salt_2026';
    
    var currentBytes = utf8.encode('$password::$effectiveSalt');
    var digest = sha256.convert(currentBytes);

    final hmacKey = utf8.encode(effectiveSalt);
    final hmac = Hmac(sha256, hmacKey);
    for (int i = 1; i < iterations; i++) {
      digest = hmac.convert(digest.bytes);
    }

    return 'pbkdf2_\$i$iterations\$${digest.toString()}';
  }

  /// Legacy static salt hashing used in previous builds
  static String hashPasswordLegacy(String password) {
    final bytes = utf8.encode('$password::mlms_salt_${password.length}_dynamic');
    return sha256.convert(bytes).toString();
  }

  /// Old fallback static salt
  static String hashPasswordOldStatic(String password) {
    final bytes = utf8.encode('$password::mlms_secure_salt_2026');
    return sha256.convert(bytes).toString();
  }

  /// Legacy formula without delimiter: sha256(password + salt)
  static String hashPasswordLegacyNoDelimiter(String password, {String? salt}) {
    final effectiveSalt = (salt != null && salt.isNotEmpty)
        ? salt.toLowerCase().trim()
        : 'mlms_secure_salt_2026';
    final bytes = utf8.encode('$password$effectiveSalt');
    return sha256.convert(bytes).toString();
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

    // Verify caller credentials against DB if provided
    Map<String, dynamic>? caller;
    if (effectiveCallerId != null || effectiveCallerName != null) {
      caller = await verifyCaller(
        userId: effectiveCallerId,
        username: effectiveCallerName,
        requireExists: effectiveCallerId != null,
      );
    }
    final auditUser = caller?['username'] as String? ?? effectiveCallerName ?? 'Admin';

    // Check for case-insensitive duplicate username
    final existing = await db.query(
      'users',
      where: 'LOWER(username) = ?',
      whereArgs: [normalizedUsername],
    );
    if (existing.isNotEmpty) {
      throw ArgumentError('اسم المستخدم "${user.username}" مسجل بالفعل في النظام (غير حساس لحالة الأحرف).');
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
      action: 'إضافة مستخدم جديد: "${user.username}" بصلاحية "${user.role}"',
      dataType: 'Users',
      userName: auditUser,
    );
    return id;
  }

  /// Verifies caller identity against SQLite database.
  /// Throws [SecurityException] if caller is not found (when [requireExists] is true) or if caller ID and username conflict.
  Future<Map<String, dynamic>?> verifyCaller({
    int? userId,
    String? username,
    bool requireExists = false,
    DatabaseExecutor? txn,
  }) async {
    final db = txn ?? await _dbService.database;
    Map<String, dynamic>? userRow;

    if (userId != null) {
      final rows = await db.query('users', where: 'id = ?', whereArgs: [userId]);
      if (rows.isNotEmpty) {
        userRow = rows.first;
      } else if (requireExists) {
        throw SecurityException('معرف المستخدم المتصل ($userId) غير مسجل في قاعدة البيانات.');
      }
    }

    if (username != null && username.trim().isNotEmpty) {
      final cleanName = username.trim().toLowerCase();
      if (userRow != null) {
        final dbName = (userRow['username'] as String?)?.toLowerCase().trim();
        if (dbName != cleanName) {
          throw SecurityException('تعارض أمني: معرف المستخدم ($userId) لا يتطابق مع اسم المستخدم المقدم ("$username").');
        }
      } else {
        final rows = await db.query('users', where: 'LOWER(username) = ?', whereArgs: [cleanName]);
        if (rows.isNotEmpty) {
          userRow = rows.first;
        } else if (requireExists) {
          throw SecurityException('المستخدم المتصل ("$username") غير مسجل في قاعدة البيانات.');
        }
      }
    }

    return userRow;
  }

  Future<void> updateUser(
    UserModel user, {
    bool isPasswordAlreadyHashed = false,
    int? currentUserId,
    String? currentUsername,
    int? callerUserId,
    String? callerUsername,
  }) async {
    final effectiveCallerId = currentUserId ?? callerUserId;
    final effectiveCallerName = currentUsername ?? callerUsername;
    final db = await _dbService.database;
    final userMap = user.toMap();

    // Verify caller credentials against DB if provided
    Map<String, dynamic>? caller;
    if (effectiveCallerId != null || effectiveCallerName != null) {
      caller = await verifyCaller(
        userId: effectiveCallerId,
        username: effectiveCallerName,
        requireExists: effectiveCallerId != null,
      );
    }
    final verifiedCallerUsername = caller?['username'] as String? ?? effectiveCallerName;
    final verifiedCallerRole = caller?['role'] as String?;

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
          throw StateError('لا يمكن تعديل اسم المستخدم الخاص بالمشرف الرئيسي (admin)');
        }
        // Prevent role downgrade of root admin
        if (user.role != 'admin') {
          throw StateError('لا يمكن تعديل أو تخفيض صلاحيات المشرف الرئيسي (admin)');
        }
        // Prevent non-root admin from changing root admin password
        if (verifiedCallerUsername != null && verifiedCallerUsername.toLowerCase().trim() != 'admin') {
          if (user.password.isNotEmpty && !isPasswordAlreadyHashed) {
            throw StateError('لا يمكن تغيير كلمة مرور المشرف الرئيسي إلا بواسطة الحساب نفسه');
          }
        }
      }

      // Role modification guard: only admin can modify user roles
      if (caller != null && verifiedCallerRole != 'admin' && existingRole != user.role) {
        throw const SecurityException('غير مصرح: تعديل صلاحيات المستخدمين مقتصر على المشرف (Admin)');
      }

      // Check if user is being downgraded from admin
      if (existingRole == 'admin' && user.role != 'admin') {
        if (caller != null && verifiedCallerRole != 'admin') {
          throw const SecurityException('فقط المشرف يمكنه تعديل أو تخفيض صلاحيات المشرفين');
        }
        final remainingActiveAdmins = await countActiveUnlockedAdmins(excludingUserId: user.id);
        if (remainingActiveAdmins < 1) {
          throw StateError('لا يمكن تخفيض صلاحية المشرف الأخير في النظام');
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
          throw ArgumentError('اسم المستخدم "${user.username}" مسجل بالفعل لمستخدم آخر (غير حساس لحالة الأحرف).');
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
          action: 'تعديل اسم المستخدم من "$existingUsername" إلى "${user.username}"',
          dataType: 'Users',
          userName: verifiedCallerUsername ?? 'Admin',
        );
      }
      if (existingRole != user.role) {
        await AuditService().logAction(
          action: 'تعديل صلاحية المستخدم "${user.username}" من "$existingRole" إلى "${user.role}"',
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

  /// Deletes a user dynamically preventing self-deletion, non-admin deletion of root admin, or deletion of the last admin
  Future<bool> deleteUser(int id, {int? currentUserId, String? currentUsername}) async {
    final db = await _dbService.database;

    // 1. Prevent self-deletion
    if (currentUserId != null && id == currentUserId) {
      return false;
    }

    // Verify caller credentials against DB if provided
    final caller = await verifyCaller(
      userId: currentUserId,
      username: currentUsername,
      requireExists: currentUserId != null,
    );

    // If caller was verified from DB, also check self-deletion against verified caller ID or username
    if (caller != null) {
      final callerId = caller['id'] as int?;
      if (callerId != null && callerId == id) {
        return false;
      }
    }

    final targetUser = await db.query('users', where: 'id = ?', whereArgs: [id]);
    if (targetUser.isEmpty) return false;

    final targetUsername = (targetUser.first['username'] as String?) ?? '';
    final targetRole = targetUser.first['role'] as String?;
    final callerRole = caller?['role'] as String?;

    // If caller is verified from DB and is not an admin, block deletion of other users
    if (caller != null && callerRole != 'admin') {
      return false;
    }

    // 2. Prevent deleting the last remaining active Administrator
    if (targetRole == 'admin') {
      final remainingActiveAdmins = await countActiveUnlockedAdmins(excludingUserId: id);
      if (remainingActiveAdmins < 1) {
        return false; // Cannot delete the only remaining active and unlocked administrator
      }
    }

    // 3. Immutability guard for the default 'admin' account:
    // Can only be deleted by another verified user holding the 'admin' role
    if (targetUsername.toLowerCase() == 'admin') {
      if (callerRole != 'admin') {
        return false;
      }
    }

    final deletedRows = await db.delete('users', where: 'id = ?', whereArgs: [id]);
    if (deletedRows > 0) {
      await clearLockout(targetUsername);
      await setAccountSuspended(targetUsername, false);
      final auditUserName = caller?['username'] as String? ?? currentUsername ?? 'Admin';
      await AuditService().logAction(
        action: 'حذف المستخدم "$targetUsername" ذو الصلاحية "$targetRole"',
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
        action: 'محاولة تسجيل دخول مرفوضة لحساب معطل: "$cleanUsername"',
        dataType: 'Authentication',
        userName: cleanUsername,
      );
      throw const AccountSuspendedException();
    }

    // 1. Check account lockout state (persisted in DB/memory)
    if (await isAccountLocked(cleanUsername)) {
      final remainingMins = await getRemainingLockoutMinutes(cleanUsername);
      await AuditService().logAction(
        action: 'محاولة تسجيل دخول مرفوضة لحساب مقفل مؤقتاً: "$cleanUsername" (متبقي $remainingMins دقيقة)',
        dataType: 'Authentication',
        userName: cleanUsername,
      );
      throw AccountLockedException(
        'تم قفل هذا الحساب مؤقتاً بسبب تكرار محاولات الدخول الخاطئة. يرجى الانتظار $remainingMins دقيقة قبل المحاولة مجدداً.',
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
      // Lazy-evaluation: offload pseudo-PBKDF2 and legacy candidates to background isolate worker
      final legacyMatch = await compute(
        _executeLegacyHashCheck,
        _LegacyCheckParams(
          password: password,
          salt: cleanUsername,
          storedHash: storedHash,
        ),
      );
      if (legacyMatch) {
        isMatch = true;
        needsUpgrade = true;
      } else if (renameOldSalt != null && renameOldSalt.isNotEmpty) {
        final legacyMatchOldSalt = await compute(
          _executeLegacyHashCheck,
          _LegacyCheckParams(
            password: password,
            salt: renameOldSalt,
            storedHash: storedHash,
          ),
        );
        if (legacyMatchOldSalt) {
          isMatch = true;
          needsUpgrade = true;
        }
      }
    }

    if (!isMatch) {
      await _recordFailedLoginAttempt(cleanUsername);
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
        action: 'ترقية تجزئة كلمة المرور للمستخدم "$cleanUsername" إلى معيار PBKDF2 الحديث ($defaultIterations تكرار)',
        dataType: 'SecurityAudit',
        userName: cleanUsername,
      );
      updatedRow['password'] = newHash;
    }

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

  /// Records a failed login attempt (exposed for tests)
  @visibleForTesting
  static Future<void> recordFailedLogin(String username) => _recordFailedLoginAttempt(username);

  /// Returns the current lockout multiplier for an account (exposed for tests)
  @visibleForTesting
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
        action: 'قفل أمني للحساب "$username" بعد ${record.failedAttempts} محاولات دخول فاشلة متتالية لمدة ${lockoutDuration.inMinutes} دقيقة',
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
        action: 'فشل محاولة تسجيل دخول للحساب "$username" (المحاولة ${record.failedAttempts} من $maxFailedAttempts)',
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
        action: 'إلغاء القفل الأمني لحساب المستخدم "$username"',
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
      action: 'طلب إلغاء قفل الحساب للمستخدم "$cleanUsername"',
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
          'يرجى الانتظار $waitSec ثانية قبل إرسال طلب جديد من هذا الجهاز.',
          remainingMinutes: (waitSec / 60).ceil(),
        );
      }
    }

    // 2. Per-device hourly request cap check
    if (deviceAttempts.length >= maxDeviceRecoveryRequestsPerHour) {
      final oldestAttempt = deviceAttempts.first;
      final remainingMins = 60 - now.difference(oldestAttempt).inMinutes;
      throw PasswordRecoveryRateLimitException(
        'تم تجاوز الحد الأقصى لطلبات استعادة كلمة المرور من هذا الجهاز ($maxDeviceRecoveryRequestsPerHour طلبات في الساعة). يرجى الانتظار $remainingMins دقيقة.',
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
        'يوجد طلب استعادة كلمة مرور معلق بالفعل لهذا الحساب لدى إدارة المختبر.',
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
        'تم تجاوز الحد الأقصى المسموح به لطلبات استعادة كلمة المرور لهذا الحساب ($maxRecoveryRequestsPerHour طلبات في الساعة). يرجى الانتظار $remainingMins دقيقة.',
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
      action: 'طلب استعادة كلمة مرور للمستخدم "$cleanUsername"',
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

    final caller = await verifyCaller(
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
      action: 'طلب إلغاء اعتماد نتيجة الفحص "$cleanTestName" (رقم #$patientTestId)',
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
    final caller = await verifyCaller(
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
          ? '$existingDetails | سبب الرفض: $cleanReason'
          : 'سبب الرفض: $cleanReason';
    }

    await db.update(
      'admin_requests',
      updateData,
      where: 'id = ?',
      whereArgs: [requestId],
    );

    final reasonSuffix = (rejectionReason != null && rejectionReason.trim().isNotEmpty)
        ? ' (سبب الرفض: ${rejectionReason.trim()})'
        : '';

    await AuditService().logAction(
      action: 'تحديث حالة الطلب #$requestId ($reqType للمستخدم "$targetUser") إلى: $status$reasonSuffix',
      dataType: 'AdminRequests',
      userName: verifiedUserName,
    );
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

    // Verify performing caller identity and permissions against database
    Map<String, dynamic>? caller;
    if (performedByUserId != null || (performedByUsername != null && performedByUsername.isNotEmpty)) {
      caller = await verifyCaller(
        userId: performedByUserId,
        username: performedByUsername,
        requireExists: performedByUserId != null || (performedByUsername != null && performedByUsername.toLowerCase() != 'admin'),
      );

      // If caller exists in DB, ensure caller has admin role
      if (caller != null) {
        final callerRole = caller['role'] as String?;
        if (callerRole != 'admin') {
          throw const SecurityException('فقط المشرف (Admin) يمكنه إعادة تعيين كلمات المرور للمستخدمين');
        }
      } else if (performedByUsername != null && performedByUsername.toLowerCase() != 'admin') {
        // Caller claimed a non-default username that does not exist in the database
        throw SecurityException('المستخدم القائم بالعملية ("$performedByUsername") غير مسجل في قاعدة البيانات');
      }
    }

    final verifiedCallerName = caller?['username'] as String? ?? performedByUsername;

    // Default admin protection guard: only root admin can reset root admin
    if (username.toLowerCase() == 'admin' &&
        verifiedCallerName != null &&
        verifiedCallerName.toLowerCase() != 'admin') {
      throw StateError('لا يمكن إعادة تعيين كلمة مرور المشرف الرئيسي إلا من حسابه الخاص');
    }

    final effectiveSalt = (salt != null && salt.isNotEmpty)
        ? salt
        : generateRandomSalt();
    final hashed = await hashPasswordAsync(newPassword, salt: effectiveSalt, iterations: defaultIterations);
    final count = await db.update(
      'users',
      {
        'password': hashed,
        'force_password_change': 0,
      },
      where: 'LOWER(username) = ?',
      whereArgs: [username.toLowerCase().trim()],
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
        action: 'إعادة تعيين كلمة المرور للمستخدم "$username" وإلغاء أي قفل أمني نشط',
        dataType: 'SecurityAudit',
        userName: verifiedCallerName ?? 'Admin',
      );
    }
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
  final String message;
  final int remainingMinutes;

  AccountLockedException(this.message, {required this.remainingMinutes});

  @override
  String toString() => message;
}

/// Thrown when an unauthorized caller or identity spoofing is detected
class SecurityException implements Exception {
  final String message;
  const SecurityException(this.message);

  @override
  String toString() => 'SecurityException: $message';
}

/// Thrown when an account has been suspended administratively
class AccountSuspendedException implements Exception {
  final String message;
  const AccountSuspendedException([this.message = 'هذا الحساب معطل حالياً من قبل الإدارة. يرجى مراجعة المسؤول.']);

  @override
  String toString() => message;
}

/// Thrown when password recovery requests exceed rate limits, caps, or device throttle thresholds
class PasswordRecoveryRateLimitException implements Exception {
  final String message;
  final int remainingMinutes;
  final bool hasPendingRequest;

  const PasswordRecoveryRateLimitException(
    this.message, {
    this.remainingMinutes = 0,
    this.hasPendingRequest = false,
  });

  @override
  String toString() => message;
}
