// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Medical Laboratory Management System';

  @override
  String get dashboard => 'Dashboard';

  @override
  String get patients => 'Patients';

  @override
  String get registration => 'Patient Registration';

  @override
  String get resultsEntry => 'Results Entry';

  @override
  String get invoices => 'Invoices';

  @override
  String get inventory => 'Inventory';

  @override
  String get settings => 'Settings';

  @override
  String get reports => 'Reports';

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
  String get doctor => 'Doctor';

  @override
  String get completed => 'Completed';

  @override
  String get pending => 'Pending';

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
  String get actions => 'Actions';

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
  String get loginTitle => 'Login';

  @override
  String get username => 'Username';

  @override
  String get password => 'Password';

  @override
  String get forgotPassword => 'Forgot Password?';

  @override
  String get loginButton => 'Sign In';

  @override
  String get invalidCredentials => 'Invalid username or password';

  @override
  String get allFieldsRequired => 'Please fill all required fields';

  @override
  String get backupManagement => 'Backup Management';

  @override
  String get createBackup => 'Create Backup';

  @override
  String get restoreBackup => 'Restore Backup';

  @override
  String get backupSuccess => 'Backup created successfully';

  @override
  String get restoreSuccess => 'Backup restored successfully';

  @override
  String get date => 'Date';

  @override
  String get exportPdf => 'Export PDF';

  @override
  String get exportExcel => 'Export Excel';

  @override
  String get exportCsv => 'Export CSV';

  @override
  String get startDate => 'Start Date';

  @override
  String get endDate => 'End Date';

  @override
  String get quantity => 'Quantity';

  @override
  String get unit => 'Unit';

  @override
  String get minThreshold => 'Minimum Threshold';

  @override
  String get expiryDate => 'Expiry Date';

  @override
  String get addItem => 'Add Item';

  @override
  String get filter => 'Filter';

  @override
  String get notes => 'Notes';

  @override
  String get confirmDelete => 'Are you sure you want to delete this record?';

  @override
  String get warning => 'Warning';

  @override
  String get success => 'Success';

  @override
  String get error => 'Error';

  @override
  String get todayPatients => 'Today\'s Patients';

  @override
  String get todayTests => 'Today\'s Tests';

  @override
  String get pendingResults => 'Pending Results';

  @override
  String get todayRevenue => 'Today\'s Revenue';

  @override
  String get todayDebts => 'Today\'s Debts';

  @override
  String get doctorName => 'Doctor Name';

  @override
  String get referredDoctor => 'Referred Doctor';

  @override
  String get financialSummary => 'Financial Summary';

  @override
  String get summaryReport => 'Summary Report';

  @override
  String get addNewDoctor => 'Add New Doctor';

  @override
  String get editDoctor => 'Edit Doctor';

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
  String get reportsAndAnalytics => 'Reports & Analytics';

  @override
  String get noDataForPeriod => 'No data available for this period';

  @override
  String get noData => 'No data available';

  @override
  String get saveCurrentReport => 'Save Current Report';

  @override
  String get editReport => 'Edit Report';

  @override
  String get reportSavedSuccess => 'Report saved successfully';

  @override
  String get reportUpdatedSuccess => 'Report updated successfully';

  @override
  String get confirmDeleteReport =>
      'Are you sure you want to permanently delete this report?';

  @override
  String get reportDeletedSuccess => 'Report deleted successfully';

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
  String get databaseUpgradeCancelled => 'Database upgrade cancelled by user.';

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
  String get testLabel => 'Test';

  @override
  String get resultLabel => 'Result';

  @override
  String get referenceRangeLabel => 'Reference Range';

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
}
