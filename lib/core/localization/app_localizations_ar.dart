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
  String get clickRelinkToReauth =>
      'يرجى الضغط على \"إعادة ربط الحساب الآن\" لإعادة المصادقة.';
}
