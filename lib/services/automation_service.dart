import 'dart:async';
import 'package:flutter/material.dart';
import '../core/localization/app_localizations.dart';
import '../utils/service_localization.dart';
import 'audit_service.dart';
import 'backup_service.dart';
import 'app_log.dart';

/// Representation of an automation task alert emitted when a scheduled background task encounters a failure.
class AutomationAlert {
  final String taskCode;
  final String errorCode;
  final String taskName;
  final String message;
  final dynamic error;
  final DateTime timestamp;

  AutomationAlert({
    this.taskCode = '',
    this.errorCode = '',
    required this.taskName,
    required this.message,
    this.error,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();
}

/// Service managing periodic background tasks in the application.
///
/// ### Architectural & Operational Constraints:
/// 1. **Lifecycle & Single-Instance Constraint:**
///    Runs as a singleton on the Flutter UI isolate. It operates only while the application process is running.
///    If the desktop window is closed or the OS terminates the application, background tasks will NOT run until next launch.
/// 2. **Execution Interval & Non-Overlapping Polling:**
///    Runs periodic polling at 1-minute intervals (`Duration(minutes: 1)`). An initial check is deferred by 10 seconds
///    to avoid database lock contention during engine startup and pre-warming passes.
/// 3. **Non-Blocking Fault Isolation:**
///    Each automated task (`BackupService.checkAndRunScheduledBackup`, `AuditService.checkAndPruneScheduled`) is wrapped
///    in an independent try-catch block so that the failure of one task does not halt subsequent automated tasks or crash the timer loop.
/// 4. **Visual UI Notification & Failure Tracking:**
///    Persistent diagnostic errors are recorded to [AppLog.error]. If an automated background task fails, a visible alert
///    is dispatched to [onVisualAlertRequired] or displayed via [messengerKey]/[navigatorKey] to notify the laboratory staff.
class AutomationService {
  static final AutomationService _instance = AutomationService._internal();
  factory AutomationService() => _instance;
  AutomationService._internal();

  Timer? _backupTimer;
  final BackupService _backupService = BackupService();

  static GlobalKey<NavigatorState>? navigatorKey;
  static GlobalKey<ScaffoldMessengerState>? messengerKey;
  static void Function(AutomationAlert alert)? onVisualAlertRequired;

  static final ValueNotifier<AutomationAlert?> _latestAlertNotifier = ValueNotifier<AutomationAlert?>(null);
  static ValueNotifier<AutomationAlert?> get latestAlertNotifier => _latestAlertNotifier;
  static AutomationAlert? get latestAlert => _latestAlertNotifier.value;

  /// Starts the scheduled automation loop.
  void start() {
    // Stop any existing timer
    stop();

    // Run every 60 seconds
    _backupTimer = Timer.periodic(const Duration(minutes: 1), (timer) {
      checkTasks();
    });

    // Run first check after a delay to avoid startup contention
    Future.delayed(const Duration(seconds: 10), () {
      checkTasks();
    });
  }

  /// Stops the background timer.
  void stop() {
    _backupTimer?.cancel();
    _backupTimer = null;
  }

  /// Checks and runs scheduled automation tasks.
  /// Exposed for testing and periodic timer callbacks.
  Future<void> checkTasks() async {
    // 1. Scheduled automated backup
    try {
      await _backupService.checkAndRunScheduledBackup();
    } catch (e, stack) {
      AppLog.error('AutomationService Backup Error: $e', e, stack);
      _dispatchAlert(
        taskCode: AutomationTaskCode.scheduledBackup,
        errorCode: ServiceErrorCode.scheduledBackupFailed,
        taskName: AutomationTaskCode.scheduledBackup,
        message: 'Scheduled backup failed: $e',
        error: e,
      );
    }

    // 2. Scheduled audit log pruning and archiving
    try {
      await AuditService().checkAndPruneScheduled();
    } catch (e, stack) {
      AppLog.error('AutomationService Audit Prune Error: $e', e, stack);
      _dispatchAlert(
        taskCode: AutomationTaskCode.auditArchive,
        errorCode: ServiceErrorCode.auditArchiveFailed,
        taskName: AutomationTaskCode.auditArchive,
        message: 'Scheduled audit log archiving failed: $e',
        error: e,
      );
    }
  }

  static void _dispatchAlert({
    required String taskCode,
    required String errorCode,
    required String taskName,
    required String message,
    dynamic error,
  }) {
    final alert = AutomationAlert(
      taskCode: taskCode,
      errorCode: errorCode,
      taskName: taskName,
      message: message,
      error: error,
    );
    _latestAlertNotifier.value = alert;
    onVisualAlertRequired?.call(alert);

    final navCtx = navigatorKey?.currentContext;
    final l10n = navCtx != null ? AppLocalizations.of(navCtx) : null;
    final displayMsg = ServiceLocalization.translateAutomationAlert(alert, l10n: l10n);

    // 1. Try displaying via global ScaffoldMessengerState key
    final messenger = messengerKey?.currentState;
    if (messenger != null) {
      try {
        messenger.removeCurrentSnackBar();
        messenger.showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.error_outline, color: Colors.white),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    displayMsg,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.red.shade800,
            duration: const Duration(seconds: 6),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      } catch (err) {
        AppLog.warning('Failed to show automation alert via messengerKey: $err');
      }
    }

    // 2. Fallback to navigatorKey context
    final navContext = navigatorKey?.currentContext;
    if (navContext != null && navContext.mounted) {
      try {
        ScaffoldMessenger.maybeOf(navContext)?.removeCurrentSnackBar();
        ScaffoldMessenger.maybeOf(navContext)?.showSnackBar(
          SnackBar(
            content: Text(displayMsg),
            backgroundColor: Colors.red.shade800,
            duration: const Duration(seconds: 6),
            behavior: SnackBarBehavior.floating,
          ),
        );
      } catch (err) {
        AppLog.warning('Failed to show automation alert via navContext: $err');
      }
    }
  }

  /// Resets alert states (useful between test runs).
  static void resetAlertState() {
    _latestAlertNotifier.value = null;
  }
}
