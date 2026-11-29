import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'database_service.dart';

class SettingsService {
  final DatabaseService _dbService = DatabaseService();

  // Unified canonical default fallback values
  static const String defaultLabName = 'Medical Laboratory';
  static const String currentAppVersion = '1.0.0+1';

  // Unified canonical setting keys
  static const String keyLabName = 'lab_name';
  static const String keyLabPhone = 'lab_phone';
  static const String keyLabAddress = 'lab_address';
  static const String keyLabLogoPath = 'lab_logo_path';
  static const String keyReceiptBackgroundPath = 'receipt_background_path';
  static const String keyReportHeaderPath = 'report_header_path';
  static const String keyReportFooterPath = 'report_footer_path';
  static const String keyReportIncludeInfo = 'report_include_info';
  static const String keyReportPosLabName = 'report_pos_lab_name';
  static const String keyReportPosLabAddress = 'report_pos_lab_address';
  static const String keyReportPosLabPhone = 'report_pos_lab_phone';
  static const String keyReportPosLabLogo = 'report_pos_lab_logo';
  static const String keyUsePreprintedLetterhead = 'use_preprinted_letterhead';
  static const String keyPbkdf2Iterations = 'pbkdf2_iterations';
  static const String keyPbkdf2CalibratedAppVersion = 'pbkdf2_calibrated_app_version';

  Future<void> saveSetting(String key, String value) async {
    final db = await _dbService.database;
    await db.insert('app_settings', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String?> getSetting(String key) async {
    final db = await _dbService.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'app_settings',
      where: 'key = ?',
      whereArgs: [key],
    );
    if (maps.isEmpty) return null;
    return maps.first['value'] as String?;
  }

  // Helper getters for specific settings
  Future<String?> getLabName() => getSetting(keyLabName);
  Future<String?> getLabPhone() => getSetting(keyLabPhone);
  Future<String?> getLabAddress() => getSetting(keyLabAddress);
  Future<String?> getLabLogoPath() => getSetting(keyLabLogoPath);
  Future<String?> getReceiptBackgroundPath() =>
      getSetting(keyReceiptBackgroundPath);
  Future<String?> getReportHeaderPath() => getSetting(keyReportHeaderPath);
  Future<String?> getReportFooterPath() => getSetting(keyReportFooterPath);

  // Report Customization
  /// Determines whether laboratory branding information (name, address, phone, logo)
  /// should be included in generated reports. Defaults to `false` when unset, unconfigured,
  /// or when any string value other than explicit `'true'` is stored.
  Future<bool> getReportIncludeInfo() async {
    final val = await getSetting(keyReportIncludeInfo);
    return val == 'true'; // default to false
  }

  Future<String> getReportPosLabName() async =>
      await getSetting(keyReportPosLabName) ?? 'top_right';
  Future<String> getReportPosLabAddress() async =>
      await getSetting(keyReportPosLabAddress) ?? 'top_center';
  Future<String> getReportPosLabPhone() async =>
      await getSetting(keyReportPosLabPhone) ?? 'top_left';
  Future<String> getReportPosLabLogo() async =>
      await getSetting(keyReportPosLabLogo) ?? 'top_left';

  Future<bool> getUsePreprintedLetterhead() async {
    final val = await getSetting(keyUsePreprintedLetterhead);
    return val == 'true';
  }

  /// Returns the persisted calibrated PBKDF2 iteration count, or `null` if unset/invalid.
  Future<int?> getPbkdf2Iterations() async {
    final raw = await getSetting(keyPbkdf2Iterations);
    if (raw == null || raw.isEmpty) return null;
    return int.tryParse(raw.trim());
  }

  /// Returns the app version under which PBKDF2 iterations were last calibrated.
  Future<String?> getPbkdf2CalibratedAppVersion() =>
      getSetting(keyPbkdf2CalibratedAppVersion);

  /// Persists the calibrated PBKDF2 iteration count together with the app version.
  Future<void> savePbkdf2Calibration({
    required int iterations,
    required String appVersion,
  }) async {
    await saveSetting(keyPbkdf2Iterations, iterations.toString());
    await saveSetting(keyPbkdf2CalibratedAppVersion, appVersion);
  }

  /// Retrieves the unified laboratory configuration profile map.
  /// Supports both canonical keys and legacy/shorthand aliases to prevent null lookups.
  Future<Map<String, dynamic>> getLabProfile() async {
    final values = await Future.wait([
      getLabName(),
      getLabPhone(),
      getLabAddress(),
      getLabLogoPath(),
      getReportIncludeInfo(),
      getReportPosLabName(),
      getReportPosLabAddress(),
      getReportPosLabPhone(),
      getReportPosLabLogo(),
      getUsePreprintedLetterhead(),
    ]);

    final labName = values[0] as String?;
    final labPhone = values[1] as String?;
    final labAddress = values[2] as String?;
    final labLogo = values[3] as String?;
    final includeInfo = values[4] as bool;
    final posName = values[5] as String;
    final posAddress = values[6] as String;
    final posPhone = values[7] as String;
    final posLogo = values[8] as String;
    final usePreprinted = values[9] as bool;

    return {
      // Canonical keys
      keyLabName: labName,
      keyLabPhone: labPhone,
      keyLabAddress: labAddress,
      keyLabLogoPath: labLogo,
      keyReportIncludeInfo: includeInfo,
      keyReportPosLabName: posName,
      keyReportPosLabAddress: posAddress,
      keyReportPosLabPhone: posPhone,
      keyReportPosLabLogo: posLogo,
      keyUsePreprintedLetterhead: usePreprinted,

      // Shorthand/legacy aliases
      'name': labName,
      'phone': labPhone,
      'address': labAddress,
      'logo': labLogo,
      'include_info': includeInfo,
      'pos_name': posName,
      'pos_address': posAddress,
      'pos_phone': posPhone,
      'pos_logo': posLogo,
    };
  }

  /// Atomically saves laboratory configuration profile parameters
  /// without wiping existing values if omitted or null.
  Future<void> saveLabProfile({
    String? name,
    String? phone,
    String? address,
    String? logoPath,
    bool? includeInfo,
    bool? usePreprintedLetterhead,
    String? posName,
    String? posAddress,
    String? posPhone,
    String? posLogo,
  }) async {
    if (name != null) await saveSetting(keyLabName, name);
    if (phone != null) await saveSetting(keyLabPhone, phone);
    if (address != null) await saveSetting(keyLabAddress, address);
    if (logoPath != null) await saveSetting(keyLabLogoPath, logoPath);
    if (includeInfo != null) {
      await saveSetting(keyReportIncludeInfo, includeInfo.toString());
    }
    if (usePreprintedLetterhead != null) {
      await saveSetting(
        keyUsePreprintedLetterhead,
        usePreprintedLetterhead.toString(),
      );
    }
    if (posName != null) await saveSetting(keyReportPosLabName, posName);
    if (posAddress != null) {
      await saveSetting(keyReportPosLabAddress, posAddress);
    }
    if (posPhone != null) await saveSetting(keyReportPosLabPhone, posPhone);
    if (posLogo != null) await saveSetting(keyReportPosLabLogo, posLogo);
  }
}
