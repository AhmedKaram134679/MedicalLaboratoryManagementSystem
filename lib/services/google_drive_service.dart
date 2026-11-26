import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart' hide Hmac;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:googleapis_auth/auth_io.dart';
import 'package:lab_managment_system/services/database_service.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'audit_service.dart';
import 'settings_service.dart';
import '../utils/service_localization.dart';
import 'app_log.dart';

class GoogleDriveService {
  final SettingsService _settingsService = SettingsService();

  // Categorized diagnostic error codes for structured AppLog tracking
  static const String errKeyRead = 'GDRIVE_KEY_READ_ERROR';
  static const String errKeyWrite = 'GDRIVE_KEY_WRITE_ERROR';
  static const String errEncrypt = 'GDRIVE_ENCRYPT_ERROR';
  static const String errDecrypt = 'GDRIVE_DECRYPT_ERROR';
  static const String errCipherLength = 'GDRIVE_CIPHERTEXT_LENGTH_INVALID';
  static const String errTamperDetected = 'GDRIVE_TAMPER_DETECTED';
  static const String errLegacyFormat = 'GDRIVE_LEGACY_XOR_DETECTED';
  static const String errUnrecognizedFormat = 'GDRIVE_UNRECOGNIZED_FORMAT';
  static const String errStorageRead = 'GDRIVE_STORAGE_READ_ERROR';
  static const String errStorageParse = 'GDRIVE_STORAGE_PARSE_WARNING';
  static const String errStorageWrite = 'GDRIVE_STORAGE_WRITE_ERROR';
  static const String errTokenRefresh = 'GDRIVE_TOKEN_REFRESH_ERROR';
  static const String errAuth = 'GDRIVE_AUTH_ERROR';
  static const String errFolderAccess = 'GDRIVE_FOLDER_ACCESS_ERROR';

  // These should ideally be provided by the user or hardcoded if the app has its own project
  static const String _clientIdKey = 'gdrive_client_id';
  static const String _clientSecretKey = 'gdrive_client_secret';
  static const String _refreshTokenKey = 'gdrive_refresh_token';
  static const String _folderIdKey = 'gdrive_backup_folder_id';

  final _scopes = [drive.DriveApi.driveFileScope];

  // Secure encryption key derivation for legacy vault v2 decryption
  static List<int> get _derivedEncryptionKey {
    return sha256.convert(utf8.encode('MLMS_GDrive_Secret_Vault_Key_2026!')).bytes;
  }

  static List<int> get _derivedHmacKey {
    return sha256.convert(utf8.encode('MLMS_GDrive_Secret_HMAC_Key_2026!')).bytes;
  }

  static const String _vaultMasterKeyStorageKey = 'mlms_gdrive_vault_master_key_v3';
  static FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  static List<int>? _mockInstallationKey;
  static List<int>? _cachedInstallationKey;

  /// Override or reset the installation vault key (useful in unit testing)
  static void setMockInstallationKey(List<int>? key) {
    _mockInstallationKey = key;
    _cachedInstallationKey = key;
  }

  /// Override the FlutterSecureStorage instance (useful in unit testing)
  static void setSecureStorageForTesting(FlutterSecureStorage storage) {
    _secureStorage = storage;
  }

  /// Reset any in-memory cached keys
  static void clearCachedInstallationKey() {
    _cachedInstallationKey = null;
    _mockInstallationKey = null;
  }

  /// Retrieve or generate an authentic 256-bit randomized installation master key via FlutterSecureStorage.
  /// Throws [VaultKeyPersistenceException] if reading or persisting the key fails, halting operations.
  static Future<List<int>> getOrCreateInstallationKey() async {
    if (_mockInstallationKey != null) return _mockInstallationKey!;
    if (_cachedInstallationKey != null) return _cachedInstallationKey!;
    
    String? storedHex;
    try {
      storedHex = await _secureStorage.read(
        key: _vaultMasterKeyStorageKey,
        wOptions: const WindowsOptions(),
        aOptions: const AndroidOptions(),
      );
    } catch (e) {
      final detail = e is Error ? e.toString().split('\n').first : '$e';
      AppLog.error('[$errKeyRead] Failed to read encryption master key from secure storage: $detail');
      throw VaultKeyPersistenceException(
        'Failed to read secure vault encryption key from system storage.',
        e,
        ServiceErrorCode.gdriveKeyReadFailed,
      );
    }

    if (storedHex != null && storedHex.isNotEmpty) {
      if (storedHex.length != 64 || !RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(storedHex)) {
        AppLog.error(
          '[$errKeyRead] Vault master key is corrupted or has invalid format/length (${storedHex.length}). Refusing silent key regeneration; account re-linking required.',
        );
        throw const VaultKeyPersistenceException(
          'Stored vault encryption key is corrupted or has invalid format/length.',
          null,
          ServiceErrorCode.gdriveKeyCorrupted,
        );
      }

      final bytes = <int>[];
      for (int i = 0; i < storedHex.length; i += 2) {
        bytes.add(int.parse(storedHex.substring(i, i + 2), radix: 16));
      }
      _cachedInstallationKey = bytes;
      return bytes;
    }

    final rng = Random.secure();
    final keyBytes = List<int>.generate(32, (_) => rng.nextInt(256));
    final keyHex = keyBytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

    try {
      await _secureStorage.write(
        key: _vaultMasterKeyStorageKey,
        value: keyHex,
        wOptions: const WindowsOptions(),
        aOptions: const AndroidOptions(),
      );
    } catch (e) {
      final detail = e is Error ? e.toString().split('\n').first : '$e';
      AppLog.error('[$errKeyWrite] Failed to persist encryption master key to secure storage: $detail');
      throw VaultKeyPersistenceException(
        'Failed to persist secure vault encryption key to system storage.',
        e,
        ServiceErrorCode.gdriveKeyWriteFailed,
      );
    }

    _cachedInstallationKey = keyBytes;
    return keyBytes;
  }

  /// Encrypt plaintext using AES-GCM 256-bit authenticated cipher (`enc_v3`).
  /// Nonce (12 bytes) + 16-byte MAC authentication tag + ciphertext.
  static Future<String> encryptString(String input, {List<int>? customKey}) async {
    if (input.isEmpty) return '';
    try {
      final keyBytes = customKey ?? await getOrCreateInstallationKey();
      final algorithm = AesGcm.with256bits();
      final secretKey = SecretKey(keyBytes);
      final secretBox = await algorithm.encrypt(
        utf8.encode(input),
        secretKey: secretKey,
      );
      final combined = <int>[
        ...secretBox.nonce,
        ...secretBox.mac.bytes,
        ...secretBox.cipherText,
      ];
      return 'enc_v3:${base64Encode(combined)}';
    } on GDriveVaultException {
      rethrow;
    } catch (e) {
      final detail = e is Error ? e.toString().split('\n').first : '$e';
      AppLog.error('[$errEncrypt] Exception during credential encryption: $detail');
      throw VaultEncryptionException(
        'Failed to encrypt credentials in secure vault: $e',
        e,
      );
    }
  }

  /// Decrypt ciphertext supporting enc_v3 (AES-GCM), enc_v2 (CBC+HMAC legacy),
  /// with explicit exceptions for legacy XOR tokens.
  static Future<String?> decryptString(String input, {List<int>? customKey}) async {
    if (input.isEmpty) return null;
    try {
      if (input.startsWith('enc_v3:')) {
        final rawBase64 = input.substring(7);
        final combined = base64Decode(rawBase64);
        if (combined.length < 28) {
          AppLog.warning('[$errCipherLength] Invalid AES-GCM ciphertext length (${combined.length} bytes; minimum expected: 28)');
          return null;
        }

        final nonce = combined.sublist(0, 12);
        final macBytes = combined.sublist(12, 28);
        final ciphertext = combined.sublist(28);

        final keyBytes = customKey ?? await getOrCreateInstallationKey();
        final algorithm = AesGcm.with256bits();
        final secretKey = SecretKey(keyBytes);
        final secretBox = SecretBox(
          ciphertext,
          nonce: nonce,
          mac: Mac(macBytes),
        );

        final decrypted = await algorithm.decrypt(
          secretBox,
          secretKey: secretKey,
        );
        return utf8.decode(decrypted);
      }

      if (input.startsWith('enc_v2:')) {
        final rawBase64 = input.substring(7);
        final combined = base64Decode(rawBase64);
        if (combined.length < 48) {
          AppLog.warning('[$errCipherLength] Invalid legacy ciphertext length (${combined.length} bytes; minimum expected: 48)');
          return null;
        }

        final tag = combined.sublist(0, 32);
        final payload = combined.sublist(32);

        // Constant-time HMAC verification
        final hmac = Hmac(sha256, _derivedHmacKey);
        final computedDigest = hmac.convert(payload);
        int diff = 0;
        for (int i = 0; i < 32; i++) {
          diff |= tag[i] ^ computedDigest.bytes[i];
        }
        if (diff != 0) {
          AppLog.warning('[$errTamperDetected] Legacy HMAC authentication failure in GoogleDriveService: Data tampering detected');
          return null;
        }

        final iv = payload.sublist(0, 16);
        final ciphertext = payload.sublist(16);
        final key = _derivedEncryptionKey;

        // Decrypt blocks
        final decryptedPadded = <int>[];
        List<int> previousBlock = iv;
        for (int i = 0; i < ciphertext.length; i += 16) {
          final block = ciphertext.sublist(i, i + 16);
          final rawBlock = List<int>.generate(16, (j) => block[j] ^ key[j % key.length] ^ previousBlock[j]);
          decryptedPadded.addAll(rawBlock);
          previousBlock = block;
        }

        // Remove PKCS7 padding
        final padLength = decryptedPadded.last;
        if (padLength > 0 && padLength <= 16) {
          return utf8.decode(decryptedPadded.sublist(0, decryptedPadded.length - padLength));
        }
        return utf8.decode(decryptedPadded);
      }

      // Check if unreadable legacy 0xA5 or XOR data is encountered
      if (input.startsWith('enc:') || input.startsWith('legacy_')) {
        AppLog.warning('[$errLegacyFormat] Encountered unreadable legacy 0xA5 XOR credentials in Google Drive vault. Re-authentication required.');
        AuditService().logAction(
          action: AuditActionCode.gdriveLegacyVaultDetected,
          actionCode: AuditActionCode.gdriveLegacyVaultDetected,
          dataType: 'SecurityAudit',
        );
        throw const LegacyVaultTokenException();
      }

      // Unrecognized format
      AppLog.warning('[$errUnrecognizedFormat] Unrecognized credential encryption format in Google Drive vault.');
      AuditService().logAction(
        action: AuditActionCode.gdriveUnknownFormat,
        actionCode: AuditActionCode.gdriveUnknownFormat,
        dataType: 'SecurityAudit',
      );
      throw const InvalidVaultFormatException();
    } on SecretBoxAuthenticationError catch (e) {
      final detail = e.toString().split('\n').first;
      AppLog.warning('[$errTamperDetected] AES-GCM authentication failure in GoogleDriveService: Data tampering detected ($detail)');
      AuditService().logAction(
        action: AuditActionCode.gdriveAuthTagFailed,
        actionCode: AuditActionCode.gdriveAuthTagFailed,
        dataType: 'SecurityAudit',
      );
      return null;
    } catch (e) {
      if (e is GDriveVaultException || e is FormatException) rethrow;
      final detail = e is Error ? e.toString().split('\n').first : '$e';
      AppLog.error('[$errDecrypt] Credential decryption error: $detail');
      AuditService().logAction(
        action: AuditActionCode.gdriveDecryptFailed,
        actionCode: AuditActionCode.gdriveDecryptFailed,
        params: {'detail': detail},
        dataType: 'SecurityAudit',
      );
      return null;
    }
  }

  Future<File> _getSecureStorageFile() async {
    final supportDir = await getApplicationSupportDirectory();
    return File(p.join(supportDir.path, '.gdrive_secure_vault.json'));
  }

  Future<String?> _getSecureValue(String key) async {
    try {
      final file = await _getSecureStorageFile();
      if (!await file.exists()) {
        // Fallback to legacy settings table if present, migrate safely
        final legacyVal = await _settingsService.getSetting(key);
        if (legacyVal != null && legacyVal.isNotEmpty) {
          await _saveSecureValue(key, legacyVal);
          // Only delete after confirmed file save
          if (await file.exists()) {
            final db = await DatabaseService().database;
            await db.delete('app_settings', where: 'key = ?', whereArgs: [key]);
          }
        }
        return legacyVal;
      }
      final content = await file.readAsString();
      final Map<String, dynamic> data = jsonDecode(content);
      if (data.containsKey(key)) {
        final rawEncrypted = data[key].toString();
        final decrypted = await decryptString(rawEncrypted);
        // Transparent migration: if stored format was enc_v2, upgrade in place to enc_v3
        if (rawEncrypted.startsWith('enc_v2:') && decrypted != null && decrypted.isNotEmpty) {
          AppLog.info('Migrating Google Drive credential "$key" from enc_v2 to authenticated AES-GCM enc_v3');
          data[key] = await encryptString(decrypted);
          await file.writeAsString(jsonEncode(data));
        }
        return decrypted;
      }
      final legacyVal = await _settingsService.getSetting(key);
      if (legacyVal != null && legacyVal.isNotEmpty) {
        await _saveSecureValue(key, legacyVal);
        final db = await DatabaseService().database;
        await db.delete('app_settings', where: 'key = ?', whereArgs: [key]);
      }
      return legacyVal;
    } catch (e) {
      final detail = e is Error ? e.toString().split('\n').first : '$e';
      AppLog.error('[$errStorageRead] Error retrieving secure vault value for key "$key": $detail');
      if (e is GDriveVaultException) rethrow;
      return await _settingsService.getSetting(key);
    }
  }

  Future<void> _saveSecureValue(String key, String value) async {
    try {
      final file = await _getSecureStorageFile();
      Map<String, dynamic> data = {};
      if (await file.exists()) {
        try {
          data = jsonDecode(await file.readAsString());
        } catch (e) {
          final detail = e is Error ? e.toString().split('\n').first : '$e';
          AppLog.warning('[$errStorageParse] Error reading secure storage file JSON: $detail');
        }
      }
      data[key] = await encryptString(value);
      await file.writeAsString(jsonEncode(data));

      // Verify that vault file exists and contains the saved key before purging from plaintext app_settings
      if (await file.exists()) {
        final verifyContent = await file.readAsString();
        final verifyMap = jsonDecode(verifyContent) as Map<String, dynamic>;
        if (verifyMap.containsKey(key) && verifyMap[key] != null) {
          final db = await DatabaseService().database;
          await db.delete('app_settings', where: 'key = ?', whereArgs: [key]);
          // Check if all 3 credentials exist in vault; if so, purge all 3 from plaintext table
          if (verifyMap.containsKey(_clientIdKey) &&
              verifyMap.containsKey(_clientSecretKey) &&
              verifyMap.containsKey(_refreshTokenKey)) {
            await db.delete('app_settings', where: 'key IN (?, ?, ?)', whereArgs: [
              _clientIdKey,
              _clientSecretKey,
              _refreshTokenKey,
            ]);
          }
        }
      }
    } catch (e) {
      final detail = e is Error ? e.toString().split('\n').first : '$e';
      AppLog.error('[$errStorageWrite] Error saving secure vault value for key "$key": $detail');
      if (e is GDriveVaultException) rethrow;
    }
  }

  Future<drive.DriveApi?> getDriveApi() async {
    final clientId = await _getSecureValue(_clientIdKey);
    final clientSecret = await _getSecureValue(_clientSecretKey);
    final refreshToken = await _getSecureValue(_refreshTokenKey);

    if (clientId == null || clientSecret == null) {
      return null;
    }

    final id = ClientId(clientId, clientSecret);

    if (refreshToken != null) {
      try {
        final credentials = AccessCredentials(
          AccessToken(
            'Bearer',
            '',
            DateTime.now().toUtc().subtract(const Duration(hours: 1)),
          ),
          refreshToken,
          _scopes,
        );
        final client = autoRefreshingClient(id, credentials, http.Client());
        return drive.DriveApi(client);
      } catch (e) {
        final detail = e is Error ? e.toString().split('\n').first : '$e';
        AppLog.error('[$errTokenRefresh] Error refreshing Drive OAuth access token: $detail');
      }
    }
    return null;
  }

  /// Securely saves OAuth Client ID and Secret directly into encrypted vault
  Future<void> setOAuthCredentials(String clientId, String clientSecret) async {
    await _saveSecureValue(_clientIdKey, clientId);
    await _saveSecureValue(_clientSecretKey, clientSecret);
  }

  Future<bool> authenticate() async {
    final clientIdStr = await _getSecureValue(_clientIdKey);
    final clientSecretStr = await _getSecureValue(_clientSecretKey);

    if (clientIdStr == null || clientSecretStr == null) {
      throw const GDriveServiceException(
        ServiceErrorCode.gdriveMissingCredentials,
        'Google Drive Client ID and Client Secret must be configured first.',
      );
    }

    final clientId = ClientId(clientIdStr, clientSecretStr);

    try {
      final client = await clientViaUserConsent(clientId, _scopes, (url) {
        launchUrl(Uri.parse(url));
      });

      await _saveSecureValue(
        _refreshTokenKey,
        client.credentials.refreshToken!,
      );
      client.close();
      return true;
    } catch (e) {
      final detail = e is Error ? e.toString().split('\n').first : '$e';
      AppLog.error('[$errAuth] OAuth user authentication error: $detail');
      return false;
    }
  }

  Future<String?> getBackupFolderId() async {
    final folderId = await _settingsService.getSetting(_folderIdKey);
    if (folderId == null) return null;

    final api = await getDriveApi();
    if (api == null) return null;

    try {
      await api.files.get(folderId);
      return folderId;
    } catch (e) {
      final detail = e is Error ? e.toString().split('\n').first : '$e';
      AppLog.error('[$errFolderAccess] Error getting backup folder $folderId: $detail');
      return null;
    }
  }

  Future<List<drive.File>> listFolders() async {
    final api = await getDriveApi();
    if (api == null) return [];

    try {
      final list = await api.files.list(
        q: "mimeType = 'application/vnd.google-apps.folder' and trashed = false",
        spaces: 'drive',
        $fields: 'files(id, name, createdTime)',
        orderBy: 'name',
      );
      return list.files ?? [];
    } catch (e) {
      return [];
    }
  }

  Future<void> saveFolderId(String id) async {
    await _settingsService.saveSetting(_folderIdKey, id);
  }

  Future<void> uploadFile({
    required File file,
    required String remoteName,
    Function(double)? onProgress,
  }) async {
    final api = await getDriveApi();
    if (api == null) {
      throw const GDriveServiceException(
        ServiceErrorCode.gdriveNotConnected,
        'Google Drive is not connected or not authenticated.',
      );
    }

    final folderId = await getBackupFolderId();
    if (folderId == null) {
      throw const GDriveServiceException(
        ServiceErrorCode.gdriveFolderNotSelected,
        'Backup folder is not selected in settings.',
      );
    }

    final driveFile = drive.File()
      ..name = remoteName
      ..parents = [folderId];

    final totalBytes = await file.length();
    int uploadedBytes = 0;

    final streamController = StreamController<List<int>>();
    file.openRead().listen(
      (chunk) {
        uploadedBytes += chunk.length;
        if (onProgress != null) {
          onProgress(uploadedBytes / totalBytes);
        }
        streamController.add(chunk);
      },
      onDone: () => streamController.close(),
      onError: (e) => streamController.addError(e),
    );

    final trackedMedia = drive.Media(streamController.stream, totalBytes);

    await api.files.create(driveFile, uploadMedia: trackedMedia);
  }

  Future<List<drive.File>> listBackups() async {
    final api = await getDriveApi();
    if (api == null) return [];

    final folderId = await getBackupFolderId();
    if (folderId == null) return [];

    final list = await api.files.list(
      q: "'$folderId' in parents and trashed = false",
      spaces: 'drive',
      $fields: 'files(id, name, createdTime, size)',
      orderBy: 'createdTime desc',
    );

    return list.files ?? [];
  }

  Future<void> downloadFile({
    required String fileId,
    required String localPath,
    Function(double)? onProgress,
  }) async {
    final api = await getDriveApi();
    if (api == null) {
      throw const GDriveServiceException(
        ServiceErrorCode.gdriveNotConnected,
        'Google Drive is not connected or not authenticated.',
      );
    }

    final driveFile =
        await api.files.get(
              fileId,
              downloadOptions: drive.DownloadOptions.fullMedia,
            )
            as drive.Media;

    final totalBytes = driveFile.length;
    int downloadedBytes = 0;

    final file = File(localPath);
    final sink = file.openWrite();

    await for (final chunk in driveFile.stream) {
      sink.add(chunk);
      downloadedBytes += chunk.length;
      if (onProgress != null && totalBytes != null) {
        onProgress(downloadedBytes / totalBytes);
      }
    }

    await sink.close();
  }

  Future<bool> isConnected() async {
    final api = await getDriveApi();
    return api != null;
  }
}

/// Structured exception for Google Drive configuration/connection errors.
class GDriveServiceException implements Exception {
  final String code;
  final String message;
  const GDriveServiceException(this.code, this.message);

  @override
  String toString() => message;
}

/// Base exception class for Google Drive secure vault failures
abstract class GDriveVaultException implements Exception {
  final String code;
  final String message;
  const GDriveVaultException(this.message, {required this.code});

  @override
  String toString() => message;
}

/// Thrown when legacy unencrypted or insecure XOR tokens are detected and require re-authentication
class LegacyVaultTokenException extends GDriveVaultException {
  const LegacyVaultTokenException([
    super.message = 'Legacy incompatible vault credentials detected. Please relink your Google Drive account.',
  ]) : super(code: ServiceErrorCode.gdriveLegacyVaultToken);
}

/// Thrown when vault credentials cannot be decrypted or are unrecognized
class InvalidVaultFormatException extends GDriveVaultException {
  const InvalidVaultFormatException([
    super.message = 'Unknown or corrupted Google Drive vault encryption format. Please reset authentication.',
  ]) : super(code: ServiceErrorCode.gdriveInvalidVaultFormat);
}

/// Thrown when encryption key persistence or retrieval fails, halting vault operations
class VaultKeyPersistenceException extends GDriveVaultException {
  final Object? cause;
  const VaultKeyPersistenceException([
    super.message = 'Failed to persist or retrieve the secure vault encryption key.',
    this.cause,
    String code = ServiceErrorCode.gdriveKeyWriteFailed,
  ]) : super(code: code);

  @override
  String toString() => cause != null ? '$message (Cause: $cause)' : message;
}

/// Thrown when encryption operations in Google Drive secure vault fail
class VaultEncryptionException extends GDriveVaultException {
  final Object? cause;
  const VaultEncryptionException([
    super.message = 'Failed to encrypt Google Drive credentials in the secure vault.',
    this.cause,
  ]) : super(code: ServiceErrorCode.gdriveEncryptionFailed);

  @override
  String toString() => cause != null ? '$message (Cause: $cause)' : message;
}

