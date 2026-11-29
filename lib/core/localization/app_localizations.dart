import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'localization/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// No description provided for @dashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get dashboard;

  /// No description provided for @patients.
  ///
  /// In en, this message translates to:
  /// **'Patients'**
  String get patients;

  /// No description provided for @registration.
  ///
  /// In en, this message translates to:
  /// **'Patient Registration'**
  String get registration;

  /// No description provided for @resultsEntry.
  ///
  /// In en, this message translates to:
  /// **'Results Entry'**
  String get resultsEntry;

  /// No description provided for @inventory.
  ///
  /// In en, this message translates to:
  /// **'Inventory'**
  String get inventory;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Logout'**
  String get logout;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @print.
  ///
  /// In en, this message translates to:
  /// **'Print'**
  String get print;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @status.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get status;

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @age.
  ///
  /// In en, this message translates to:
  /// **'Age'**
  String get age;

  /// No description provided for @gender.
  ///
  /// In en, this message translates to:
  /// **'Gender'**
  String get gender;

  /// No description provided for @male.
  ///
  /// In en, this message translates to:
  /// **'Male'**
  String get male;

  /// No description provided for @female.
  ///
  /// In en, this message translates to:
  /// **'Female'**
  String get female;

  /// No description provided for @phone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get phone;

  /// No description provided for @address.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get address;

  /// No description provided for @draft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get draft;

  /// No description provided for @approved.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get approved;

  /// No description provided for @total.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get total;

  /// No description provided for @paid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get paid;

  /// No description provided for @remaining.
  ///
  /// In en, this message translates to:
  /// **'Remaining'**
  String get remaining;

  /// No description provided for @discount.
  ///
  /// In en, this message translates to:
  /// **'Discount'**
  String get discount;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @adminRequests.
  ///
  /// In en, this message translates to:
  /// **'Admin Requests'**
  String get adminRequests;

  /// No description provided for @noPendingRequests.
  ///
  /// In en, this message translates to:
  /// **'No pending requests'**
  String get noPendingRequests;

  /// No description provided for @newPassword.
  ///
  /// In en, this message translates to:
  /// **'New Password'**
  String get newPassword;

  /// No description provided for @resetAndApprove.
  ///
  /// In en, this message translates to:
  /// **'Reset & Approve'**
  String get resetAndApprove;

  /// No description provided for @passwordResetSuccess.
  ///
  /// In en, this message translates to:
  /// **'Password reset successfully'**
  String get passwordResetSuccess;

  /// No description provided for @passwordRecovery.
  ///
  /// In en, this message translates to:
  /// **'Password Recovery'**
  String get passwordRecovery;

  /// No description provided for @unapproveTest.
  ///
  /// In en, this message translates to:
  /// **'Unapprove Test'**
  String get unapproveTest;

  /// No description provided for @requestedOn.
  ///
  /// In en, this message translates to:
  /// **'Requested on: {date}'**
  String requestedOn(String date);

  /// No description provided for @resetPasswordFor.
  ///
  /// In en, this message translates to:
  /// **'Reset Password for {username}'**
  String resetPasswordFor(String username);

  /// No description provided for @approve.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get approve;

  /// No description provided for @reject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get reject;

  /// No description provided for @errorLoadingRequests.
  ///
  /// In en, this message translates to:
  /// **'Error loading requests: {error}'**
  String errorLoadingRequests(String error);

  /// No description provided for @username.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get username;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @createBackup.
  ///
  /// In en, this message translates to:
  /// **'Create Backup'**
  String get createBackup;

  /// No description provided for @exportExcel.
  ///
  /// In en, this message translates to:
  /// **'Export Excel'**
  String get exportExcel;

  /// No description provided for @startDate.
  ///
  /// In en, this message translates to:
  /// **'Start Date'**
  String get startDate;

  /// No description provided for @endDate.
  ///
  /// In en, this message translates to:
  /// **'End Date'**
  String get endDate;

  /// No description provided for @unit.
  ///
  /// In en, this message translates to:
  /// **'Unit'**
  String get unit;

  /// No description provided for @addItem.
  ///
  /// In en, this message translates to:
  /// **'Add Item'**
  String get addItem;

  /// No description provided for @notes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get notes;

  /// No description provided for @warning.
  ///
  /// In en, this message translates to:
  /// **'Warning'**
  String get warning;

  /// No description provided for @error.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get error;

  /// No description provided for @doctorName.
  ///
  /// In en, this message translates to:
  /// **'Doctor Name'**
  String get doctorName;

  /// No description provided for @referredDoctor.
  ///
  /// In en, this message translates to:
  /// **'Referred Doctor'**
  String get referredDoctor;

  /// No description provided for @allDoctors.
  ///
  /// In en, this message translates to:
  /// **'All Doctors'**
  String get allDoctors;

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @allTests.
  ///
  /// In en, this message translates to:
  /// **'All Tests'**
  String get allTests;

  /// No description provided for @reportType.
  ///
  /// In en, this message translates to:
  /// **'Report Type'**
  String get reportType;

  /// No description provided for @reportStatus.
  ///
  /// In en, this message translates to:
  /// **'Report / Test Status'**
  String get reportStatus;

  /// No description provided for @ready.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get ready;

  /// No description provided for @rejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get rejected;

  /// No description provided for @filterResults.
  ///
  /// In en, this message translates to:
  /// **'Filter Results and Analytics'**
  String get filterResults;

  /// No description provided for @resetFilters.
  ///
  /// In en, this message translates to:
  /// **'Reset Filters'**
  String get resetFilters;

  /// No description provided for @financial.
  ///
  /// In en, this message translates to:
  /// **'Financial'**
  String get financial;

  /// No description provided for @tests.
  ///
  /// In en, this message translates to:
  /// **'Tests'**
  String get tests;

  /// No description provided for @daily.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get daily;

  /// No description provided for @monthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get monthly;

  /// No description provided for @startDateAfterEndDate.
  ///
  /// In en, this message translates to:
  /// **'Start date cannot be after end date'**
  String get startDateAfterEndDate;

  /// No description provided for @endDateBeforeStartDate.
  ///
  /// In en, this message translates to:
  /// **'End date cannot be before start date'**
  String get endDateBeforeStartDate;

  /// No description provided for @createReport.
  ///
  /// In en, this message translates to:
  /// **'Create Report'**
  String get createReport;

  /// No description provided for @checkingConnection.
  ///
  /// In en, this message translates to:
  /// **'Checking connection...'**
  String get checkingConnection;

  /// No description provided for @creatingLocalBackup.
  ///
  /// In en, this message translates to:
  /// **'Creating local backup...'**
  String get creatingLocalBackup;

  /// No description provided for @uploadingToDrive.
  ///
  /// In en, this message translates to:
  /// **'Uploading to Google Drive...'**
  String get uploadingToDrive;

  /// No description provided for @backupCompletedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Backup completed successfully.'**
  String get backupCompletedSuccessfully;

  /// No description provided for @databaseUpgradeRequired.
  ///
  /// In en, this message translates to:
  /// **'Database Upgrade Required'**
  String get databaseUpgradeRequired;

  /// No description provided for @databaseUpgradePrompt.
  ///
  /// In en, this message translates to:
  /// **'A newer application version requires upgrading the database schema from v{oldVersion} to v{newVersion}.\nAn automatic backup will be created before proceeding.\n\nDo you want to proceed and upgrade the database now?'**
  String databaseUpgradePrompt(int oldVersion, int newVersion);

  /// No description provided for @systemSettings.
  ///
  /// In en, this message translates to:
  /// **'System Settings'**
  String get systemSettings;

  /// No description provided for @reportCustomization.
  ///
  /// In en, this message translates to:
  /// **'Report Customization'**
  String get reportCustomization;

  /// No description provided for @preprintedLetterhead.
  ///
  /// In en, this message translates to:
  /// **'Use Pre-Printed Letterhead'**
  String get preprintedLetterhead;

  /// No description provided for @items.
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String items(int count);

  /// No description provided for @physicalExamination.
  ///
  /// In en, this message translates to:
  /// **'Physical examination:'**
  String get physicalExamination;

  /// No description provided for @chemicalExamination.
  ///
  /// In en, this message translates to:
  /// **'Chemical examination:'**
  String get chemicalExamination;

  /// No description provided for @microscopicExamination.
  ///
  /// In en, this message translates to:
  /// **'Microscopic examination:'**
  String get microscopicExamination;

  /// No description provided for @volume.
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get volume;

  /// No description provided for @aspect.
  ///
  /// In en, this message translates to:
  /// **'Aspect'**
  String get aspect;

  /// No description provided for @color.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get color;

  /// No description provided for @deposit.
  ///
  /// In en, this message translates to:
  /// **'Deposit'**
  String get deposit;

  /// No description provided for @reactionPh.
  ///
  /// In en, this message translates to:
  /// **'Reaction ( PH )'**
  String get reactionPh;

  /// No description provided for @spGr.
  ///
  /// In en, this message translates to:
  /// **'Sp.Gr'**
  String get spGr;

  /// No description provided for @albumin.
  ///
  /// In en, this message translates to:
  /// **'Albumin'**
  String get albumin;

  /// No description provided for @glucose.
  ///
  /// In en, this message translates to:
  /// **'Glucose'**
  String get glucose;

  /// No description provided for @ketone.
  ///
  /// In en, this message translates to:
  /// **'ketone'**
  String get ketone;

  /// No description provided for @bilirubin.
  ///
  /// In en, this message translates to:
  /// **'Bilirubin'**
  String get bilirubin;

  /// No description provided for @urobilinogen.
  ///
  /// In en, this message translates to:
  /// **'Urobilinogen'**
  String get urobilinogen;

  /// No description provided for @nitrite.
  ///
  /// In en, this message translates to:
  /// **'Nitrite'**
  String get nitrite;

  /// No description provided for @blood.
  ///
  /// In en, this message translates to:
  /// **'Blood'**
  String get blood;

  /// No description provided for @leucocytes.
  ///
  /// In en, this message translates to:
  /// **'Leucocytes'**
  String get leucocytes;

  /// No description provided for @pusCells.
  ///
  /// In en, this message translates to:
  /// **'Pus cells'**
  String get pusCells;

  /// No description provided for @rbcs.
  ///
  /// In en, this message translates to:
  /// **'RBCs'**
  String get rbcs;

  /// No description provided for @epithelialCells.
  ///
  /// In en, this message translates to:
  /// **'Epithelial Cells'**
  String get epithelialCells;

  /// No description provided for @crystals.
  ///
  /// In en, this message translates to:
  /// **'Crystals'**
  String get crystals;

  /// No description provided for @castes.
  ///
  /// In en, this message translates to:
  /// **'Casts'**
  String get castes;

  /// No description provided for @amorphous.
  ///
  /// In en, this message translates to:
  /// **'Amorphous'**
  String get amorphous;

  /// No description provided for @ova.
  ///
  /// In en, this message translates to:
  /// **'Ova'**
  String get ova;

  /// No description provided for @other.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get other;

  /// No description provided for @chemical.
  ///
  /// In en, this message translates to:
  /// **'Chemical'**
  String get chemical;

  /// No description provided for @tool.
  ///
  /// In en, this message translates to:
  /// **'Tool'**
  String get tool;

  /// No description provided for @consumable.
  ///
  /// In en, this message translates to:
  /// **'Consumable'**
  String get consumable;

  /// No description provided for @piece.
  ///
  /// In en, this message translates to:
  /// **'Piece'**
  String get piece;

  /// No description provided for @box.
  ///
  /// In en, this message translates to:
  /// **'Box'**
  String get box;

  /// No description provided for @liter.
  ///
  /// In en, this message translates to:
  /// **'Liter'**
  String get liter;

  /// No description provided for @ml.
  ///
  /// In en, this message translates to:
  /// **'ml'**
  String get ml;

  /// No description provided for @gram.
  ///
  /// In en, this message translates to:
  /// **'Gram'**
  String get gram;

  /// No description provided for @patientDailyId.
  ///
  /// In en, this message translates to:
  /// **'Patient ID (Daily)'**
  String get patientDailyId;

  /// No description provided for @priceRequired.
  ///
  /// In en, this message translates to:
  /// **'Test price is required'**
  String get priceRequired;

  /// No description provided for @invalidPriceNumber.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid numeric price'**
  String get invalidPriceNumber;

  /// No description provided for @priceMustBeNonNegative.
  ///
  /// In en, this message translates to:
  /// **'Test price must be zero or greater'**
  String get priceMustBeNonNegative;

  /// No description provided for @confirmDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm Delete'**
  String get confirmDeleteTitle;

  /// No description provided for @addNewDoctor.
  ///
  /// In en, this message translates to:
  /// **'Add New Doctor'**
  String get addNewDoctor;

  /// No description provided for @unlockAccount.
  ///
  /// In en, this message translates to:
  /// **'Unlock Account'**
  String get unlockAccount;

  /// No description provided for @priceLabel.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get priceLabel;

  /// No description provided for @quantityLabel.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get quantityLabel;

  /// No description provided for @typeLabel.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get typeLabel;

  /// No description provided for @savedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Saved successfully'**
  String get savedSuccessfully;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @inventoryError.
  ///
  /// In en, this message translates to:
  /// **'Inventory Error'**
  String get inventoryError;

  /// No description provided for @phoneNumber.
  ///
  /// In en, this message translates to:
  /// **'Phone Number'**
  String get phoneNumber;

  /// No description provided for @reportTitle.
  ///
  /// In en, this message translates to:
  /// **'Report Title'**
  String get reportTitle;

  /// No description provided for @noDataAvailable.
  ///
  /// In en, this message translates to:
  /// **'No data available'**
  String get noDataAvailable;

  /// No description provided for @requiredFieldsAlertNote.
  ///
  /// In en, this message translates to:
  /// **'* Marked fields are required for alerts to work properly.'**
  String get requiredFieldsAlertNote;

  /// No description provided for @femaleWithArabic.
  ///
  /// In en, this message translates to:
  /// **'Female'**
  String get femaleWithArabic;

  /// No description provided for @maleWithArabic.
  ///
  /// In en, this message translates to:
  /// **'Male'**
  String get maleWithArabic;

  /// No description provided for @reportsLibraryTab.
  ///
  /// In en, this message translates to:
  /// **'Reports Archive (Library)'**
  String get reportsLibraryTab;

  /// No description provided for @posBottomCenter.
  ///
  /// In en, this message translates to:
  /// **'Bottom Center'**
  String get posBottomCenter;

  /// No description provided for @posBottomLeft.
  ///
  /// In en, this message translates to:
  /// **'Bottom Left'**
  String get posBottomLeft;

  /// No description provided for @posBottomRight.
  ///
  /// In en, this message translates to:
  /// **'Bottom Right'**
  String get posBottomRight;

  /// No description provided for @posTopCenter.
  ///
  /// In en, this message translates to:
  /// **'Top Center'**
  String get posTopCenter;

  /// No description provided for @posTopLeft.
  ///
  /// In en, this message translates to:
  /// **'Top Left'**
  String get posTopLeft;

  /// No description provided for @posTopRight.
  ///
  /// In en, this message translates to:
  /// **'Top Right'**
  String get posTopRight;

  /// No description provided for @top10RequestedTests.
  ///
  /// In en, this message translates to:
  /// **'Top 10 Requested Tests'**
  String get top10RequestedTests;

  /// No description provided for @inventoryManagementTitle.
  ///
  /// In en, this message translates to:
  /// **'Inventory Management'**
  String get inventoryManagementTitle;

  /// No description provided for @usersManagementTitle.
  ///
  /// In en, this message translates to:
  /// **'User Management'**
  String get usersManagementTitle;

  /// No description provided for @cloudBackupManagementTitle.
  ///
  /// In en, this message translates to:
  /// **'Cloud Backup Management (Google Drive)'**
  String get cloudBackupManagementTitle;

  /// No description provided for @dataEntryGuidelines.
  ///
  /// In en, this message translates to:
  /// **'Data Entry Guidelines'**
  String get dataEntryGuidelines;

  /// No description provided for @inventoryEntryGuidelines.
  ///
  /// In en, this message translates to:
  /// **'Inventory Entry Guidelines'**
  String get inventoryEntryGuidelines;

  /// No description provided for @addTestAction.
  ///
  /// In en, this message translates to:
  /// **'Add Test'**
  String get addTestAction;

  /// No description provided for @addNewTest.
  ///
  /// In en, this message translates to:
  /// **'Add New Test'**
  String get addNewTest;

  /// No description provided for @addNewField.
  ///
  /// In en, this message translates to:
  /// **'Add New Field'**
  String get addNewField;

  /// No description provided for @addNewInventoryItem.
  ///
  /// In en, this message translates to:
  /// **'Add New Item'**
  String get addNewInventoryItem;

  /// No description provided for @addInventoryConsumptionItem.
  ///
  /// In en, this message translates to:
  /// **'Add Inventory Item'**
  String get addInventoryConsumptionItem;

  /// No description provided for @addNewUser.
  ///
  /// In en, this message translates to:
  /// **'Add New User'**
  String get addNewUser;

  /// No description provided for @relinkAccountNow.
  ///
  /// In en, this message translates to:
  /// **'Relink Account Now'**
  String get relinkAccountNow;

  /// No description provided for @setupGoogleDriveApi.
  ///
  /// In en, this message translates to:
  /// **'Google Drive API Setup'**
  String get setupGoogleDriveApi;

  /// No description provided for @setupConnectionNow.
  ///
  /// In en, this message translates to:
  /// **'Setup Connection Now'**
  String get setupConnectionNow;

  /// No description provided for @clearFilter.
  ///
  /// In en, this message translates to:
  /// **'Clear Filter'**
  String get clearFilter;

  /// No description provided for @clearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear Filters'**
  String get clearFilters;

  /// No description provided for @unlockAction.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get unlockAction;

  /// No description provided for @unlockSecurityAndResetAttempts.
  ///
  /// In en, this message translates to:
  /// **'Unlock Security Lockout & Reset Attempts'**
  String get unlockSecurityAndResetAttempts;

  /// No description provided for @cancelKeepCurrentFile.
  ///
  /// In en, this message translates to:
  /// **'Cancel & Keep Current File'**
  String get cancelKeepCurrentFile;

  /// No description provided for @selectBackupFolder.
  ///
  /// In en, this message translates to:
  /// **'Select Backup Folder'**
  String get selectBackupFolder;

  /// No description provided for @selectLogo.
  ///
  /// In en, this message translates to:
  /// **'Select Logo'**
  String get selectLogo;

  /// No description provided for @selectFolder.
  ///
  /// In en, this message translates to:
  /// **'Select Folder'**
  String get selectFolder;

  /// No description provided for @restoreAction.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restoreAction;

  /// No description provided for @inventoryConsumptionTitle.
  ///
  /// In en, this message translates to:
  /// **'Inventory Consumption'**
  String get inventoryConsumptionTitle;

  /// No description provided for @testNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Test Name'**
  String get testNameLabel;

  /// No description provided for @newDoctorName.
  ///
  /// In en, this message translates to:
  /// **'New Doctor Name'**
  String get newDoctorName;

  /// No description provided for @fieldNameRequiredLabel.
  ///
  /// In en, this message translates to:
  /// **'Field Name*'**
  String get fieldNameRequiredLabel;

  /// No description provided for @itemNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Item Name'**
  String get itemNameLabel;

  /// No description provided for @patientNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Patient Name'**
  String get patientNameLabel;

  /// No description provided for @usernameRequired.
  ///
  /// In en, this message translates to:
  /// **'Username is required'**
  String get usernameRequired;

  /// No description provided for @labNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Laboratory Name'**
  String get labNameLabel;

  /// No description provided for @approveAction.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get approveAction;

  /// No description provided for @approveResultAction.
  ///
  /// In en, this message translates to:
  /// **'Approve Result'**
  String get approveResultAction;

  /// No description provided for @enterAdditionalNotesHint.
  ///
  /// In en, this message translates to:
  /// **'Enter any additional notes here...'**
  String get enterAdditionalNotesHint;

  /// No description provided for @daySunday.
  ///
  /// In en, this message translates to:
  /// **'Sunday'**
  String get daySunday;

  /// No description provided for @dayWednesday.
  ///
  /// In en, this message translates to:
  /// **'Wednesday'**
  String get dayWednesday;

  /// No description provided for @doctorsTab.
  ///
  /// In en, this message translates to:
  /// **'Doctors'**
  String get doctorsTab;

  /// No description provided for @dayMonday.
  ///
  /// In en, this message translates to:
  /// **'Monday'**
  String get dayMonday;

  /// No description provided for @actionsColumn.
  ///
  /// In en, this message translates to:
  /// **'Actions'**
  String get actionsColumn;

  /// No description provided for @analyticsTab.
  ///
  /// In en, this message translates to:
  /// **'Analytics'**
  String get analyticsTab;

  /// No description provided for @stayAction.
  ///
  /// In en, this message translates to:
  /// **'Stay'**
  String get stayAction;

  /// No description provided for @basicInfoSection.
  ///
  /// In en, this message translates to:
  /// **'Basic Information'**
  String get basicInfoSection;

  /// No description provided for @testsTab.
  ///
  /// In en, this message translates to:
  /// **'Tests'**
  String get testsTab;

  /// No description provided for @requestedTestsLabel.
  ///
  /// In en, this message translates to:
  /// **'Requested Tests'**
  String get requestedTestsLabel;

  /// No description provided for @reportsAndAnalyticsTitle.
  ///
  /// In en, this message translates to:
  /// **'Reports & Analytics'**
  String get reportsAndAnalyticsTitle;

  /// No description provided for @dayTuesday.
  ///
  /// In en, this message translates to:
  /// **'Tuesday'**
  String get dayTuesday;

  /// No description provided for @dayFriday.
  ///
  /// In en, this message translates to:
  /// **'Friday'**
  String get dayFriday;

  /// No description provided for @minThresholdLabel.
  ///
  /// In en, this message translates to:
  /// **'Min Threshold'**
  String get minThresholdLabel;

  /// No description provided for @dayThursday.
  ///
  /// In en, this message translates to:
  /// **'Thursday'**
  String get dayThursday;

  /// No description provided for @daySaturday.
  ///
  /// In en, this message translates to:
  /// **'Saturday'**
  String get daySaturday;

  /// No description provided for @ageLabel.
  ///
  /// In en, this message translates to:
  /// **'Age'**
  String get ageLabel;

  /// No description provided for @monthLabel.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get monthLabel;

  /// No description provided for @lastPage.
  ///
  /// In en, this message translates to:
  /// **'Last Page'**
  String get lastPage;

  /// No description provided for @firstPage.
  ///
  /// In en, this message translates to:
  /// **'First Page'**
  String get firstPage;

  /// No description provided for @nextPage.
  ///
  /// In en, this message translates to:
  /// **'Next Page'**
  String get nextPage;

  /// No description provided for @previousPage.
  ///
  /// In en, this message translates to:
  /// **'Previous Page'**
  String get previousPage;

  /// No description provided for @roleLabel.
  ///
  /// In en, this message translates to:
  /// **'Role'**
  String get roleLabel;

  /// No description provided for @referringDoctorLabel.
  ///
  /// In en, this message translates to:
  /// **'Referring Doctor'**
  String get referringDoctorLabel;

  /// No description provided for @recordedReportItems.
  ///
  /// In en, this message translates to:
  /// **'Recorded Report Items:'**
  String get recordedReportItems;

  /// No description provided for @addressWithEnglish.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get addressWithEnglish;

  /// No description provided for @analysisTimeRange.
  ///
  /// In en, this message translates to:
  /// **'Analysis Period:'**
  String get analysisTimeRange;

  /// No description provided for @examLabel.
  ///
  /// In en, this message translates to:
  /// **'Test'**
  String get examLabel;

  /// No description provided for @usersTab.
  ///
  /// In en, this message translates to:
  /// **'Users'**
  String get usersTab;

  /// No description provided for @defaultNormalRange.
  ///
  /// In en, this message translates to:
  /// **'Normal Range (Default)'**
  String get defaultNormalRange;

  /// No description provided for @normalRangeColumn.
  ///
  /// In en, this message translates to:
  /// **'Normal Range'**
  String get normalRangeColumn;

  /// No description provided for @resultColumn.
  ///
  /// In en, this message translates to:
  /// **'Result'**
  String get resultColumn;

  /// No description provided for @unitColumn.
  ///
  /// In en, this message translates to:
  /// **'Unit'**
  String get unitColumn;

  /// No description provided for @dayOfWeekLabel.
  ///
  /// In en, this message translates to:
  /// **'Day of Week'**
  String get dayOfWeekLabel;

  /// No description provided for @dayOfMonthLabel.
  ///
  /// In en, this message translates to:
  /// **'Day of Month'**
  String get dayOfMonthLabel;

  /// No description provided for @searchReportHint.
  ///
  /// In en, this message translates to:
  /// **'Search report (title, ID, user)...'**
  String get searchReportHint;

  /// No description provided for @searchAuditLogHint.
  ///
  /// In en, this message translates to:
  /// **'Search audit log (action or username)...'**
  String get searchAuditLogHint;

  /// No description provided for @labInfoTab.
  ///
  /// In en, this message translates to:
  /// **'Lab Info'**
  String get labInfoTab;

  /// No description provided for @basicLabInfo.
  ///
  /// In en, this message translates to:
  /// **'Basic Laboratory Information'**
  String get basicLabInfo;

  /// No description provided for @confirmRestoreOverwriteData.
  ///
  /// In en, this message translates to:
  /// **'Confirm Restore & Overwrite Current Data'**
  String get confirmRestoreOverwriteData;

  /// No description provided for @confirmApproval.
  ///
  /// In en, this message translates to:
  /// **'Confirm Approval'**
  String get confirmApproval;

  /// No description provided for @confirmModifyTests.
  ///
  /// In en, this message translates to:
  /// **'Confirm Modifying Tests'**
  String get confirmModifyTests;

  /// No description provided for @confirmDeleteTestField.
  ///
  /// In en, this message translates to:
  /// **'Confirm Delete Test Field'**
  String get confirmDeleteTestField;

  /// No description provided for @expiryDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Expiry Date'**
  String get expiryDateLabel;

  /// No description provided for @updateGoogleDriveSecurityTitle.
  ///
  /// In en, this message translates to:
  /// **'Update Google Drive Connection Security'**
  String get updateGoogleDriveSecurityTitle;

  /// No description provided for @refreshLogs.
  ///
  /// In en, this message translates to:
  /// **'Refresh Logs'**
  String get refreshLogs;

  /// No description provided for @refreshList.
  ///
  /// In en, this message translates to:
  /// **'Refresh List'**
  String get refreshList;

  /// No description provided for @criticalRestoreWarning.
  ///
  /// In en, this message translates to:
  /// **'Critical Warning (Restore Data)'**
  String get criticalRestoreWarning;

  /// No description provided for @warningUnsavedChanges.
  ///
  /// In en, this message translates to:
  /// **'Warning: Unsaved Changes'**
  String get warningUnsavedChanges;

  /// No description provided for @integrityCheckFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Warning: Restored Database Integrity Check Failed'**
  String get integrityCheckFailedTitle;

  /// No description provided for @stoolAnalysisTemplate.
  ///
  /// In en, this message translates to:
  /// **'Complete Stool Analysis'**
  String get stoolAnalysisTemplate;

  /// No description provided for @urinalysisTemplate.
  ///
  /// In en, this message translates to:
  /// **'Complete Urinalysis'**
  String get urinalysisTemplate;

  /// No description provided for @rollbackRestorePreviousNow.
  ///
  /// In en, this message translates to:
  /// **'Rollback & Restore Previous Copy (.bak) Now'**
  String get rollbackRestorePreviousNow;

  /// No description provided for @exportCsvAction.
  ///
  /// In en, this message translates to:
  /// **'Export CSV'**
  String get exportCsvAction;

  /// No description provided for @includeLabInfoInReport.
  ///
  /// In en, this message translates to:
  /// **'Include Lab Info in Report'**
  String get includeLabInfoInReport;

  /// No description provided for @editReportTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Report'**
  String get editReportTitle;

  /// No description provided for @editTestFieldsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Edit Test Fields'**
  String get editTestFieldsTooltip;

  /// No description provided for @deleteFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Cannot Delete'**
  String get deleteFailedTitle;

  /// No description provided for @errorLoadingData.
  ///
  /// In en, this message translates to:
  /// **'Unable to load data. Please try again later.'**
  String get errorLoadingData;

  /// No description provided for @errorLoadingTopTests.
  ///
  /// In en, this message translates to:
  /// **'Unable to load top requested tests. Please try again later.'**
  String get errorLoadingTopTests;

  /// No description provided for @errorLoadingDoctors.
  ///
  /// In en, this message translates to:
  /// **'Unable to load doctors list. Please try again later.'**
  String get errorLoadingDoctors;

  /// No description provided for @errorLoadingLabInfo.
  ///
  /// In en, this message translates to:
  /// **'Unable to load laboratory information. Please try again later.'**
  String get errorLoadingLabInfo;

  /// No description provided for @errorLoadingPatientTests.
  ///
  /// In en, this message translates to:
  /// **'Unable to load patient tests. Please try again later.'**
  String get errorLoadingPatientTests;

  /// No description provided for @errorLoadingPatientDistribution.
  ///
  /// In en, this message translates to:
  /// **'Unable to load patient distribution. Please try again later.'**
  String get errorLoadingPatientDistribution;

  /// No description provided for @errorLoadingRevenueTrend.
  ///
  /// In en, this message translates to:
  /// **'Unable to load revenue trend. Please try again later.'**
  String get errorLoadingRevenueTrend;

  /// No description provided for @errorLoadingTestFields.
  ///
  /// In en, this message translates to:
  /// **'Unable to load test fields. Please try again later.'**
  String get errorLoadingTestFields;

  /// No description provided for @errorLoadingAuditLogs.
  ///
  /// In en, this message translates to:
  /// **'Unable to load audit logs. Please try again later.'**
  String get errorLoadingAuditLogs;

  /// No description provided for @errorLoadingBackupLogs.
  ///
  /// In en, this message translates to:
  /// **'Unable to load backup logs. Please try again later.'**
  String get errorLoadingBackupLogs;

  /// No description provided for @errorLoadingTestsList.
  ///
  /// In en, this message translates to:
  /// **'Unable to load tests list. Please try again later.'**
  String get errorLoadingTestsList;

  /// No description provided for @errorLoadingUsersList.
  ///
  /// In en, this message translates to:
  /// **'Unable to load users list. Please try again later.'**
  String get errorLoadingUsersList;

  /// No description provided for @disableTestAction.
  ///
  /// In en, this message translates to:
  /// **'Disable Test'**
  String get disableTestAction;

  /// No description provided for @unsavedChangesTitle.
  ///
  /// In en, this message translates to:
  /// **'Unsaved Changes'**
  String get unsavedChangesTitle;

  /// No description provided for @enableAutoBackup.
  ///
  /// In en, this message translates to:
  /// **'Enable Automatic Backup'**
  String get enableAutoBackup;

  /// No description provided for @backupFrequency.
  ///
  /// In en, this message translates to:
  /// **'Backup Frequency'**
  String get backupFrequency;

  /// No description provided for @unapproveRequestSent.
  ///
  /// In en, this message translates to:
  /// **'Unapproval request sent to admin for approval'**
  String get unapproveRequestSent;

  /// No description provided for @unapprovedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Unapproved successfully'**
  String get unapprovedSuccessfully;

  /// No description provided for @rollbackSuccessRestart.
  ///
  /// In en, this message translates to:
  /// **'Previous version restored successfully. Please restart the application.'**
  String get rollbackSuccessRestart;

  /// No description provided for @integrityCheckFailureDesc.
  ///
  /// In en, this message translates to:
  /// **'Database file was restored, but PRAGMA integrity_check detected corruption errors.'**
  String get integrityCheckFailureDesc;

  /// No description provided for @resultApprovedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Result approved successfully'**
  String get resultApprovedSuccess;

  /// No description provided for @resultApprovedLockedBanner.
  ///
  /// In en, this message translates to:
  /// **'This result is approved and locked. Editing is restricted to administrators only.'**
  String get resultApprovedLockedBanner;

  /// No description provided for @legacyVaultTokenDetected.
  ///
  /// In en, this message translates to:
  /// **'Legacy Vault Token credentials format detected.'**
  String get legacyVaultTokenDetected;

  /// No description provided for @savedAndPrinting.
  ///
  /// In en, this message translates to:
  /// **'Saved and printing...'**
  String get savedAndPrinting;

  /// No description provided for @reportUpdatedSuccessMsg.
  ///
  /// In en, this message translates to:
  /// **'Report updated successfully'**
  String get reportUpdatedSuccessMsg;

  /// No description provided for @userDeletedSuccess.
  ///
  /// In en, this message translates to:
  /// **'User deleted successfully'**
  String get userDeletedSuccess;

  /// No description provided for @scheduleSettingsSaved.
  ///
  /// In en, this message translates to:
  /// **'Schedule settings saved successfully'**
  String get scheduleSettingsSaved;

  /// No description provided for @settingsSavedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Settings saved successfully'**
  String get settingsSavedSuccess;

  /// No description provided for @reportSavedSuccessMsg.
  ///
  /// In en, this message translates to:
  /// **'Report saved successfully'**
  String get reportSavedSuccessMsg;

  /// No description provided for @patientAndTestsSaved.
  ///
  /// In en, this message translates to:
  /// **'Patient and tests saved successfully'**
  String get patientAndTestsSaved;

  /// No description provided for @warningTestInUse.
  ///
  /// In en, this message translates to:
  /// **'Warning: Test In Use'**
  String get warningTestInUse;

  /// No description provided for @warningTestFieldInUse.
  ///
  /// In en, this message translates to:
  /// **'Warning: Test Field In Use'**
  String get warningTestFieldInUse;

  /// No description provided for @deleteUserTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete User'**
  String get deleteUserTooltip;

  /// No description provided for @revenueTrendForPeriod.
  ///
  /// In en, this message translates to:
  /// **'Revenue Trend for Selected Period'**
  String get revenueTrendForPeriod;

  /// No description provided for @saveScheduleSettings.
  ///
  /// In en, this message translates to:
  /// **'Save Schedule Settings'**
  String get saveScheduleSettings;

  /// No description provided for @saveTestAction.
  ///
  /// In en, this message translates to:
  /// **'Save Test'**
  String get saveTestAction;

  /// No description provided for @saveChangesAction.
  ///
  /// In en, this message translates to:
  /// **'Save Changes'**
  String get saveChangesAction;

  /// No description provided for @saveCurrentReportTitle.
  ///
  /// In en, this message translates to:
  /// **'Save Current Report'**
  String get saveCurrentReportTitle;

  /// No description provided for @saveAsAction.
  ///
  /// In en, this message translates to:
  /// **'Save As...'**
  String get saveAsAction;

  /// No description provided for @saveAllDataAction.
  ///
  /// In en, this message translates to:
  /// **'Save All Data'**
  String get saveAllDataAction;

  /// No description provided for @saveAsDraftAction.
  ///
  /// In en, this message translates to:
  /// **'Save as Draft'**
  String get saveAsDraftAction;

  /// No description provided for @saveAsCompletedAction.
  ///
  /// In en, this message translates to:
  /// **'Save as Completed'**
  String get saveAsCompletedAction;

  /// No description provided for @connectAccountAction.
  ///
  /// In en, this message translates to:
  /// **'Connect Account'**
  String get connectAccountAction;

  /// No description provided for @auditLogsTab.
  ///
  /// In en, this message translates to:
  /// **'Audit Logs'**
  String get auditLogsTab;

  /// No description provided for @cloudBackupsHistory.
  ///
  /// In en, this message translates to:
  /// **'Cloud Backup History'**
  String get cloudBackupsHistory;

  /// No description provided for @recentActivityLogs.
  ///
  /// In en, this message translates to:
  /// **'Activity Log (Last 20 Operations)'**
  String get recentActivityLogs;

  /// No description provided for @restoreOverwriteWarningLine1.
  ///
  /// In en, this message translates to:
  /// **'This action will replace all current system data with the selected backup.'**
  String get restoreOverwriteWarningLine1;

  /// No description provided for @savePeriodStatsDescription.
  ///
  /// In en, this message translates to:
  /// **'Statistics for the selected period will be saved as a report in the archive.'**
  String get savePeriodStatsDescription;

  /// No description provided for @labLogoLabel.
  ///
  /// In en, this message translates to:
  /// **'Laboratory Logo'**
  String get labLogoLabel;

  /// No description provided for @printReceiptAction.
  ///
  /// In en, this message translates to:
  /// **'Print Receipt'**
  String get printReceiptAction;

  /// No description provided for @printReportAction.
  ///
  /// In en, this message translates to:
  /// **'Print Report'**
  String get printReportAction;

  /// No description provided for @genericTableTemplate.
  ///
  /// In en, this message translates to:
  /// **'Generic Table'**
  String get genericTableTemplate;

  /// No description provided for @manualOperationsSection.
  ///
  /// In en, this message translates to:
  /// **'Manual Operations'**
  String get manualOperationsSection;

  /// No description provided for @pageItemsLabel.
  ///
  /// In en, this message translates to:
  /// **'Items per page: '**
  String get pageItemsLabel;

  /// No description provided for @includeLabInfoSubtitle.
  ///
  /// In en, this message translates to:
  /// **'When enabled, lab name, logo, and phone are printed on the report. When disabled, space is left blank for pre-printed letterhead.'**
  String get includeLabInfoSubtitle;

  /// No description provided for @preprintedLetterheadSubtitle.
  ///
  /// In en, this message translates to:
  /// **'When enabled, a 5 cm (141.7 pt) top margin is reserved for letterhead and the built-in header is hidden automatically.'**
  String get preprintedLetterheadSubtitle;

  /// No description provided for @inactiveBadge.
  ///
  /// In en, this message translates to:
  /// **'Inactive'**
  String get inactiveBadge;

  /// No description provided for @understoodAction.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get understoodAction;

  /// No description provided for @vitaminDTemplate.
  ///
  /// In en, this message translates to:
  /// **'Vitamin D'**
  String get vitaminDTemplate;

  /// No description provided for @referringDoctorsList.
  ///
  /// In en, this message translates to:
  /// **'Referring Doctors List'**
  String get referringDoctorsList;

  /// No description provided for @availableTestsList.
  ///
  /// In en, this message translates to:
  /// **'Available Tests List'**
  String get availableTestsList;

  /// No description provided for @everyMonth.
  ///
  /// In en, this message translates to:
  /// **'Every Month'**
  String get everyMonth;

  /// No description provided for @noDataForPeriodMsg.
  ///
  /// In en, this message translates to:
  /// **'No data available for this period'**
  String get noDataForPeriodMsg;

  /// No description provided for @noTestsRegistered.
  ///
  /// In en, this message translates to:
  /// **'No tests registered yet'**
  String get noTestsRegistered;

  /// No description provided for @noTestsForPatient.
  ///
  /// In en, this message translates to:
  /// **'No tests registered for this patient'**
  String get noTestsForPatient;

  /// No description provided for @noMatchingReports.
  ///
  /// In en, this message translates to:
  /// **'No matching reports found'**
  String get noMatchingReports;

  /// No description provided for @noLogsCurrently.
  ///
  /// In en, this message translates to:
  /// **'No logs available currently.'**
  String get noLogsCurrently;

  /// No description provided for @noFoldersAvailable.
  ///
  /// In en, this message translates to:
  /// **'No folders available.'**
  String get noFoldersAvailable;

  /// No description provided for @noResultsRecordedYet.
  ///
  /// In en, this message translates to:
  /// **'No results recorded for this test yet'**
  String get noResultsRecordedYet;

  /// No description provided for @noCloudBackupsYet.
  ///
  /// In en, this message translates to:
  /// **'No cloud backups available yet.'**
  String get noCloudBackupsYet;

  /// No description provided for @cannotApproveEmptyResult.
  ///
  /// In en, this message translates to:
  /// **'Cannot approve an empty result. Please enter results first.'**
  String get cannotApproveEmptyResult;

  /// No description provided for @cannotEditRootAdminPassword.
  ///
  /// In en, this message translates to:
  /// **'The main administrator password can only be changed directly from their own account.'**
  String get cannotEditRootAdminPassword;

  /// No description provided for @cannotDeleteDoctorLinked.
  ///
  /// In en, this message translates to:
  /// **'Cannot delete this doctor because they are linked to patient records.'**
  String get cannotDeleteDoctorLinked;

  /// No description provided for @cannotDeleteProtectedUser.
  ///
  /// In en, this message translates to:
  /// **'Cannot delete this user (root admin, sole administrator, or active session).'**
  String get cannotDeleteProtectedUser;

  /// No description provided for @noneLabel.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get noneLabel;

  /// No description provided for @noDoctorsRegistered.
  ///
  /// In en, this message translates to:
  /// **'No doctors registered yet'**
  String get noDoctorsRegistered;

  /// No description provided for @noUsersRegistered.
  ///
  /// In en, this message translates to:
  /// **'No users registered yet'**
  String get noUsersRegistered;

  /// No description provided for @laterAction.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get laterAction;

  /// No description provided for @legacyVaultRelinkExplanation.
  ///
  /// In en, this message translates to:
  /// **'To protect laboratory data and ensure cloud backup security, please relink your Google Drive account to upgrade encryption to AES-GCM 256-bit.'**
  String get legacyVaultRelinkExplanation;

  /// No description provided for @unsavedDataLeavePrompt.
  ///
  /// In en, this message translates to:
  /// **'You have unsaved data. Do you want to leave without saving?'**
  String get unsavedDataLeavePrompt;

  /// No description provided for @trackReagentsAndSupplies.
  ///
  /// In en, this message translates to:
  /// **'Track Reagents & Medical Supplies'**
  String get trackReagentsAndSupplies;

  /// No description provided for @exampleUrineContainer.
  ///
  /// In en, this message translates to:
  /// **'Example: Urine Container'**
  String get exampleUrineContainer;

  /// No description provided for @backupFolderLabel.
  ///
  /// In en, this message translates to:
  /// **'Backup Folder'**
  String get backupFolderLabel;

  /// No description provided for @todayPatientsLabel.
  ///
  /// In en, this message translates to:
  /// **'Today\'s Patients'**
  String get todayPatientsLabel;

  /// No description provided for @clearSearchTooltip.
  ///
  /// In en, this message translates to:
  /// **'Clear Search'**
  String get clearSearchTooltip;

  /// No description provided for @previewAndPrintAction.
  ///
  /// In en, this message translates to:
  /// **'Preview & Print'**
  String get previewAndPrintAction;

  /// No description provided for @leaveWithoutSaving.
  ///
  /// In en, this message translates to:
  /// **'Leave Without Saving'**
  String get leaveWithoutSaving;

  /// No description provided for @temporarilyLockedBadge.
  ///
  /// In en, this message translates to:
  /// **'Temporarily Locked'**
  String get temporarilyLockedBadge;

  /// No description provided for @notesCommentLabel.
  ///
  /// In en, this message translates to:
  /// **'Notes / Comment'**
  String get notesCommentLabel;

  /// No description provided for @additionalNotesLabel.
  ///
  /// In en, this message translates to:
  /// **'Additional Notes'**
  String get additionalNotesLabel;

  /// No description provided for @clinicalNotesLabel.
  ///
  /// In en, this message translates to:
  /// **'Clinical Notes'**
  String get clinicalNotesLabel;

  /// No description provided for @billingSummaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Account Summary'**
  String get billingSummaryTitle;

  /// No description provided for @backupNowAction.
  ///
  /// In en, this message translates to:
  /// **'Backup Now'**
  String get backupNowAction;

  /// No description provided for @backupSystemDisabled.
  ///
  /// In en, this message translates to:
  /// **'Backup System Not Configured'**
  String get backupSystemDisabled;

  /// No description provided for @yesDeleteAndContinue.
  ///
  /// In en, this message translates to:
  /// **'Yes, Delete & Continue'**
  String get yesDeleteAndContinue;

  /// No description provided for @templateTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Clinical Template Type'**
  String get templateTypeLabel;

  /// No description provided for @testInUseDisableHint.
  ///
  /// In en, this message translates to:
  /// **'This test is used in patient records and cannot be deleted, but you can disable it for new registrations.'**
  String get testInUseDisableHint;

  /// No description provided for @irreversibleOperationWarning.
  ///
  /// In en, this message translates to:
  /// **'This operation cannot be undone and any unbacked-up data will be lost.'**
  String get irreversibleOperationWarning;

  /// No description provided for @confirmApproveResultMessage.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to approve this result? Once approved, only an administrator can modify it.'**
  String get confirmApproveResultMessage;

  /// No description provided for @executionTimeLabel.
  ///
  /// In en, this message translates to:
  /// **'Execution Time'**
  String get executionTimeLabel;

  /// No description provided for @mustConnectGoogleDriveDesc.
  ///
  /// In en, this message translates to:
  /// **'Connect the application to the lab\'s Google Drive account to enable cloud backup and restore.'**
  String get mustConnectGoogleDriveDesc;

  /// No description provided for @enterGoogleCloudCredentialsPrompt.
  ///
  /// In en, this message translates to:
  /// **'Please enter your Google Cloud Console project credentials.'**
  String get enterGoogleCloudCredentialsPrompt;

  /// No description provided for @enterValidAgeRange.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid age (0 - 150)'**
  String get enterValidAgeRange;

  /// No description provided for @selectAtLeastOneTest.
  ///
  /// In en, this message translates to:
  /// **'Please select at least one test'**
  String get selectAtLeastOneTest;

  /// No description provided for @selectPatientToStart.
  ///
  /// In en, this message translates to:
  /// **'Please select a patient from the list to begin'**
  String get selectPatientToStart;

  /// No description provided for @saveBeforeSwitchingPatient.
  ///
  /// In en, this message translates to:
  /// **'Please save your changes before switching to another patient.'**
  String get saveBeforeSwitchingPatient;

  /// No description provided for @fillFieldsBeforeComplete.
  ///
  /// In en, this message translates to:
  /// **'Please fill in the test fields before saving as completed'**
  String get fillFieldsBeforeComplete;

  /// No description provided for @recommendImmediateRollback.
  ///
  /// In en, this message translates to:
  /// **'Immediate rollback to your previous backup is strongly recommended to prevent data loss or system failure.'**
  String get recommendImmediateRollback;

  /// No description provided for @retryAction.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retryAction;

  /// No description provided for @passwordRulesHint.
  ///
  /// In en, this message translates to:
  /// **'At least 8 characters; cannot be \'admin\''**
  String get passwordRulesHint;

  /// No description provided for @actionsHeader.
  ///
  /// In en, this message translates to:
  /// **'Actions'**
  String get actionsHeader;

  /// No description provided for @approveReportAction.
  ///
  /// In en, this message translates to:
  /// **'Approve Report'**
  String get approveReportAction;

  /// No description provided for @stayHereAction.
  ///
  /// In en, this message translates to:
  /// **'Stay Here'**
  String get stayHereAction;

  /// No description provided for @nextAction.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get nextAction;

  /// No description provided for @alertsNotificationCenter.
  ///
  /// In en, this message translates to:
  /// **'Alerts & Notification Center'**
  String get alertsNotificationCenter;

  /// No description provided for @previousAction.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get previousAction;

  /// No description provided for @searchPatientsHint.
  ///
  /// In en, this message translates to:
  /// **'Search by name, phone, or file number...'**
  String get searchPatientsHint;

  /// No description provided for @confirmPermanentDelete.
  ///
  /// In en, this message translates to:
  /// **'Confirm Permanent Delete'**
  String get confirmPermanentDelete;

  /// No description provided for @confirmPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Confirm Password'**
  String get confirmPasswordLabel;

  /// No description provided for @confirmNewPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Confirm New Password'**
  String get confirmNewPasswordLabel;

  /// No description provided for @registrationDateHeader.
  ///
  /// In en, this message translates to:
  /// **'Registration Date'**
  String get registrationDateHeader;

  /// No description provided for @discardAndContinue.
  ///
  /// In en, this message translates to:
  /// **'Discard & Continue'**
  String get discardAndContinue;

  /// No description provided for @pendingTestsSection.
  ///
  /// In en, this message translates to:
  /// **'Pending Tests'**
  String get pendingTestsSection;

  /// No description provided for @warningUnapproveReport.
  ///
  /// In en, this message translates to:
  /// **'Warning: Unapprove Report'**
  String get warningUnapproveReport;

  /// No description provided for @loginHeader.
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get loginHeader;

  /// No description provided for @errorLoadingStats.
  ///
  /// In en, this message translates to:
  /// **'Unable to load statistics. Please try again later.'**
  String get errorLoadingStats;

  /// No description provided for @errorLoadingPendingTests.
  ///
  /// In en, this message translates to:
  /// **'Unable to load pending tests. Please try again later.'**
  String get errorLoadingPendingTests;

  /// No description provided for @errorLoadingAlerts.
  ///
  /// In en, this message translates to:
  /// **'Unable to load alerts. Please try again later.'**
  String get errorLoadingAlerts;

  /// No description provided for @errorLoadingAlertTicker.
  ///
  /// In en, this message translates to:
  /// **'Unable to load alert ticker'**
  String get errorLoadingAlertTicker;

  /// No description provided for @errorLoadingTodayPatients.
  ///
  /// In en, this message translates to:
  /// **'Unable to load today\'s patients. Please try again later.'**
  String get errorLoadingTodayPatients;

  /// No description provided for @loginUnavailableError.
  ///
  /// In en, this message translates to:
  /// **'Unable to sign in right now. Please check your connection and try again.'**
  String get loginUnavailableError;

  /// No description provided for @changePasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Change Password'**
  String get changePasswordTitle;

  /// No description provided for @mandatoryPasswordChangeTitle.
  ///
  /// In en, this message translates to:
  /// **'Password Change Required'**
  String get mandatoryPasswordChangeTitle;

  /// No description provided for @changePasswordNow.
  ///
  /// In en, this message translates to:
  /// **'Change Password Now'**
  String get changePasswordNow;

  /// No description provided for @unlockRequestSentSuccess.
  ///
  /// In en, this message translates to:
  /// **'Unlock request sent to lab administration successfully.'**
  String get unlockRequestSentSuccess;

  /// No description provided for @reportApprovedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Report approved successfully'**
  String get reportApprovedSuccess;

  /// No description provided for @savedAsDraftSuccess.
  ///
  /// In en, this message translates to:
  /// **'Saved as draft successfully'**
  String get savedAsDraftSuccess;

  /// No description provided for @passwordChangedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Password changed successfully'**
  String get passwordChangedSuccess;

  /// No description provided for @passwordChangedWelcome.
  ///
  /// In en, this message translates to:
  /// **'Password changed successfully. Welcome!'**
  String get passwordChangedWelcome;

  /// No description provided for @securityWarningDefaultAdmin.
  ///
  /// In en, this message translates to:
  /// **'Security Warning: Default Administrator'**
  String get securityWarningDefaultAdmin;

  /// No description provided for @warningUnsavedChangesNav.
  ///
  /// In en, this message translates to:
  /// **'Warning: Unsaved Changes'**
  String get warningUnsavedChangesNav;

  /// No description provided for @saveChangeAction.
  ///
  /// In en, this message translates to:
  /// **'Save Change'**
  String get saveChangeAction;

  /// No description provided for @saveDraftButton.
  ///
  /// In en, this message translates to:
  /// **'Save as Draft'**
  String get saveDraftButton;

  /// No description provided for @saveAndContinueAction.
  ///
  /// In en, this message translates to:
  /// **'Save & Continue'**
  String get saveAndContinueAction;

  /// No description provided for @invalidUsernameOrPassword.
  ///
  /// In en, this message translates to:
  /// **'Invalid username or password'**
  String get invalidUsernameOrPassword;

  /// No description provided for @signInAction.
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get signInAction;

  /// No description provided for @testCountHeader.
  ///
  /// In en, this message translates to:
  /// **'Tests Count'**
  String get testCountHeader;

  /// No description provided for @viewPatientResultsTooltip.
  ///
  /// In en, this message translates to:
  /// **'View Patient Test Results'**
  String get viewPatientResultsTooltip;

  /// No description provided for @unauthorizedScreenAccess.
  ///
  /// In en, this message translates to:
  /// **'You are not authorized to access this screen'**
  String get unauthorizedScreenAccess;

  /// No description provided for @currentPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Current Password'**
  String get currentPasswordLabel;

  /// No description provided for @mustChangeDefaultPasswordDesc.
  ///
  /// In en, this message translates to:
  /// **'For security reasons, you must change your default password before accessing the system.'**
  String get mustChangeDefaultPasswordDesc;

  /// No description provided for @noAlertsCurrently.
  ///
  /// In en, this message translates to:
  /// **'No alerts currently'**
  String get noAlertsCurrently;

  /// No description provided for @noMatchingPatients.
  ///
  /// In en, this message translates to:
  /// **'No matching patients found'**
  String get noMatchingPatients;

  /// No description provided for @continueToLogin.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueToLogin;

  /// No description provided for @patientsRegisteredToday.
  ///
  /// In en, this message translates to:
  /// **'Patients Registered Today'**
  String get patientsRegisteredToday;

  /// No description provided for @shareAction.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get shareAction;

  /// No description provided for @forgotPasswordLink.
  ///
  /// In en, this message translates to:
  /// **'Forgot Password?'**
  String get forgotPasswordLink;

  /// No description provided for @mlmsSystemTitle.
  ///
  /// In en, this message translates to:
  /// **'Medical Laboratory Management System'**
  String get mlmsSystemTitle;

  /// No description provided for @yesRevertToDraft.
  ///
  /// In en, this message translates to:
  /// **'Yes, Revert to Draft'**
  String get yesRevertToDraft;

  /// No description provided for @confirmRevertApprovedReportDesc.
  ///
  /// In en, this message translates to:
  /// **'This report is already approved. Are you sure you want to unapprove it and revert to draft? This action will be recorded in the audit log.'**
  String get confirmRevertApprovedReportDesc;

  /// No description provided for @unsavedPageDataPrompt.
  ///
  /// In en, this message translates to:
  /// **'There are unsaved changes on the current page. Do you want to discard them and continue?'**
  String get unsavedPageDataPrompt;

  /// No description provided for @statusComplete.
  ///
  /// In en, this message translates to:
  /// **'Complete'**
  String get statusComplete;

  /// No description provided for @statusIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Incomplete'**
  String get statusIncomplete;

  /// No description provided for @statusUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get statusUnknown;

  /// No description provided for @continueUpgrade.
  ///
  /// In en, this message translates to:
  /// **'Continue Upgrade'**
  String get continueUpgrade;

  /// No description provided for @passwordCannotBeAdmin.
  ///
  /// In en, this message translates to:
  /// **'Cannot use \"admin\" as a password for security reasons'**
  String get passwordCannotBeAdmin;

  /// No description provided for @passwordMinLengthError.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 8 characters'**
  String get passwordMinLengthError;

  /// No description provided for @requestUnlockAction.
  ///
  /// In en, this message translates to:
  /// **'Request Unlock'**
  String get requestUnlockAction;

  /// No description provided for @defaultAdminSecurityNotice.
  ///
  /// In en, this message translates to:
  /// **'You signed in using the default administrator credentials (admin / admin).\n\nFor system security and laboratory data protection, it is strongly recommended to update the password or create a dedicated administrator account.'**
  String get defaultAdminSecurityNotice;

  /// No description provided for @passwordsDoNotMatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get passwordsDoNotMatch;

  /// No description provided for @updateErrorWithDetails.
  ///
  /// In en, this message translates to:
  /// **'Error updating: {error}'**
  String updateErrorWithDetails(String error);

  /// No description provided for @confirmDeletePatientWithResults.
  ///
  /// In en, this message translates to:
  /// **'Patient \"{name}\" has recorded test results.\n\nConfirming deletion will permanently delete the patient and all related results.\n\nAre you sure?'**
  String confirmDeletePatientWithResults(String name);

  /// No description provided for @patientDeletedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Patient \"{name}\" deleted successfully'**
  String patientDeletedSuccess(String name);

  /// No description provided for @pageWithCount.
  ///
  /// In en, this message translates to:
  /// **'Page {page} (Count: {count})'**
  String pageWithCount(int page, int count);

  /// No description provided for @pleaseEnterUsername.
  ///
  /// In en, this message translates to:
  /// **'Please enter username'**
  String get pleaseEnterUsername;

  /// No description provided for @waitBeforeNewRequest.
  ///
  /// In en, this message translates to:
  /// **'Please wait a few seconds before sending a new request.'**
  String get waitBeforeNewRequest;

  /// No description provided for @requestReceivedTitle.
  ///
  /// In en, this message translates to:
  /// **'Request Received'**
  String get requestReceivedTitle;

  /// No description provided for @recoveryRequestSubmittedBody.
  ///
  /// In en, this message translates to:
  /// **'If the account is registered in the system, a password recovery request has been sent to the laboratory administrator for review and approval.'**
  String get recoveryRequestSubmittedBody;

  /// No description provided for @okAction.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get okAction;

  /// No description provided for @pendingRecoveryRequestTitle.
  ///
  /// In en, this message translates to:
  /// **'Pending Recovery Request'**
  String get pendingRecoveryRequestTitle;

  /// No description provided for @requestLimitExceededTitle.
  ///
  /// In en, this message translates to:
  /// **'Request Limit Exceeded'**
  String get requestLimitExceededTitle;

  /// No description provided for @gotItAction.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get gotItAction;

  /// No description provided for @unableToSendRequestNow.
  ///
  /// In en, this message translates to:
  /// **'Unable to send request right now. Please try again later.'**
  String get unableToSendRequestNow;

  /// No description provided for @passwordRecoveryTitle.
  ///
  /// In en, this message translates to:
  /// **'Password Recovery'**
  String get passwordRecoveryTitle;

  /// No description provided for @requestPasswordRecoveryHeading.
  ///
  /// In en, this message translates to:
  /// **'Request Password Recovery'**
  String get requestPasswordRecoveryHeading;

  /// No description provided for @enterUsernameForRecoveryHint.
  ///
  /// In en, this message translates to:
  /// **'Enter your username to send a password recovery request to the system administrator.'**
  String get enterUsernameForRecoveryHint;

  /// No description provided for @sendRequestAction.
  ///
  /// In en, this message translates to:
  /// **'Send Request'**
  String get sendRequestAction;

  /// No description provided for @backToLoginAction.
  ///
  /// In en, this message translates to:
  /// **'Back to Login'**
  String get backToLoginAction;

  /// No description provided for @reportIdLabel.
  ///
  /// In en, this message translates to:
  /// **'Report ID: {id}'**
  String reportIdLabel(String id);

  /// No description provided for @createdAtLabel.
  ///
  /// In en, this message translates to:
  /// **'Created At: {date}'**
  String createdAtLabel(String date);

  /// No description provided for @createdByLabel.
  ///
  /// In en, this message translates to:
  /// **'By: {user}'**
  String createdByLabel(String user);

  /// No description provided for @saveErrorWithDetails.
  ///
  /// In en, this message translates to:
  /// **'Save error: {error}'**
  String saveErrorWithDetails(String error);

  /// No description provided for @approveErrorWithDetails.
  ///
  /// In en, this message translates to:
  /// **'Approval error: {error}'**
  String approveErrorWithDetails(String error);

  /// No description provided for @readyForApprovalStatus.
  ///
  /// In en, this message translates to:
  /// **'Ready for Approval'**
  String get readyForApprovalStatus;

  /// No description provided for @notesColonLabel.
  ///
  /// In en, this message translates to:
  /// **'Notes:'**
  String get notesColonLabel;

  /// No description provided for @liveLabStatusSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Live laboratory status - {date}'**
  String liveLabStatusSubtitle(String date);

  /// No description provided for @todayPatientsStat.
  ///
  /// In en, this message translates to:
  /// **'Today\'s Patients'**
  String get todayPatientsStat;

  /// No description provided for @todayTestsStat.
  ///
  /// In en, this message translates to:
  /// **'Today\'s Tests'**
  String get todayTestsStat;

  /// No description provided for @pendingResultsStat.
  ///
  /// In en, this message translates to:
  /// **'Pending Results'**
  String get pendingResultsStat;

  /// No description provided for @todayRevenueStat.
  ///
  /// In en, this message translates to:
  /// **'Today\'s Revenue'**
  String get todayRevenueStat;

  /// No description provided for @todayDebtsStat.
  ///
  /// In en, this message translates to:
  /// **'Today\'s Debts'**
  String get todayDebtsStat;

  /// No description provided for @patientColumn.
  ///
  /// In en, this message translates to:
  /// **'Patient'**
  String get patientColumn;

  /// No description provided for @testColumn.
  ///
  /// In en, this message translates to:
  /// **'Test'**
  String get testColumn;

  /// No description provided for @testsColumn.
  ///
  /// In en, this message translates to:
  /// **'Tests'**
  String get testsColumn;

  /// No description provided for @statusColumn.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get statusColumn;

  /// No description provided for @timeColumn.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get timeColumn;

  /// No description provided for @doctorColumn.
  ///
  /// In en, this message translates to:
  /// **'Doctor'**
  String get doctorColumn;

  /// No description provided for @showingTopAlertsCount.
  ///
  /// In en, this message translates to:
  /// **'Showing 10 of {total} alerts'**
  String showingTopAlertsCount(int total);

  /// No description provided for @totalPendingTestsCount.
  ///
  /// In en, this message translates to:
  /// **'Total pending tests: {total}'**
  String totalPendingTestsCount(int total);

  /// No description provided for @showingTopAlertsBadge.
  ///
  /// In en, this message translates to:
  /// **'   [Showing 10 of {total} alerts]'**
  String showingTopAlertsBadge(int total);

  /// No description provided for @totalPendingBadge.
  ///
  /// In en, this message translates to:
  /// **'   [Total pending: {total}]'**
  String totalPendingBadge(int total);

  /// No description provided for @rejectionReasonRequired.
  ///
  /// In en, this message translates to:
  /// **'Rejection reason is required and cannot be empty'**
  String get rejectionReasonRequired;

  /// No description provided for @accountUnlockedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Account \"{username}\" unlocked successfully'**
  String accountUnlockedSuccess(String username);

  /// No description provided for @rejectRequestTitle.
  ///
  /// In en, this message translates to:
  /// **'Reject Request: {requestType}'**
  String rejectRequestTitle(String requestType);

  /// No description provided for @enterRejectionReasonPrompt.
  ///
  /// In en, this message translates to:
  /// **'Please enter a rejection reason for user \"{username}\" (required):'**
  String enterRejectionReasonPrompt(String username);

  /// No description provided for @rejectionReasonLabel.
  ///
  /// In en, this message translates to:
  /// **'Rejection Reason *'**
  String get rejectionReasonLabel;

  /// No description provided for @rejectionReasonHint.
  ///
  /// In en, this message translates to:
  /// **'Enter administrative rejection reason here...'**
  String get rejectionReasonHint;

  /// No description provided for @requestRejectedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Request #{id} rejected successfully'**
  String requestRejectedSuccess(int id);

  /// No description provided for @rejectRequestError.
  ///
  /// In en, this message translates to:
  /// **'Error rejecting request: {error}'**
  String rejectRequestError(String error);

  /// No description provided for @confirmRejectionAction.
  ///
  /// In en, this message translates to:
  /// **'Confirm Rejection'**
  String get confirmRejectionAction;

  /// No description provided for @unlockAccountRequestType.
  ///
  /// In en, this message translates to:
  /// **'Unlock Account'**
  String get unlockAccountRequestType;

  /// No description provided for @expandSidebarTooltip.
  ///
  /// In en, this message translates to:
  /// **'Expand Sidebar'**
  String get expandSidebarTooltip;

  /// No description provided for @collapseSidebarTooltip.
  ///
  /// In en, this message translates to:
  /// **'Collapse Sidebar'**
  String get collapseSidebarTooltip;

  /// No description provided for @adminRequestsNav.
  ///
  /// In en, this message translates to:
  /// **'Admin Requests'**
  String get adminRequestsNav;

  /// No description provided for @lightModeLabel.
  ///
  /// In en, this message translates to:
  /// **'Light Mode'**
  String get lightModeLabel;

  /// No description provided for @darkModeLabel.
  ///
  /// In en, this message translates to:
  /// **'Dark Mode'**
  String get darkModeLabel;

  /// No description provided for @confirmLogoutPrompt.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to log out?'**
  String get confirmLogoutPrompt;

  /// No description provided for @enterCurrentPasswordError.
  ///
  /// In en, this message translates to:
  /// **'Please enter your current password'**
  String get enterCurrentPasswordError;

  /// No description provided for @enterNewPasswordError.
  ///
  /// In en, this message translates to:
  /// **'Please enter a new password'**
  String get enterNewPasswordError;

  /// No description provided for @incorrectCurrentPasswordError.
  ///
  /// In en, this message translates to:
  /// **'Current password is incorrect'**
  String get incorrectCurrentPasswordError;

  /// No description provided for @changePasswordError.
  ///
  /// In en, this message translates to:
  /// **'Error changing password: {error}'**
  String changePasswordError(String error);

  /// No description provided for @testsCountLabel.
  ///
  /// In en, this message translates to:
  /// **'{count} tests'**
  String testsCountLabel(int count);

  /// No description provided for @visitDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Visit Date'**
  String get visitDateLabel;

  /// No description provided for @unapproveAdminAction.
  ///
  /// In en, this message translates to:
  /// **'Unapprove (Admin)'**
  String get unapproveAdminAction;

  /// No description provided for @requestUnapproveAction.
  ///
  /// In en, this message translates to:
  /// **'Request Unapproval'**
  String get requestUnapproveAction;

  /// No description provided for @approveResultError.
  ///
  /// In en, this message translates to:
  /// **'Failed to approve result: {error}'**
  String approveResultError(String error);

  /// No description provided for @printErrorWithDetails.
  ///
  /// In en, this message translates to:
  /// **'Print error: {error}'**
  String printErrorWithDetails(String error);

  /// No description provided for @invalidPhoneNumberError.
  ///
  /// In en, this message translates to:
  /// **'Invalid phone number (must contain 7 to 15 digits only)'**
  String get invalidPhoneNumberError;

  /// No description provided for @pleaseEnterNameError.
  ///
  /// In en, this message translates to:
  /// **'Please enter name'**
  String get pleaseEnterNameError;

  /// No description provided for @fileNoOptionalLabel.
  ///
  /// In en, this message translates to:
  /// **'File No / ID (Optional)'**
  String get fileNoOptionalLabel;

  /// No description provided for @invalidAgeRangeError.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid age (0 - 150)'**
  String get invalidAgeRangeError;

  /// No description provided for @whatsappNumberQuestion.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp number?'**
  String get whatsappNumberQuestion;

  /// No description provided for @testNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'Test {number}'**
  String testNumberLabel(int number);

  /// No description provided for @testsTotalLabel.
  ///
  /// In en, this message translates to:
  /// **'Tests Total'**
  String get testsTotalLabel;

  /// No description provided for @discountNonNegativeError.
  ///
  /// In en, this message translates to:
  /// **'Discount must be zero or a positive number'**
  String get discountNonNegativeError;

  /// No description provided for @discountExceedsTotalError.
  ///
  /// In en, this message translates to:
  /// **'Discount cannot exceed total tests ({total})'**
  String discountExceedsTotalError(String total);

  /// No description provided for @netTotalLabel.
  ///
  /// In en, this message translates to:
  /// **'Net Total'**
  String get netTotalLabel;

  /// No description provided for @paidNonNegativeError.
  ///
  /// In en, this message translates to:
  /// **'Paid amount must be zero or a positive number'**
  String get paidNonNegativeError;

  /// No description provided for @remainingDueValue.
  ///
  /// In en, this message translates to:
  /// **'{amount} (Debt / Due)'**
  String remainingDueValue(String amount);

  /// No description provided for @overpaymentRefundValue.
  ///
  /// In en, this message translates to:
  /// **'{amount} (Overpayment / Change)'**
  String overpaymentRefundValue(String amount);

  /// No description provided for @settledZeroValue.
  ///
  /// In en, this message translates to:
  /// **'0.00 (Settled)'**
  String get settledZeroValue;

  /// No description provided for @updateAndPrintAction.
  ///
  /// In en, this message translates to:
  /// **'Update & Print'**
  String get updateAndPrintAction;

  /// No description provided for @saveAndPrintAction.
  ///
  /// In en, this message translates to:
  /// **'Save & Print'**
  String get saveAndPrintAction;

  /// No description provided for @updateDataAction.
  ///
  /// In en, this message translates to:
  /// **'Update Data'**
  String get updateDataAction;

  /// No description provided for @saveAndRegisterAction.
  ///
  /// In en, this message translates to:
  /// **'Save & Register'**
  String get saveAndRegisterAction;

  /// No description provided for @confirmRemoveTestsWithResults.
  ///
  /// In en, this message translates to:
  /// **'Warning: Removing some tests will delete {count} already-recorded result(s).\nAre you sure you want to continue and delete these results?'**
  String confirmRemoveTestsWithResults(int count);

  /// No description provided for @statementColumn.
  ///
  /// In en, this message translates to:
  /// **'Item'**
  String get statementColumn;

  /// No description provided for @valueColumn.
  ///
  /// In en, this message translates to:
  /// **'Value'**
  String get valueColumn;

  /// No description provided for @totalPatientsLabel.
  ///
  /// In en, this message translates to:
  /// **'Total Patients'**
  String get totalPatientsLabel;

  /// No description provided for @totalTestsLabel.
  ///
  /// In en, this message translates to:
  /// **'Total Tests'**
  String get totalTestsLabel;

  /// No description provided for @revenuesLabel.
  ///
  /// In en, this message translates to:
  /// **'Revenue'**
  String get revenuesLabel;

  /// No description provided for @collectedAmountsLabel.
  ///
  /// In en, this message translates to:
  /// **'Collected Amounts'**
  String get collectedAmountsLabel;

  /// No description provided for @remainingDebtsLabel.
  ///
  /// In en, this message translates to:
  /// **'Remaining Debts'**
  String get remainingDebtsLabel;

  /// No description provided for @overpaidAmountsLabel.
  ///
  /// In en, this message translates to:
  /// **'Overpaid Amounts'**
  String get overpaidAmountsLabel;

  /// No description provided for @approvedResultsLabel.
  ///
  /// In en, this message translates to:
  /// **'Approved Results'**
  String get approvedResultsLabel;

  /// No description provided for @awaitingApprovalLabel.
  ///
  /// In en, this message translates to:
  /// **'Awaiting Approval'**
  String get awaitingApprovalLabel;

  /// No description provided for @financialSummaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Financial Summary'**
  String get financialSummaryTitle;

  /// No description provided for @overpaidSummaryLabel.
  ///
  /// In en, this message translates to:
  /// **'Overpaid: {amount}'**
  String overpaidSummaryLabel(String amount);

  /// No description provided for @netRevenueLabel.
  ///
  /// In en, this message translates to:
  /// **'Net Revenue'**
  String get netRevenueLabel;

  /// No description provided for @patientsByDoctorTitle.
  ///
  /// In en, this message translates to:
  /// **'Patients Distribution by Doctor'**
  String get patientsByDoctorTitle;

  /// No description provided for @summaryReportDefaultTitle.
  ///
  /// In en, this message translates to:
  /// **'Summary Report - {date}'**
  String summaryReportDefaultTitle(String date);

  /// No description provided for @pleaseEnterReportTitle.
  ///
  /// In en, this message translates to:
  /// **'Please enter report title'**
  String get pleaseEnterReportTitle;

  /// No description provided for @confirmDeleteReportPermanent.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to permanently delete report \"{title}\"?'**
  String confirmDeleteReportPermanent(String title);

  /// No description provided for @reportDeletedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Report \"{title}\" deleted successfully'**
  String reportDeletedSuccess(String title);

  /// No description provided for @backupUnexpectedError.
  ///
  /// In en, this message translates to:
  /// **'An unexpected error occurred during backup.'**
  String get backupUnexpectedError;

  /// No description provided for @backupFolderNotSelectedError.
  ///
  /// In en, this message translates to:
  /// **'No Google Drive backup folder selected. Please select a folder from Settings first.'**
  String get backupFolderNotSelectedError;

  /// No description provided for @driveNotConnectedError.
  ///
  /// In en, this message translates to:
  /// **'Google Drive is not connected or signed in. Please set up the connection first.'**
  String get driveNotConnectedError;

  /// No description provided for @legacyCredentialsDetectedError.
  ///
  /// In en, this message translates to:
  /// **'Legacy credentials format detected. Please relink your Google Drive account to upgrade encryption.'**
  String get legacyCredentialsDetectedError;

  /// No description provided for @dpapiKeyAccessFailedError.
  ///
  /// In en, this message translates to:
  /// **'Failed to access Windows DPAPI secure encryption key. Please check system permissions.'**
  String get dpapiKeyAccessFailedError;

  /// No description provided for @backupCryptoFailedError.
  ///
  /// In en, this message translates to:
  /// **'Failed to encrypt or decrypt the backup. Please check the encryption key and app permissions.'**
  String get backupCryptoFailedError;

  /// No description provided for @restoreIntegrityFailedError.
  ///
  /// In en, this message translates to:
  /// **'Restored database integrity check failed. Your previous database backup was preserved automatically.'**
  String get restoreIntegrityFailedError;

  /// No description provided for @driveNetworkError.
  ///
  /// In en, this message translates to:
  /// **'Could not connect to Google Drive servers. Please check your internet connection and try again.'**
  String get driveNetworkError;

  /// No description provided for @insufficientStorageError.
  ///
  /// In en, this message translates to:
  /// **'Insufficient storage space on Google Drive or local disk to complete the operation.'**
  String get insufficientStorageError;

  /// No description provided for @backupFileNotFoundError.
  ///
  /// In en, this message translates to:
  /// **'The requested backup file was not found or was deleted from Google Drive.'**
  String get backupFileNotFoundError;

  /// No description provided for @driveSessionExpiredError.
  ///
  /// In en, this message translates to:
  /// **'Google Drive session expired or insufficient permissions. Please reconfigure the connection.'**
  String get driveSessionExpiredError;

  /// No description provided for @backupFileCorruptError.
  ///
  /// In en, this message translates to:
  /// **'Backup file format is invalid or the file is corrupted.'**
  String get backupFileCorruptError;

  /// No description provided for @backupFailedWithDetails.
  ///
  /// In en, this message translates to:
  /// **'Backup failed: {details}'**
  String backupFailedWithDetails(String details);

  /// No description provided for @existingFolderVerifyAccount.
  ///
  /// In en, this message translates to:
  /// **'Existing folder (check account)'**
  String get existingFolderVerifyAccount;

  /// No description provided for @startingProgressStatus.
  ///
  /// In en, this message translates to:
  /// **'Starting...'**
  String get startingProgressStatus;

  /// No description provided for @connectedToDriveStatus.
  ///
  /// In en, this message translates to:
  /// **'Connected to Google Drive'**
  String get connectedToDriveStatus;

  /// No description provided for @notConnectedToDriveStatus.
  ///
  /// In en, this message translates to:
  /// **'Not connected to Google Drive'**
  String get notConnectedToDriveStatus;

  /// No description provided for @driveConnectedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'You can now run manual and scheduled cloud backups.'**
  String get driveConnectedSubtitle;

  /// No description provided for @driveDisconnectedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Please set up the connection to enable cloud backups.'**
  String get driveDisconnectedSubtitle;

  /// No description provided for @reconfigureAction.
  ///
  /// In en, this message translates to:
  /// **'Reconfigure'**
  String get reconfigureAction;

  /// No description provided for @setupConnectionAction.
  ///
  /// In en, this message translates to:
  /// **'Setup Connection'**
  String get setupConnectionAction;

  /// No description provided for @monthNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'Month {month}'**
  String monthNumberLabel(int month);

  /// No description provided for @fileNameColumn.
  ///
  /// In en, this message translates to:
  /// **'File Name'**
  String get fileNameColumn;

  /// No description provided for @dateColumn.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get dateColumn;

  /// No description provided for @sizeColumn.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get sizeColumn;

  /// No description provided for @restoringDataTitle.
  ///
  /// In en, this message translates to:
  /// **'Restoring Data'**
  String get restoringDataTitle;

  /// No description provided for @downloadingFromDriveStatus.
  ///
  /// In en, this message translates to:
  /// **'Downloading from Google Drive...'**
  String get downloadingFromDriveStatus;

  /// No description provided for @restoreSuccessRestartNotice.
  ///
  /// In en, this message translates to:
  /// **'Restore completed successfully. Please restart the application.'**
  String get restoreSuccessRestartNotice;

  /// No description provided for @detailsWithValue.
  ///
  /// In en, this message translates to:
  /// **'Details: {details}'**
  String detailsWithValue(String details);

  /// No description provided for @rollbackBackupPreservedNotice.
  ///
  /// In en, this message translates to:
  /// **'To protect laboratory data, a full rollback copy of your previous database was preserved at:\n{path}'**
  String rollbackBackupPreservedNotice(String path);

  /// No description provided for @rollbackFailedWithDetails.
  ///
  /// In en, this message translates to:
  /// **'Rollback failed: {message}'**
  String rollbackFailedWithDetails(String message);

  /// No description provided for @noFolderSelectedYet.
  ///
  /// In en, this message translates to:
  /// **'No folder selected yet.'**
  String get noFolderSelectedYet;

  /// No description provided for @untitledFolder.
  ///
  /// In en, this message translates to:
  /// **'Untitled'**
  String get untitledFolder;

  /// No description provided for @scheduledBackupType.
  ///
  /// In en, this message translates to:
  /// **'Scheduled Backup'**
  String get scheduledBackupType;

  /// No description provided for @manualBackupType.
  ///
  /// In en, this message translates to:
  /// **'Manual Backup'**
  String get manualBackupType;

  /// No description provided for @errorWithMessage.
  ///
  /// In en, this message translates to:
  /// **'Error: {message}'**
  String errorWithMessage(String message);

  /// No description provided for @succeededLabel.
  ///
  /// In en, this message translates to:
  /// **'Succeeded'**
  String get succeededLabel;

  /// No description provided for @failedLabel.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get failedLabel;

  /// No description provided for @inventoryReportTitle.
  ///
  /// In en, this message translates to:
  /// **'Inventory Report'**
  String get inventoryReportTitle;

  /// No description provided for @itemNameColumn.
  ///
  /// In en, this message translates to:
  /// **'Item Name'**
  String get itemNameColumn;

  /// No description provided for @typeColumn.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get typeColumn;

  /// No description provided for @quantityColumn.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get quantityColumn;

  /// No description provided for @safeStatusLabel.
  ///
  /// In en, this message translates to:
  /// **'Safe'**
  String get safeStatusLabel;

  /// No description provided for @warningStatusLabel.
  ///
  /// In en, this message translates to:
  /// **'Warning'**
  String get warningStatusLabel;

  /// No description provided for @criticalStatusLabel.
  ///
  /// In en, this message translates to:
  /// **'Critical'**
  String get criticalStatusLabel;

  /// No description provided for @addNewItemTitle.
  ///
  /// In en, this message translates to:
  /// **'Add New Item'**
  String get addNewItemTitle;

  /// No description provided for @editItemTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Item'**
  String get editItemTitle;

  /// No description provided for @itemNameRequiredLabel.
  ///
  /// In en, this message translates to:
  /// **'Item Name *'**
  String get itemNameRequiredLabel;

  /// No description provided for @fieldRequiredError.
  ///
  /// In en, this message translates to:
  /// **'This field is required'**
  String get fieldRequiredError;

  /// No description provided for @typeRequiredLabel.
  ///
  /// In en, this message translates to:
  /// **'Type *'**
  String get typeRequiredLabel;

  /// No description provided for @requiredError.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get requiredError;

  /// No description provided for @unitRequiredLabel.
  ///
  /// In en, this message translates to:
  /// **'Unit *'**
  String get unitRequiredLabel;

  /// No description provided for @currentQuantityRequiredLabel.
  ///
  /// In en, this message translates to:
  /// **'Current Quantity *'**
  String get currentQuantityRequiredLabel;

  /// No description provided for @nonNegativeNumberError.
  ///
  /// In en, this message translates to:
  /// **'Must be zero or a positive value'**
  String get nonNegativeNumberError;

  /// No description provided for @alertThresholdRequiredLabel.
  ///
  /// In en, this message translates to:
  /// **'Alert Threshold *'**
  String get alertThresholdRequiredLabel;

  /// No description provided for @invalidDateFormatError.
  ///
  /// In en, this message translates to:
  /// **'Invalid date format'**
  String get invalidDateFormatError;

  /// No description provided for @expiredDateInPastError.
  ///
  /// In en, this message translates to:
  /// **'Cannot select an expiry date in the past'**
  String get expiredDateInPastError;

  /// No description provided for @helpItemNameTitle.
  ///
  /// In en, this message translates to:
  /// **'Item Name:'**
  String get helpItemNameTitle;

  /// No description provided for @helpItemNameDesc.
  ///
  /// In en, this message translates to:
  /// **'Full clear name (e.g., Glucose Reagent).'**
  String get helpItemNameDesc;

  /// No description provided for @helpTypeTitle.
  ///
  /// In en, this message translates to:
  /// **'Type:'**
  String get helpTypeTitle;

  /// No description provided for @helpTypeDesc.
  ///
  /// In en, this message translates to:
  /// **'Item classification (Reagents, Consumables, Tools).'**
  String get helpTypeDesc;

  /// No description provided for @helpQuantityTitle.
  ///
  /// In en, this message translates to:
  /// **'Quantity:'**
  String get helpQuantityTitle;

  /// No description provided for @helpQuantityDesc.
  ///
  /// In en, this message translates to:
  /// **'Current quantity available in the laboratory.'**
  String get helpQuantityDesc;

  /// No description provided for @helpUnitTitle.
  ///
  /// In en, this message translates to:
  /// **'Unit:'**
  String get helpUnitTitle;

  /// No description provided for @helpUnitDesc.
  ///
  /// In en, this message translates to:
  /// **'Unit of measurement (Piece, Box, Liter, etc.).'**
  String get helpUnitDesc;

  /// No description provided for @helpMinThresholdTitle.
  ///
  /// In en, this message translates to:
  /// **'Minimum Threshold:'**
  String get helpMinThresholdTitle;

  /// No description provided for @helpMinThresholdDesc.
  ///
  /// In en, this message translates to:
  /// **'Lowest allowed quantity before a low-stock alert appears.'**
  String get helpMinThresholdDesc;

  /// No description provided for @helpExpiryDateTitle.
  ///
  /// In en, this message translates to:
  /// **'Expiry Date:'**
  String get helpExpiryDateTitle;

  /// No description provided for @helpExpiryDateDesc.
  ///
  /// In en, this message translates to:
  /// **'Item expiration date (important for alerts).'**
  String get helpExpiryDateDesc;

  /// No description provided for @confirmDeleteItemNamed.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete \"{name}\"?'**
  String confirmDeleteItemNamed(String name);

  /// No description provided for @priceWithValue.
  ///
  /// In en, this message translates to:
  /// **'Price: {price}'**
  String priceWithValue(String price);

  /// No description provided for @userRowSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Username: {username} - Role: {role}'**
  String userRowSubtitle(String username, String role);

  /// No description provided for @labNamePositionLabel.
  ///
  /// In en, this message translates to:
  /// **'Lab Name Position'**
  String get labNamePositionLabel;

  /// No description provided for @logoPositionLabel.
  ///
  /// In en, this message translates to:
  /// **'Logo Position'**
  String get logoPositionLabel;

  /// No description provided for @phonePositionLabel.
  ///
  /// In en, this message translates to:
  /// **'Phone Position'**
  String get phonePositionLabel;

  /// No description provided for @addressPositionLabel.
  ///
  /// In en, this message translates to:
  /// **'Address Position'**
  String get addressPositionLabel;

  /// No description provided for @exportAuditCsvTitle.
  ///
  /// In en, this message translates to:
  /// **'Export Audit Logs (CSV)'**
  String get exportAuditCsvTitle;

  /// No description provided for @auditExportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Audit log exported successfully to: {path}'**
  String auditExportSuccess(String path);

  /// No description provided for @auditExportError.
  ///
  /// In en, this message translates to:
  /// **'Failed to export audit log: {error}'**
  String auditExportError(String error);

  /// No description provided for @totalLogsRangeLabel.
  ///
  /// In en, this message translates to:
  /// **'Total logs: {total} (showing {start} - {end})'**
  String totalLogsRangeLabel(int total, int start, int end);

  /// No description provided for @searchLogsRangeLabel.
  ///
  /// In en, this message translates to:
  /// **'Search results: {total} log(s) (showing {start} - {end})'**
  String searchLogsRangeLabel(int total, int start, int end);

  /// No description provided for @noAuditLogsMatchingQuery.
  ///
  /// In en, this message translates to:
  /// **'No logs matching \"{query}\"'**
  String noAuditLogsMatchingQuery(String query);

  /// No description provided for @noAuditLogsCurrently.
  ///
  /// In en, this message translates to:
  /// **'No audit logs currently'**
  String get noAuditLogsCurrently;

  /// No description provided for @pageOfTotal.
  ///
  /// In en, this message translates to:
  /// **'Page {page} of {total}'**
  String pageOfTotal(int page, int total);

  /// No description provided for @addNewTestTitle.
  ///
  /// In en, this message translates to:
  /// **'Add New Test'**
  String get addNewTestTitle;

  /// No description provided for @editTestTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Test'**
  String get editTestTitle;

  /// No description provided for @testNameRequiredError.
  ///
  /// In en, this message translates to:
  /// **'Test name is required and cannot be empty'**
  String get testNameRequiredError;

  /// No description provided for @unitWithValue.
  ///
  /// In en, this message translates to:
  /// **'Unit: {unit}'**
  String unitWithValue(String unit);

  /// No description provided for @invalidValueError.
  ///
  /// In en, this message translates to:
  /// **'Invalid'**
  String get invalidValueError;

  /// No description provided for @confirmDeleteTestNamed.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete test \"{name}\"?'**
  String confirmDeleteTestNamed(String name);

  /// No description provided for @testFieldsTitle.
  ///
  /// In en, this message translates to:
  /// **'Test Fields: {name}'**
  String testFieldsTitle(String name);

  /// No description provided for @noCustomTestFieldsHint.
  ///
  /// In en, this message translates to:
  /// **'No custom fields added for this test yet.\nStandard tests (Stool, Urine, Vitamin D) use built-in templates, or you can add additional fields here.'**
  String get noCustomTestFieldsHint;

  /// No description provided for @unitAndRangeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Unit: {unit} | Normal Range: {range}'**
  String unitAndRangeSubtitle(String unit, String range);

  /// No description provided for @cannotDeleteLinkedTestField.
  ///
  /// In en, this message translates to:
  /// **'Cannot delete field \"{name}\" because it is linked to previous patient test results.'**
  String cannotDeleteLinkedTestField(String name);

  /// No description provided for @confirmDeleteTestFieldNamed.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete field \"{name}\" from this test?'**
  String confirmDeleteTestFieldNamed(String name);

  /// No description provided for @deleteFieldError.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete field: {error}'**
  String deleteFieldError(String error);

  /// No description provided for @addTestFieldTitle.
  ///
  /// In en, this message translates to:
  /// **'Add Test Field'**
  String get addTestFieldTitle;

  /// No description provided for @editTestFieldTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Test Field'**
  String get editTestFieldTitle;

  /// No description provided for @addNewDoctorTitle.
  ///
  /// In en, this message translates to:
  /// **'Add New Doctor'**
  String get addNewDoctorTitle;

  /// No description provided for @editDoctorNameTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Doctor Name'**
  String get editDoctorNameTitle;

  /// No description provided for @confirmDeleteDoctorNamed.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete doctor \"{name}\"?'**
  String confirmDeleteDoctorNamed(String name);

  /// No description provided for @saveLogoError.
  ///
  /// In en, this message translates to:
  /// **'Failed to save logo image: {error}'**
  String saveLogoError(String error);

  /// No description provided for @addNewUserTitle.
  ///
  /// In en, this message translates to:
  /// **'Add New User'**
  String get addNewUserTitle;

  /// No description provided for @editUserTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit User: {username}'**
  String editUserTitle(String username);

  /// No description provided for @newPasswordOptionalLabel.
  ///
  /// In en, this message translates to:
  /// **'New Password (Optional)'**
  String get newPasswordOptionalLabel;

  /// No description provided for @userAddedSuccess.
  ///
  /// In en, this message translates to:
  /// **'User added successfully'**
  String get userAddedSuccess;

  /// No description provided for @userUpdatedSuccess.
  ///
  /// In en, this message translates to:
  /// **'User updated successfully'**
  String get userUpdatedSuccess;

  /// No description provided for @confirmUnlockUserPrompt.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to remove the security lockout for \"{username}\" and allow immediate sign-in?'**
  String confirmUnlockUserPrompt(String username);

  /// No description provided for @confirmDeleteUserNamed.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete user \"{username}\"?'**
  String confirmDeleteUserNamed(String username);

  /// No description provided for @reportsNav.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get reportsNav;

  /// No description provided for @backupsNav.
  ///
  /// In en, this message translates to:
  /// **'Backups'**
  String get backupsNav;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
