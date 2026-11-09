// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'نظام إدارة المختبرات الطبية';

  @override
  String get dashboard => 'لوحة التحكم';

  @override
  String get patients => 'سجل المرضى';

  @override
  String get registration => 'تسجيل مريض جديد';

  @override
  String get resultsEntry => 'إدخال النتائج';

  @override
  String get invoices => 'الفواتير والحسابات';

  @override
  String get inventory => 'إدارة المخزون';

  @override
  String get settings => 'الإعدادات';

  @override
  String get reports => 'التقارير';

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
  String get doctor => 'الطبيب المعالج';

  @override
  String get completed => 'مكتمل';

  @override
  String get pending => 'معلق';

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
  String get actions => 'إجراءات';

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
  String get loginTitle => 'تسجيل الدخول';

  @override
  String get username => 'اسم المستخدم';

  @override
  String get password => 'كلمة المرور';

  @override
  String get forgotPassword => 'نسيت كلمة المرور؟';

  @override
  String get loginButton => 'دخول';

  @override
  String get invalidCredentials => 'اسم المستخدم أو كلمة المرور غير صحيحة';

  @override
  String get allFieldsRequired => 'يرجى ملء جميع الحقول المطلوبة';

  @override
  String get backupManagement => 'إدارة النسخ الاحتياطي';

  @override
  String get createBackup => 'إنشاء نسخة احتياطية';

  @override
  String get restoreBackup => 'استعادة نسخة احتياطية';

  @override
  String get backupSuccess => 'تم إنشاء النسخة الاحتياطية بنجاح';

  @override
  String get restoreSuccess => 'تمت استعادة النسخة الاحتياطية بنجاح';

  @override
  String get date => 'التاريخ';

  @override
  String get exportPdf => 'تصدير PDF';

  @override
  String get exportExcel => 'تصدير Excel';

  @override
  String get exportCsv => 'تصدير CSV';

  @override
  String get startDate => 'من تاريخ';

  @override
  String get endDate => 'إلى تاريخ';

  @override
  String get quantity => 'الكمية';

  @override
  String get unit => 'الوحدة';

  @override
  String get minThreshold => 'حد الطلب الأدنى';

  @override
  String get expiryDate => 'تاريخ الصلاحية';

  @override
  String get addItem => 'إضافة صنف';

  @override
  String get filter => 'تصفية';

  @override
  String get notes => 'ملاحظات';

  @override
  String get confirmDelete => 'هل أنت متأكد من حذف هذا السجل؟';

  @override
  String get warning => 'تنبيه';

  @override
  String get success => 'نجاح';

  @override
  String get error => 'خطأ';

  @override
  String get todayPatients => 'مرضى اليوم';

  @override
  String get todayTests => 'تحاليل اليوم';

  @override
  String get pendingResults => 'نتائج معلقة';

  @override
  String get todayRevenue => 'إيراد اليوم';

  @override
  String get todayDebts => 'ديون اليوم';

  @override
  String get doctorName => 'اسم الطبيب';

  @override
  String get referredDoctor => 'الطبيب المحول';

  @override
  String get financialSummary => 'الملخص المالي';

  @override
  String get summaryReport => 'تقرير موجز';

  @override
  String get addNewDoctor => 'إضافة طبيب جديد';

  @override
  String get editDoctor => 'تعديل اسم الطبيب';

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
  String get reportsAndAnalytics => 'التقارير والإحصائيات';

  @override
  String get noDataForPeriod => 'لا توجد بيانات لهذه الفترة';

  @override
  String get noData => 'لا توجد بيانات';

  @override
  String get saveCurrentReport => 'حفظ التقرير الحالي';

  @override
  String get editReport => 'تعديل التقرير';

  @override
  String get reportSavedSuccess => 'تم حفظ التقرير بنجاح';

  @override
  String get reportUpdatedSuccess => 'تم تحديث التقرير بنجاح';

  @override
  String get confirmDeleteReport => 'هل أنت متأكد من حذف التقرير نهائياً؟';

  @override
  String get reportDeletedSuccess => 'تم حذف التقرير بنجاح';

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
  String get databaseUpgradeCancelled =>
      'تم إلغاء ترقية قاعدة البيانات بناءً على اختيار المستخدم.';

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
  String get testLabel => 'الفحص';

  @override
  String get resultLabel => 'النتيجة';

  @override
  String get referenceRangeLabel => 'المعدل الطبيعي';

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
}
