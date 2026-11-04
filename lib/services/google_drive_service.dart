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
import 'app_log.dart';

class GoogleDriveService {
  final SettingsService _settingsService = SettingsService();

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
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();
  static List<int>? _mockInstallationKey;
  static List<int>? _cachedInstallationKey;

  /// Override or reset the installation vault key (useful in unit testing)
  static void setMockInstallationKey(List<int>? key) {
    _mockInstallationKey = key;
  }

  /// Retrieve or generate an authentic 256-bit randomized installation master key via FlutterSecureStorage
  static Future<List<int>> getOrCreateInstallationKey() async {
    if (_mockInstallationKey != null) return _mockInstallationKey!;
    if (_cachedInstallationKey != null) return _cachedInstallationKey!;
    try {
      final storedHex = await _secureStorage.read(
        key: _vaultMasterKeyStorageKey,
        wOptions: const WindowsOptions(),
        aOptions: const AndroidOptions(),
      );
      if (storedHex != null && storedHex.length == 64) {
        final bytes = <int>[];
        for (int i = 0; i < storedHex.length; i += 2) {
          bytes.add(int.parse(storedHex.substring(i, i + 2), radix: 16));
        }
        _cachedInstallationKey = bytes;
        return bytes;
      }
    } catch (e) {
      AppLog.warning('FlutterSecureStorage read exception: $e');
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
      AppLog.warning('FlutterSecureStorage write exception (cached in memory): $e');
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
    } catch (e) {
      AppLog.error('Error in GoogleDriveService.encryptString: $e');
      throw StateError('Encryption failure in GoogleDriveService: $e');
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
          AppLog.warning('GoogleDriveService.decryptString: Invalid AES-GCM ciphertext length');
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
          AppLog.warning('GoogleDriveService.decryptString: Invalid ciphertext length');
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
          AppLog.warning('HMAC authentication failure in GoogleDriveService.decryptString: Data tampering detected');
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
        AppLog.warning('Warning: Encountered unreadable legacy 0xA5 XOR credentials in Google Drive vault. Re-authentication required.');
        AuditService().logAction(
          action: 'تحذير: تم اكتشاف بيانات اعتماد مشفرة بالصيغة القديمة (Legacy XOR) في Google Drive وتتطلب إعادة تهيئة',
          dataType: 'SecurityAudit',
        );
        throw const LegacyVaultTokenException();
      }

      // Unrecognized format
      AppLog.warning('Warning: Unrecognized credential encryption format in Google Drive vault.');
      AuditService().logAction(
        action: 'تحذير أمني: صيغة تشفير غير معروفة في مخزن بيانات Google Drive',
        dataType: 'SecurityAudit',
      );
      throw const InvalidVaultFormatException();
    } on SecretBoxAuthenticationError catch (e) {
      AppLog.warning('AES-GCM authentication failure in GoogleDriveService.decryptString: Data tampering detected: $e');
      AuditService().logAction(
        action: 'تحذير أمني: فشل التحقق من صحة بيانات Google Drive المشفرة بـ AES-GCM (اكتشاف تلاعب)',
        dataType: 'SecurityAudit',
      );
      return null;
    } catch (e) {
      if (e is GDriveVaultException || e is FormatException) rethrow;
      AppLog.error('Error in GoogleDriveService.decryptString: $e');
      AuditService().logAction(
        action: 'فشل فك تشفير بيانات اعتماد Google Drive: $e',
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
      AppLog.error('Error in GoogleDriveService._getSecureValue: $e');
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
          AppLog.warning('Error reading secure storage file JSON: $e');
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
      AppLog.error('Error in GoogleDriveService._saveSecureValue: $e');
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
        AppLog.error('Error refreshing Drive token: $e');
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
      throw Exception('يجب تهيئة معرف العميل (Client ID) والمفتاح السري أولاً.');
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
      AppLog.error('Error in GoogleDriveService.authenticate: $e');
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
      AppLog.error('Error getting backup folder $folderId: $e');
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
    if (api == null) throw Exception('Google Drive غير متصل أو لم تتم المصادقة بنجاح.');

    final folderId = await getBackupFolderId();
    if (folderId == null) throw Exception('لم يتم تحديد مجلد النسخ الاحتياطي في الإعدادات.');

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
    if (api == null) throw Exception('Google Drive غير متصل أو لم تتم المصادقة بنجاح.');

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

/// Base exception class for Google Drive secure vault failures
abstract class GDriveVaultException implements Exception {
  final String message;
  const GDriveVaultException(this.message);

  @override
  String toString() => message;
}

/// Thrown when legacy unencrypted or insecure XOR tokens are detected and require re-authentication
class LegacyVaultTokenException extends GDriveVaultException {
  const LegacyVaultTokenException([
    super.message = 'تم اكتشاف بيانات اعتماد مخزنة بالصيغة القديمة غير المتوافقة. يرجى إعادة تسجيل الدخول وربط حساب Google Drive من جديد لتحديث التشفير الآمن.',
  ]);
}

/// Thrown when vault credentials cannot be decrypted or are unrecognized
class InvalidVaultFormatException extends GDriveVaultException {
  const InvalidVaultFormatException([
    super.message = 'صيغة تشفير بيانات Google Drive غير معروفة أو تالفة. يرجى إعادة ضبط المصادقة في شاشة النسخ الاحتياطي.',
  ]);
}

