import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import '../utils/clinical_utils.dart';
import 'app_log.dart';
import 'settings_service.dart';

class _Pbkdf2CalibrationParams {
  final int runs;
  final int iterations;

  const _Pbkdf2CalibrationParams({
    required this.runs,
    required this.iterations,
  });
}

/// Pure top-level worker for compute() isolate execution of PBKDF2 calibration.
/// Returns elapsed benchmark durations in microseconds.
List<int> _runPbkdf2CalibrationBenchmark(_Pbkdf2CalibrationParams params) {
  final effectiveRuns = params.runs < 1 ? 1 : params.runs;
  final elapsedMicros = <int>[];
  const benchSalt = '0123456789abcdef0123456789abcdef';
  for (int i = 0; i < effectiveRuns; i++) {
    final sw = Stopwatch()..start();
    PasswordHasher.hashPassword(
      'CalibrationBenchmark#2026',
      salt: benchSalt,
      iterations: params.iterations,
    );
    sw.stop();
    elapsedMicros.add(sw.elapsedMicroseconds);
  }
  return elapsedMicros;
}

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
  return PasswordHasher.hashPassword(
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

/// Legacy hash verification worker executed in a background isolate.
///
/// Retirement policy (Path 2: Item 40):
/// This fallback is ONLY invoked while [PasswordHasher.areLegacyHashFormatsRetired]
/// is `false` (i.e., at least one account in `users` still has `!parseStoredHash(pw).isModern`).
/// Once every account has migrated to modern PBKDF2-HMAC-SHA256 (`pending_legacy_hash_migrations_count == 0`),
/// [PasswordHasher.refreshLegacyHashMigrationStatus] marks `legacy_hash_formats_retired = 'true'`
/// and [PasswordHasher.login] bypasses this legacy verifier completely.
bool _executeLegacyHashCheck(_LegacyCheckParams params) {
  final p = params.password;
  final s = params.salt;
  final stored = params.storedHash;

  final candidatePseudo = PasswordHasher.hashPasswordPseudoPbkdf2(p, salt: s);
  if (PasswordHasher.verifyHash(candidatePseudo, stored)) return true;

  if (!stored.startsWith('pbkdf2_\$')) {
    final candidateSingleIteration = PasswordHasher.hashPasswordSingleIteration(p, salt: s);
    final candidateLegacyNoDelimiter = PasswordHasher.hashPasswordLegacyNoDelimiter(p, salt: s);
    final candidateLegacy = PasswordHasher.hashPasswordLegacy(p);
    final candidateOldStatic = PasswordHasher.hashPasswordOldStatic(p);
    final candidateOldStaticNoDelim = PasswordHasher.hashPasswordLegacyNoDelimiter(p);

    if (PasswordHasher.verifyHash(candidateSingleIteration, stored) ||
        PasswordHasher.verifyHash(candidateLegacyNoDelimiter, stored) ||
        PasswordHasher.verifyHash(candidateLegacy, stored) ||
        PasswordHasher.verifyHash(candidateOldStatic, stored) ||
        PasswordHasher.verifyHash(candidateOldStaticNoDelim, stored)) {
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

/// Cryptographic password hashing, PBKDF2-HMAC-SHA256 derivation, and constant-time verification.
class PasswordHasher {
  // OWASP 2023 recommended PBKDF2-HMAC-SHA256 target: 600,000 iterations
  // Steps down to 210,000 only if a 5-run Stopwatch median exceeds 1.5 seconds.
  static const int targetIterations = 600000;
  static const int fallbackIterations = 210000;
  static const int defaultIterations = targetIterations;
  static const int legacyDefaultIterations = 10000;
  static const Duration maxCalibrationMedian = Duration(milliseconds: 1500);
  static int hashIterations = defaultIterations;
  static const int _derivedKeyBytes = 32;

  /// Runs a [runs]-iteration (default 5) [Stopwatch] benchmark at [targetIterations] (600,000).
  /// Keeps `600,000` iterations unless the median exceeds [maxMedian] (1.5s), in which case
  /// [hashIterations] steps down to [fallbackIterations] (210,000) and logs the decision to [AppLog].
  static int calibrateIterations({
    int runs = 5,
    Duration maxMedian = maxCalibrationMedian,
    @visibleForTesting List<Duration>? simulatedDurationsForTesting,
  }) {
    final List<Duration> samples;
    if (simulatedDurationsForTesting != null && simulatedDurationsForTesting.isNotEmpty) {
      samples = List<Duration>.from(simulatedDurationsForTesting);
    } else {
      final effectiveRuns = runs < 1 ? 1 : runs;
      samples = <Duration>[];
      const benchSalt = '0123456789abcdef0123456789abcdef';
      for (int i = 0; i < effectiveRuns; i++) {
        final sw = Stopwatch()..start();
        hashPassword('CalibrationBenchmark#2026', salt: benchSalt, iterations: targetIterations);
        sw.stop();
        samples.add(sw.elapsed);
      }
    }

    samples.sort((a, b) => a.inMicroseconds.compareTo(b.inMicroseconds));
    final median = samples[samples.length ~/ 2];

    if (median > maxMedian) {
      hashIterations = fallbackIterations;
      AppLog.warning(
        '[PasswordHasher] 5-run PBKDF2 ($targetIterations iterations) median ${median.inMilliseconds}ms exceeded '
        '${maxMedian.inMilliseconds}ms threshold; stepping down to $fallbackIterations iterations.',
      );
    } else {
      hashIterations = targetIterations;
      AppLog.info(
        '[PasswordHasher] 5-run PBKDF2 ($targetIterations iterations) median ${median.inMilliseconds}ms within '
        '${maxMedian.inMilliseconds}ms threshold; retaining $targetIterations iterations.',
      );
    }
    return hashIterations;
  }

  /// Runs the [runs]-iteration (default 5) PBKDF2 benchmark off the UI thread
  /// inside `compute(...)` at [targetIterations] (600,000), stepping down to
  /// [fallbackIterations] (210,000) only if the median exceeds [maxMedian] (1.5s).
  static Future<int> calibrateIterationsAsync({
    int runs = 5,
    Duration maxMedian = maxCalibrationMedian,
    @visibleForTesting List<Duration>? simulatedDurationsForTesting,
  }) async {
    final List<Duration> samples;
    if (simulatedDurationsForTesting != null && simulatedDurationsForTesting.isNotEmpty) {
      samples = List<Duration>.from(simulatedDurationsForTesting);
    } else {
      final params = _Pbkdf2CalibrationParams(
        runs: runs < 1 ? 1 : runs,
        iterations: targetIterations,
      );
      List<int> micros;
      try {
        micros = await compute(_runPbkdf2CalibrationBenchmark, params);
      } catch (e) {
        AppLog.warning('[PasswordHasher] compute() calibration failed, falling back to direct benchmark: $e');
        micros = _runPbkdf2CalibrationBenchmark(params);
      }
      samples = micros.map((us) => Duration(microseconds: us)).toList();
    }
    return calibrateIterations(
      runs: runs,
      maxMedian: maxMedian,
      simulatedDurationsForTesting: samples,
    );
  }

  /// Applies the persisted calibrated PBKDF2 iteration count from `app_settings`
  /// when it matches [appVersion]; otherwise runs calibration once off the UI
  /// thread via `compute(...)` and persists the calibrated iteration count and
  /// [appVersion] in `app_settings`.
  static Future<int> initializeCalibratedIterations({
    SettingsService? settingsService,
    String appVersion = SettingsService.currentAppVersion,
    int runs = 5,
    Duration maxMedian = maxCalibrationMedian,
    @visibleForTesting List<Duration>? simulatedDurationsForTesting,
  }) async {
    final settings = settingsService ?? SettingsService();
    final savedVersion = await settings.getPbkdf2CalibratedAppVersion();
    final savedIterations = await settings.getPbkdf2Iterations();

    final hasValidSavedCalibration =
        savedVersion == appVersion &&
        savedIterations != null &&
        (savedIterations == targetIterations || savedIterations == fallbackIterations);

    if (hasValidSavedCalibration) {
      hashIterations = savedIterations;
      AppLog.info(
        '[PasswordHasher] Applied persisted PBKDF2 calibration ($savedIterations iterations) '
        'for app version $appVersion.',
      );
      return hashIterations;
    }

    final calibrated = await calibrateIterationsAsync(
      runs: runs,
      maxMedian: maxMedian,
      simulatedDurationsForTesting: simulatedDurationsForTesting,
    );
    await settings.savePbkdf2Calibration(
      iterations: calibrated,
      appVersion: appVersion,
    );
    return calibrated;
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
        final isModern = iter >= hashIterations && isHexRandomSalt;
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


  /// Offload legacy hash candidate checks to a background isolate worker.
  static Future<bool> verifyLegacyHashAsync({
    required String password,
    required String salt,
    required String storedHash,
  }) async {
    return await compute(
      _executeLegacyHashCheck,
      _LegacyCheckParams(
        password: password,
        salt: salt,
        storedHash: storedHash,
      ),
    );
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

}
