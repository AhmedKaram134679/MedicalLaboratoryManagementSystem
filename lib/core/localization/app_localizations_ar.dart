// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get dashboard => 'لوحة التحكم';

  @override
  String get patients => 'سجل المرضى';

  @override
  String get registration => 'تسجيل مريض جديد';

  @override
  String get resultsEntry => 'إدخال النتائج';

  @override
  String get inventory => 'إدارة المخزون';

  @override
  String get settings => 'الإعدادات';

  @override
  String get logout => 'تسجيل الخروج';

  @override
  String get search => 'بحث';

  @override
  String get save => 'حفظ';

  @override
  String get cancel => 'إلغاء';

  @override
  String get delete => 'حذف';

  @override
  String get edit => 'تعديل';

  @override
  String get print => 'طباعة';

  @override
  String get refresh => 'تحديث';

  @override
  String get status => 'الحالة';

  @override
  String get name => 'الاسم';

  @override
  String get age => 'العمر';

  @override
  String get gender => 'الجنس';

  @override
  String get male => 'ذكر';

  @override
  String get female => 'أنثى';

  @override
  String get phone => 'الهاتف';

  @override
  String get address => 'العنوان';

  @override
  String get draft => 'مسودة';

  @override
  String get approved => 'معتمد';

  @override
  String get total => 'الإجمالي';

  @override
  String get paid => 'المدفوع';

  @override
  String get remaining => 'المتبقي';

  @override
  String get discount => 'الخصم';

  @override
  String get close => 'إغلاق';

  @override
  String get adminRequests => 'طلبات الإدارة';

  @override
  String get noPendingRequests => 'لا توجد طلبات معلقة';

  @override
  String get newPassword => 'كلمة المرور الجديدة';

  @override
  String get resetAndApprove => 'إعادة التعيين والموافقة';

  @override
  String get passwordResetSuccess => 'تمت إعادة تعيين كلمة المرور بنجاح';

  @override
  String get passwordRecovery => 'استعادة كلمة المرور';

  @override
  String get unapproveTest => 'إلغاء اعتماد فحص';

  @override
  String requestedOn(String date) {
    return 'تاريخ الطلب: $date';
  }

  @override
  String resetPasswordFor(String username) {
    return 'إعادة تعيين كلمة المرور للمستخدم $username';
  }

  @override
  String get approve => 'موافقة';

  @override
  String get reject => 'رفض';

  @override
  String errorLoadingRequests(String error) {
    return 'خطأ في تحميل الطلبات: $error';
  }

  @override
  String get username => 'اسم المستخدم';

  @override
  String get password => 'كلمة المرور';

  @override
  String get createBackup => 'إنشاء نسخة احتياطية';

  @override
  String get exportExcel => 'تصدير Excel';

  @override
  String get startDate => 'من تاريخ';

  @override
  String get endDate => 'إلى تاريخ';

  @override
  String get unit => 'الوحدة';

  @override
  String get addItem => 'إضافة صنف';

  @override
  String get notes => 'ملاحظات';

  @override
  String get warning => 'تنبيه';

  @override
  String get error => 'خطأ';

  @override
  String get doctorName => 'اسم الطبيب';

  @override
  String get referredDoctor => 'الطبيب المحول';

  @override
  String get allDoctors => 'كل الأطباء';

  @override
  String get all => 'الكل';

  @override
  String get allTests => 'كل التحاليل';

  @override
  String get reportType => 'نوع التقرير';

  @override
  String get reportStatus => 'حالة التقرير / الفحص';

  @override
  String get ready => 'جاهز';

  @override
  String get rejected => 'مرفوض';

  @override
  String get filterResults => 'تصفية النتائج والتحليلات';

  @override
  String get resetFilters => 'إعادة تعيين الفلاتر';

  @override
  String get financial => 'مالي';

  @override
  String get tests => 'تحاليل';

  @override
  String get daily => 'يومي';

  @override
  String get monthly => 'شهري';

  @override
  String get startDateAfterEndDate =>
      'تاريخ البداية لا يمكن أن يكون بعد تاريخ النهاية';

  @override
  String get endDateBeforeStartDate =>
      'تاريخ النهاية لا يمكن أن يكون قبل تاريخ البداية';

  @override
  String get createReport => 'إنشاء تقرير';

  @override
  String get checkingConnection => 'جارٍ التحقق من الاتصال...';

  @override
  String get creatingLocalBackup => 'جارٍ إنشاء النسخة الاحتياطية المحلية...';

  @override
  String get uploadingToDrive => 'جارٍ الرفع إلى Google Drive...';

  @override
  String get backupCompletedSuccessfully => 'تمت عملية النسخ الاحتياطي بنجاح.';

  @override
  String get databaseUpgradeRequired => 'تحديث قاعدة البيانات مطلوب';

  @override
  String databaseUpgradePrompt(int oldVersion, int newVersion) {
    return 'تتطلب النسخة الجديدة من البرنامج ترقية مخطط قاعدة البيانات من الإصدار $oldVersion إلى $newVersion.\nسيتم أخذ نسخة احتياطية تلقائية قبل بدء العملية.\n\nهل تريد المتابعة وترقية قاعدة البيانات الآن؟';
  }

  @override
  String get systemSettings => 'إعدادات النظام';

  @override
  String get reportCustomization => 'تخصيص التقرير';

  @override
  String get preprintedLetterhead => 'استخدام ورق ترويسة مطبوع مسبقاً';

  @override
  String items(int count) {
    return '$count عنصر';
  }

  @override
  String get physicalExamination => 'الفحص الفيزيائي:';

  @override
  String get chemicalExamination => 'الفحص الكيميائي:';

  @override
  String get microscopicExamination => 'الفحص المجهري:';

  @override
  String get volume => 'الحجم (Volume)';

  @override
  String get aspect => 'المظهر (Aspect)';

  @override
  String get color => 'اللون (Color)';

  @override
  String get deposit => 'الراسب (Deposit)';

  @override
  String get reactionPh => 'التفاعل (Reaction PH)';

  @override
  String get spGr => 'الوزن النوعي (Sp.Gr)';

  @override
  String get albumin => 'الزلال (Albumin)';

  @override
  String get glucose => 'السكر (Glucose)';

  @override
  String get ketone => 'الأسيتون (Ketone)';

  @override
  String get bilirubin => 'البيليروبين (Bilirubin)';

  @override
  String get urobilinogen => 'اليوروبيلينوجين (Urobilinogen)';

  @override
  String get nitrite => 'النتريت (Nitrite)';

  @override
  String get blood => 'الدم (Blood)';

  @override
  String get leucocytes => 'الكريات البيضاء (Leucocytes)';

  @override
  String get pusCells => 'خلايا صديدية (Pus cells)';

  @override
  String get rbcs => 'كريات دم حمراء (RBCs)';

  @override
  String get epithelialCells => 'خلايا طلائية (Epithelial Cells)';

  @override
  String get crystals => 'بلورات (Crystals)';

  @override
  String get castes => 'اسطوانات (Casts)';

  @override
  String get amorphous => 'غير متبلور (Amorphous)';

  @override
  String get ova => 'بويضات (Ova)';

  @override
  String get other => 'أخرى (Other)';

  @override
  String get chemical => 'كاشف';

  @override
  String get tool => 'أداة';

  @override
  String get consumable => 'مستهلك';

  @override
  String get piece => 'قطعة';

  @override
  String get box => 'علبة';

  @override
  String get liter => 'لتر';

  @override
  String get ml => 'مل';

  @override
  String get gram => 'جرام';

  @override
  String get patientDailyId => 'رقم المريض اليومي';

  @override
  String get priceRequired => 'سعر التحليل مطلوب';

  @override
  String get invalidPriceNumber => 'يرجى إدخال قيمة رقمية صحيحة للسعر';

  @override
  String get priceMustBeNonNegative => 'يجب أن يكون سعر التحليل صفراً أو أكبر';

  @override
  String get confirmDeleteTitle => 'تأكيد الحذف';

  @override
  String get addNewDoctor => 'إضافة طبيب جديد';

  @override
  String get unlockAccount => 'إلغاء قفل الحساب';

  @override
  String get priceLabel => 'السعر';

  @override
  String get quantityLabel => 'الكمية';

  @override
  String get typeLabel => 'النوع';

  @override
  String get savedSuccessfully => 'تم الحفظ بنجاح';

  @override
  String get ok => 'حسناً';

  @override
  String get inventoryError => 'خطأ في المخزون';

  @override
  String get phoneNumber => 'رقم الهاتف';

  @override
  String get reportTitle => 'عنوان التقرير';

  @override
  String get noDataAvailable => 'لا توجد بيانات';

  @override
  String get requiredFieldsAlertNote =>
      '* الحقول المميزة مطلوبة لضمان عمل نظام التنبيهات.';

  @override
  String get femaleWithArabic => 'Female (أنثى)';

  @override
  String get maleWithArabic => 'Male (ذكر)';

  @override
  String get reportsLibraryTab => 'أرشيف التقارير (Library)';

  @override
  String get posBottomCenter => 'أسفل وسط';

  @override
  String get posBottomLeft => 'أسفل يسار';

  @override
  String get posBottomRight => 'أسفل يمين';

  @override
  String get posTopCenter => 'أعلى وسط';

  @override
  String get posTopLeft => 'أعلى يسار';

  @override
  String get posTopRight => 'أعلى يمين';

  @override
  String get top10RequestedTests => 'أكثر 10 تحاليل طلباً';

  @override
  String get inventoryManagementTitle => 'إدارة المخزون - Inventory Management';

  @override
  String get usersManagementTitle => 'إدارة المستخدمين';

  @override
  String get cloudBackupManagementTitle =>
      'إدارة النسخ الاحتياطي السحابي (Google Drive)';

  @override
  String get dataEntryGuidelines => 'إرشادات إدخال البيانات';

  @override
  String get inventoryEntryGuidelines => 'إرشادات إدخال بيانات المخزون';

  @override
  String get addTestAction => 'إضافة تحليل (Add Test)';

  @override
  String get addNewTest => 'إضافة تحليل جديد';

  @override
  String get addNewField => 'إضافة عنصر جديد';

  @override
  String get addNewInventoryItem => 'إضافة مادة جديدة';

  @override
  String get addInventoryConsumptionItem => 'إضافة مادة من المخزون';

  @override
  String get addNewUser => 'إضافة مستخدم جديد';

  @override
  String get relinkAccountNow => 'إعادة ربط الحساب الآن';

  @override
  String get setupGoogleDriveApi => 'إعداد Google Drive API';

  @override
  String get setupConnectionNow => 'إعداد الاتصال الآن';

  @override
  String get clearFilter => 'إلغاء التصفية';

  @override
  String get clearFilters => 'إلغاء الفلاتر';

  @override
  String get unlockAction => 'إلغاء القفل';

  @override
  String get unlockSecurityAndResetAttempts =>
      'إلغاء القفل الأمني وإعادة تعيين المحاولات';

  @override
  String get cancelKeepCurrentFile => 'إلغاء والاحتفاظ بالملف الحالي';

  @override
  String get selectBackupFolder => 'اختر مجلد النسخ الاحتياطي';

  @override
  String get selectLogo => 'اختيار شعار';

  @override
  String get selectFolder => 'اختيار مجلد';

  @override
  String get restoreAction => 'استعادة';

  @override
  String get inventoryConsumptionTitle =>
      'استهلاك المخزون (Inventory Consumption)';

  @override
  String get testNameLabel => 'اسم التحليل';

  @override
  String get newDoctorName => 'اسم الطبيب الجديد';

  @override
  String get fieldNameRequiredLabel => 'اسم العنصر (Field Name)*';

  @override
  String get itemNameLabel => 'اسم المادة';

  @override
  String get patientNameLabel => 'اسم المريض';

  @override
  String get usernameRequired => 'اسم المستخدم مطلوب';

  @override
  String get labNameLabel => 'اسم المعمل';

  @override
  String get approveAction => 'اعتماد';

  @override
  String get approveResultAction => 'اعتماد النتيجة';

  @override
  String get enterAdditionalNotesHint => 'اكتب أي ملاحظات إضافية هنا...';

  @override
  String get daySunday => 'الأحد';

  @override
  String get dayWednesday => 'الأربعاء';

  @override
  String get doctorsTab => 'الأطباء';

  @override
  String get dayMonday => 'الإثنين';

  @override
  String get actionsColumn => 'الإجراءات';

  @override
  String get analyticsTab => 'الإحصائيات (Analytics)';

  @override
  String get stayAction => 'البقاء';

  @override
  String get basicInfoSection => 'البيانات الأساسية';

  @override
  String get testsTab => 'التحاليل';

  @override
  String get requestedTestsLabel => 'التحاليل المطلوبة';

  @override
  String get reportsAndAnalyticsTitle => 'التقارير والإحصائيات';

  @override
  String get dayTuesday => 'الثلاثاء';

  @override
  String get dayFriday => 'الجمعة';

  @override
  String get minThresholdLabel => 'الحد الأدنى';

  @override
  String get dayThursday => 'الخميس';

  @override
  String get daySaturday => 'السبت';

  @override
  String get ageLabel => 'السن';

  @override
  String get monthLabel => 'الشهر';

  @override
  String get lastPage => 'الصفحة الأخيرة';

  @override
  String get firstPage => 'الصفحة الأولى';

  @override
  String get nextPage => 'الصفحة التالية';

  @override
  String get previousPage => 'الصفحة السابقة';

  @override
  String get roleLabel => 'الصلاحية';

  @override
  String get referringDoctorLabel => 'الطبيب المحوّل';

  @override
  String get recordedReportItems => 'العناصر المسجلة للتقرير:';

  @override
  String get addressWithEnglish => 'العنوان (Address)';

  @override
  String get analysisTimeRange => 'الفترة الزمنية للتحليل:';

  @override
  String get examLabel => 'الفحص';

  @override
  String get usersTab => 'المستخدمين';

  @override
  String get defaultNormalRange => 'المعدل الطبيعي (Default Range)';

  @override
  String get normalRangeColumn => 'المعدل الطبيعي (Normal)';

  @override
  String get resultColumn => 'النتيجة (Result)';

  @override
  String get unitColumn => 'الوحدة (Unit)';

  @override
  String get dayOfWeekLabel => 'اليوم في الأسبوع';

  @override
  String get dayOfMonthLabel => 'اليوم في الشهر';

  @override
  String get searchReportHint => 'بحث عن تقرير (اسم، رقم، المستخدم)...';

  @override
  String get searchAuditLogHint =>
      'بحث في سجل التدقيق (بالعملية أو اسم المستخدم)...';

  @override
  String get labInfoTab => 'بيانات المعمل';

  @override
  String get basicLabInfo => 'بيانات المعمل الأساسية';

  @override
  String get confirmRestoreOverwriteData =>
      'تأكيد الاستعادة وتدمير البيانات الحالية';

  @override
  String get confirmApproval => 'تأكيد الاعتماد';

  @override
  String get confirmModifyTests => 'تأكيد تعديل الفحوصات';

  @override
  String get confirmDeleteTestField => 'تأكيد حذف عنصر الفحص';

  @override
  String get expiryDateLabel => 'تاريخ الصلاحية';

  @override
  String get updateGoogleDriveSecurityTitle =>
      'تحديث أمان الاتصال بـ Google Drive';

  @override
  String get refreshLogs => 'تحديث السجلات';

  @override
  String get refreshList => 'تحديث القائمة';

  @override
  String get criticalRestoreWarning => 'تحذير شديد (استعادة البيانات)';

  @override
  String get warningUnsavedChanges => 'تحذير: تغييرات غير محفوظة';

  @override
  String get integrityCheckFailedTitle =>
      'تحذير: فشل فحص سلامة قاعدة البيانات المستعادة';

  @override
  String get stoolAnalysisTemplate => 'تحليل براز كامل (Stool Analysis)';

  @override
  String get urinalysisTemplate => 'تحليل بول كامل (Urinalysis)';

  @override
  String get rollbackRestorePreviousNow =>
      'تراجع واستعادة النسخة السابقة (.bak) الآن';

  @override
  String get exportCsvAction => 'تصدير CSV';

  @override
  String get includeLabInfoInReport => 'تضمين بيانات المعمل في التقرير';

  @override
  String get editReportTitle => 'تعديل التقرير';

  @override
  String get editTestFieldsTooltip => 'تعديل عناصر التحليل (Test Fields)';

  @override
  String get deleteFailedTitle => 'تعذر الحذف';

  @override
  String get errorLoadingData => 'تعذر تحميل البيانات، يرجى المحاولة لاحقاً';

  @override
  String get errorLoadingTopTests =>
      'تعذر تحميل التحاليل الأكثر طلباً، يرجى المحاولة لاحقاً';

  @override
  String get errorLoadingDoctors =>
      'تعذر تحميل بيانات الأطباء، يرجى المحاولة لاحقاً';

  @override
  String get errorLoadingLabInfo =>
      'تعذر تحميل بيانات المعمل، يرجى المحاولة لاحقاً';

  @override
  String get errorLoadingPatientTests =>
      'تعذر تحميل تحاليل المريض، يرجى المحاولة لاحقاً';

  @override
  String get errorLoadingPatientDistribution =>
      'تعذر تحميل توزيع المرضى، يرجى المحاولة لاحقاً';

  @override
  String get errorLoadingRevenueTrend =>
      'تعذر تحميل حركة الإيرادات، يرجى المحاولة لاحقاً';

  @override
  String get errorLoadingTestFields =>
      'تعذر تحميل حقول التحليل، يرجى المحاولة لاحقاً';

  @override
  String get errorLoadingAuditLogs =>
      'تعذر تحميل سجل العمليات، يرجى المحاولة لاحقاً';

  @override
  String get errorLoadingBackupLogs =>
      'تعذر تحميل سجلات النسخ الاحتياطي، يرجى المحاولة لاحقاً';

  @override
  String get errorLoadingTestsList =>
      'تعذر تحميل قائمة التحاليل، يرجى المحاولة لاحقاً';

  @override
  String get errorLoadingUsersList =>
      'تعذر تحميل قائمة المستخدمين، يرجى المحاولة لاحقاً';

  @override
  String get disableTestAction => 'تعطيل التحليل';

  @override
  String get unsavedChangesTitle => 'تغييرات غير محفوظة';

  @override
  String get enableAutoBackup => 'تفعيل النسخ الاحتياطي التلقائي';

  @override
  String get backupFrequency => 'تكرار النسخ';

  @override
  String get unapproveRequestSent =>
      'تم إرسال طلب إلغاء الاعتماد إلى الإدارة للموافقة';

  @override
  String get unapprovedSuccessfully => 'تم إلغاء الاعتماد بنجاح';

  @override
  String get rollbackSuccessRestart =>
      'تم استرجاع النسخة السابقة بنجاح. يرجى إعادة تشغيل التطبيق.';

  @override
  String get integrityCheckFailureDesc =>
      'تم استرجاع ملف قاعدة البيانات ولكن عند التحقق من سلامة الجداول (PRAGMA integrity_check) تم اكتشاف أخطاء تلف.';

  @override
  String get resultApprovedSuccess => 'تم اعتماد النتيجة بنجاح';

  @override
  String get resultApprovedLockedBanner =>
      'تم اعتماد هذه النتيجة وهي الآن مقفلة. التعديل متاح للمسؤولين فقط.';

  @override
  String get legacyVaultTokenDetected =>
      'تم اكتشاف بيانات اعتماد مخزنة بصيغة أمان قديمة (Legacy Vault Token).';

  @override
  String get savedAndPrinting => 'تم الحفظ وجاري الطباعة...';

  @override
  String get reportUpdatedSuccessMsg => 'تم تحديث التقرير بنجاح';

  @override
  String get userDeletedSuccess => 'تم حذف المستخدم بنجاح';

  @override
  String get scheduleSettingsSaved => 'تم حفظ إعدادات الجدولة بنجاح';

  @override
  String get settingsSavedSuccess => 'تم حفظ الإعدادات بنجاح';

  @override
  String get reportSavedSuccessMsg => 'تم حفظ التقرير بنجاح';

  @override
  String get patientAndTestsSaved => 'تم حفظ بيانات المريض والتحاليل بنجاح';

  @override
  String get warningTestInUse => 'تنبيه: التحليل مستخدم';

  @override
  String get warningTestFieldInUse => 'تنبيه: عنصر التحليل مستخدم';

  @override
  String get deleteUserTooltip => 'حذف المستخدم';

  @override
  String get revenueTrendForPeriod => 'حركة الإيرادات خلال الفترة المختارة';

  @override
  String get saveScheduleSettings => 'حفظ إعدادات الجدولة';

  @override
  String get saveTestAction => 'حفظ التحليل';

  @override
  String get saveChangesAction => 'حفظ التعديلات';

  @override
  String get saveCurrentReportTitle => 'حفظ التقرير الحالي';

  @override
  String get saveAsAction => 'حفظ باسم...';

  @override
  String get saveAllDataAction => 'حفظ جميع البيانات';

  @override
  String get saveAsDraftAction => 'حفظ كـ مسودة (Draft)';

  @override
  String get saveAsCompletedAction => 'حفظ كـ مكتمل (Completed)';

  @override
  String get connectAccountAction => 'ربط الحساب';

  @override
  String get auditLogsTab => 'سجل العمليات';

  @override
  String get cloudBackupsHistory => 'سجل النسخ السحابية';

  @override
  String get recentActivityLogs => 'سجل النشاط (آخر 20 عملية)';

  @override
  String get restoreOverwriteWarningLine1 =>
      'سيؤدي هذا الإجراء إلى استبدال كافة بيانات النظام الحالية بالنسخة الاحتياطية المختارة.';

  @override
  String get savePeriodStatsDescription =>
      'سيتم حفظ إحصائيات الفترة المختارة كتقرير في الأرشيف.';

  @override
  String get labLogoLabel => 'شعار المعمل (Logo)';

  @override
  String get printReceiptAction => 'طباعة إيصال (Print Receipt)';

  @override
  String get printReportAction => 'طباعة التقرير';

  @override
  String get genericTableTemplate => 'عام (Generic Table)';

  @override
  String get manualOperationsSection => 'عمليات يدوية';

  @override
  String get pageItemsLabel => 'عناصر الصفحة: ';

  @override
  String get includeLabInfoSubtitle =>
      'عند التفعيل، سيتم طباعة الاسم والشعار والهاتف في التقرير. عند التعطيل، يترك المكان فارغاً للورق المطبوع مسبقاً.';

  @override
  String get preprintedLetterheadSubtitle =>
      'عند التفعيل، يترك هامش علوي مقداره 5 سم (141.7 pt) لكليشة الورق وتُحجب الترويسة المضمنة تلقائياً.';

  @override
  String get inactiveBadge => 'غير نشط';

  @override
  String get understoodAction => 'فهمت';

  @override
  String get vitaminDTemplate => 'فيتامين د (Vitamin D)';

  @override
  String get referringDoctorsList => 'قائمة الأطباء المحولين';

  @override
  String get availableTestsList => 'قائمة التحاليل المتاحة';

  @override
  String get everyMonth => 'كل شهر';

  @override
  String get noDataForPeriodMsg => 'لا توجد بيانات لهذه الفترة';

  @override
  String get noTestsRegistered => 'لا توجد تحاليل مسجلة حالياً';

  @override
  String get noTestsForPatient => 'لا توجد تحاليل مسجلة لهذا المريض';

  @override
  String get noMatchingReports => 'لا توجد تقارير مطابقة';

  @override
  String get noLogsCurrently => 'لا توجد سجلات حالياً.';

  @override
  String get noFoldersAvailable => 'لا توجد مجلدات متاحة.';

  @override
  String get noResultsRecordedYet => 'لا توجد نتائج مسجلة لهذا التحليل بعد';

  @override
  String get noCloudBackupsYet => 'لا توجد نسخ احتياطية سحابية حالياً.';

  @override
  String get cannotApproveEmptyResult =>
      'لا يمكن اعتماد نتيجة فارغة. يرجى إدخال النتائج أولاً.';

  @override
  String get cannotEditRootAdminPassword =>
      'لا يمكن تعديل كلمة مرور المشرف الرئيسي إلا عبر حسابه مباشرة.';

  @override
  String get cannotDeleteDoctorLinked =>
      'لا يمكن حذف هذا الطبيب لأنه مرتبط بسجلات مرضى.';

  @override
  String get cannotDeleteProtectedUser =>
      'لا يمكن حذف هذا المستخدم (المشرف الرئيسي admin أو المسؤول الوحيد أو الحساب النشط)';

  @override
  String get noneLabel => 'لا يوجد';

  @override
  String get noDoctorsRegistered => 'لا يوجد أطباء مسجلون حالياً';

  @override
  String get noUsersRegistered => 'لا يوجد مستخدمون مسجلون حالياً';

  @override
  String get laterAction => 'لاحقاً';

  @override
  String get legacyVaultRelinkExplanation =>
      'لحماية بيانات المعمل وضمان أمان النسخ الاحتياطية السحابية، يتطلب النظام إعادة ربط حساب Google Drive لتحديث التشفير إلى المعيار الحديث (AES-GCM 256-bit).';

  @override
  String get unsavedDataLeavePrompt =>
      'لديك بيانات لم يتم حفظها. هل تريد المغادرة دون حفظ؟';

  @override
  String get trackReagentsAndSupplies => 'متابعة الكواشف والمستلزمات الطبية';

  @override
  String get exampleUrineContainer => 'مثال: Urine Container';

  @override
  String get backupFolderLabel => 'مجلد النسخ الاحتياطي';

  @override
  String get todayPatientsLabel => 'مرضى اليوم';

  @override
  String get clearSearchTooltip => 'مسح البحث';

  @override
  String get previewAndPrintAction => 'معاينة وطباعة';

  @override
  String get leaveWithoutSaving => 'مغادرة دون حفظ';

  @override
  String get temporarilyLockedBadge => 'مقفل مؤقتاً';

  @override
  String get notesCommentLabel => 'ملاحظات / تعليق (Comment)';

  @override
  String get additionalNotesLabel => 'ملاحظات إضافية';

  @override
  String get clinicalNotesLabel => 'ملاحظات طبية (Clinical Notes)';

  @override
  String get billingSummaryTitle => 'ملخص الحساب';

  @override
  String get backupNowAction => 'نسخ احتياطي الآن';

  @override
  String get backupSystemDisabled => 'نظام النسخ الاحتياطي غير مفعل';

  @override
  String get yesDeleteAndContinue => 'نعم، احذف وتابع';

  @override
  String get templateTypeLabel => 'نوع القالب الطبي (Template Type)';

  @override
  String get testInUseDisableHint =>
      'هذا التحليل مستخدم في سجلات المرضى. لا يمكن حذفه، ولكن يمكنك تعطيله ليكون غير متاح للتسجيلات الجديدة.';

  @override
  String get irreversibleOperationWarning =>
      'هذه العملية لا يمكن التراجع عنها وستفقد أي بيانات لم يتم نسخها.';

  @override
  String get confirmApproveResultMessage =>
      'هل أنت متأكد من اعتماد هذه النتيجة؟ لن يمكن تعديلها بعد الاعتماد إلا بواسطة المسؤول.';

  @override
  String get executionTimeLabel => 'وقت التنفيذ';

  @override
  String get mustConnectGoogleDriveDesc =>
      'يجب ربط التطبيق بحساب Google Drive الخاص بالمعمل للتمكن من حفظ واسترجاع البيانات سحابياً.';

  @override
  String get enterGoogleCloudCredentialsPrompt =>
      'يرجى إدخال بيانات مشروع Google Cloud Console الخاص بك.';

  @override
  String get enterValidAgeRange => 'يرجى إدخال سن صحيح (0 - 150)';

  @override
  String get selectAtLeastOneTest => 'يرجى اختيار تحليل واحد على الأقل';

  @override
  String get selectPatientToStart => 'يرجى اختيار مريض من القائمة للبدء';

  @override
  String get saveBeforeSwitchingPatient =>
      'يرجى حفظ ما قمت به أولاً قبل الانتقال إلى مريض آخر.';

  @override
  String get fillFieldsBeforeComplete =>
      'يرجى ملء حقول التحليل قبل الحفظ كمكتمل';

  @override
  String get recommendImmediateRollback =>
      'يوصى بشدة بالتراجع فوراً واستعادة نسختك السابقة لتجنب فقدان البيانات أو تعطل النظام.';

  @override
  String get retryAction => 'إعادة المحاولة';

  @override
  String get passwordRulesHint => '8 أحرف على الأقل، ويمنع استخدام كلمة admin';

  @override
  String get actionsHeader => 'إجراءات';

  @override
  String get approveReportAction => 'اعتماد التقرير';

  @override
  String get stayHereAction => 'البقاء هنا';

  @override
  String get nextAction => 'التالي';

  @override
  String get alertsNotificationCenter => 'التنبيهات ومركز الإشعارات';

  @override
  String get previousAction => 'السابق';

  @override
  String get searchPatientsHint => 'بحث بالاسم، رقم الهاتف، أو ملف المريض...';

  @override
  String get confirmPermanentDelete => 'تأكيد الحذف النهائي';

  @override
  String get confirmPasswordLabel => 'تأكيد كلمة المرور';

  @override
  String get confirmNewPasswordLabel => 'تأكيد كلمة المرور الجديدة';

  @override
  String get registrationDateHeader => 'تاريخ التسجيل';

  @override
  String get discardAndContinue => 'تجاهل والانتقال';

  @override
  String get pendingTestsSection => 'تحاليل قيد المعالجة (Pending)';

  @override
  String get warningUnapproveReport => 'تحذير: إلغاء اعتماد التقرير';

  @override
  String get loginHeader => 'تسجيل الدخول';

  @override
  String get errorLoadingStats => 'تعذر تحميل الإحصائيات، يرجى المحاولة لاحقاً';

  @override
  String get errorLoadingPendingTests =>
      'تعذر تحميل التحاليل المعلقة، يرجى المحاولة لاحقاً';

  @override
  String get errorLoadingAlerts => 'تعذر تحميل التنبيهات، يرجى المحاولة لاحقاً';

  @override
  String get errorLoadingAlertTicker => 'تعذر تحميل شريط التنبيهات';

  @override
  String get errorLoadingTodayPatients =>
      'تعذر تحميل مرضى اليوم، يرجى المحاولة لاحقاً';

  @override
  String get loginUnavailableError =>
      'تعذر تسجيل الدخول في الوقت الحالي. يرجى التحقق من الاتصال بالخادم والمحاولة مجدداً.';

  @override
  String get changePasswordTitle => 'تغيير كلمة المرور';

  @override
  String get mandatoryPasswordChangeTitle => 'تغيير كلمة المرور إلزامي';

  @override
  String get changePasswordNow => 'تغيير كلمة المرور الآن';

  @override
  String get unlockRequestSentSuccess =>
      'تم إرسال طلب إلغاء القفل إلى إدارة المختبر بنجاح.';

  @override
  String get reportApprovedSuccess => 'تم اعتماد التقرير بنجاح';

  @override
  String get savedAsDraftSuccess => 'تم الحفظ كمسودة بنجاح';

  @override
  String get passwordChangedSuccess => 'تم تغيير كلمة المرور بنجاح';

  @override
  String get passwordChangedWelcome => 'تم تغيير كلمة المرور بنجاح. مرحباً بك!';

  @override
  String get securityWarningDefaultAdmin => 'تنبيه أمني: المشرف الافتراضي';

  @override
  String get warningUnsavedChangesNav => 'تنبيه: تغييرات غير محفوظة';

  @override
  String get saveChangeAction => 'حفظ التغيير';

  @override
  String get saveDraftButton => 'حفظ كمسودة';

  @override
  String get saveAndContinueAction => 'حفظ والمتابعة';

  @override
  String get invalidUsernameOrPassword => 'خطأ في اسم المستخدم أو كلمة المرور';

  @override
  String get signInAction => 'دخول';

  @override
  String get testCountHeader => 'عدد التحاليل';

  @override
  String get viewPatientResultsTooltip => 'عرض نتائج فحوصات المريض';

  @override
  String get unauthorizedScreenAccess => 'غير مصرح لك بالوصول إلى هذه الشاشة';

  @override
  String get currentPasswordLabel => 'كلمة المرور الحالية';

  @override
  String get mustChangeDefaultPasswordDesc =>
      'لأسباب أمنية، يجب عليك تغيير كلمة المرور الافتراضية قبل الدخول إلى النظام.';

  @override
  String get noAlertsCurrently => 'لا توجد تنبيهات حالياً';

  @override
  String get noMatchingPatients => 'لا يوجد مرضى مطابقين للبحث';

  @override
  String get continueToLogin => 'متابعة للدخول';

  @override
  String get patientsRegisteredToday => 'مرضى مسجلون اليوم';

  @override
  String get shareAction => 'مشاركة';

  @override
  String get forgotPasswordLink => 'نسيت كلمة المرور؟';

  @override
  String get mlmsSystemTitle => 'نظام إدارة المختبرات الطبية';

  @override
  String get yesRevertToDraft => 'نعم، إعادة للمسودة';

  @override
  String get confirmRevertApprovedReportDesc =>
      'هذا التقرير معتمد بالفعل. هل أنت متأكد من إلغاء اعتماده وإعادته إلى حالة المسودة؟ سيتم تسجيل هذه العملية في سجل العمليات الرقابي.';

  @override
  String get unsavedPageDataPrompt =>
      'هناك بيانات أو نتائج غير محفوظة في الصفحة الحالية. هل تود تجاهلها والمتابعة؟';

  @override
  String get statusComplete => 'مكتمل';

  @override
  String get statusIncomplete => 'غير مكتمل';

  @override
  String get statusUnknown => 'غير معروف';

  @override
  String get continueUpgrade => 'متابعة الترقية';

  @override
  String get passwordCannotBeAdmin =>
      'لا يمكن استخدام \"admin\" ككلمة مرور لأسباب أمنية';

  @override
  String get passwordMinLengthError =>
      'كلمة المرور يجب أن تكون 8 أحرف على الأقل';

  @override
  String get requestUnlockAction => 'طلب إلغاء القفل';

  @override
  String get defaultAdminSecurityNotice =>
      'لقد قمت بتسجيل الدخول باستخدام بيانات المشرف الافتراضية (admin / admin).\n\nلضمان أمان النظام وحماية بيانات المختبر، يُنصح بشدة بتحديث كلمة المرور أو إنشاء حساب مشرف جديد ببيانات مخصصة.';

  @override
  String get passwordsDoNotMatch => 'كلمتا المرور غير متطابقتين';

  @override
  String updateErrorWithDetails(String error) {
    return 'حدث خطأ أثناء التحديث: $error';
  }

  @override
  String confirmDeletePatientWithResults(String name) {
    return 'المريض \"$name\" لديه نتائج مسجلة.\n\nتأكيد الحذف سيقوم بحذف المريض وجميع النتائج المتعلقة به نهائياً.\n\nهل أنت متأكد؟';
  }

  @override
  String patientDeletedSuccess(String name) {
    return 'تم حذف المريض \"$name\" بنجاح';
  }

  @override
  String pageWithCount(int page, int count) {
    return 'الصفحة $page (العدد: $count)';
  }

  @override
  String get pleaseEnterUsername => 'يرجى إدخال اسم المستخدم';

  @override
  String get waitBeforeNewRequest =>
      'يرجى الانتظار بضع ثوانٍ قبل محاولة إرسال طلب جديد.';

  @override
  String get requestReceivedTitle => 'تم استلام الطلب';

  @override
  String get recoveryRequestSubmittedBody =>
      'إذا كان الحساب مسجلاً في النظام، فقد تم إرسال طلب استعادة كلمة المرور إلى إدارة المختبر للمراجعة والاعتماد.';

  @override
  String get okAction => 'موافق';

  @override
  String get pendingRecoveryRequestTitle => 'طلب استعادة معلق';

  @override
  String get requestLimitExceededTitle => 'تجاوز حد الطلبات';

  @override
  String get gotItAction => 'حسناً';

  @override
  String get unableToSendRequestNow =>
      'تعذر إرسال الطلب في الوقت الحالي. يرجى المحاولة لاحقاً.';

  @override
  String get passwordRecoveryTitle => 'استعادة كلمة المرور';

  @override
  String get requestPasswordRecoveryHeading => 'طلب استعادة كلمة المرور';

  @override
  String get enterUsernameForRecoveryHint =>
      'أدخل اسم المستخدم الخاص بك لإرسال طلب استعادة كلمة المرور إلى مسؤول النظام.';

  @override
  String get sendRequestAction => 'إرسال الطلب';

  @override
  String get backToLoginAction => 'العودة لتسجيل الدخول';

  @override
  String reportIdLabel(String id) {
    return 'رقم التقرير: $id';
  }

  @override
  String createdAtLabel(String date) {
    return 'تاريخ الإنشاء: $date';
  }

  @override
  String createdByLabel(String user) {
    return 'بواسطة: $user';
  }

  @override
  String saveErrorWithDetails(String error) {
    return 'خطأ في الحفظ: $error';
  }

  @override
  String approveErrorWithDetails(String error) {
    return 'خطأ في الاعتماد: $error';
  }

  @override
  String get readyForApprovalStatus => 'جاهز للاعتماد';

  @override
  String get notesColonLabel => 'ملاحظات:';

  @override
  String liveLabStatusSubtitle(String date) {
    return 'متابعة حالة المعمل لحظياً - $date';
  }

  @override
  String get todayPatientsStat => 'مرضى اليوم';

  @override
  String get todayTestsStat => 'تحاليل اليوم';

  @override
  String get pendingResultsStat => 'نتائج معلقة';

  @override
  String get todayRevenueStat => 'إيراد اليوم';

  @override
  String get todayDebtsStat => 'ديون اليوم';

  @override
  String get patientColumn => 'المريض';

  @override
  String get testColumn => 'التحليل';

  @override
  String get testsColumn => 'التحاليل';

  @override
  String get statusColumn => 'الحالة';

  @override
  String get timeColumn => 'الوقت';

  @override
  String get doctorColumn => 'الطبيب';

  @override
  String showingTopAlertsCount(int total) {
    return 'عرض 10 من أصل $total تنبيهاً';
  }

  @override
  String totalPendingTestsCount(int total) {
    return 'إجمالي الفحوصات المعلقة: $total';
  }

  @override
  String showingTopAlertsBadge(int total) {
    return '   [عرض 10 من $total تنبيهاً]';
  }

  @override
  String totalPendingBadge(int total) {
    return '   [إجمالي المعلق: $total]';
  }

  @override
  String get rejectionReasonRequired =>
      'سبب رفض الطلب مطلوب ولا يمكن تركه فارغاً';

  @override
  String accountUnlockedSuccess(String username) {
    return 'تم إلغاء قفل حساب \"$username\" بنجاح';
  }

  @override
  String rejectRequestTitle(String requestType) {
    return 'رفض الطلب: $requestType';
  }

  @override
  String enterRejectionReasonPrompt(String username) {
    return 'يرجى إدخال سبب رفض الطلب للمستخدم \"$username\" (إلزامي):';
  }

  @override
  String get rejectionReasonLabel => 'سبب الرفض *';

  @override
  String get rejectionReasonHint => 'اكتب سبب الرفض الإداري هنا...';

  @override
  String requestRejectedSuccess(int id) {
    return 'تم رفض الطلب #$id بنجاح';
  }

  @override
  String rejectRequestError(String error) {
    return 'حدث خطأ أثناء رفض الطلب: $error';
  }

  @override
  String get confirmRejectionAction => 'تأكيد الرفض';

  @override
  String get unlockAccountRequestType => 'إلغاء قفل الحساب';

  @override
  String get expandSidebarTooltip => 'توسيع القائمة';

  @override
  String get collapseSidebarTooltip => 'طي القائمة';

  @override
  String get adminRequestsNav => 'طلبات الإدارة';

  @override
  String get lightModeLabel => 'الوضع الفاتح';

  @override
  String get darkModeLabel => 'الوضع الداكن';

  @override
  String get confirmLogoutPrompt => 'هل أنت متأكد من تسجيل الخروج؟';

  @override
  String get enterCurrentPasswordError => 'يرجى إدخال كلمة المرور الحالية';

  @override
  String get enterNewPasswordError => 'يرجى إدخال كلمة المرور الجديدة';

  @override
  String get incorrectCurrentPasswordError => 'كلمة المرور الحالية غير صحيحة';

  @override
  String changePasswordError(String error) {
    return 'حدث خطأ أثناء تغيير كلمة المرور: $error';
  }

  @override
  String testsCountLabel(int count) {
    return '$count تحاليل';
  }

  @override
  String get visitDateLabel => 'تاريخ الزيارة';

  @override
  String get unapproveAdminAction => 'إلغاء الاعتماد (Admin)';

  @override
  String get requestUnapproveAction => 'طلب إلغاء الاعتماد';

  @override
  String approveResultError(String error) {
    return 'فشل اعتماد النتيجة: $error';
  }

  @override
  String printErrorWithDetails(String error) {
    return 'خطأ في الطباعة: $error';
  }

  @override
  String get invalidPhoneNumberError =>
      'رقم الهاتف غير صالح (يجب أن يحتوي على أرقام فقط بين 7 إلى 15 رقماً)';

  @override
  String get pleaseEnterNameError => 'يرجى إدخال الاسم';

  @override
  String get fileNoOptionalLabel => 'رقم الملف / ID (اختياري)';

  @override
  String get invalidAgeRangeError => 'يرجى إدخال سن صحيح (0 - 150)';

  @override
  String get whatsappNumberQuestion => 'رقم واتساب؟';

  @override
  String testNumberLabel(int number) {
    return 'التحليل $number';
  }

  @override
  String get testsTotalLabel => 'إجمالي التحاليل';

  @override
  String get discountNonNegativeError =>
      'يجب أن تكون قيمة الخصم رقماً موجباً أو صفراً';

  @override
  String discountExceedsTotalError(String total) {
    return 'لا يمكن أن يتجاوز الخصم إجمالي التحاليل ($total)';
  }

  @override
  String get netTotalLabel => 'الإجمالي الصافي';

  @override
  String get paidNonNegativeError =>
      'يجب أن يكون المبلغ المدفوع رقماً موجباً أو صفراً';

  @override
  String remainingDueValue(String amount) {
    return '$amount (دين / مستحق)';
  }

  @override
  String overpaymentRefundValue(String amount) {
    return '$amount (فائض / مسترد)';
  }

  @override
  String get settledZeroValue => '0.00 (خالص)';

  @override
  String get updateAndPrintAction => 'تحديث وطباعة';

  @override
  String get saveAndPrintAction => 'حفظ وطباعة';

  @override
  String get updateDataAction => 'تحديث البيانات';

  @override
  String get saveAndRegisterAction => 'حفظ وتسجيل';

  @override
  String confirmRemoveTestsWithResults(int count) {
    return 'تنبيه: إزالة بعض الفحوصات سيؤدي إلى حذف $count نتيجة مسجلة بالفعل لها.\nهل أنت متأكد من المتابعة وحذف هذه النتائج؟';
  }

  @override
  String get statementColumn => 'البيان';

  @override
  String get valueColumn => 'القيمة';

  @override
  String get totalPatientsLabel => 'إجمالي المرضى';

  @override
  String get totalTestsLabel => 'إجمالي التحاليل';

  @override
  String get revenuesLabel => 'الإيرادات';

  @override
  String get collectedAmountsLabel => 'المبالغ المحصلة';

  @override
  String get remainingDebtsLabel => 'الديون المتبقية';

  @override
  String get overpaidAmountsLabel => 'المبالغ المدفوعة بالزيادة';

  @override
  String get approvedResultsLabel => 'نتائج معتمدة';

  @override
  String get awaitingApprovalLabel => 'بانتظار الموافقة';

  @override
  String get financialSummaryTitle => 'الملخص المالي';

  @override
  String overpaidSummaryLabel(String amount) {
    return 'فائض مدفوع: $amount';
  }

  @override
  String get netRevenueLabel => 'صافي الإيراد';

  @override
  String get patientsByDoctorTitle => 'توزيع المرضى حسب الطبيب';

  @override
  String summaryReportDefaultTitle(String date) {
    return 'تقرير موجز - $date';
  }

  @override
  String get pleaseEnterReportTitle => 'يرجى إدخال عنوان التقرير';

  @override
  String confirmDeleteReportPermanent(String title) {
    return 'هل أنت متأكد من حذف التقرير \"$title\" نهائياً؟';
  }

  @override
  String reportDeletedSuccess(String title) {
    return 'تم حذف التقرير \"$title\" بنجاح';
  }

  @override
  String get backupUnexpectedError =>
      'حدث خطأ غير متوقع أثناء عملية النسخ الاحتياطي.';

  @override
  String get backupFolderNotSelectedError =>
      'لم يتم تحديد مجلد النسخ الاحتياطي على Google Drive. يرجى اختيار المجلد أولاً من الإعدادات.';

  @override
  String get driveNotConnectedError =>
      'تطبيق Google Drive غير متصل أو غير مسجل الدخول. يرجى إعداد الاتصال أولاً.';

  @override
  String get legacyCredentialsDetectedError =>
      'تم اكتشاف بيانات اعتماد بالصيغة القديمة. يرجى إعادة ربط حساب Google Drive لتحديث التشفير.';

  @override
  String get dpapiKeyAccessFailedError =>
      'فشل الوصول إلى مفتاح التشفير الآمن لنظام التشغيل (Windows DPAPI). يرجى التحقق من صلاحيات النظام.';

  @override
  String get backupCryptoFailedError =>
      'فشل تشفير أو فك تشفير النسخة الاحتياطية. يرجى التحقق من مفتاح التشفير وصلاحيات التطبيق.';

  @override
  String get restoreIntegrityFailedError =>
      'فشل فحص سلامة قاعدة البيانات المستعادة. تم الاحتفاظ بنسخة احتياطية سابقة تلقائياً.';

  @override
  String get driveNetworkError =>
      'تعذر الاتصال بخوادم Google Drive. يرجى التحقق من اتصالك بالإنترنت والمحاولة مجدداً.';

  @override
  String get insufficientStorageError =>
      'مساحة التخزين غير كافية على Google Drive أو على القرص الصلب لإتمام العملية.';

  @override
  String get backupFileNotFoundError =>
      'ملف النسخة الاحتياطية المطلوب غير موجود أو تم حذفه من Google Drive.';

  @override
  String get driveSessionExpiredError =>
      'انتهت صلاحية جلسة Google Drive أو لا تملك الصلاحيات الكافية. يرجى إعادة إعداد الاتصال.';

  @override
  String get backupFileCorruptError =>
      'صيغة ملف النسخة الاحتياطية غير صالحة أو الملف تالف.';

  @override
  String backupFailedWithDetails(String details) {
    return 'فشلت عملية النسخ الاحتياطي: $details';
  }

  @override
  String get existingFolderVerifyAccount => 'مجلد موجود (تحقق الحساب)';

  @override
  String get startingProgressStatus => 'جاري البدء...';

  @override
  String get connectedToDriveStatus => 'متصل بـ Google Drive';

  @override
  String get notConnectedToDriveStatus => 'غير متصل بـ Google Drive';

  @override
  String get driveConnectedSubtitle =>
      'يمكنك الآن إجراء عمليات النسخ والجدولة.';

  @override
  String get driveDisconnectedSubtitle =>
      'يرجى إعداد الاتصال للتمكن من النسخ السحابي.';

  @override
  String get reconfigureAction => 'إعادة الإعداد';

  @override
  String get setupConnectionAction => 'إعداد الاتصال';

  @override
  String monthNumberLabel(int month) {
    return 'شهر $month';
  }

  @override
  String get fileNameColumn => 'اسم الملف';

  @override
  String get dateColumn => 'التاريخ';

  @override
  String get sizeColumn => 'الحجم';

  @override
  String get restoringDataTitle => 'جاري استعادة البيانات';

  @override
  String get downloadingFromDriveStatus => 'جاري التحميل من Google Drive...';

  @override
  String get restoreSuccessRestartNotice =>
      'تمت الاستعادة بنجاح. يرجى إعادة تشغيل التطبيق.';

  @override
  String detailsWithValue(String details) {
    return 'التفاصيل: $details';
  }

  @override
  String rollbackBackupPreservedNotice(String path) {
    return 'لحماية بيانات المعمل، تم الاحتفاظ بنسخة تراجعية كاملة من قاعدة بياناتك السابقة في:\n$path';
  }

  @override
  String rollbackFailedWithDetails(String message) {
    return 'فشل التراجع: $message';
  }

  @override
  String get noFolderSelectedYet => 'لم يتم اختيار مجلد بعد.';

  @override
  String get untitledFolder => 'بدون اسم';

  @override
  String get scheduledBackupType => 'نسخ مجدول';

  @override
  String get manualBackupType => 'نسخ يدوي';

  @override
  String errorWithMessage(String message) {
    return 'خطأ: $message';
  }

  @override
  String get succeededLabel => 'نجح';

  @override
  String get failedLabel => 'فشل';

  @override
  String get inventoryReportTitle => 'تقرير المخزون';

  @override
  String get itemNameColumn => 'اسم المادة';

  @override
  String get typeColumn => 'النوع';

  @override
  String get quantityColumn => 'الكمية';

  @override
  String get safeStatusLabel => 'آمن';

  @override
  String get warningStatusLabel => 'تحذير';

  @override
  String get criticalStatusLabel => 'حرج';

  @override
  String get addNewItemTitle => 'إضافة مادة جديدة';

  @override
  String get editItemTitle => 'تعديل بيانات مادة';

  @override
  String get itemNameRequiredLabel => 'اسم المادة *';

  @override
  String get fieldRequiredError => 'هذا الحقل مطلوب';

  @override
  String get typeRequiredLabel => 'النوع *';

  @override
  String get requiredError => 'مطلوب';

  @override
  String get unitRequiredLabel => 'الوحدة *';

  @override
  String get currentQuantityRequiredLabel => 'الكمية الحالية *';

  @override
  String get nonNegativeNumberError => 'يجب أن تكون قيمة موجبة أو صفراً';

  @override
  String get alertThresholdRequiredLabel => 'حد التنبيه *';

  @override
  String get invalidDateFormatError => 'صيغة التاريخ غير صحيحة';

  @override
  String get expiredDateInPastError =>
      'لا يمكن اختيار تاريخ صلاحية منتهي في الماضي';

  @override
  String get helpItemNameTitle => 'اسم المادة:';

  @override
  String get helpItemNameDesc =>
      'الاسم الكامل والواضح (مثال: Glucose Reagent).';

  @override
  String get helpTypeTitle => 'النوع:';

  @override
  String get helpTypeDesc => 'تصنيف المادة (كواشف، مستهلكات، أجهزة).';

  @override
  String get helpQuantityTitle => 'الكمية:';

  @override
  String get helpQuantityDesc => 'الرقم المتوفر حالياً في المختبر.';

  @override
  String get helpUnitTitle => 'الوحدة:';

  @override
  String get helpUnitDesc => 'وحدة القياس (كيس، علبة، لتر، إلخ).';

  @override
  String get helpMinThresholdTitle => 'الحد الأدنى:';

  @override
  String get helpMinThresholdDesc =>
      'أقل كمية تسمح بها قبل ظهور تنبيه نقص المخزون.';

  @override
  String get helpExpiryDateTitle => 'تاريخ الصلاحية:';

  @override
  String get helpExpiryDateDesc => 'تاريخ انتهاء المادة (هام جداً للتنبيهات).';

  @override
  String confirmDeleteItemNamed(String name) {
    return 'هل أنت متأكد من حذف \"$name\"؟';
  }

  @override
  String priceWithValue(String price) {
    return 'السعر: $price';
  }

  @override
  String userRowSubtitle(String username, String role) {
    return 'اسم المستخدم: $username - النوع: $role';
  }

  @override
  String get labNamePositionLabel => 'موقع اسم المعمل';

  @override
  String get logoPositionLabel => 'موقع الشعار';

  @override
  String get phonePositionLabel => 'موقع الهاتف';

  @override
  String get addressPositionLabel => 'موقع العنوان';

  @override
  String get exportAuditCsvTitle => 'تصدير سجل العمليات والتدقيق (CSV)';

  @override
  String auditExportSuccess(String path) {
    return 'تم تصدير سجل التدقيق بنجاح إلى: $path';
  }

  @override
  String auditExportError(String error) {
    return 'فشل تصدير سجل التدقيق: $error';
  }

  @override
  String totalLogsRangeLabel(int total, int start, int end) {
    return 'إجمالي السجلات: $total (عرض $start - $end)';
  }

  @override
  String searchLogsRangeLabel(int total, int start, int end) {
    return 'نتائج البحث: $total سجل (عرض $start - $end)';
  }

  @override
  String noAuditLogsMatchingQuery(String query) {
    return 'لا توجد سجلات مطابقة للبحث \"$query\"';
  }

  @override
  String get noAuditLogsCurrently => 'لا توجد سجلات تدقيق حالياً';

  @override
  String pageOfTotal(int page, int total) {
    return 'صفحة $page من $total';
  }

  @override
  String get addNewTestTitle => 'إضافة تحليل جديد';

  @override
  String get editTestTitle => 'تعديل تحليل';

  @override
  String get testNameRequiredError =>
      'اسم التحليل مطلوب ولا يمكن أن يكون فارغاً';

  @override
  String unitWithValue(String unit) {
    return 'الوحدة: $unit';
  }

  @override
  String get invalidValueError => 'غير صالح';

  @override
  String confirmDeleteTestNamed(String name) {
    return 'هل أنت متأكد من حذف التحليل \"$name\"؟';
  }

  @override
  String testFieldsTitle(String name) {
    return 'عناصر فحص: $name';
  }

  @override
  String get noCustomTestFieldsHint =>
      'لا توجد عناصر مخصصة بعد لهذا التحليل.\nالتحاليل القياسية (Stool, Urine, Vitamin D) تستخدم قوالب مدمجة، أو يمكنك إضافة عناصر إضافية هنا.';

  @override
  String unitAndRangeSubtitle(String unit, String range) {
    return 'الوحدة: $unit | المعدل الطبيعي: $range';
  }

  @override
  String cannotDeleteLinkedTestField(String name) {
    return 'لا يمكن حذف العنصر \"$name\" لأنه مرتبط بنتائج فحوصات سابقة للمرضى.';
  }

  @override
  String confirmDeleteTestFieldNamed(String name) {
    return 'هل أنت متأكد من حذف العنصر \"$name\" من هذا التحليل؟';
  }

  @override
  String deleteFieldError(String error) {
    return 'تعذر حذف العنصر: $error';
  }

  @override
  String get addTestFieldTitle => 'إضافة عنصر للتحليل';

  @override
  String get editTestFieldTitle => 'تعديل عنصر التحليل';

  @override
  String get addNewDoctorTitle => 'إضافة طبيب جديد';

  @override
  String get editDoctorNameTitle => 'تعديل اسم الطبيب';

  @override
  String confirmDeleteDoctorNamed(String name) {
    return 'هل أنت متأكد من حذف الطبيب \"$name\"؟';
  }

  @override
  String saveLogoError(String error) {
    return 'تعذر حفظ صورة الشعار: $error';
  }

  @override
  String get addNewUserTitle => 'إضافة مستخدم جديد';

  @override
  String editUserTitle(String username) {
    return 'تعديل مستخدم: $username';
  }

  @override
  String get newPasswordOptionalLabel => 'كلمة المرور الجديدة (اختياري)';

  @override
  String get userAddedSuccess => 'تمت إضافة المستخدم بنجاح';

  @override
  String get userUpdatedSuccess => 'تم تعديل المستخدم بنجاح';

  @override
  String confirmUnlockUserPrompt(String username) {
    return 'هل أنت متأكد من إلغاء القفل الأمني لحساب المستخدم \"$username\" وإعادة تمكينه من تسجيل الدخول فوراً؟';
  }

  @override
  String confirmDeleteUserNamed(String username) {
    return 'هل أنت متأكد من حذف المستخدم \"$username\"؟';
  }

  @override
  String get reportsNav => 'التقارير';

  @override
  String get backupsNav => 'النسخ الاحتياطي';
}
