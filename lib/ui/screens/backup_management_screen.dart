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
        icon: const Icon(
          Icons.lock_reset_rounded,
          color: Colors.orange,
          size: 48,
        ),
        title: const Text(
          'تحديث أمان الاتصال بـ Google Drive',
          textAlign: TextAlign.center,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'تم اكتشاف بيانات اعتماد مخزنة بصيغة أمان قديمة (Legacy Vault Token).',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            const Text(
              'لحماية بيانات المعمل وضمان أمان النسخ الاحتياطية السحابية، يتطلب النظام إعادة ربط حساب Google Drive لتحديث التشفير إلى المعيار الحديث (AES-GCM 256-bit).',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            Builder(
              builder: (ctx) {
                final isDark = Theme.of(ctx).brightness == Brightness.dark;
                return Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.orange.withValues(alpha: 0.15) : Colors.orange.withValues(alpha: 0.1),
                    border: Border.all(
                      color: isDark ? Colors.orange.withValues(alpha: 0.4) : Colors.orange.withValues(alpha: 0.3),
                    ),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.info_outline, color: Colors.orange, size: 20),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'يرجى الضغط على "إعادة ربط الحساب الآن" لإعادة المصادقة.',
                          style: TextStyle(fontSize: 12),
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
            child: const Text('لاحقاً'),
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
            label: const Text('إعادة ربط الحساب الآن'),
          ),
        ],
      ),
    );
  }

  /// Formats raw technical exceptions into clear, localized user-friendly messages.
  static String formatBackupErrorMessage(dynamic error) {
    if (error == null) return 'حدث خطأ غير متوقع أثناء عملية النسخ الاحتياطي.';

    final raw = error.toString().trim();

    // 1. Google Drive Connection & Folder Configuration
    if (raw.contains('Google Drive backup folder has not been selected') ||
        raw.contains('gdrive_backup_folder_id') ||
        raw.contains('مجلد النسخ الاحتياطي')) {
      return 'لم يتم تحديد مجلد النسخ الاحتياطي على Google Drive. يرجى اختيار المجلد أولاً من الإعدادات.';
    }
    if (raw.contains('Google Drive is not authenticated or connected') ||
        raw.contains('غير متصل بـ Google Drive') ||
        raw.contains('not connected') ||
        raw.contains('not authenticated')) {
      return 'تطبيق Google Drive غير متصل أو غير مسجل الدخول. يرجى إعداد الاتصال أولاً.';
    }

    // 2. Vault and Security Exceptions
    if (error is LegacyVaultTokenException || raw.contains('LegacyVaultTokenException')) {
      return 'تم اكتشاف بيانات اعتماد بالصيغة القديمة. يرجى إعادة ربط حساب Google Drive لتحديث التشفير.';
    }
    if (error is VaultKeyPersistenceException || raw.contains('VaultKeyPersistenceException')) {
      return 'فشل الوصول إلى مفتاح التشفير الآمن لنظام التشغيل (Windows DPAPI). يرجى التحقق من صلاحيات النظام.';
    }
    if (error is VaultEncryptionException || raw.contains('VaultEncryptionException')) {
      return 'فشل تشفير أو فك تشفير النسخة الاحتياطية. يرجى التحقق من مفتاح التشفير وصلاحيات التطبيق.';
    }

    // 3. Database Integrity Failures
    if (error is DatabaseIntegrityException || raw.contains('DatabaseIntegrityException')) {
      return 'فشل فحص سلامة قاعدة البيانات المستعادة. تم الاحتفاظ بنسخة احتياطية سابقة تلقائياً.';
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
      return 'تعذر الاتصال بخوادم Google Drive. يرجى التحقق من اتصالك بالإنترنت والمحاولة مجدداً.';
    }

    // 5. Storage Quota Exceeded
    if (raw.contains('quotaExceeded') ||
        raw.contains('storageQuotaExceeded') ||
        raw.contains('insufficient space') ||
        raw.contains('disk full') ||
        raw.contains('No space left')) {
      return 'مساحة التخزين غير كافية على Google Drive أو على القرص الصلب لإتمام العملية.';
    }

    // 6. File Not Found
    if (raw.contains('404') ||
        raw.contains('notFound') ||
        raw.contains('File not found') ||
        raw.contains('الملف غير موجود')) {
      return 'ملف النسخة الاحتياطية المطلوب غير موجود أو تم حذفه من Google Drive.';
    }

    // 7. Authentication, Token Expiry, and Permissions
    if (raw.contains('401') ||
        raw.contains('403') ||
        raw.contains('invalid_grant') ||
        raw.contains('unauthorized') ||
        raw.contains('insufficient permissions') ||
        raw.contains('Access denied') ||
        raw.contains('Token expired')) {
      return 'انتهت صلاحية جلسة Google Drive أو لا تملك الصلاحيات الكافية. يرجى إعادة إعداد الاتصال.';
    }

    // 8. Corrupt or Invalid File
    if (raw.contains('FormatException') ||
        raw.contains('Bad state') ||
        raw.contains('corrupt') ||
        raw.contains('invalid archive') ||
        raw.contains('not a valid database')) {
      return 'صيغة ملف النسخة الاحتياطية غير صالحة أو الملف تالف.';
    }

    // 9. Generic Exception fallback: strip prefixes like 'Exception: '
    String cleaned = raw;
    if (cleaned.startsWith('Exception: ')) {
      cleaned = cleaned.substring('Exception: '.length).trim();
    } else if (cleaned.startsWith('StateError: ')) {
      cleaned = cleaned.substring('StateError: '.length).trim();
    }
    return 'فشلت عملية النسخ الاحتياطي: $cleaned';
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
          _selectedFolderName = "مجلد موجود (تحقق الحساب)";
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
        const SnackBar(content: Text('تم حفظ إعدادات الجدولة بنجاح')),
      );
    }
  }

  Future<void> _showProgressDialog(
    String title,
    Future<void> Function(Function(double), Function(String)) task,
  ) async {
    double progress = 0;
    String status = "جاري البدء...";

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
                const Icon(Icons.error_outline, color: Colors.white),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    friendlyMsg,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.red.shade800,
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
        title: const Text('إدارة النسخ الاحتياطي السحابي (Google Drive)'),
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
        ? (isDark ? Colors.green.withValues(alpha: 0.15) : Colors.green.withValues(alpha: 0.1))
        : (isDark ? Colors.orange.withValues(alpha: 0.15) : Colors.orange.withValues(alpha: 0.1));
    final cardBorder = _isConnected
        ? (isDark ? Colors.green.withValues(alpha: 0.4) : Colors.green.withValues(alpha: 0.3))
        : (isDark ? Colors.orange.withValues(alpha: 0.4) : Colors.orange.withValues(alpha: 0.3));

    return Card(
      color: cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: cardBorder),
      ),
      child: ListTile(
        leading: Icon(
          _isConnected ? Icons.cloud_done : Icons.cloud_off,
          color: _isConnected ? Colors.green : Colors.orange,
          size: 40,
        ),
        title: Text(
          _isConnected ? 'متصل بـ Google Drive' : 'غير متصل بـ Google Drive',
        ),
        subtitle: Text(
          _isConnected
              ? 'يمكنك الآن إجراء عمليات النسخ والجدولة.'
              : 'يرجى إعداد الاتصال للتمكن من النسخ السحابي.',
        ),
        trailing: ElevatedButton(
          onPressed: _showConfigDialog,
          child: Text(_isConnected ? 'إعادة الإعداد' : 'إعداد الاتصال'),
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
        title: const Text('إعداد Google Drive API'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'يرجى إدخال بيانات مشروع Google Cloud Console الخاص بك.',
              style: TextStyle(fontSize: 12),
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
            child: const Text('إلغاء'),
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
                    backgroundColor: Colors.red.shade800,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
            child: const Text('ربط الحساب'),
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
        const Text(
          'عمليات يدوية',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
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
                            l10n?.createBackup ?? 'إنشاء نسخة احتياطية',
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
                              backgroundColor: Colors.red.shade800,
                            ),
                          );
                        }
                      },
                icon: const Icon(Icons.backup),
                label: const Text('نسخ احتياطي الآن'),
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
              title: const Text(
                'تفعيل النسخ الاحتياطي التلقائي',
                style: TextStyle(fontWeight: FontWeight.bold),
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
                      title: const Text('تكرار النسخ'),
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
                      title: const Text('وقت التنفيذ'),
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
                  title: const Text('اليوم في الأسبوع'),
                  subtitle: DropdownButton<int>(
                    value: _dayOfWeek,
                    isExpanded: true,
                    items: const [
                      DropdownMenuItem(value: 1, child: Text('الإثنين')),
                      DropdownMenuItem(value: 2, child: Text('الثلاثاء')),
                      DropdownMenuItem(value: 3, child: Text('الأربعاء')),
                      DropdownMenuItem(value: 4, child: Text('الخميس')),
                      DropdownMenuItem(value: 5, child: Text('الجمعة')),
                      DropdownMenuItem(value: 6, child: Text('السبت')),
                      DropdownMenuItem(value: 7, child: Text('الأحد')),
                    ],
                    onChanged: (v) => setState(() => _dayOfWeek = v!),
                  ),
                ),
              if (_frequency == 'Monthly')
                Row(
                  children: [
                    Expanded(
                      child: ListTile(
                        title: const Text('اليوم في الشهر'),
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
                        title: const Text('الشهر'),
                        subtitle: DropdownButton<int>(
                          value: _month,
                          isExpanded: true,
                          items: [
                            const DropdownMenuItem(
                              value: 0,
                              child: Text('كل شهر'),
                            ),
                            ...List.generate(
                              12,
                              (i) => DropdownMenuItem(
                                value: i + 1,
                                child: Text('شهر ${i + 1}'),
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
                  child: const Text('حفظ إعدادات الجدولة'),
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
            const Text(
              'سجل النسخ السحابية',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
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
          const Center(child: Text('لا توجد نسخ احتياطية سحابية حالياً.'))
        else
          Table(
            border: TableBorder.all(color: Theme.of(context).dividerColor),
            columnWidths: const {3: FixedColumnWidth(100)},
            children: [
              TableRow(
                decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5)),
                children: ['اسم الملف', 'التاريخ', 'الحجم', 'إجراءات']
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
                        icon: const Icon(Icons.restore, color: Colors.red),
                        onPressed: () => _confirmRestore(file),
                        tooltip: 'استعادة',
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
        title: const Text('تحذير شديد (استعادة البيانات)'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'سيؤدي هذا الإجراء إلى استبدال كافة بيانات النظام الحالية بالنسخة الاحتياطية المختارة.',
            ),
            SizedBox(height: 8),
            Text(
              'هذه العملية لا يمكن التراجع عنها وستفقد أي بيانات لم يتم نسخها.',
              style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            style: ButtonStyle(
              backgroundColor: WidgetStateProperty.all(Colors.red),
              foregroundColor: WidgetStateProperty.all(Colors.white),
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('تأكيد الاستعادة وتدمير البيانات الحالية'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      if (!mounted) return;
      try {
        await _showProgressDialog('جاري استعادة البيانات', (p, s) async {
          s('جاري التحميل من Google Drive...');
          await _backupService.restoreFromGDrive(file.id!, onProgress: p);
          s('تمت الاستعادة بنجاح. يرجى إعادة تشغيل التطبيق.');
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
            backgroundColor: Colors.red.shade800,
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
        icon: const Icon(Icons.warning_amber_rounded, color: Colors.red, size: 48),
        title: const Text('تحذير: فشل فحص سلامة قاعدة البيانات المستعادة'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'تم استرجاع ملف قاعدة البيانات ولكن عند التحقق من سلامة الجداول (PRAGMA integrity_check) تم اكتشاف أخطاء تلف.',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Builder(
              builder: (ctx) {
                final isDark = Theme.of(ctx).brightness == Brightness.dark;
                return Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.red.withValues(alpha: 0.15) : Colors.red.withValues(alpha: 0.08),
                    border: Border.all(color: isDark ? Colors.red.withValues(alpha: 0.4) : Colors.red.withValues(alpha: 0.3)),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'التفاصيل: ${exception.details}',
                    style: TextStyle(color: isDark ? Colors.red.shade200 : Colors.red.shade900, fontSize: 12),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            Text(
              'لحماية بيانات المعمل، تم الاحتفاظ بنسخة تراجعية كاملة من قاعدة بياناتك السابقة في:\n${exception.backupPath}',
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 8),
            const Text(
              'يوصى بشدة بالتراجع فوراً واستعادة نسختك السابقة لتجنب فقدان البيانات أو تعطل النظام.',
              style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء والاحتفاظ بالملف الحالي'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.undo),
            label: const Text('تراجع واستعادة النسخة السابقة (.bak) الآن'),
          ),
        ],
      ),
    );

    if (rollback == true && mounted) {
      try {
        await _backupService.revertToRollbackCopy();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم استرجاع النسخة السابقة بنجاح. يرجى إعادة تشغيل التطبيق.'),
            backgroundColor: Colors.green,
          ),
        );
      } catch (err) {
        if (!mounted) return;
        final msg = BackupManagementScreen.formatBackupErrorMessage(err);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('فشل التراجع: $msg'),
            backgroundColor: Colors.red.shade800,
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
          const Text(
            'نظام النسخ الاحتياطي غير مفعل',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'يجب ربط التطبيق بحساب Google Drive الخاص بالمعمل للتمكن من حفظ واسترجاع البيانات سحابياً.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).textTheme.bodySmall?.color ?? Theme.of(context).hintColor),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _showConfigDialog,
            icon: const Icon(Icons.settings),
            label: const Text('إعداد الاتصال الآن'),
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
            const Text(
              'مجلد النسخ الاحتياطي',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _selectedFolderName ?? 'لم يتم اختيار مجلد بعد.',
                    style: TextStyle(
                      color: _selectedFolderName == null ? Colors.red : null,
                      fontWeight: _selectedFolderName == null
                          ? FontWeight.bold
                          : null,
                    ),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _showFolderPicker,
                  icon: const Icon(Icons.folder_open),
                  label: const Text('اختيار مجلد'),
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
          backgroundColor: Colors.red.shade800,
        ),
      );
    }
    if (!mounted) return;
    setState(() => _isLoadingHistory = false);

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (pickerContext) => AlertDialog(
        title: const Text('اختر مجلد النسخ الاحتياطي'),
        content: SizedBox(
          width: 400,
          child: folders.isEmpty
              ? const Center(child: Text('لا توجد مجلدات متاحة.'))
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: folders.length,
                  itemBuilder: (context, index) {
                    final folder = folders[index];
                    return ListTile(
                      leading: const Icon(Icons.folder),
                      title: Text(folder.name ?? 'بدون اسم'),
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
            child: const Text('إلغاء'),
          ),
        ],
      ),
    );
  }

  Widget _buildLogsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'سجل النشاط (آخر 20 عملية)',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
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
                  'تعذر تحميل سجلات النسخ الاحتياطي، يرجى المحاولة لاحقاً',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              );
            }
            if (!snapshot.hasData || snapshot.data!.isEmpty) {
              return const Center(child: Text('لا توجد سجلات حالياً.'));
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
                    color: isSuccess ? Colors.green : Colors.red,
                  ),
                  title: Text(
                    log['trigger_type'] == 'scheduled'
                        ? 'نسخ مجدول'
                        : 'نسخ يدوي',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(formattedTime),
                      if (log['error_message'] != null)
                        Text(
                          'خطأ: ${log['error_message']}',
                          style: const TextStyle(
                            color: Colors.red,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                  trailing: Text(
                    isSuccess ? 'نجح' : 'فشل',
                    style: TextStyle(
                      color: isSuccess ? Colors.green : Colors.red,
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
