import 'package:flutter/foundation.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../models/user_model.dart';
import 'lockout_service.dart';
import 'password_hasher.dart';
import 'recovery_request_service.dart';
import 'user_auth_service.dart';
import 'user_management_service.dart';

export 'lockout_service.dart';
export 'password_hasher.dart';
export 'recovery_request_service.dart';
export 'user_auth_service.dart';
export 'user_management_service.dart';

/// Public facade preserving 100% backward compatibility while delegating to
/// [UserAuthService], [UserManagementService], [PasswordHasher], [LockoutService],
/// and [RecoveryRequestService].
class UserService {
  final UserAuthService _authService = UserAuthService();
  final UserManagementService _managementService = UserManagementService();
  final RecoveryRequestService _recoveryService = RecoveryRequestService();

  // --- Session & Auth delegates (UserAuthService) ---
  static int? get activeSessionUserId => UserAuthService.activeSessionUserId;

  static void setActiveSessionUserId(int? userId) =>
      UserAuthService.setActiveSessionUserId(userId);

  static void registerSessionRestorer(Future<void> Function()? restorer) =>
      UserAuthService.registerSessionRestorer(restorer);

  static Future<void> awaitSessionReady() => UserAuthService.awaitSessionReady();

  /// Guarded internal accessor; guaranteed `false` in release/profile builds
  /// and outside Flutter test execution.
  static bool get isCallerIdFallbackAllowed => UserAuthService.isCallerIdFallbackAllowed;

  @visibleForTesting
  static bool get allowCallerIdFallbackForTesting => UserAuthService.isCallerIdFallbackAllowed;

  @visibleForTesting
  static set allowCallerIdFallbackForTesting(bool value) {
    // ignore: invalid_use_of_visible_for_testing_member
    UserAuthService.allowCallerIdFallbackForTesting = value;
  }

  static const String keyPendingLegacyHashesCount = UserAuthService.keyPendingLegacyHashesCount;
  static const String keyLegacyHashesRetired = UserAuthService.keyLegacyHashesRetired;

  Future<int> countAccountsNeedingHashUpgrade({DatabaseExecutor? txn}) =>
      _authService.countAccountsNeedingHashUpgrade(txn: txn);

  Future<int> refreshLegacyHashMigrationStatus({DatabaseExecutor? txn}) =>
      _authService.refreshLegacyHashMigrationStatus(txn: txn);

  Future<bool> areLegacyHashFormatsRetired({DatabaseExecutor? txn}) =>
      _authService.areLegacyHashFormatsRetired(txn: txn);

  Future<bool> verifyUserPassword(String username, String password) =>
      _authService.verifyUserPassword(username, password);

  Future<Map<String, dynamic>?> verifyCaller({
    int? userId,
    String? username,
    bool requireExists = false,
    bool requireActiveSession = false,
    DatabaseExecutor? txn,
  }) =>
      _authService.verifyCaller(
        userId: userId,
        username: username,
        requireExists: requireExists,
        requireActiveSession: requireActiveSession,
        txn: txn,
      );

  Future<UserModel?> login(String username, String password) =>
      _authService.login(username, password);

  // --- PasswordHasher delegates ---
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

  // --- LockoutService delegates ---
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

  // --- RecoveryRequestService delegates ---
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

  // --- UserManagementService delegates ---
  Future<int> countActiveUnlockedAdmins({int? excludingUserId}) =>
      _managementService.countActiveUnlockedAdmins(excludingUserId: excludingUserId);

  Future<void> clearForcePasswordChange(int userId) =>
      _managementService.clearForcePasswordChange(userId);

  Future<List<UserModel>> getAllUsers() => _managementService.getAllUsers();

  Future<int> addUser(
    UserModel user, {
    int? currentUserId,
    String? currentUsername,
    int? callerUserId,
    String? callerUsername,
  }) =>
      _managementService.addUser(
        user,
        currentUserId: currentUserId,
        currentUsername: currentUsername,
        callerUserId: callerUserId,
        callerUsername: callerUsername,
      );

  Future<void> updateUser(
    UserModel user, {
    bool isPasswordAlreadyHashed = false,
    int? currentUserId,
    String? currentUsername,
    int? callerUserId,
    String? callerUsername,
  }) =>
      _managementService.updateUser(
        user,
        isPasswordAlreadyHashed: isPasswordAlreadyHashed,
        currentUserId: currentUserId,
        currentUsername: currentUsername,
        callerUserId: callerUserId,
        callerUsername: callerUsername,
      );

  Future<bool> deleteUser(int id, {int? currentUserId, String? currentUsername}) =>
      _managementService.deleteUser(
        id,
        currentUserId: currentUserId,
        currentUsername: currentUsername,
      );

  Future<bool> isAdmin(int userId) => _managementService.isAdmin(userId);

  Future<void> resetUserPassword(
    String username,
    String newPassword, {
    String? performedByUsername,
    int? performedByUserId,
    String? salt,
  }) =>
      _managementService.resetUserPassword(
        username,
        newPassword,
        performedByUsername: performedByUsername,
        performedByUserId: performedByUserId,
        salt: salt,
      );
}
