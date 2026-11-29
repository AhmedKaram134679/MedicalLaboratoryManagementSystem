import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import '../../core/localization/app_localizations.dart';
import '../../services/backup_service.dart';
import '../../services/google_drive_service.dart';
import '../../services/settings_service.dart';
import '../../services/database_service.dart';
import '../../providers/app_provider.dart';
import '../../services/app_log.dart';


AppLocalizations _l10n(BuildContext context) =>
    AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('ar'));

class BackupManagementScreen extends StatefulWidget {
  const BackupManagementScreen({super.key});

  /// Displays a localized Arabic modal dialog informing the user about legacy vault tokens
  /// and directing them to re-link their Google Drive account.
  static Future<bool?> showLegacyVaultPrompt(
    BuildContext context, {
    VoidCallback? onRelink,
  }) async {
    return await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(
          Icons.lock_reset_rounded,
          color: Theme.of(context).colorScheme.tertiary,
          size: 48,
        ),
        title: Text(
          _l10n(context).updateGoogleDriveSecurityTitle,
          textAlign: TextAlign.center,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _l10n(context).legacyVaultTokenDetected,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Text(
              _l10n(context).legacyVaultRelinkExplanation,
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            Builder(
              builder: (ctx) {
                final isDark = Theme.of(ctx).brightness == Brightness.dark;
                return Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isDark ? Theme.of(context).colorScheme.tertiary.withValues(alpha: 0.15) : Theme.of(context).colorScheme.tertiary.withValues(alpha: 0.1),
                    border: Border.all(
                      color: isDark ? Theme.of(context).colorScheme.tertiary.withValues(alpha: 0.4) : Theme.of(context).colorScheme.tertiary.withValues(alpha: 0.3),
                    ),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, color: Theme.of(context).colorScheme.tertiary, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _l10n(context).legacyCredentialsDetectedError,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(_l10n(context).laterAction),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.primary,
              foregroundColor: Theme.of(dialogContext).colorScheme.onPrimary,
            ),
            onPressed: () {
              Navigator.pop(dialogContext, true);
              onRelink?.call();
            },
            icon: const Icon(Icons.link),
            label: Text(_l10n(context).relinkAccountNow),
          ),
        ],
      ),
    );
  }

  /// Formats raw technical exceptions into clear, localized user-friendly messages.
  static String formatBackupErrorMessage(dynamic error) {
    if (error == null) return lookupAppLocalizations(const Locale('ar')).backupUnexpectedError;

    final raw = error.toString().trim();

    // 1. Google Drive Connection & Folder Configuration
    if (raw.contains('Google Drive backup folder has not been selected') ||
        raw.contains('gdrive_backup_folder_id') ||
        raw.contains('مجلد النسخ الاحتياطي')) {
      return lookupAppLocalizations(const Locale('ar')).backupFolderNotSelectedError;
    }
    if (raw.contains('Google Drive is not authenticated or connected') ||
        raw.contains('غير متصل بـ Google Drive') ||
        raw.contains('not connected') ||
        raw.contains('not authenticated')) {
      return lookupAppLocalizations(const Locale('ar')).driveNotConnectedError;
    }

    // 2. Vault and Security Exceptions
    if (error is LegacyVaultTokenException || raw.contains('LegacyVaultTokenException')) {
      return lookupAppLocalizations(const Locale('ar')).legacyCredentialsDetectedError;
    }
    if (error is VaultKeyPersistenceException || raw.contains('VaultKeyPersistenceException')) {
      return lookupAppLocalizations(const Locale('ar')).dpapiKeyAccessFailedError;
    }
    if (error is VaultEncryptionException || raw.contains('VaultEncryptionException')) {
      return lookupAppLocalizations(const Locale('ar')).backupCryptoFailedError;
    }

    // 3. Database Integrity Failures
    if (error is DatabaseIntegrityException || raw.contains('DatabaseIntegrityException')) {
      return lookupAppLocalizations(const Locale('ar')).restoreIntegrityFailedError;
    }

    // 4. Network and Connection Failures
    if (raw.contains('SocketException') ||
        raw.contains('Failed host lookup') ||
        raw.contains('Network is unreachable') ||
        raw.contains('Connection refused') ||
        raw.contains('Connection reset') ||
        raw.contains('ClientException') ||
        raw.contains('TimeoutException') ||
        raw.contains('HandshakeException') ||
        raw.contains('HttpException')) {
      return lookupAppLocalizations(const Locale('ar')).driveNetworkError;
    }

    // 5. Storage Quota Exceeded
    if (raw.contains('quotaExceeded') ||
        raw.contains('storageQuotaExceeded') ||
        raw.contains('insufficient space') ||
        raw.contains('disk full') ||
        raw.contains('No space left')) {
      return lookupAppLocalizations(const Locale('ar')).insufficientStorageError;
    }

    // 6. File Not Found
    if (raw.contains('404') ||
        raw.contains('notFound') ||
        raw.contains('File not found') ||
        raw.contains('الملف غير موجود')) {
      return lookupAppLocalizations(const Locale('ar')).backupFileNotFoundError;
    }

    // 7. Authentication, Token Expiry, and Permissions
    if (raw.contains('401') ||
        raw.contains('403') ||
        raw.contains('invalid_grant') ||
        raw.contains('unauthorized') ||
        raw.contains('insufficient permissions') ||
        raw.contains('Access denied') ||
        raw.contains('Token expired')) {
      return lookupAppLocalizations(const Locale('ar')).driveSessionExpiredError;
    }

    // 8. Corrupt or Invalid File
    if (raw.contains('FormatException') ||
        raw.contains('Bad state') ||
        raw.contains('corrupt') ||
        raw.contains('invalid archive') ||
        raw.contains('not a valid database')) {
      return lookupAppLocalizations(const Locale('ar')).backupFileCorruptError;
    }

    // 9. Generic Exception fallback: strip prefixes like 'Exception: '
    String cleaned = raw;
    if (cleaned.startsWith('Exception: ')) {
      cleaned = cleaned.substring('Exception: '.length).trim();
    } else if (cleaned.startsWith('StateError: ')) {
      cleaned = cleaned.substring('StateError: '.length).trim();
    }
    return lookupAppLocalizations(const Locale('ar')).backupFailedWithDetails(cleaned);
  }

  /// Formats Google Drive file creation timestamps or log timestamps into local time strings.
  /// Handles null timestamps cleanly without defaulting or throwing exceptions.
  static String formatBackupTimestamp(dynamic timestamp, {String pattern = 'yyyy-MM-dd HH:mm'}) {
    if (timestamp == null) return '-';
    DateTime dt;
    if (timestamp is DateTime) {
      dt = timestamp.toLocal();
    } else if (timestamp is String) {
      final trimmed = timestamp.trim();
      if (trimmed.isEmpty) return '-';
      final parsed = DateTime.tryParse(trimmed);
      if (parsed == null) return trimmed;
      dt = parsed.toLocal();
    } else {
      return timestamp.toString();
    }
    return DateFormat(pattern).format(dt);
  }

  @override
  State<BackupManagementScreen> createState() => _BackupManagementScreenState();
}

class _BackupManagementScreenState extends State<BackupManagementScreen> {
  final BackupService _backupService = BackupService();
  final GoogleDriveService _gDriveService = GoogleDriveService();
  final SettingsService _settingsService = SettingsService();

  bool _isConnected = false;
  bool _isLoadingHistory = false;
  List<drive.File> _backupHistory = [];
  String? _selectedFolderId;
  String? _selectedFolderName;

  // Scheduled backup settings
  bool _autoEnabled = false;
  String _frequency = 'Daily';
  TimeOfDay _backupTime = const TimeOfDay(hour: 0, minute: 0);
  DateTime _startDate = DateTime.now();
  int _dayOfWeek = 1; // Monday
  int _dayOfMonth = 1;
  int _month = 0; // 0 = Every Month

  late Future<List<Map<String, dynamic>>> _backupLogsFuture;
  bool _isShowingLegacyPrompt = false;

  Future<void> _showLegacyVaultPrompt() async {
    if (!mounted || _isShowingLegacyPrompt) return;
    _isShowingLegacyPrompt = true;
    try {
      final relink = await BackupManagementScreen.showLegacyVaultPrompt(
        context,
        onRelink: _showConfigDialog,
      );
      if (relink == true && mounted) {
        // Prevent duplicate trigger if onRelink already invoked
      }
    } finally {
      _isShowingLegacyPrompt = false;
    }
  }

  @override
  void initState() {
    super.initState();
    _refreshLogsFuture();
    _checkConnection();
    _loadScheduleSettings();
  }

  void _refreshLogsFuture() {
    _backupLogsFuture = _fetchBackupLogs();
  }

  Future<void> _checkConnection() async {
    try {
      final connected = await _gDriveService.isConnected();
      if (!mounted) return;
      setState(() => _isConnected = connected);
      if (connected) {
        _loadHistory();
        _checkFolder();
      }
    } on LegacyVaultTokenException {
      if (!mounted) return;
      setState(() => _isConnected = false);
      await _showLegacyVaultPrompt();
    } catch (e) {
      AppLog.warning('Failed to check Google Drive connection in BackupManagementScreen: $e');
    }
  }

  Future<void> _checkFolder() async {
    try {
      final folderId = await _gDriveService.getBackupFolderId();
      if (folderId != null) {
        // In a real app we might want to fetch the folder name from GDrive
        // For now we'll just show "Selected Folder" or use a cached name
        if (!mounted) return;
        setState(() {
          _selectedFolderId = folderId;
          _selectedFolderName = _l10n(context).existingFolderVerifyAccount;
        });
        // Try to get actual name
        final api = await _gDriveService.getDriveApi();
        if (api != null) {
          try {
            final drive.File folder = await api.files.get(folderId) as drive.File;
            if (!mounted) return;
            setState(() => _selectedFolderName = folder.name);
          } catch (e) {
            AppLog.warning('Failed to fetch Google Drive folder metadata: $e');
            if (!mounted) return;
            setState(() {
              _selectedFolderId = null;
              _selectedFolderName = null;
            });
          }
        }
      }
    } on LegacyVaultTokenException {
      if (!mounted) return;
      setState(() {
        _selectedFolderId = null;
        _selectedFolderName = null;
      });
      await _showLegacyVaultPrompt();
    } catch (e) {
      AppLog.warning('Failed to check Google Drive folder in BackupManagementScreen: $e');
    }
  }

  Future<void> _loadHistory() async {
    setState(() => _isLoadingHistory = true);
    try {
      final files = await _gDriveService.listBackups();
      if (!mounted) return;
      setState(() => _backupHistory = files);
    } on LegacyVaultTokenException {
      if (!mounted) return;
      await _showLegacyVaultPrompt();
    } catch (e) {
      // Error loading history
    } finally {
      if (mounted) {
        setState(() => _isLoadingHistory = false);
      }
    }
  }

  Future<void> _loadScheduleSettings() async {
    final enabled =
        await _settingsService.getSetting('backup_auto_enabled') == 'true';
    final freq =
        await _settingsService.getSetting('backup_frequency') ?? 'Daily';
    final timeStr = await _settingsService.getSetting('backup_time') ?? '00:00';
    final startStr = await _settingsService.getSetting('backup_start_date');
    final dayOfWeekStr = await _settingsService.getSetting(
      'backup_day_of_week',
    );
    final dayOfMonthStr = await _settingsService.getSetting(
      'backup_day_of_month',
    );
    final monthStr = await _settingsService.getSetting('backup_month');

    final timeParts = timeStr.split(':');
    if (!mounted) return;
    setState(() {
      _autoEnabled = enabled;
      _frequency = freq;
      _backupTime = TimeOfDay(
        hour: int.parse(timeParts[0]),
        minute: int.parse(timeParts[1]),
      );
      if (startStr != null) _startDate = DateTime.parse(startStr);
      _dayOfWeek = int.parse(dayOfWeekStr ?? '1');
      _dayOfMonth = int.parse(dayOfMonthStr ?? '1');
      _month = int.parse(monthStr ?? '0');
    });
  }

  Future<void> _saveSchedule() async {
    await _settingsService.saveSetting(
      'backup_auto_enabled',
      _autoEnabled.toString(),
    );
    await _settingsService.saveSetting('backup_frequency', _frequency);
    await _settingsService.saveSetting(
      'backup_time',
      '${_backupTime.hour.toString().padLeft(2, '0')}:${_backupTime.minute.toString().padLeft(2, '0')}',
    );
    await _settingsService.saveSetting(
      'backup_start_date',
      _startDate.toIso8601String(),
    );
    await _settingsService.saveSetting(
      'backup_day_of_week',
      _dayOfWeek.toString(),
    );
    await _settingsService.saveSetting(
      'backup_day_of_month',
      _dayOfMonth.toString(),
    );
    await _settingsService.saveSetting('backup_month', _month.toString());

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_l10n(context).scheduleSettingsSaved)),
      );
    }
  }

  Future<void> _showProgressDialog(
    String title,
    Future<void> Function(Function(double), Function(String)) task,
  ) async {
    double progress = 0;
    String status = _l10n(context).startingProgressStatus;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: Text(title),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                LinearProgressIndicator(value: progress),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(status),
                    Text('${(progress * 100).toInt()}%'),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );

    try {
      await task(
        (p) {
          progress = p;
          if (!mounted) return;
          if (Navigator.canPop(context)) {
            (context as Element)
                .markNeedsBuild(); // Force rebuild of dialog content
          }
        },
        (s) {
          status = s;
          if (!mounted) return;
          if (Navigator.canPop(context)) {
            (context as Element).markNeedsBuild();
          }
        },
      );
    } on LegacyVaultTokenException {
      if (mounted) {
        if (Navigator.canPop(context)) {
          Navigator.pop(context);
        }
        await _showLegacyVaultPrompt();
      }
    } on DatabaseIntegrityException {
      // Must re-throw DatabaseIntegrityException to allow caller's specialized rollback dialog
      rethrow;
    } catch (e) {
      if (mounted) {
        final friendlyMsg = BackupManagementScreen.formatBackupErrorMessage(e);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.error_outline, color: Theme.of(context).colorScheme.onPrimary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    friendlyMsg,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
            backgroundColor: Theme.of(context).colorScheme.error,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 6),
          ),
        );
      }
    } finally {
      if (mounted && Navigator.canPop(context)) {
        Navigator.pop(context);
      }
      _loadHistory();
      if (mounted) {
        setState(() {
          _refreshLogsFuture();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!Provider.of<AppProvider>(context).isAdmin) {
      return const Scaffold(body: Center(child: Text('Access Denied')));
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_l10n(context).cloudBackupManagementTitle),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildConnectionStatus(),
            const SizedBox(height: 32),
            if (_isConnected) ...[
              _buildManualSection(),
              const SizedBox(height: 32),
              _buildFolderSection(),
              const SizedBox(height: 32),
              _buildScheduleSection(),
              const SizedBox(height: 32),
              _buildHistorySection(),
              const SizedBox(height: 32),
              _buildLogsSection(),
            ] else
              _buildSetupInstructions(),
          ],
        ),
      ),
    );
  }

  Widget _buildConnectionStatus() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = _isConnected
        ? (isDark ? Theme.of(context).colorScheme.secondary.withValues(alpha: 0.15) : Theme.of(context).colorScheme.secondary.withValues(alpha: 0.1))
        : (isDark ? Theme.of(context).colorScheme.tertiary.withValues(alpha: 0.15) : Theme.of(context).colorScheme.tertiary.withValues(alpha: 0.1));
    final cardBorder = _isConnected
        ? (isDark ? Theme.of(context).colorScheme.secondary.withValues(alpha: 0.4) : Theme.of(context).colorScheme.secondary.withValues(alpha: 0.3))
        : (isDark ? Theme.of(context).colorScheme.tertiary.withValues(alpha: 0.4) : Theme.of(context).colorScheme.tertiary.withValues(alpha: 0.3));

    return Card(
      color: cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: cardBorder),
      ),
      child: ListTile(
        leading: Icon(
          _isConnected ? Icons.cloud_done : Icons.cloud_off,
          color: _isConnected ? Theme.of(context).colorScheme.secondary : Theme.of(context).colorScheme.tertiary,
          size: 40,
        ),
        title: Text(
          _isConnected ? _l10n(context).connectedToDriveStatus : _l10n(context).notConnectedToDriveStatus,
        ),
        subtitle: Text(
          _isConnected
              ? _l10n(context).driveConnectedSubtitle
              : _l10n(context).driveDisconnectedSubtitle,
        ),
        trailing: ElevatedButton(
          onPressed: _showConfigDialog,
          child: Text(_isConnected ? _l10n(context).reconfigureAction : _l10n(context).setupConnectionAction),
        ),
      ),
    );
  }

  void _showConfigDialog() {
    final clientIdController = TextEditingController();
    final clientSecretController = TextEditingController();

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_l10n(context).setupGoogleDriveApi),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _l10n(context).enterGoogleCloudCredentialsPrompt,
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: clientIdController,
              decoration: const InputDecoration(
                labelText: 'Client ID',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: clientSecretController,
              decoration: const InputDecoration(
                labelText: 'Client Secret',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
            },
            child: Text(_l10n(context).cancel),
          ),
          ElevatedButton(
            onPressed: () async {
              final cId = clientIdController.text.trim();
              final cSecret = clientSecretController.text.trim();
              if (dialogContext.mounted) {
                Navigator.pop(dialogContext);
              }
              if (!mounted) return;
              try {
                // Securely save OAuth Client ID and Secret directly into encrypted vault
                await _gDriveService.setOAuthCredentials(cId, cSecret);
                final success = await _gDriveService.authenticate();
                if (success && mounted) {
                  await _checkConnection();
                }
              } catch (e) {
                if (!mounted) return;
                final msg = BackupManagementScreen.formatBackupErrorMessage(e);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(msg),
                    backgroundColor: Theme.of(context).colorScheme.error,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
            child: Text(_l10n(context).connectAccountAction),
          ),
        ],
      ),
    ).whenComplete(() {
      clientIdController.dispose();
      clientSecretController.dispose();
    });
  }

  Widget _buildManualSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _l10n(context).manualOperationsSection,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _selectedFolderId == null
                    ? null
                    : () async {
                        try {
                          final l10n = AppLocalizations.of(context);
                          await _showProgressDialog(
                            _l10n(context).createBackup,
                            (p, s) => _backupService.performFullBackup(
                              onProgress: p,
                              onStatus: s,
                              l10n: l10n,
                            ),
                          );
                        } on LegacyVaultTokenException {
                          if (!mounted) return;
                          await _showLegacyVaultPrompt();
                        } catch (err) {
                          if (!mounted) return;
                          final msg = BackupManagementScreen.formatBackupErrorMessage(err);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(msg),
                              backgroundColor: Theme.of(context).colorScheme.error,
                            ),
                          );
                        }
                      },
                icon: const Icon(Icons.backup),
                label: Text(_l10n(context).backupNowAction),
                style: ButtonStyle(
                  padding: WidgetStateProperty.all(const EdgeInsets.all(20)),
                  backgroundColor: WidgetStateProperty.all(Theme.of(context).colorScheme.primary),
                  foregroundColor: WidgetStateProperty.all(Theme.of(context).colorScheme.onPrimary),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildScheduleSection() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              title: Text(
                _l10n(context).enableAutoBackup,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              value: _autoEnabled,
              onChanged: (v) => setState(() => _autoEnabled = v),
            ),
            if (_autoEnabled) ...[
              const Divider(),
              Row(
                children: [
                  Expanded(
                    child: ListTile(
                      title: Text(_l10n(context).backupFrequency),
                      subtitle: DropdownButton<String>(
                        value: _frequency,
                        isExpanded: true,
                        items: ['Daily', 'Weekly', 'Monthly']
                            .map(
                              (f) => DropdownMenuItem(value: f, child: Text(f)),
                            )
                            .toList(),
                        onChanged: (v) => setState(() => _frequency = v!),
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListTile(
                      title: Text(_l10n(context).executionTimeLabel),
                      subtitle: TextButton(
                        onPressed: () async {
                          final time = await showTimePicker(
                            context: context,
                            initialTime: _backupTime,
                          );
                          if (time != null) {
                            if (!mounted) return;
                            setState(() => _backupTime = time);
                          }
                        },
                        child: Text(_backupTime.format(context)),
                      ),
                    ),
                  ),
                ],
              ),
              if (_frequency == 'Weekly')
                ListTile(
                  title: Text(_l10n(context).dayOfWeekLabel),
                  subtitle: DropdownButton<int>(
                    value: _dayOfWeek,
                    isExpanded: true,
                    items: [
                      DropdownMenuItem(value: 1, child: Text(_l10n(context).dayMonday)),
                      DropdownMenuItem(value: 2, child: Text(_l10n(context).dayTuesday)),
                      DropdownMenuItem(value: 3, child: Text(_l10n(context).dayWednesday)),
                      DropdownMenuItem(value: 4, child: Text(_l10n(context).dayThursday)),
                      DropdownMenuItem(value: 5, child: Text(_l10n(context).dayFriday)),
                      DropdownMenuItem(value: 6, child: Text(_l10n(context).daySaturday)),
                      DropdownMenuItem(value: 7, child: Text(_l10n(context).daySunday)),
                    ],
                    onChanged: (v) => setState(() => _dayOfWeek = v!),
                  ),
                ),
              if (_frequency == 'Monthly')
                Row(
                  children: [
                    Expanded(
                      child: ListTile(
                        title: Text(_l10n(context).dayOfMonthLabel),
                        subtitle: DropdownButton<int>(
                          value: _dayOfMonth,
                          isExpanded: true,
                          items: List.generate(
                            28,
                            (i) => DropdownMenuItem(
                              value: i + 1,
                              child: Text((i + 1).toString()),
                            ),
                          ),
                          onChanged: (v) => setState(() => _dayOfMonth = v!),
                        ),
                      ),
                    ),
                    Expanded(
                      child: ListTile(
                        title: Text(_l10n(context).monthLabel),
                        subtitle: DropdownButton<int>(
                          value: _month,
                          isExpanded: true,
                          items: [
                            DropdownMenuItem(
                              value: 0,
                              child: Text(_l10n(context).everyMonth),
                            ),
                            ...List.generate(
                              12,
                              (i) => DropdownMenuItem(
                                value: i + 1,
                                child: Text(_l10n(context).monthNumberLabel(i + 1)),
                              ),
                            ),
                          ],
                          onChanged: (v) => setState(() => _month = v!),
                        ),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 16),
              Center(
                child: ElevatedButton(
                  onPressed: _saveSchedule,
                  child: Text(_l10n(context).saveScheduleSettings),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHistorySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              _l10n(context).cloudBackupsHistory,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            IconButton(
              onPressed: _loadHistory,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (_isLoadingHistory)
          const Center(child: CircularProgressIndicator())
        else if (_backupHistory.isEmpty)
          Center(child: Text(_l10n(context).noCloudBackupsYet))
        else
          Table(
            border: TableBorder.all(color: Theme.of(context).dividerColor),
            columnWidths: const {3: FixedColumnWidth(100)},
            children: [
              TableRow(
                decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5)),
                children: [_l10n(context).fileNameColumn, _l10n(context).dateColumn, _l10n(context).sizeColumn, _l10n(context).actionsColumn]
                    .map(
                      (e) => Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          e,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    )
                    .toList(),
              ),
              ..._backupHistory.map(
                (file) => TableRow(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(file.name ?? 'Unknown'),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        BackupManagementScreen.formatBackupTimestamp(file.createdTime),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        '${((int.parse(file.size ?? '0')) / 1024 / 1024).toStringAsFixed(2)} MB',
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(4),
                      child: IconButton(
                        icon: Icon(Icons.restore, color: Theme.of(context).colorScheme.error),
                        onPressed: () => _confirmRestore(file),
                        tooltip: _l10n(context).restoreAction,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }

  Future<void> _confirmRestore(drive.File file) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_l10n(context).criticalRestoreWarning),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _l10n(context).restoreOverwriteWarningLine1,
            ),
            const SizedBox(height: 8),
            Text(
              _l10n(context).irreversibleOperationWarning,
              style: TextStyle(color: Theme.of(context).colorScheme.error, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(_l10n(context).cancel),
          ),
          ElevatedButton(
            style: ButtonStyle(
              backgroundColor: WidgetStateProperty.all(Theme.of(context).colorScheme.error),
              foregroundColor: WidgetStateProperty.all(Theme.of(context).colorScheme.onPrimary),
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(_l10n(context).confirmRestoreOverwriteData),
          ),
        ],
      ),
    );

    if (confirm == true) {
      if (!mounted) return;
      try {
        final l10n = _l10n(context);
        await _showProgressDialog(l10n.restoringDataTitle, (p, s) async {
          s(l10n.downloadingFromDriveStatus);
          await _backupService.restoreFromGDrive(file.id!, onProgress: p);
          s(l10n.restoreSuccessRestartNotice);
        });
      } on LegacyVaultTokenException {
        if (!mounted) return;
        await _showLegacyVaultPrompt();
      } on DatabaseIntegrityException catch (e) {
        if (!mounted) return;
        await _showIntegrityFailureDialog(e);
      } catch (e) {
        if (!mounted) return;
        final msg = BackupManagementScreen.formatBackupErrorMessage(e);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  Future<void> _showIntegrityFailureDialog(DatabaseIntegrityException exception) async {
    final rollback = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(Icons.warning_amber_rounded, color: Theme.of(context).colorScheme.error, size: 48),
        title: Text(_l10n(context).integrityCheckFailedTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _l10n(context).integrityCheckFailureDesc,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Builder(
              builder: (ctx) {
                final isDark = Theme.of(ctx).brightness == Brightness.dark;
                return Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isDark ? Theme.of(context).colorScheme.error.withValues(alpha: 0.15) : Theme.of(context).colorScheme.error.withValues(alpha: 0.08),
                    border: Border.all(color: isDark ? Theme.of(context).colorScheme.error.withValues(alpha: 0.4) : Theme.of(context).colorScheme.error.withValues(alpha: 0.3)),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    _l10n(context).detailsWithValue(exception.details),
                    style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer, fontSize: 12),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            Text(
              _l10n(context).rollbackBackupPreservedNotice(exception.backupPath),
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 8),
            Text(
              _l10n(context).recommendImmediateRollback,
              style: TextStyle(color: Theme.of(context).colorScheme.error, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(_l10n(context).cancelKeepCurrentFile),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onPrimary,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.undo),
            label: Text(_l10n(context).rollbackRestorePreviousNow),
          ),
        ],
      ),
    );

    if (rollback == true && mounted) {
      try {
        await _backupService.revertToRollbackCopy();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_l10n(context).rollbackSuccessRestart),
            backgroundColor: Theme.of(context).colorScheme.secondary,
          ),
        );
      } catch (err) {
        if (!mounted) return;
        final msg = BackupManagementScreen.formatBackupErrorMessage(err);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_l10n(context).rollbackFailedWithDetails(msg)),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  Widget _buildSetupInstructions() {
    return Center(
      child: Column(
        children: [
          Icon(Icons.help_outline, size: 80, color: Theme.of(context).hintColor),
          const SizedBox(height: 16),
          Text(
            _l10n(context).backupSystemDisabled,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            _l10n(context).mustConnectGoogleDriveDesc,
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).textTheme.bodySmall?.color ?? Theme.of(context).hintColor),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _showConfigDialog,
            icon: const Icon(Icons.settings),
            label: Text(_l10n(context).setupConnectionNow),
          ),
        ],
      ),
    );
  }

  Widget _buildFolderSection() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _l10n(context).backupFolderLabel,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _selectedFolderName ?? _l10n(context).noFolderSelectedYet,
                    style: TextStyle(
                      color: _selectedFolderName == null ? Theme.of(context).colorScheme.error : null,
                      fontWeight: _selectedFolderName == null
                          ? FontWeight.bold
                          : null,
                    ),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _showFolderPicker,
                  icon: const Icon(Icons.folder_open),
                  label: Text(_l10n(context).selectFolder),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showFolderPicker() async {
    setState(() => _isLoadingHistory = true);
    List<drive.File> folders = [];
    try {
      folders = await _gDriveService.listFolders();
    } on LegacyVaultTokenException {
      if (!mounted) return;
      setState(() => _isLoadingHistory = false);
      await _showLegacyVaultPrompt();
      return;
    } catch (e) {
      if (!mounted) return;
      final msg = BackupManagementScreen.formatBackupErrorMessage(e);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
    if (!mounted) return;
    setState(() => _isLoadingHistory = false);

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (pickerContext) => AlertDialog(
        title: Text(_l10n(context).selectBackupFolder),
        content: SizedBox(
          width: 400,
          child: folders.isEmpty
              ? Center(child: Text(_l10n(context).noFoldersAvailable))
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: folders.length,
                  itemBuilder: (context, index) {
                    final folder = folders[index];
                    return ListTile(
                      leading: const Icon(Icons.folder),
                      title: Text(folder.name ?? _l10n(context).untitledFolder),
                      onTap: () async {
                        await _gDriveService.saveFolderId(folder.id!);
                        if (!mounted) return;
                        setState(() {
                          _selectedFolderId = folder.id;
                          _selectedFolderName = folder.name;
                        });
                        if (pickerContext.mounted) Navigator.pop(pickerContext);
                        _loadHistory();
                      },
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(pickerContext),
            child: Text(_l10n(context).cancel),
          ),
        ],
      ),
    );
  }

  Widget _buildLogsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _l10n(context).recentActivityLogs,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: _backupLogsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: Text(
                  _l10n(context).errorLoadingBackupLogs,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              );
            }
            if (!snapshot.hasData || snapshot.data!.isEmpty) {
              return Center(child: Text(_l10n(context).noLogsCurrently));
            }

            final logs = snapshot.data!;
            return ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: logs.length,
              separatorBuilder: (context, index) => const Divider(),
              itemBuilder: (context, index) {
                final log = logs[index];
                final isSuccess = log['status'] == 'success';
                final formattedTime = BackupManagementScreen.formatBackupTimestamp(
                  log['timestamp'],
                  pattern: 'yyyy-MM-dd HH:mm:ss',
                );

                return ListTile(
                  leading: Icon(
                    isSuccess ? Icons.check_circle : Icons.error,
                    color: isSuccess ? Theme.of(context).colorScheme.secondary : Theme.of(context).colorScheme.error,
                  ),
                  title: Text(
                    log['trigger_type'] == 'scheduled'
                        ? _l10n(context).scheduledBackupType
                        : _l10n(context).manualBackupType,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(formattedTime),
                      if (log['error_message'] != null)
                        Text(
                          _l10n(context).errorWithMessage('${log['error_message']}'),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                  trailing: Text(
                    isSuccess ? _l10n(context).succeededLabel : _l10n(context).failedLabel,
                    style: TextStyle(
                      color: isSuccess ? Theme.of(context).colorScheme.secondary : Theme.of(context).colorScheme.error,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }

  Future<List<Map<String, dynamic>>> _fetchBackupLogs() async {
    final db = await DatabaseService().database;
    return await db.query('backup_logs', orderBy: 'timestamp DESC', limit: 20);
  }
}
