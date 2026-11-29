import 'dart:convert';
import 'package:flutter/material.dart';
import '../core/localization/app_localizations.dart';
import '../models/audit_log_model.dart';
import '../services/app_log.dart';
import '../services/audit_service.dart';
import '../services/automation_service.dart';
import '../services/google_drive_service.dart';
import '../services/user_service.dart';

/// Structured error codes emitted by core services (locale-independent).
class ServiceErrorCode {
  // UserService error codes
  static const String cannotSuspendLastAdmin = 'user_cannot_suspend_last_admin';
  static const String duplicateUsername = 'user_duplicate_username';
  static const String sessionUserMismatch = 'security_session_user_mismatch';
  static const String callerIdNotFound = 'security_caller_id_not_found';
  static const String callerIdentityMismatch = 'security_caller_identity_mismatch';
  static const String callerUsernameNotFound = 'security_caller_username_not_found';
  static const String adminSessionRequired = 'security_admin_session_required';
  static const String adminLoginRequired = 'security_admin_login_required';
  static const String adminRoleRequired = 'security_admin_role_required';
  static const String authenticatedUserRequired = 'security_authenticated_user_required';
  static const String callerVerificationFailed = 'security_caller_verification_failed';
  static const String adminRequiredToEditOthers = 'security_admin_required_to_edit_others';
  static const String cannotRenameRootAdmin = 'user_cannot_rename_root_admin';
  static const String cannotDemoteRootAdmin = 'user_cannot_demote_root_admin';
  static const String rootAdminSelfPasswordOnly = 'user_root_admin_self_password_only';
  static const String adminRequiredToChangeRole = 'security_admin_required_to_change_role';
  static const String adminRequiredToDemoteAdmin = 'security_admin_required_to_demote_admin';
  static const String cannotDemoteLastAdmin = 'user_cannot_demote_last_admin';
  static const String accountLocked = 'user_account_locked';
  static const String accountSuspended = 'user_account_suspended';
  static const String recoveryDeviceThrottle = 'user_recovery_device_throttle';
  static const String recoveryDeviceHourlyCap = 'user_recovery_device_hourly_cap';
  static const String recoveryPendingExists = 'user_recovery_pending_exists';
  static const String recoveryAccountHourlyCap = 'user_recovery_account_hourly_cap';

  // GoogleDriveService error codes
  static const String gdriveKeyReadFailed = 'gdrive_key_read_failed';
  static const String gdriveKeyCorrupted = 'gdrive_key_corrupted';
  static const String gdriveKeyWriteFailed = 'gdrive_key_write_failed';
  static const String gdriveEncryptionFailed = 'gdrive_encryption_failed';
  static const String gdriveLegacyVaultToken = 'gdrive_legacy_vault_token';
  static const String gdriveInvalidVaultFormat = 'gdrive_invalid_vault_format';
  static const String gdriveMissingCredentials = 'gdrive_missing_credentials';
  static const String gdriveNotConnected = 'gdrive_not_connected';
  static const String gdriveFolderNotSelected = 'gdrive_folder_not_selected';

  // AuditService & AutomationService alert codes
  static const String auditPersistenceFailure = 'audit_persistence_failure';
  static const String scheduledBackupFailed = 'automation_scheduled_backup_failed';
  static const String auditArchiveFailed = 'automation_audit_archive_failed';

  // Backup, Inventory, Patient, Report & Test service error codes
  static const String backupNoRollbackCopy = 'backup_no_rollback_copy';
  static const String backupRollbackIntegrityFailed = 'backup_rollback_integrity_failed';
  static const String backupDriveConnectionFailed = 'backup_drive_connection_failed';
  static const String inventoryNameRequired = 'inventory_name_required';
  static const String inventoryQuantityRequired = 'inventory_quantity_required';
  static const String inventoryQuantityInvalid = 'inventory_quantity_invalid';
  static const String inventoryThresholdRequired = 'inventory_threshold_required';
  static const String inventoryThresholdInvalid = 'inventory_threshold_invalid';
  static const String inventoryExpiryInvalid = 'inventory_expiry_invalid';
  static const String inventoryExpiryInPast = 'inventory_expiry_in_past';
  static const String inventoryInUse = 'inventory_in_use';
  static const String inventoryItemNotFound = 'inventory_item_not_found';
  static const String inventoryItemExpired = 'inventory_item_expired';
  static const String inventoryInsufficientStock = 'inventory_insufficient_stock';
  static const String inventoryCheckFailed = 'inventory_check_failed';
  static const String patientRoleConflict = 'security_patient_role_conflict';
  static const String patientAdminRequiredToUnapprove = 'patient_admin_required_to_unapprove';
  static const String reportAdminRequiredToRevert = 'report_admin_required_to_revert';
  static const String testNameRequired = 'test_name_required';
  static const String testPriceInvalid = 'test_price_invalid';
  static const String testIdInvalid = 'test_id_invalid';
  static const String testConsumptionInvalid = 'test_consumption_invalid';
  static const String testFieldNameRequired = 'test_field_name_required';
  static const String testFieldIdInvalid = 'test_field_id_invalid';
  static const String passwordCannotBeAdmin = 'password_cannot_be_admin';
  static const String passwordMinLength = 'password_min_length';
  static const String rejectionReasonRequired = 'rejection_reason_required';
}

/// Structured audit log action codes stored in `audit_logs.action_code`.
class AuditActionCode {
  static const String userSuspended = 'user.suspended';
  static const String userUnsuspended = 'user.unsuspended';
  static const String userAdded = 'user.added';
  static const String userRenamed = 'user.renamed';
  static const String userRoleChanged = 'user.role_changed';
  static const String userDeleted = 'user.deleted';
  static const String loginRejectedSuspended = 'auth.login_rejected_suspended';
  static const String loginRejectedLocked = 'auth.login_rejected_locked';
  static const String passwordHashUpgraded = 'auth.password_hash_upgraded';
  static const String accountLockedOut = 'auth.account_locked_out';
  static const String loginFailedAttempt = 'auth.login_failed_attempt';
  static const String accountLockoutCleared = 'auth.lockout_cleared';
  static const String unlockRequested = 'request.unlock_requested';
  static const String passwordRecoveryRequested = 'request.password_recovery_requested';
  static const String unapproveResultRequested = 'request.unapprove_result_requested';
  static const String adminRequestUpdated = 'request.status_updated';
  static const String passwordResetByAdmin = 'user.password_reset';
  static const String gdriveLegacyVaultDetected = 'gdrive.legacy_vault_detected';
  static const String gdriveUnknownFormat = 'gdrive.unknown_vault_format';
  static const String gdriveAuthTagFailed = 'gdrive.auth_tag_failed';
  static const String gdriveDecryptFailed = 'gdrive.decrypt_failed';
  static const String reportDeleted = 'report.deleted';
  static const String reportUnapproved = 'report.unapproved';
  static const String reportStatusChanged = 'report.status_changed';
  static const String inventoryStockDeducted = 'inventory.stock_deducted';
  static const String inventoryStockRestored = 'inventory.stock_restored';
  static const String patientTestResultsSaved = 'patient.test_results_saved';
  static const String patientTestUnapproved = 'patient.test_unapproved';
  static const String patientTestStatusChanged = 'patient.test_status_changed';
  static const String patientDeleted = 'patient.deleted';
  static const String receiptIssued = 'pdf.receipt_issued';
  static const String dbMigrationStarted = 'db.migration_started';
  static const String dbMigrationCancelled = 'db.migration_cancelled';
  static const String dbMigrationCompleted = 'db.migration_completed';
  static const String dbMigrationWarning = 'db.migration_warning';
  static const String dbMigrationDecision = 'db.migration_decision';
  static const String dbDoctorsMerged = 'db.doctors_merged';
  static const String settingsLabProfileUpdated = 'settings.lab_profile_updated';
  static const String settingsImageUpdated = 'settings.image_updated';
  static const String testAdded = 'test.added';
  static const String testUpdated = 'test.updated';
  static const String testDisabled = 'test.disabled';
  static const String testDeleted = 'test.deleted';
  static const String testFieldDeleted = 'test.field_deleted';
  static const String doctorAdded = 'doctor.added';
  static const String doctorUpdated = 'doctor.updated';
  static const String doctorDeleted = 'doctor.deleted';
  static const String adminRequestRejected = 'admin_request.rejected';
}

/// Structured automation task codes.
class AutomationTaskCode {
  static const String scheduledBackup = 'scheduled_backup';
  static const String auditArchive = 'audit_archive';
}

/// Translates structured service errors, alerts, and audit log entries to the active locale.
class ServiceLocalization {
  static bool _isArabic(AppLocalizations? l10n, [Locale? locale]) {
    final code = locale?.languageCode ?? l10n?.localeName ?? 'ar';
    return code.toLowerCase().startsWith('ar');
  }

  /// Translates an [AuditLogModel] using its structured [AuditLogModel.actionCode] and [AuditLogModel.params],
  /// falling back to the raw [AuditLogModel.action] string for legacy rows.
  static String translateAuditLog(
    AuditLogModel log, {
    AppLocalizations? l10n,
    Locale? locale,
  }) {
    final code = log.actionCode;
    if (code == null || code.isEmpty) {
      return log.action;
    }
    final params = log.params ?? const <String, dynamic>{};
    final ar = _isArabic(l10n, locale);

    String p(String key, [String fallback = '']) =>
        params[key]?.toString() ?? fallback;

    switch (code) {
      case AuditActionCode.userSuspended:
        return ar
            ? 'تعطيل حساب المستخدم "${p('username')}"'
            : 'Suspended user account "${p('username')}"';
      case AuditActionCode.userUnsuspended:
        return ar
            ? 'إلغاء تعطيل حساب المستخدم "${p('username')}"'
            : 'Unsuspended user account "${p('username')}"';
      case AuditActionCode.userAdded:
        return ar
            ? 'إضافة مستخدم جديد: "${p('username')}" بصلاحية "${p('role')}"'
            : 'Added new user "${p('username')}" with role "${p('role')}"';
      case AuditActionCode.userRenamed:
        return ar
            ? 'تعديل اسم المستخدم من "${p('oldUsername')}" إلى "${p('newUsername')}"'
            : 'Renamed user from "${p('oldUsername')}" to "${p('newUsername')}"';
      case AuditActionCode.userRoleChanged:
        return ar
            ? 'تعديل صلاحية المستخدم "${p('username')}" من "${p('oldRole')}" إلى "${p('newRole')}"'
            : 'Changed role of "${p('username')}" from "${p('oldRole')}" to "${p('newRole')}"';
      case AuditActionCode.userDeleted:
        return ar
            ? 'حذف المستخدم "${p('username')}" ذو الصلاحية "${p('role')}"'
            : 'Deleted user "${p('username')}" (role: "${p('role')}")';
      case AuditActionCode.loginRejectedSuspended:
        return ar
            ? 'محاولة تسجيل دخول مرفوضة لحساب معطل: "${p('username')}"'
            : 'Rejected login attempt for suspended account: "${p('username')}"';
      case AuditActionCode.loginRejectedLocked:
        return ar
            ? 'محاولة تسجيل دخول مرفوضة لحساب مقفل مؤقتاً: "${p('username')}" (متبقي ${p('remainingMinutes')} دقيقة)'
            : 'Rejected login attempt for locked account "${p('username')}" (${p('remainingMinutes')} min remaining)';
      case AuditActionCode.passwordHashUpgraded:
        return ar
            ? 'ترقية تجزئة كلمة المرور للمستخدم "${p('username')}" إلى معيار PBKDF2 الحديث (${p('iterations')} تكرار)'
            : 'Upgraded password hash for "${p('username')}" to PBKDF2 (${p('iterations')} iterations)';
      case AuditActionCode.accountLockedOut:
        return ar
            ? 'قفل أمني للحساب "${p('username')}" بعد ${p('attempts')} محاولات دخول فاشلة متتالية لمدة ${p('durationMinutes')} دقيقة'
            : 'Locked account "${p('username')}" after ${p('attempts')} failed attempts for ${p('durationMinutes')} min';
      case AuditActionCode.loginFailedAttempt:
        return ar
            ? 'فشل محاولة تسجيل دخول للحساب "${p('username')}" (المحاولة ${p('attempt')} من ${p('maxAttempts')})'
            : 'Failed login attempt for "${p('username')}" (attempt ${p('attempt')} of ${p('maxAttempts')})';
      case AuditActionCode.accountLockoutCleared:
        return ar
            ? 'إلغاء القفل الأمني لحساب المستخدم "${p('username')}"'
            : 'Cleared security lockout for user "${p('username')}"';
      case AuditActionCode.unlockRequested:
        return ar
            ? 'طلب إلغاء قفل الحساب للمستخدم "${p('username')}"'
            : 'Account unlock requested for user "${p('username')}"';
      case AuditActionCode.passwordRecoveryRequested:
        return ar
            ? 'طلب استعادة كلمة مرور للمستخدم "${p('username')}"'
            : 'Password recovery requested for user "${p('username')}"';
      case AuditActionCode.unapproveResultRequested:
        return ar
            ? 'طلب إلغاء اعتماد نتيجة الفحص "${p('testName')}" (رقم #${p('patientTestId')})'
            : 'Unapproval requested for test "${p('testName')}" (#${p('patientTestId')})';
      case AuditActionCode.adminRequestUpdated:
        final reason = p('rejectionReason');
        final suffix = reason.isNotEmpty
            ? (ar ? ' (سبب الرفض: $reason)' : ' (reason: $reason)')
            : '';
        return ar
            ? 'تحديث حالة الطلب #${p('requestId')} (${p('requestType')} للمستخدم "${p('targetUser')}") إلى: ${p('status')}$suffix'
            : 'Updated request #${p('requestId')} (${p('requestType')} for "${p('targetUser')}") to ${p('status')}$suffix';
      case AuditActionCode.passwordResetByAdmin:
        return ar
            ? 'إعادة تعيين كلمة المرور للمستخدم "${p('username')}" وإلغاء أي قفل أمني نشط'
            : 'Reset password for user "${p('username')}" and cleared any active lockout';
      case AuditActionCode.gdriveLegacyVaultDetected:
        return ar
            ? 'تحذير: تم اكتشاف بيانات اعتماد مشفرة بالصيغة القديمة (Legacy XOR) في Google Drive وتتطلب إعادة تهيئة'
            : 'Warning: Legacy XOR Google Drive credentials detected; re-authentication required';
      case AuditActionCode.gdriveUnknownFormat:
        return ar
            ? 'تحذير أمني: صيغة تشفير غير معروفة في مخزن بيانات Google Drive'
            : 'Security warning: Unknown encryption format in Google Drive vault';
      case AuditActionCode.gdriveAuthTagFailed:
        return ar
            ? 'تحذير أمني: فشل التحقق من صحة بيانات Google Drive المشفرة بـ AES-GCM (اكتشاف تلاعب)'
            : 'Security warning: AES-GCM authentication tag verification failed for Google Drive credentials';
      case AuditActionCode.gdriveDecryptFailed:
        return ar
            ? 'فشل فك تشفير بيانات اعتماد Google Drive: ${p('detail')}'
            : 'Failed to decrypt Google Drive credentials: ${p('detail')}';
      case AuditActionCode.reportDeleted:
        return ar
            ? 'حذف التقرير "${p('title')}" (معرف: ${p('reportId')})'
            : 'Deleted report "${p('title')}" (ID: ${p('reportId')})';
      case AuditActionCode.inventoryStockDeducted:
        return ar
            ? 'خصم تلقائي للمخزون: ${p('quantity')} (${p('itemName')}) لفحص المريض #${p('patientTestId')}'
            : 'Automatically deducted ${p('quantity')} (${p('itemName')}) for patient test #${p('patientTestId')}';
      case AuditActionCode.inventoryStockRestored:
        return ar
            ? 'استرجاع تلقائي للمخزون: ${p('quantity')} (${p('itemName')}) لفحص المريض #${p('patientTestId')}'
            : 'Automatically restored ${p('quantity')} (${p('itemName')}) for patient test #${p('patientTestId')}';
      case AuditActionCode.reportUnapproved:
        return ar
            ? 'تنبيه أمني رقابي: تم إلغاء اعتماد التقرير "${p('title')}" (ID: ${p('reportId')}) وإعادته إلى مسودة'
            : 'Security audit: Unapproved report "${p('title')}" (ID: ${p('reportId')}) back to draft';
      case AuditActionCode.reportStatusChanged:
        return ar
            ? 'تغيير حالة التقرير "${p('title')}" من ${p('oldStatus')} إلى ${p('newStatus')}'
            : 'Changed report "${p('title')}" status from ${p('oldStatus')} to ${p('newStatus')}';
      case AuditActionCode.patientTestResultsSaved:
        return ar
            ? 'حفظ وتحديث نتائج التحليل "${p('testName')}" (معرف: ${p('patientTestId')}، حالة: ${p('status')})'
            : 'Saved test results for "${p('testName')}" (ID: ${p('patientTestId')}, status: ${p('status')})';
      case AuditActionCode.patientTestUnapproved:
        return ar
            ? 'تنبيه أمني رقابي: تم إلغاء اعتماد التحليل "${p('testName')}" (معرف: ${p('patientTestId')}) وإعادته إلى: ${p('status')}'
            : 'Security audit: Unapproved test "${p('testName')}" (ID: ${p('patientTestId')}) to ${p('status')}';
      case AuditActionCode.patientTestStatusChanged:
        return ar
            ? 'تحديث حالة التحليل "${p('testName')}" (معرف: ${p('patientTestId')}) من ${p('oldStatus')} إلى ${p('status')}'
            : 'Updated test "${p('testName')}" (ID: ${p('patientTestId')}) status from ${p('oldStatus')} to ${p('status')}';
      case AuditActionCode.patientDeleted:
        return ar
            ? 'حذف المريض "${p('patientName')}" (رقم المعرف: ${p('patientId')}) وجميع تحاليله ونتائجه'
            : 'Deleted patient "${p('patientName')}" (ID: ${p('patientId')}) and all associated tests/results';
      case AuditActionCode.receiptIssued:
        return ar
            ? 'إصدار إيصال مالي للمريض "${p('patientName')}" (المبلغ: ${p('total')}، المدفوع: ${p('paid')}، المتبقي: ${p('remaining')})'
            : 'Issued financial receipt for "${p('patientName')}" (total: ${p('total')}, paid: ${p('paid')}, remaining: ${p('remaining')})';
      case AuditActionCode.dbMigrationStarted:
        return ar
            ? 'بدء ترقية قاعدة البيانات من v${p('oldVersion')} إلى v${p('newVersion')}'
            : 'Started database migration from v${p('oldVersion')} to v${p('newVersion')}';
      case AuditActionCode.dbMigrationCancelled:
        return ar
            ? 'إلغاء ترقية قاعدة البيانات من v${p('oldVersion')} إلى v${p('newVersion')}'
            : 'Cancelled database migration from v${p('oldVersion')} to v${p('newVersion')}';
      case AuditActionCode.dbMigrationCompleted:
        return ar
            ? 'اكتمال ترقية قاعدة البيانات بنجاح من v${p('oldVersion')} إلى v${p('newVersion')}'
            : 'Completed database migration from v${p('oldVersion')} to v${p('newVersion')}';
      case AuditActionCode.dbMigrationWarning:
        return ar
            ? 'تحذير ترقية قاعدة البيانات: ${p('details')}'
            : 'Database migration warning: ${p('details')}';
      case AuditActionCode.dbMigrationDecision:
        return ar
            ? 'قرار المستخدم حول ترقية قاعدة البيانات (v${p('oldVersion')} -> v${p('newVersion')}): ${p('decision')}'
            : 'User database migration decision (v${p('oldVersion')} -> v${p('newVersion')}): ${p('decision')}';
      case AuditActionCode.dbDoctorsMerged:
        return ar
            ? 'دمج الأطباء المكررين تلقائياً: ${p('doctors')}'
            : 'Automatically merged duplicate doctors: ${p('doctors')}';
      case AuditActionCode.settingsLabProfileUpdated:
        return ar
            ? 'تعديل بيانات المعمل وتخصيص التقرير'
            : 'Updated lab profile and report customization';
      case AuditActionCode.settingsImageUpdated:
        return ar
            ? 'تغيير صورة ${p('settingKey')}'
            : 'Updated image setting: ${p('settingKey')}';
      case AuditActionCode.testAdded:
        return ar
            ? 'إضافة تحليل: ${p('name')} (${p('templateType')})'
            : 'Added test: ${p('name')} (${p('templateType')})';
      case AuditActionCode.testUpdated:
        return ar
            ? 'تعديل تحليل: ${p('oldName')} -> ${p('newName')} (${p('templateType')})'
            : 'Updated test: ${p('oldName')} -> ${p('newName')} (${p('templateType')})';
      case AuditActionCode.testDisabled:
        return ar
            ? 'تعطيل تحليل: ${p('name')}'
            : 'Disabled test: ${p('name')}';
      case AuditActionCode.testDeleted:
        return ar
            ? 'حذف تحليل: ${p('name')}'
            : 'Deleted test: ${p('name')}';
      case AuditActionCode.testFieldDeleted:
        return ar
            ? 'حذف عنصر تحليل: ${p('fieldName')} من التحليل ${p('testName')}'
            : 'Deleted test field: ${p('fieldName')} from ${p('testName')}';
      case AuditActionCode.doctorAdded:
        return ar
            ? 'إضافة طبيب: ${p('name')}'
            : 'Added doctor: ${p('name')}';
      case AuditActionCode.doctorUpdated:
        return ar
            ? 'تعديل طبيب: ${p('oldName')} -> ${p('newName')}'
            : 'Updated doctor: ${p('oldName')} -> ${p('newName')}';
      case AuditActionCode.doctorDeleted:
        return ar
            ? 'حذف طبيب: ${p('name')}'
            : 'Deleted doctor: ${p('name')}';
      case AuditActionCode.adminRequestRejected:
        final target = p('targetUsername');
        final targetPart = target.isNotEmpty ? ' ($target)' : '';
        return ar
            ? 'رفض الطلب الإداري #${p('requestId')} (${p('requestType')}$targetPart) - السبب: ${p('reason')}'
            : 'Rejected admin request #${p('requestId')} (${p('requestType')}$targetPart) - reason: ${p('reason')}';
      default:
        return log.action;
    }
  }

  /// Translates an [AuditAlert] for UI display.
  static String translateAuditAlert(
    AuditAlert alert, {
    AppLocalizations? l10n,
    Locale? locale,
  }) {
    final ar = _isArabic(l10n, locale);
    return ar
        ? 'تحذير رقابي حرج: فشل تسجيل سجلات التدقيق والرقابة (${alert.failureCount} مرات متتالية)! يرجى التحقق من سلامة قاعدة البيانات.'
        : 'Critical audit warning: Audit logging failed (${alert.failureCount} consecutive times). Please verify database integrity.';
  }

  /// Translates an [AutomationAlert] for UI display.
  static String translateAutomationAlert(
    AutomationAlert alert, {
    AppLocalizations? l10n,
    Locale? locale,
  }) {
    final ar = _isArabic(l10n, locale);
    final err = alert.error?.toString() ?? '';
    switch (alert.taskCode) {
      case AutomationTaskCode.scheduledBackup:
        return ar
            ? 'فشلت عملية النسخ الاحتياطي المجدول: $err'
            : 'Scheduled backup failed: $err';
      case AutomationTaskCode.auditArchive:
        return ar
            ? 'فشلت عملية أرشفة سجلات التدقيق المجدولة: $err'
            : 'Scheduled audit log archiving failed: $err';
      default:
        return alert.message;
    }
  }

  /// Translates structured service exceptions to a localized user-facing message.
  static String translateError(
    Object error, {
    AppLocalizations? l10n,
    Locale? locale,
  }) {
    final ar = _isArabic(l10n, locale);
    if (error is AccountSuspendedException) {
      return ar
          ? 'هذا الحساب معطل حالياً من قبل الإدارة. يرجى مراجعة المسؤول.'
          : 'This account is currently suspended by administration. Please contact an administrator.';
    }
    if (error is AccountLockedException) {
      return ar
          ? 'تم قفل هذا الحساب مؤقتاً بسبب تكرار محاولات الدخول الخاطئة. يرجى الانتظار ${error.remainingMinutes} دقيقة قبل المحاولة مجدداً.'
          : 'This account is temporarily locked due to repeated failed login attempts. Please wait ${error.remainingMinutes} minute(s) before trying again.';
    }
    if (error is PasswordRecoveryRateLimitException) {
      switch (error.code) {
        case ServiceErrorCode.recoveryPendingExists:
          return ar
              ? 'يوجد طلب استعادة كلمة مرور معلق بالفعل لهذا الحساب لدى إدارة المختبر.'
              : 'A pending password recovery request already exists for this account.';
        case ServiceErrorCode.recoveryDeviceHourlyCap:
          return ar
              ? 'تم تجاوز الحد الأقصى لطلبات استعادة كلمة المرور من هذا الجهاز (${error.params['limit'] ?? 5} طلبات في الساعة). يرجى الانتظار ${error.remainingMinutes} دقيقة.'
              : 'Maximum password recovery requests from this device exceeded (${error.params['limit'] ?? 5}/hour). Please wait ${error.remainingMinutes} minute(s).';
        case ServiceErrorCode.recoveryAccountHourlyCap:
          return ar
              ? 'تم تجاوز الحد الأقصى المسموح به لطلبات استعادة كلمة المرور لهذا الحساب (${error.params['limit'] ?? 3} طلبات في الساعة). يرجى الانتظار ${error.remainingMinutes} دقيقة.'
              : 'Maximum password recovery requests for this account exceeded (${error.params['limit'] ?? 3}/hour). Please wait ${error.remainingMinutes} minute(s).';
        case ServiceErrorCode.recoveryDeviceThrottle:
          return ar
              ? 'يرجى الانتظار ${error.params['waitSeconds'] ?? 10} ثانية قبل إرسال طلب جديد.'
              : 'Please wait ${error.params['waitSeconds'] ?? 10} second(s) before submitting a new request.';
      }
    }
    if (error is SecurityException) {
      return ar
          ? 'غير مصرح بتنفيذ هذه العملية (${error.code}).'
          : 'Unauthorized operation (${error.code}).';
    }
    if (error is LegacyVaultTokenException) {
      return ar
          ? 'تم اكتشاف بيانات اعتماد مخزنة بالصيغة القديمة غير المتوافقة. يرجى إعادة ربط حساب Google Drive.'
          : 'Legacy Google Drive credentials detected. Please relink your Google Drive account.';
    }
    if (error is InvalidVaultFormatException) {
      return ar
          ? 'صيغة تشفير بيانات Google Drive غير معروفة أو تالفة. يرجى إعادة ضبط المصادقة.'
          : 'Unknown or corrupted Google Drive vault format. Please reset authentication.';
    }
    if (error is VaultKeyPersistenceException) {
      return ar
          ? 'فشل في حفظ أو استرجاع مفتاح التشفير الآمن من مخزن النظام المشفر.'
          : 'Failed to store or retrieve the secure vault encryption key.';
    }
    if (error is VaultEncryptionException) {
      return ar
          ? 'فشل في تشفير بيانات الاعتماد في الخزنة الآمنة لـ Google Drive.'
          : 'Failed to encrypt Google Drive credentials in the secure vault.';
    }
    if (error is GDriveServiceException) {
      switch (error.code) {
        case ServiceErrorCode.gdriveMissingCredentials:
          return ar
              ? 'يجب تهيئة معرف العميل (Client ID) والمفتاح السري أولاً.'
              : 'Google Drive Client ID and Client Secret must be configured first.';
        case ServiceErrorCode.gdriveNotConnected:
          return ar
              ? 'Google Drive غير متصل أو لم تتم المصادقة بنجاح.'
              : 'Google Drive is not connected or not authenticated.';
        case ServiceErrorCode.gdriveFolderNotSelected:
          return ar
              ? 'لم يتم تحديد مجلد النسخ الاحتياطي في الإعدادات.'
              : 'No backup folder is selected in settings.';
      }
    }
    final raw = error.toString();
    if (raw.contains(ServiceErrorCode.inventoryItemExpired)) {
      return ar
          ? 'توجد مادة منتهية الصلاحية في المخزون ولا يمكن خصمها.'
          : 'An inventory item is expired and cannot be deducted.';
    }
    if (raw.contains(ServiceErrorCode.inventoryInsufficientStock)) {
      return ar
          ? 'الكمية المتوفرة في المخزون غير كافية لإتمام العملية.'
          : 'Insufficient inventory stock to complete this operation.';
    }
    if (raw.contains(ServiceErrorCode.passwordCannotBeAdmin)) {
      return l10n?.passwordCannotBeAdmin ??
          (ar
              ? 'لا يمكن استخدام "admin" ككلمة مرور لأسباب أمنية'
              : 'Cannot use "admin" as a password for security reasons');
    }
    if (raw.contains(ServiceErrorCode.passwordMinLength)) {
      return l10n?.passwordMinLengthError ??
          (ar
              ? 'كلمة المرور يجب أن تكون 8 أحرف على الأقل'
              : 'Password must be at least 8 characters');
    }
    if (raw.contains(ServiceErrorCode.rejectionReasonRequired)) {
      return l10n?.rejectionReasonRequired ??
          (ar
              ? 'سبب رفض الطلب مطلوب ولا يمكن تركه فارغاً'
              : 'Rejection reason is required and cannot be empty');
    }
    return raw;
  }

  /// Safely decodes JSON params stored in `audit_logs.params`.
  static Map<String, dynamic>? decodeParams(dynamic raw) {
    if (raw == null) return null;
    if (raw is Map<String, dynamic>) return raw;
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) return decoded;
      } catch (e) {
        AppLog.debug('[ServiceLocalization.decodeParams] Failed to decode JSON params payload: $e');
        return null;
      }
    }
    return null;
  }
}
