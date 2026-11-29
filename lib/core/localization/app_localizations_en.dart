// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get dashboard => 'Dashboard';

  @override
  String get patients => 'Patients';

  @override
  String get registration => 'Patient Registration';

  @override
  String get resultsEntry => 'Results Entry';

  @override
  String get inventory => 'Inventory';

  @override
  String get settings => 'Settings';

  @override
  String get logout => 'Logout';

  @override
  String get search => 'Search';

  @override
  String get save => 'Save';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get edit => 'Edit';

  @override
  String get print => 'Print';

  @override
  String get refresh => 'Refresh';

  @override
  String get status => 'Status';

  @override
  String get name => 'Name';

  @override
  String get age => 'Age';

  @override
  String get gender => 'Gender';

  @override
  String get male => 'Male';

  @override
  String get female => 'Female';

  @override
  String get phone => 'Phone';

  @override
  String get address => 'Address';

  @override
  String get draft => 'Draft';

  @override
  String get approved => 'Approved';

  @override
  String get total => 'Total';

  @override
  String get paid => 'Paid';

  @override
  String get remaining => 'Remaining';

  @override
  String get discount => 'Discount';

  @override
  String get close => 'Close';

  @override
  String get adminRequests => 'Admin Requests';

  @override
  String get noPendingRequests => 'No pending requests';

  @override
  String get newPassword => 'New Password';

  @override
  String get resetAndApprove => 'Reset & Approve';

  @override
  String get passwordResetSuccess => 'Password reset successfully';

  @override
  String get passwordRecovery => 'Password Recovery';

  @override
  String get unapproveTest => 'Unapprove Test';

  @override
  String requestedOn(String date) {
    return 'Requested on: $date';
  }

  @override
  String resetPasswordFor(String username) {
    return 'Reset Password for $username';
  }

  @override
  String get approve => 'Approve';

  @override
  String get reject => 'Reject';

  @override
  String errorLoadingRequests(String error) {
    return 'Error loading requests: $error';
  }

  @override
  String get username => 'Username';

  @override
  String get password => 'Password';

  @override
  String get createBackup => 'Create Backup';

  @override
  String get exportExcel => 'Export Excel';

  @override
  String get startDate => 'Start Date';

  @override
  String get endDate => 'End Date';

  @override
  String get unit => 'Unit';

  @override
  String get addItem => 'Add Item';

  @override
  String get notes => 'Notes';

  @override
  String get warning => 'Warning';

  @override
  String get error => 'Error';

  @override
  String get doctorName => 'Doctor Name';

  @override
  String get referredDoctor => 'Referred Doctor';

  @override
  String get allDoctors => 'All Doctors';

  @override
  String get all => 'All';

  @override
  String get allTests => 'All Tests';

  @override
  String get reportType => 'Report Type';

  @override
  String get reportStatus => 'Report / Test Status';

  @override
  String get ready => 'Ready';

  @override
  String get rejected => 'Rejected';

  @override
  String get filterResults => 'Filter Results and Analytics';

  @override
  String get resetFilters => 'Reset Filters';

  @override
  String get financial => 'Financial';

  @override
  String get tests => 'Tests';

  @override
  String get daily => 'Daily';

  @override
  String get monthly => 'Monthly';

  @override
  String get startDateAfterEndDate => 'Start date cannot be after end date';

  @override
  String get endDateBeforeStartDate => 'End date cannot be before start date';

  @override
  String get createReport => 'Create Report';

  @override
  String get checkingConnection => 'Checking connection...';

  @override
  String get creatingLocalBackup => 'Creating local backup...';

  @override
  String get uploadingToDrive => 'Uploading to Google Drive...';

  @override
  String get backupCompletedSuccessfully => 'Backup completed successfully.';

  @override
  String get databaseUpgradeRequired => 'Database Upgrade Required';

  @override
  String databaseUpgradePrompt(int oldVersion, int newVersion) {
    return 'A newer application version requires upgrading the database schema from v$oldVersion to v$newVersion.\nAn automatic backup will be created before proceeding.\n\nDo you want to proceed and upgrade the database now?';
  }

  @override
  String get systemSettings => 'System Settings';

  @override
  String get reportCustomization => 'Report Customization';

  @override
  String get preprintedLetterhead => 'Use Pre-Printed Letterhead';

  @override
  String items(int count) {
    return '$count items';
  }

  @override
  String get physicalExamination => 'Physical examination:';

  @override
  String get chemicalExamination => 'Chemical examination:';

  @override
  String get microscopicExamination => 'Microscopic examination:';

  @override
  String get volume => 'Volume';

  @override
  String get aspect => 'Aspect';

  @override
  String get color => 'Color';

  @override
  String get deposit => 'Deposit';

  @override
  String get reactionPh => 'Reaction ( PH )';

  @override
  String get spGr => 'Sp.Gr';

  @override
  String get albumin => 'Albumin';

  @override
  String get glucose => 'Glucose';

  @override
  String get ketone => 'ketone';

  @override
  String get bilirubin => 'Bilirubin';

  @override
  String get urobilinogen => 'Urobilinogen';

  @override
  String get nitrite => 'Nitrite';

  @override
  String get blood => 'Blood';

  @override
  String get leucocytes => 'Leucocytes';

  @override
  String get pusCells => 'Pus cells';

  @override
  String get rbcs => 'RBCs';

  @override
  String get epithelialCells => 'Epithelial Cells';

  @override
  String get crystals => 'Crystals';

  @override
  String get castes => 'Casts';

  @override
  String get amorphous => 'Amorphous';

  @override
  String get ova => 'Ova';

  @override
  String get other => 'Other';

  @override
  String get chemical => 'Chemical';

  @override
  String get tool => 'Tool';

  @override
  String get consumable => 'Consumable';

  @override
  String get piece => 'Piece';

  @override
  String get box => 'Box';

  @override
  String get liter => 'Liter';

  @override
  String get ml => 'ml';

  @override
  String get gram => 'Gram';

  @override
  String get patientDailyId => 'Patient ID (Daily)';

  @override
  String get priceRequired => 'Test price is required';

  @override
  String get invalidPriceNumber => 'Please enter a valid numeric price';

  @override
  String get priceMustBeNonNegative => 'Test price must be zero or greater';

  @override
  String get confirmDeleteTitle => 'Confirm Delete';

  @override
  String get addNewDoctor => 'Add New Doctor';

  @override
  String get unlockAccount => 'Unlock Account';

  @override
  String get priceLabel => 'Price';

  @override
  String get quantityLabel => 'Quantity';

  @override
  String get typeLabel => 'Type';

  @override
  String get savedSuccessfully => 'Saved successfully';

  @override
  String get ok => 'OK';

  @override
  String get inventoryError => 'Inventory Error';

  @override
  String get phoneNumber => 'Phone Number';

  @override
  String get reportTitle => 'Report Title';

  @override
  String get noDataAvailable => 'No data available';

  @override
  String get requiredFieldsAlertNote =>
      '* Marked fields are required for alerts to work properly.';

  @override
  String get femaleWithArabic => 'Female';

  @override
  String get maleWithArabic => 'Male';

  @override
  String get reportsLibraryTab => 'Reports Archive (Library)';

  @override
  String get posBottomCenter => 'Bottom Center';

  @override
  String get posBottomLeft => 'Bottom Left';

  @override
  String get posBottomRight => 'Bottom Right';

  @override
  String get posTopCenter => 'Top Center';

  @override
  String get posTopLeft => 'Top Left';

  @override
  String get posTopRight => 'Top Right';

  @override
  String get top10RequestedTests => 'Top 10 Requested Tests';

  @override
  String get inventoryManagementTitle => 'Inventory Management';

  @override
  String get usersManagementTitle => 'User Management';

  @override
  String get cloudBackupManagementTitle =>
      'Cloud Backup Management (Google Drive)';

  @override
  String get dataEntryGuidelines => 'Data Entry Guidelines';

  @override
  String get inventoryEntryGuidelines => 'Inventory Entry Guidelines';

  @override
  String get addTestAction => 'Add Test';

  @override
  String get addNewTest => 'Add New Test';

  @override
  String get addNewField => 'Add New Field';

  @override
  String get addNewInventoryItem => 'Add New Item';

  @override
  String get addInventoryConsumptionItem => 'Add Inventory Item';

  @override
  String get addNewUser => 'Add New User';

  @override
  String get relinkAccountNow => 'Relink Account Now';

  @override
  String get setupGoogleDriveApi => 'Google Drive API Setup';

  @override
  String get setupConnectionNow => 'Setup Connection Now';

  @override
  String get clearFilter => 'Clear Filter';

  @override
  String get clearFilters => 'Clear Filters';

  @override
  String get unlockAction => 'Unlock';

  @override
  String get unlockSecurityAndResetAttempts =>
      'Unlock Security Lockout & Reset Attempts';

  @override
  String get cancelKeepCurrentFile => 'Cancel & Keep Current File';

  @override
  String get selectBackupFolder => 'Select Backup Folder';

  @override
  String get selectLogo => 'Select Logo';

  @override
  String get selectFolder => 'Select Folder';

  @override
  String get restoreAction => 'Restore';

  @override
  String get inventoryConsumptionTitle => 'Inventory Consumption';

  @override
  String get testNameLabel => 'Test Name';

  @override
  String get newDoctorName => 'New Doctor Name';

  @override
  String get fieldNameRequiredLabel => 'Field Name*';

  @override
  String get itemNameLabel => 'Item Name';

  @override
  String get patientNameLabel => 'Patient Name';

  @override
  String get usernameRequired => 'Username is required';

  @override
  String get labNameLabel => 'Laboratory Name';

  @override
  String get approveAction => 'Approve';

  @override
  String get approveResultAction => 'Approve Result';

  @override
  String get enterAdditionalNotesHint => 'Enter any additional notes here...';

  @override
  String get daySunday => 'Sunday';

  @override
  String get dayWednesday => 'Wednesday';

  @override
  String get doctorsTab => 'Doctors';

  @override
  String get dayMonday => 'Monday';

  @override
  String get actionsColumn => 'Actions';

  @override
  String get analyticsTab => 'Analytics';

  @override
  String get stayAction => 'Stay';

  @override
  String get basicInfoSection => 'Basic Information';

  @override
  String get testsTab => 'Tests';

  @override
  String get requestedTestsLabel => 'Requested Tests';

  @override
  String get reportsAndAnalyticsTitle => 'Reports & Analytics';

  @override
  String get dayTuesday => 'Tuesday';

  @override
  String get dayFriday => 'Friday';

  @override
  String get minThresholdLabel => 'Min Threshold';

  @override
  String get dayThursday => 'Thursday';

  @override
  String get daySaturday => 'Saturday';

  @override
  String get ageLabel => 'Age';

  @override
  String get monthLabel => 'Month';

  @override
  String get lastPage => 'Last Page';

  @override
  String get firstPage => 'First Page';

  @override
  String get nextPage => 'Next Page';

  @override
  String get previousPage => 'Previous Page';

  @override
  String get roleLabel => 'Role';

  @override
  String get referringDoctorLabel => 'Referring Doctor';

  @override
  String get recordedReportItems => 'Recorded Report Items:';

  @override
  String get addressWithEnglish => 'Address';

  @override
  String get analysisTimeRange => 'Analysis Period:';

  @override
  String get examLabel => 'Test';

  @override
  String get usersTab => 'Users';

  @override
  String get defaultNormalRange => 'Normal Range (Default)';

  @override
  String get normalRangeColumn => 'Normal Range';

  @override
  String get resultColumn => 'Result';

  @override
  String get unitColumn => 'Unit';

  @override
  String get dayOfWeekLabel => 'Day of Week';

  @override
  String get dayOfMonthLabel => 'Day of Month';

  @override
  String get searchReportHint => 'Search report (title, ID, user)...';

  @override
  String get searchAuditLogHint => 'Search audit log (action or username)...';

  @override
  String get labInfoTab => 'Lab Info';

  @override
  String get basicLabInfo => 'Basic Laboratory Information';

  @override
  String get confirmRestoreOverwriteData =>
      'Confirm Restore & Overwrite Current Data';

  @override
  String get confirmApproval => 'Confirm Approval';

  @override
  String get confirmModifyTests => 'Confirm Modifying Tests';

  @override
  String get confirmDeleteTestField => 'Confirm Delete Test Field';

  @override
  String get expiryDateLabel => 'Expiry Date';

  @override
  String get updateGoogleDriveSecurityTitle =>
      'Update Google Drive Connection Security';

  @override
  String get refreshLogs => 'Refresh Logs';

  @override
  String get refreshList => 'Refresh List';

  @override
  String get criticalRestoreWarning => 'Critical Warning (Restore Data)';

  @override
  String get warningUnsavedChanges => 'Warning: Unsaved Changes';

  @override
  String get integrityCheckFailedTitle =>
      'Warning: Restored Database Integrity Check Failed';

  @override
  String get stoolAnalysisTemplate => 'Complete Stool Analysis';

  @override
  String get urinalysisTemplate => 'Complete Urinalysis';

  @override
  String get rollbackRestorePreviousNow =>
      'Rollback & Restore Previous Copy (.bak) Now';

  @override
  String get exportCsvAction => 'Export CSV';

  @override
  String get includeLabInfoInReport => 'Include Lab Info in Report';

  @override
  String get editReportTitle => 'Edit Report';

  @override
  String get editTestFieldsTooltip => 'Edit Test Fields';

  @override
  String get deleteFailedTitle => 'Cannot Delete';

  @override
  String get errorLoadingData => 'Unable to load data. Please try again later.';

  @override
  String get errorLoadingTopTests =>
      'Unable to load top requested tests. Please try again later.';

  @override
  String get errorLoadingDoctors =>
      'Unable to load doctors list. Please try again later.';

  @override
  String get errorLoadingLabInfo =>
      'Unable to load laboratory information. Please try again later.';

  @override
  String get errorLoadingPatientTests =>
      'Unable to load patient tests. Please try again later.';

  @override
  String get errorLoadingPatientDistribution =>
      'Unable to load patient distribution. Please try again later.';

  @override
  String get errorLoadingRevenueTrend =>
      'Unable to load revenue trend. Please try again later.';

  @override
  String get errorLoadingTestFields =>
      'Unable to load test fields. Please try again later.';

  @override
  String get errorLoadingAuditLogs =>
      'Unable to load audit logs. Please try again later.';

  @override
  String get errorLoadingBackupLogs =>
      'Unable to load backup logs. Please try again later.';

  @override
  String get errorLoadingTestsList =>
      'Unable to load tests list. Please try again later.';

  @override
  String get errorLoadingUsersList =>
      'Unable to load users list. Please try again later.';

  @override
  String get disableTestAction => 'Disable Test';

  @override
  String get unsavedChangesTitle => 'Unsaved Changes';

  @override
  String get enableAutoBackup => 'Enable Automatic Backup';

  @override
  String get backupFrequency => 'Backup Frequency';

  @override
  String get unapproveRequestSent =>
      'Unapproval request sent to admin for approval';

  @override
  String get unapprovedSuccessfully => 'Unapproved successfully';

  @override
  String get rollbackSuccessRestart =>
      'Previous version restored successfully. Please restart the application.';

  @override
  String get integrityCheckFailureDesc =>
      'Database file was restored, but PRAGMA integrity_check detected corruption errors.';

  @override
  String get resultApprovedSuccess => 'Result approved successfully';

  @override
  String get resultApprovedLockedBanner =>
      'This result is approved and locked. Editing is restricted to administrators only.';

  @override
  String get legacyVaultTokenDetected =>
      'Legacy Vault Token credentials format detected.';

  @override
  String get savedAndPrinting => 'Saved and printing...';

  @override
  String get reportUpdatedSuccessMsg => 'Report updated successfully';

  @override
  String get userDeletedSuccess => 'User deleted successfully';

  @override
  String get scheduleSettingsSaved => 'Schedule settings saved successfully';

  @override
  String get settingsSavedSuccess => 'Settings saved successfully';

  @override
  String get reportSavedSuccessMsg => 'Report saved successfully';

  @override
  String get patientAndTestsSaved => 'Patient and tests saved successfully';

  @override
  String get warningTestInUse => 'Warning: Test In Use';

  @override
  String get warningTestFieldInUse => 'Warning: Test Field In Use';

  @override
  String get deleteUserTooltip => 'Delete User';

  @override
  String get revenueTrendForPeriod => 'Revenue Trend for Selected Period';

  @override
  String get saveScheduleSettings => 'Save Schedule Settings';

  @override
  String get saveTestAction => 'Save Test';

  @override
  String get saveChangesAction => 'Save Changes';

  @override
  String get saveCurrentReportTitle => 'Save Current Report';

  @override
  String get saveAsAction => 'Save As...';

  @override
  String get saveAllDataAction => 'Save All Data';

  @override
  String get saveAsDraftAction => 'Save as Draft';

  @override
  String get saveAsCompletedAction => 'Save as Completed';

  @override
  String get connectAccountAction => 'Connect Account';

  @override
  String get auditLogsTab => 'Audit Logs';

  @override
  String get cloudBackupsHistory => 'Cloud Backup History';

  @override
  String get recentActivityLogs => 'Activity Log (Last 20 Operations)';

  @override
  String get restoreOverwriteWarningLine1 =>
      'This action will replace all current system data with the selected backup.';

  @override
  String get savePeriodStatsDescription =>
      'Statistics for the selected period will be saved as a report in the archive.';

  @override
  String get labLogoLabel => 'Laboratory Logo';

  @override
  String get printReceiptAction => 'Print Receipt';

  @override
  String get printReportAction => 'Print Report';

  @override
  String get genericTableTemplate => 'Generic Table';

  @override
  String get manualOperationsSection => 'Manual Operations';

  @override
  String get pageItemsLabel => 'Items per page: ';

  @override
  String get includeLabInfoSubtitle =>
      'When enabled, lab name, logo, and phone are printed on the report. When disabled, space is left blank for pre-printed letterhead.';

  @override
  String get preprintedLetterheadSubtitle =>
      'When enabled, a 5 cm (141.7 pt) top margin is reserved for letterhead and the built-in header is hidden automatically.';

  @override
  String get inactiveBadge => 'Inactive';

  @override
  String get understoodAction => 'Got it';

  @override
  String get vitaminDTemplate => 'Vitamin D';

  @override
  String get referringDoctorsList => 'Referring Doctors List';

  @override
  String get availableTestsList => 'Available Tests List';

  @override
  String get everyMonth => 'Every Month';

  @override
  String get noDataForPeriodMsg => 'No data available for this period';

  @override
  String get noTestsRegistered => 'No tests registered yet';

  @override
  String get noTestsForPatient => 'No tests registered for this patient';

  @override
  String get noMatchingReports => 'No matching reports found';

  @override
  String get noLogsCurrently => 'No logs available currently.';

  @override
  String get noFoldersAvailable => 'No folders available.';

  @override
  String get noResultsRecordedYet => 'No results recorded for this test yet';

  @override
  String get noCloudBackupsYet => 'No cloud backups available yet.';

  @override
  String get cannotApproveEmptyResult =>
      'Cannot approve an empty result. Please enter results first.';

  @override
  String get cannotEditRootAdminPassword =>
      'The main administrator password can only be changed directly from their own account.';

  @override
  String get cannotDeleteDoctorLinked =>
      'Cannot delete this doctor because they are linked to patient records.';

  @override
  String get cannotDeleteProtectedUser =>
      'Cannot delete this user (root admin, sole administrator, or active session).';

  @override
  String get noneLabel => 'None';

  @override
  String get noDoctorsRegistered => 'No doctors registered yet';

  @override
  String get noUsersRegistered => 'No users registered yet';

  @override
  String get laterAction => 'Later';

  @override
  String get legacyVaultRelinkExplanation =>
      'To protect laboratory data and ensure cloud backup security, please relink your Google Drive account to upgrade encryption to AES-GCM 256-bit.';

  @override
  String get unsavedDataLeavePrompt =>
      'You have unsaved data. Do you want to leave without saving?';

  @override
  String get trackReagentsAndSupplies => 'Track Reagents & Medical Supplies';

  @override
  String get exampleUrineContainer => 'Example: Urine Container';

  @override
  String get backupFolderLabel => 'Backup Folder';

  @override
  String get todayPatientsLabel => 'Today\'s Patients';

  @override
  String get clearSearchTooltip => 'Clear Search';

  @override
  String get previewAndPrintAction => 'Preview & Print';

  @override
  String get leaveWithoutSaving => 'Leave Without Saving';

  @override
  String get temporarilyLockedBadge => 'Temporarily Locked';

  @override
  String get notesCommentLabel => 'Notes / Comment';

  @override
  String get additionalNotesLabel => 'Additional Notes';

  @override
  String get clinicalNotesLabel => 'Clinical Notes';

  @override
  String get billingSummaryTitle => 'Account Summary';

  @override
  String get backupNowAction => 'Backup Now';

  @override
  String get backupSystemDisabled => 'Backup System Not Configured';

  @override
  String get yesDeleteAndContinue => 'Yes, Delete & Continue';

  @override
  String get templateTypeLabel => 'Clinical Template Type';

  @override
  String get testInUseDisableHint =>
      'This test is used in patient records and cannot be deleted, but you can disable it for new registrations.';

  @override
  String get irreversibleOperationWarning =>
      'This operation cannot be undone and any unbacked-up data will be lost.';

  @override
  String get confirmApproveResultMessage =>
      'Are you sure you want to approve this result? Once approved, only an administrator can modify it.';

  @override
  String get executionTimeLabel => 'Execution Time';

  @override
  String get mustConnectGoogleDriveDesc =>
      'Connect the application to the lab\'s Google Drive account to enable cloud backup and restore.';

  @override
  String get enterGoogleCloudCredentialsPrompt =>
      'Please enter your Google Cloud Console project credentials.';

  @override
  String get enterValidAgeRange => 'Please enter a valid age (0 - 150)';

  @override
  String get selectAtLeastOneTest => 'Please select at least one test';

  @override
  String get selectPatientToStart =>
      'Please select a patient from the list to begin';

  @override
  String get saveBeforeSwitchingPatient =>
      'Please save your changes before switching to another patient.';

  @override
  String get fillFieldsBeforeComplete =>
      'Please fill in the test fields before saving as completed';

  @override
  String get recommendImmediateRollback =>
      'Immediate rollback to your previous backup is strongly recommended to prevent data loss or system failure.';

  @override
  String get retryAction => 'Retry';

  @override
  String get passwordRulesHint => 'At least 8 characters; cannot be \'admin\'';

  @override
  String get actionsHeader => 'Actions';

  @override
  String get approveReportAction => 'Approve Report';

  @override
  String get stayHereAction => 'Stay Here';

  @override
  String get nextAction => 'Next';

  @override
  String get alertsNotificationCenter => 'Alerts & Notification Center';

  @override
  String get previousAction => 'Previous';

  @override
  String get searchPatientsHint => 'Search by name, phone, or file number...';

  @override
  String get confirmPermanentDelete => 'Confirm Permanent Delete';

  @override
  String get confirmPasswordLabel => 'Confirm Password';

  @override
  String get confirmNewPasswordLabel => 'Confirm New Password';

  @override
  String get registrationDateHeader => 'Registration Date';

  @override
  String get discardAndContinue => 'Discard & Continue';

  @override
  String get pendingTestsSection => 'Pending Tests';

  @override
  String get warningUnapproveReport => 'Warning: Unapprove Report';

  @override
  String get loginHeader => 'Sign In';

  @override
  String get errorLoadingStats =>
      'Unable to load statistics. Please try again later.';

  @override
  String get errorLoadingPendingTests =>
      'Unable to load pending tests. Please try again later.';

  @override
  String get errorLoadingAlerts =>
      'Unable to load alerts. Please try again later.';

  @override
  String get errorLoadingAlertTicker => 'Unable to load alert ticker';

  @override
  String get errorLoadingTodayPatients =>
      'Unable to load today\'s patients. Please try again later.';

  @override
  String get loginUnavailableError =>
      'Unable to sign in right now. Please check your connection and try again.';

  @override
  String get changePasswordTitle => 'Change Password';

  @override
  String get mandatoryPasswordChangeTitle => 'Password Change Required';

  @override
  String get changePasswordNow => 'Change Password Now';

  @override
  String get unlockRequestSentSuccess =>
      'Unlock request sent to lab administration successfully.';

  @override
  String get reportApprovedSuccess => 'Report approved successfully';

  @override
  String get savedAsDraftSuccess => 'Saved as draft successfully';

  @override
  String get passwordChangedSuccess => 'Password changed successfully';

  @override
  String get passwordChangedWelcome =>
      'Password changed successfully. Welcome!';

  @override
  String get securityWarningDefaultAdmin =>
      'Security Warning: Default Administrator';

  @override
  String get warningUnsavedChangesNav => 'Warning: Unsaved Changes';

  @override
  String get saveChangeAction => 'Save Change';

  @override
  String get saveDraftButton => 'Save as Draft';

  @override
  String get saveAndContinueAction => 'Save & Continue';

  @override
  String get invalidUsernameOrPassword => 'Invalid username or password';

  @override
  String get signInAction => 'Sign In';

  @override
  String get testCountHeader => 'Tests Count';

  @override
  String get viewPatientResultsTooltip => 'View Patient Test Results';

  @override
  String get unauthorizedScreenAccess =>
      'You are not authorized to access this screen';

  @override
  String get currentPasswordLabel => 'Current Password';

  @override
  String get mustChangeDefaultPasswordDesc =>
      'For security reasons, you must change your default password before accessing the system.';

  @override
  String get noAlertsCurrently => 'No alerts currently';

  @override
  String get noMatchingPatients => 'No matching patients found';

  @override
  String get continueToLogin => 'Continue';

  @override
  String get patientsRegisteredToday => 'Patients Registered Today';

  @override
  String get shareAction => 'Share';

  @override
  String get forgotPasswordLink => 'Forgot Password?';

  @override
  String get mlmsSystemTitle => 'Medical Laboratory Management System';

  @override
  String get yesRevertToDraft => 'Yes, Revert to Draft';

  @override
  String get confirmRevertApprovedReportDesc =>
      'This report is already approved. Are you sure you want to unapprove it and revert to draft? This action will be recorded in the audit log.';

  @override
  String get unsavedPageDataPrompt =>
      'There are unsaved changes on the current page. Do you want to discard them and continue?';

  @override
  String get statusComplete => 'Complete';

  @override
  String get statusIncomplete => 'Incomplete';

  @override
  String get statusUnknown => 'Unknown';

  @override
  String get continueUpgrade => 'Continue Upgrade';

  @override
  String get passwordCannotBeAdmin =>
      'Cannot use \"admin\" as a password for security reasons';

  @override
  String get passwordMinLengthError => 'Password must be at least 8 characters';

  @override
  String get requestUnlockAction => 'Request Unlock';

  @override
  String get defaultAdminSecurityNotice =>
      'You signed in using the default administrator credentials (admin / admin).\n\nFor system security and laboratory data protection, it is strongly recommended to update the password or create a dedicated administrator account.';

  @override
  String get passwordsDoNotMatch => 'Passwords do not match';

  @override
  String updateErrorWithDetails(String error) {
    return 'Error updating: $error';
  }

  @override
  String confirmDeletePatientWithResults(String name) {
    return 'Patient \"$name\" has recorded test results.\n\nConfirming deletion will permanently delete the patient and all related results.\n\nAre you sure?';
  }

  @override
  String patientDeletedSuccess(String name) {
    return 'Patient \"$name\" deleted successfully';
  }

  @override
  String pageWithCount(int page, int count) {
    return 'Page $page (Count: $count)';
  }

  @override
  String get pleaseEnterUsername => 'Please enter username';

  @override
  String get waitBeforeNewRequest =>
      'Please wait a few seconds before sending a new request.';

  @override
  String get requestReceivedTitle => 'Request Received';

  @override
  String get recoveryRequestSubmittedBody =>
      'If the account is registered in the system, a password recovery request has been sent to the laboratory administrator for review and approval.';

  @override
  String get okAction => 'OK';

  @override
  String get pendingRecoveryRequestTitle => 'Pending Recovery Request';

  @override
  String get requestLimitExceededTitle => 'Request Limit Exceeded';

  @override
  String get gotItAction => 'OK';

  @override
  String get unableToSendRequestNow =>
      'Unable to send request right now. Please try again later.';

  @override
  String get passwordRecoveryTitle => 'Password Recovery';

  @override
  String get requestPasswordRecoveryHeading => 'Request Password Recovery';

  @override
  String get enterUsernameForRecoveryHint =>
      'Enter your username to send a password recovery request to the system administrator.';

  @override
  String get sendRequestAction => 'Send Request';

  @override
  String get backToLoginAction => 'Back to Login';

  @override
  String reportIdLabel(String id) {
    return 'Report ID: $id';
  }

  @override
  String createdAtLabel(String date) {
    return 'Created At: $date';
  }

  @override
  String createdByLabel(String user) {
    return 'By: $user';
  }

  @override
  String saveErrorWithDetails(String error) {
    return 'Save error: $error';
  }

  @override
  String approveErrorWithDetails(String error) {
    return 'Approval error: $error';
  }

  @override
  String get readyForApprovalStatus => 'Ready for Approval';

  @override
  String get notesColonLabel => 'Notes:';

  @override
  String liveLabStatusSubtitle(String date) {
    return 'Live laboratory status - $date';
  }

  @override
  String get todayPatientsStat => 'Today\'s Patients';

  @override
  String get todayTestsStat => 'Today\'s Tests';

  @override
  String get pendingResultsStat => 'Pending Results';

  @override
  String get todayRevenueStat => 'Today\'s Revenue';

  @override
  String get todayDebtsStat => 'Today\'s Debts';

  @override
  String get patientColumn => 'Patient';

  @override
  String get testColumn => 'Test';

  @override
  String get testsColumn => 'Tests';

  @override
  String get statusColumn => 'Status';

  @override
  String get timeColumn => 'Time';

  @override
  String get doctorColumn => 'Doctor';

  @override
  String showingTopAlertsCount(int total) {
    return 'Showing 10 of $total alerts';
  }

  @override
  String totalPendingTestsCount(int total) {
    return 'Total pending tests: $total';
  }

  @override
  String showingTopAlertsBadge(int total) {
    return '   [Showing 10 of $total alerts]';
  }

  @override
  String totalPendingBadge(int total) {
    return '   [Total pending: $total]';
  }

  @override
  String get rejectionReasonRequired =>
      'Rejection reason is required and cannot be empty';

  @override
  String accountUnlockedSuccess(String username) {
    return 'Account \"$username\" unlocked successfully';
  }

  @override
  String rejectRequestTitle(String requestType) {
    return 'Reject Request: $requestType';
  }

  @override
  String enterRejectionReasonPrompt(String username) {
    return 'Please enter a rejection reason for user \"$username\" (required):';
  }

  @override
  String get rejectionReasonLabel => 'Rejection Reason *';

  @override
  String get rejectionReasonHint =>
      'Enter administrative rejection reason here...';

  @override
  String requestRejectedSuccess(int id) {
    return 'Request #$id rejected successfully';
  }

  @override
  String rejectRequestError(String error) {
    return 'Error rejecting request: $error';
  }

  @override
  String get confirmRejectionAction => 'Confirm Rejection';

  @override
  String get unlockAccountRequestType => 'Unlock Account';

  @override
  String get expandSidebarTooltip => 'Expand Sidebar';

  @override
  String get collapseSidebarTooltip => 'Collapse Sidebar';

  @override
  String get adminRequestsNav => 'Admin Requests';

  @override
  String get lightModeLabel => 'Light Mode';

  @override
  String get darkModeLabel => 'Dark Mode';

  @override
  String get confirmLogoutPrompt => 'Are you sure you want to log out?';

  @override
  String get enterCurrentPasswordError => 'Please enter your current password';

  @override
  String get enterNewPasswordError => 'Please enter a new password';

  @override
  String get incorrectCurrentPasswordError => 'Current password is incorrect';

  @override
  String changePasswordError(String error) {
    return 'Error changing password: $error';
  }

  @override
  String testsCountLabel(int count) {
    return '$count tests';
  }

  @override
  String get visitDateLabel => 'Visit Date';

  @override
  String get unapproveAdminAction => 'Unapprove (Admin)';

  @override
  String get requestUnapproveAction => 'Request Unapproval';

  @override
  String approveResultError(String error) {
    return 'Failed to approve result: $error';
  }

  @override
  String printErrorWithDetails(String error) {
    return 'Print error: $error';
  }

  @override
  String get invalidPhoneNumberError =>
      'Invalid phone number (must contain 7 to 15 digits only)';

  @override
  String get pleaseEnterNameError => 'Please enter name';

  @override
  String get fileNoOptionalLabel => 'File No / ID (Optional)';

  @override
  String get invalidAgeRangeError => 'Please enter a valid age (0 - 150)';

  @override
  String get whatsappNumberQuestion => 'WhatsApp number?';

  @override
  String testNumberLabel(int number) {
    return 'Test $number';
  }

  @override
  String get testsTotalLabel => 'Tests Total';

  @override
  String get discountNonNegativeError =>
      'Discount must be zero or a positive number';

  @override
  String discountExceedsTotalError(String total) {
    return 'Discount cannot exceed total tests ($total)';
  }

  @override
  String get netTotalLabel => 'Net Total';

  @override
  String get paidNonNegativeError =>
      'Paid amount must be zero or a positive number';

  @override
  String remainingDueValue(String amount) {
    return '$amount (Debt / Due)';
  }

  @override
  String overpaymentRefundValue(String amount) {
    return '$amount (Overpayment / Change)';
  }

  @override
  String get settledZeroValue => '0.00 (Settled)';

  @override
  String get updateAndPrintAction => 'Update & Print';

  @override
  String get saveAndPrintAction => 'Save & Print';

  @override
  String get updateDataAction => 'Update Data';

  @override
  String get saveAndRegisterAction => 'Save & Register';

  @override
  String confirmRemoveTestsWithResults(int count) {
    return 'Warning: Removing some tests will delete $count already-recorded result(s).\nAre you sure you want to continue and delete these results?';
  }

  @override
  String get statementColumn => 'Item';

  @override
  String get valueColumn => 'Value';

  @override
  String get totalPatientsLabel => 'Total Patients';

  @override
  String get totalTestsLabel => 'Total Tests';

  @override
  String get revenuesLabel => 'Revenue';

  @override
  String get collectedAmountsLabel => 'Collected Amounts';

  @override
  String get remainingDebtsLabel => 'Remaining Debts';

  @override
  String get overpaidAmountsLabel => 'Overpaid Amounts';

  @override
  String get approvedResultsLabel => 'Approved Results';

  @override
  String get awaitingApprovalLabel => 'Awaiting Approval';

  @override
  String get financialSummaryTitle => 'Financial Summary';

  @override
  String overpaidSummaryLabel(String amount) {
    return 'Overpaid: $amount';
  }

  @override
  String get netRevenueLabel => 'Net Revenue';

  @override
  String get patientsByDoctorTitle => 'Patients Distribution by Doctor';

  @override
  String summaryReportDefaultTitle(String date) {
    return 'Summary Report - $date';
  }

  @override
  String get pleaseEnterReportTitle => 'Please enter report title';

  @override
  String confirmDeleteReportPermanent(String title) {
    return 'Are you sure you want to permanently delete report \"$title\"?';
  }

  @override
  String reportDeletedSuccess(String title) {
    return 'Report \"$title\" deleted successfully';
  }

  @override
  String get backupUnexpectedError =>
      'An unexpected error occurred during backup.';

  @override
  String get backupFolderNotSelectedError =>
      'No Google Drive backup folder selected. Please select a folder from Settings first.';

  @override
  String get driveNotConnectedError =>
      'Google Drive is not connected or signed in. Please set up the connection first.';

  @override
  String get legacyCredentialsDetectedError =>
      'Legacy credentials format detected. Please relink your Google Drive account to upgrade encryption.';

  @override
  String get dpapiKeyAccessFailedError =>
      'Failed to access Windows DPAPI secure encryption key. Please check system permissions.';

  @override
  String get backupCryptoFailedError =>
      'Failed to encrypt or decrypt the backup. Please check the encryption key and app permissions.';

  @override
  String get restoreIntegrityFailedError =>
      'Restored database integrity check failed. Your previous database backup was preserved automatically.';

  @override
  String get driveNetworkError =>
      'Could not connect to Google Drive servers. Please check your internet connection and try again.';

  @override
  String get insufficientStorageError =>
      'Insufficient storage space on Google Drive or local disk to complete the operation.';

  @override
  String get backupFileNotFoundError =>
      'The requested backup file was not found or was deleted from Google Drive.';

  @override
  String get driveSessionExpiredError =>
      'Google Drive session expired or insufficient permissions. Please reconfigure the connection.';

  @override
  String get backupFileCorruptError =>
      'Backup file format is invalid or the file is corrupted.';

  @override
  String backupFailedWithDetails(String details) {
    return 'Backup failed: $details';
  }

  @override
  String get existingFolderVerifyAccount => 'Existing folder (check account)';

  @override
  String get startingProgressStatus => 'Starting...';

  @override
  String get connectedToDriveStatus => 'Connected to Google Drive';

  @override
  String get notConnectedToDriveStatus => 'Not connected to Google Drive';

  @override
  String get driveConnectedSubtitle =>
      'You can now run manual and scheduled cloud backups.';

  @override
  String get driveDisconnectedSubtitle =>
      'Please set up the connection to enable cloud backups.';

  @override
  String get reconfigureAction => 'Reconfigure';

  @override
  String get setupConnectionAction => 'Setup Connection';

  @override
  String monthNumberLabel(int month) {
    return 'Month $month';
  }

  @override
  String get fileNameColumn => 'File Name';

  @override
  String get dateColumn => 'Date';

  @override
  String get sizeColumn => 'Size';

  @override
  String get restoringDataTitle => 'Restoring Data';

  @override
  String get downloadingFromDriveStatus => 'Downloading from Google Drive...';

  @override
  String get restoreSuccessRestartNotice =>
      'Restore completed successfully. Please restart the application.';

  @override
  String detailsWithValue(String details) {
    return 'Details: $details';
  }

  @override
  String rollbackBackupPreservedNotice(String path) {
    return 'To protect laboratory data, a full rollback copy of your previous database was preserved at:\n$path';
  }

  @override
  String rollbackFailedWithDetails(String message) {
    return 'Rollback failed: $message';
  }

  @override
  String get noFolderSelectedYet => 'No folder selected yet.';

  @override
  String get untitledFolder => 'Untitled';

  @override
  String get scheduledBackupType => 'Scheduled Backup';

  @override
  String get manualBackupType => 'Manual Backup';

  @override
  String errorWithMessage(String message) {
    return 'Error: $message';
  }

  @override
  String get succeededLabel => 'Succeeded';

  @override
  String get failedLabel => 'Failed';

  @override
  String get inventoryReportTitle => 'Inventory Report';

  @override
  String get itemNameColumn => 'Item Name';

  @override
  String get typeColumn => 'Type';

  @override
  String get quantityColumn => 'Quantity';

  @override
  String get safeStatusLabel => 'Safe';

  @override
  String get warningStatusLabel => 'Warning';

  @override
  String get criticalStatusLabel => 'Critical';

  @override
  String get addNewItemTitle => 'Add New Item';

  @override
  String get editItemTitle => 'Edit Item';

  @override
  String get itemNameRequiredLabel => 'Item Name *';

  @override
  String get fieldRequiredError => 'This field is required';

  @override
  String get typeRequiredLabel => 'Type *';

  @override
  String get requiredError => 'Required';

  @override
  String get unitRequiredLabel => 'Unit *';

  @override
  String get currentQuantityRequiredLabel => 'Current Quantity *';

  @override
  String get nonNegativeNumberError => 'Must be zero or a positive value';

  @override
  String get alertThresholdRequiredLabel => 'Alert Threshold *';

  @override
  String get invalidDateFormatError => 'Invalid date format';

  @override
  String get expiredDateInPastError =>
      'Cannot select an expiry date in the past';

  @override
  String get helpItemNameTitle => 'Item Name:';

  @override
  String get helpItemNameDesc => 'Full clear name (e.g., Glucose Reagent).';

  @override
  String get helpTypeTitle => 'Type:';

  @override
  String get helpTypeDesc =>
      'Item classification (Reagents, Consumables, Tools).';

  @override
  String get helpQuantityTitle => 'Quantity:';

  @override
  String get helpQuantityDesc =>
      'Current quantity available in the laboratory.';

  @override
  String get helpUnitTitle => 'Unit:';

  @override
  String get helpUnitDesc => 'Unit of measurement (Piece, Box, Liter, etc.).';

  @override
  String get helpMinThresholdTitle => 'Minimum Threshold:';

  @override
  String get helpMinThresholdDesc =>
      'Lowest allowed quantity before a low-stock alert appears.';

  @override
  String get helpExpiryDateTitle => 'Expiry Date:';

  @override
  String get helpExpiryDateDesc =>
      'Item expiration date (important for alerts).';

  @override
  String confirmDeleteItemNamed(String name) {
    return 'Are you sure you want to delete \"$name\"?';
  }

  @override
  String priceWithValue(String price) {
    return 'Price: $price';
  }

  @override
  String userRowSubtitle(String username, String role) {
    return 'Username: $username - Role: $role';
  }

  @override
  String get labNamePositionLabel => 'Lab Name Position';

  @override
  String get logoPositionLabel => 'Logo Position';

  @override
  String get phonePositionLabel => 'Phone Position';

  @override
  String get addressPositionLabel => 'Address Position';

  @override
  String get exportAuditCsvTitle => 'Export Audit Logs (CSV)';

  @override
  String auditExportSuccess(String path) {
    return 'Audit log exported successfully to: $path';
  }

  @override
  String auditExportError(String error) {
    return 'Failed to export audit log: $error';
  }

  @override
  String totalLogsRangeLabel(int total, int start, int end) {
    return 'Total logs: $total (showing $start - $end)';
  }

  @override
  String searchLogsRangeLabel(int total, int start, int end) {
    return 'Search results: $total log(s) (showing $start - $end)';
  }

  @override
  String noAuditLogsMatchingQuery(String query) {
    return 'No logs matching \"$query\"';
  }

  @override
  String get noAuditLogsCurrently => 'No audit logs currently';

  @override
  String pageOfTotal(int page, int total) {
    return 'Page $page of $total';
  }

  @override
  String get addNewTestTitle => 'Add New Test';

  @override
  String get editTestTitle => 'Edit Test';

  @override
  String get testNameRequiredError =>
      'Test name is required and cannot be empty';

  @override
  String unitWithValue(String unit) {
    return 'Unit: $unit';
  }

  @override
  String get invalidValueError => 'Invalid';

  @override
  String confirmDeleteTestNamed(String name) {
    return 'Are you sure you want to delete test \"$name\"?';
  }

  @override
  String testFieldsTitle(String name) {
    return 'Test Fields: $name';
  }

  @override
  String get noCustomTestFieldsHint =>
      'No custom fields added for this test yet.\nStandard tests (Stool, Urine, Vitamin D) use built-in templates, or you can add additional fields here.';

  @override
  String unitAndRangeSubtitle(String unit, String range) {
    return 'Unit: $unit | Normal Range: $range';
  }

  @override
  String cannotDeleteLinkedTestField(String name) {
    return 'Cannot delete field \"$name\" because it is linked to previous patient test results.';
  }

  @override
  String confirmDeleteTestFieldNamed(String name) {
    return 'Are you sure you want to delete field \"$name\" from this test?';
  }

  @override
  String deleteFieldError(String error) {
    return 'Failed to delete field: $error';
  }

  @override
  String get addTestFieldTitle => 'Add Test Field';

  @override
  String get editTestFieldTitle => 'Edit Test Field';

  @override
  String get addNewDoctorTitle => 'Add New Doctor';

  @override
  String get editDoctorNameTitle => 'Edit Doctor Name';

  @override
  String confirmDeleteDoctorNamed(String name) {
    return 'Are you sure you want to delete doctor \"$name\"?';
  }

  @override
  String saveLogoError(String error) {
    return 'Failed to save logo image: $error';
  }

  @override
  String get addNewUserTitle => 'Add New User';

  @override
  String editUserTitle(String username) {
    return 'Edit User: $username';
  }

  @override
  String get newPasswordOptionalLabel => 'New Password (Optional)';

  @override
  String get userAddedSuccess => 'User added successfully';

  @override
  String get userUpdatedSuccess => 'User updated successfully';

  @override
  String confirmUnlockUserPrompt(String username) {
    return 'Are you sure you want to remove the security lockout for \"$username\" and allow immediate sign-in?';
  }

  @override
  String confirmDeleteUserNamed(String username) {
    return 'Are you sure you want to delete user \"$username\"?';
  }

  @override
  String get reportsNav => 'Reports';

  @override
  String get backupsNav => 'Backups';
}
