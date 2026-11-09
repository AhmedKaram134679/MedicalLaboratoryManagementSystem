import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:lab_managment_system/providers/app_provider.dart';
import 'package:provider/provider.dart';
import '../../core/localization/app_localizations.dart';
import '../../services/doctor_service.dart';
import '../../services/test_service.dart';
import '../../services/settings_service.dart';
import '../../services/audit_service.dart';
import '../../services/user_service.dart';
import '../../services/inventory_service.dart';
import '../../models/doctor_model.dart';
import '../../models/test_metadata_model.dart';
import '../../models/audit_log_model.dart';
import '../../models/user_model.dart';
import '../../utils/clinical_utils.dart';
import '../../utils/arabic_utils.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  /// Default timestamp format for audit logs display ('yyyy-MM-dd HH:mm:ss')
  static final DateFormat auditTimestampFormat = DateFormat('yyyy-MM-dd HH:mm:ss');

  /// Formats raw ISO timestamps or [DateTime] instances using [DateFormat] on parsed local datetimes.
  static String formatAuditTimestamp(dynamic timestamp, {String? pattern, DateFormat? customFormatter}) {
    if (timestamp == null) return '';
    DateTime dt;
    if (timestamp is DateTime) {
      dt = timestamp.toLocal();
    } else if (timestamp is String) {
      final trimmed = timestamp.trim();
      if (trimmed.isEmpty) return '';
      final parsed = DateTime.tryParse(trimmed);
      if (parsed == null) return trimmed;
      dt = parsed.toLocal();
    } else {
      return timestamp.toString();
    }
    final formatter = customFormatter ?? (pattern != null ? DateFormat(pattern) : auditTimestampFormat);
    return formatter.format(dt);
  }

  /// Copies a selected image from an external path into the application support directory
  /// to ensure persistent storage independent of temporary or external drive locations.
  static Future<String> copyImageToAppStorage(String sourcePath, {Directory? targetDir}) async {
    final srcFile = File(sourcePath);
    if (!await srcFile.exists()) {
      throw FileSystemException('Source image file not found', sourcePath);
    }

    final Directory dir = targetDir ?? await getApplicationSupportDirectory();
    final logosDir = Directory(p.join(dir.path, 'logos'));
    if (!await logosDir.exists()) {
      await logosDir.create(recursive: true);
    }

    final ext = p.extension(sourcePath).toLowerCase();
    final fileName = 'lab_logo_${DateTime.now().millisecondsSinceEpoch}$ext';
    final targetPath = p.join(logosDir.path, fileName);

    final copiedFile = await srcFile.copy(targetPath);
    return copiedFile.path;
  }

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with TickerProviderStateMixin {
  late TabController _tabController;
  final _labNameController = TextEditingController();
  final _labPhoneController = TextEditingController();
  final _labAddressController = TextEditingController();

  late Future<List<TestMetadataModel>> _testsFuture;
  late Future<List<DoctorModel>> _doctorsFuture;
  late Future<List<UserModel>> _usersFuture;
  late Future<Set<String>> _lockedUsersFuture;
  late Future<Map<String, dynamic>> _labInfoFuture;
  late Future<List<AuditLogModel>> _auditLogsFuture;
  final _auditSearchController = TextEditingController();
  String _auditSearchQuery = '';
  int _auditCurrentPage = 0;
  int _auditPageSize = 25;
  int _auditTotalCount = 0;
  bool _isExportingAudit = false;

  String get _currentUsername =>
      Provider.of<AppProvider>(context, listen: false).currentUser?.username ?? 'Admin';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _refreshFutures();
  }

  void _refreshFutures() {
    _testsFuture = TestService().getAllTestsIncludingInactive();
    _doctorsFuture = DoctorService().getAllDoctors();
    _usersFuture = UserService().getAllUsers();
    _lockedUsersFuture = UserService.getLockedUsernames();
    _labInfoFuture = SettingsService().getLabProfile();
    _refreshAuditLogs();
  }

  void _refreshAuditLogs() {
    final query = _auditSearchQuery.trim();
    _auditLogsFuture = AuditService().getAllLogs(
      limit: _auditPageSize,
      offset: _auditCurrentPage * _auditPageSize,
      searchQuery: query.isNotEmpty ? query : null,
    );
    AuditService().getLogsCount(searchQuery: query.isNotEmpty ? query : null).then((count) {
      if (mounted) {
        setState(() {
          _auditTotalCount = count;
          final totalPages = (_auditTotalCount / _auditPageSize).ceil();
          if (_auditCurrentPage >= totalPages && totalPages > 0) {
            _auditCurrentPage = totalPages - 1;
          }
        });
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isAdmin = Provider.of<AppProvider>(context, listen: false).isAdmin;
    final targetLength = isAdmin ? 5 : 3;
    if (_tabController.length != targetLength) {
      final oldIndex = _tabController.index.clamp(0, targetLength - 1);
      _tabController.dispose();
      _tabController = TabController(
        length: targetLength,
        initialIndex: oldIndex,
        vsync: this,
      );
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _labNameController.dispose();
    _labPhoneController.dispose();
    _labAddressController.dispose();
    _auditSearchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = Provider.of<AppProvider>(context).isAdmin;

    final tabs = <Widget>[
      const Tab(icon: Icon(Icons.science), text: 'التحاليل'),
      const Tab(icon: Icon(Icons.person_pin), text: 'الأطباء'),
      if (isAdmin) const Tab(icon: Icon(Icons.group), text: 'المستخدمين'),
      const Tab(icon: Icon(Icons.business), text: 'بيانات المعمل'),
      if (isAdmin) const Tab(icon: Icon(Icons.history), text: 'سجل العمليات'),
    ];

    final views = <Widget>[
      _buildTestsTab(),
      _buildDoctorsTab(),
      if (isAdmin) _buildUsersTab(),
      _buildLabInfoTab(),
      if (isAdmin) _buildAuditLogTab(),
    ];

    if (_tabController.length != tabs.length) {
      final oldIndex = _tabController.index.clamp(0, tabs.length - 1);
      _tabController.dispose();
      _tabController = TabController(length: tabs.length, initialIndex: oldIndex, vsync: this);
    }

    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n?.systemSettings ?? 'إعدادات النظام'),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabs: tabs,
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: views,
      ),
    );
  }

  // --- 1. Tests Management Tab ---
  Widget _buildTestsTab() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'قائمة التحاليل المتاحة',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              ElevatedButton.icon(
                onPressed: () => _showAddEditTestDialog(),
                icon: const Icon(Icons.add),
                label: const Text('إضافة تحليل جديد'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: FutureBuilder<List<TestMetadataModel>>(
              future: _testsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Text('تعذر تحميل قائمة التحاليل، يرجى المحاولة لاحقاً', style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  );
                }
                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return const Center(child: Text('لا توجد تحاليل مسجلة حالياً'));
                }
                final tests = snapshot.data!;
                return ListView.builder(
                  itemCount: tests.length,
                  itemBuilder: (context, index) {
                    final test = tests[index];
                    return ListTile(
                      title: Text(test.name),
                      subtitle: Text('السعر: ${test.price}'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (test.isActive == 0)
                            const Padding(
                              padding: EdgeInsets.only(left: 8.0),
                              child: Chip(
                                label: Text(
                                  'غير نشط',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: Colors.white,
                                  ),
                                ),
                                backgroundColor: Colors.orange,
                              ),
                            ),
                          IconButton(
                            icon: const Icon(Icons.list_alt, color: Colors.teal),
                            tooltip: 'تعديل عناصر التحليل (Test Fields)',
                            onPressed: () => _showManageTestFieldsDialog(test),
                          ),
                          IconButton(
                            icon: const Icon(Icons.edit),
                            onPressed: () => _showAddEditTestDialog(test: test),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () => _confirmDeleteTest(test),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // --- 2. Doctors Management Tab ---
  Widget _buildDoctorsTab() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'قائمة الأطباء المحولين',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              ElevatedButton.icon(
                onPressed: () => _showAddEditDoctorDialog(),
                icon: const Icon(Icons.add),
                label: const Text('إضافة طبيب جديد'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: FutureBuilder<List<DoctorModel>>(
              future: _doctorsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Text('تعذر تحميل بيانات الأطباء، يرجى المحاولة لاحقاً', style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  );
                }
                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return const Center(child: Text('لا يوجد أطباء مسجلون حالياً'));
                }
                final doctors = snapshot.data!;
                return ListView.builder(
                  itemCount: doctors.length,
                  itemBuilder: (context, index) {
                    final doctor = doctors[index];
                    return ListTile(
                      title: Text(ArabicUtils.formatDoctorName(doctor.name)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit),
                            onPressed: () =>
                                _showAddEditDoctorDialog(doctor: doctor),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () => _confirmDeleteDoctor(doctor),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // --- 3. Users Tab ---
  Widget _buildUsersTab() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'إدارة المستخدمين',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              ElevatedButton.icon(
                onPressed: () => _showAddEditUserDialog(),
                icon: const Icon(Icons.person_add),
                label: const Text('إضافة مستخدم جديد'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: FutureBuilder<List<dynamic>>(
              future: Future.wait([_usersFuture, _lockedUsersFuture]),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Text('تعذر تحميل قائمة المستخدمين، يرجى المحاولة لاحقاً', style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  );
                }
                if (!snapshot.hasData || (snapshot.data![0] as List<UserModel>).isEmpty) {
                  return const Center(child: Text('لا يوجد مستخدمون مسجلون حالياً'));
                }
                final users = snapshot.data![0] as List<UserModel>;
                final lockedUsernames = snapshot.data![1] as Set<String>;
                return ListView.separated(
                  itemCount: users.length,
                  separatorBuilder: (_, __) => const Divider(),
                  itemBuilder: (context, index) {
                    final user = users[index];
                    final isLocked = lockedUsernames.contains(user.username.toLowerCase().trim());
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: isLocked ? Colors.orange.shade100 : null,
                        child: Icon(
                          isLocked
                              ? Icons.lock
                              : (user.role == 'admin' ? Icons.security : Icons.person),
                          color: isLocked ? Colors.orange.shade900 : null,
                        ),
                      ),
                      title: Row(
                        children: [
                          Flexible(
                            child: Text(
                              user.fullName ?? user.username,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (isLocked) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.orange.shade100,
                                border: Border.all(color: Colors.orange.shade800),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.lock_clock, size: 13, color: Colors.orange.shade900),
                                  const SizedBox(width: 4),
                                  Text(
                                    'مقفل مؤقتاً',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.orange.shade900,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                      subtitle: Text(
                        'اسم المستخدم: ${user.username} - النوع: ${user.role}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isLocked)
                            IconButton(
                              icon: const Icon(Icons.lock_open, color: Colors.orange),
                              tooltip: 'إلغاء قفل الحساب',
                              onPressed: () => _confirmUnlockUser(user),
                            ),
                          IconButton(
                            icon: const Icon(Icons.edit),
                            onPressed: () => _showAddEditUserDialog(user: user),
                          ),
                          Builder(
                            builder: (btnCtx) {
                              final appProvider = Provider.of<AppProvider>(btnCtx, listen: false);
                              final isCurrentUser = appProvider.currentUser?.id == user.id;
                              final isRootAdmin = user.username.toLowerCase() == 'admin';
                              if (isCurrentUser || isRootAdmin) return const SizedBox.shrink();
                              return IconButton(
                                icon: const Icon(Icons.delete, color: Colors.red),
                                tooltip: 'حذف المستخدم',
                                onPressed: () => _confirmDeleteUser(user),
                              );
                            },
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLabInfoTab() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: FutureBuilder<Map<String, dynamic>>(
        future: _labInfoFuture,
        builder: (snapshotContext, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Text(
                'تعذر تحميل بيانات المعمل، يرجى المحاولة لاحقاً',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            );
          }
          if (snapshot.connectionState == ConnectionState.done) {
            final data = snapshot.data;
            if (_labNameController.text.isEmpty && data != null) {
              _labNameController.text = (data[SettingsService.keyLabName] ?? data['name'] ?? '').toString();
              _labPhoneController.text = (data[SettingsService.keyLabPhone] ?? data['phone'] ?? '').toString();
              _labAddressController.text = (data[SettingsService.keyLabAddress] ?? data['address'] ?? '').toString();
            }
          }
          final logoPath = snapshot.data?[SettingsService.keyLabLogoPath] ?? snapshot.data?['logo'];

          bool includeInfo = snapshot.data?[SettingsService.keyReportIncludeInfo] ?? snapshot.data?['include_info'] ?? true;
          bool usePreprintedLetterhead = snapshot.data?[SettingsService.keyUsePreprintedLetterhead] ?? false;
          String posName = snapshot.data?[SettingsService.keyReportPosLabName] ?? snapshot.data?['pos_name'] ?? 'top_right';
          String posAddress = snapshot.data?[SettingsService.keyReportPosLabAddress] ?? snapshot.data?['pos_address'] ?? 'top_center';
          String posPhone = snapshot.data?[SettingsService.keyReportPosLabPhone] ?? snapshot.data?['pos_phone'] ?? 'top_left';
          String posLogo = snapshot.data?[SettingsService.keyReportPosLabLogo] ?? snapshot.data?['pos_logo'] ?? 'top_left';

          return StatefulBuilder(
            builder: (context, setInternalState) {
              final l10n = AppLocalizations.of(context);
              return SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'بيانات المعمل الأساسية',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 24),
                    TextField(
                      controller: _labNameController,
                      decoration: const InputDecoration(
                        labelText: 'اسم المعمل',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.business),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _labPhoneController,
                      decoration: const InputDecoration(
                        labelText: 'رقم الهاتف',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.phone),
                      ),
                      keyboardType: TextInputType.phone,
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _labAddressController,
                      decoration: const InputDecoration(
                        labelText: 'العنوان',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.location_on),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'شعار المعمل (Logo)',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Container(
                          height: 100,
                          width: 200,
                          decoration: BoxDecoration(
                            border: Border.all(color: Theme.of(context).colorScheme.outline),
                            borderRadius: BorderRadius.circular(8),
                            image: logoPath != null
                                ? DecorationImage(
                                    image: FileImage(File(logoPath)),
                                    fit: BoxFit.contain,
                                  )
                                : null,
                          ),
                          child: logoPath == null
                              ? Center(
                                  child: Icon(
                                    Icons.add_a_photo_outlined,
                                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.4),
                                  ),
                                )
                              : null,
                        ),
                        const SizedBox(width: 16),
                        ElevatedButton.icon(
                          onPressed: () => _pickImage('lab_logo_path'),
                          icon: const Icon(Icons.upload),
                          label: const Text('اختيار شعار'),
                        ),
                      ],
                    ),
                    const Divider(height: 48),
                    Text(
                      l10n?.reportCustomization ?? 'تخصيص التقرير',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SwitchListTile(
                      title: const Text('تضمين بيانات المعمل في التقرير'),
                      subtitle: const Text(
                        'عند التفعيل، سيتم طباعة الاسم والشعار والهاتف في التقرير. عند التعطيل، يترك المكان فارغاً للورق المطبوع مسبقاً.',
                      ),
                      value: includeInfo,
                      onChanged: (val) {
                        setInternalState(() => includeInfo = val);
                      },
                    ),
                    SwitchListTile(
                      title: Text(l10n?.preprintedLetterhead ?? 'استخدام ورق ترويسة مطبوع مسبقاً'),
                      subtitle: const Text(
                        'عند التفعيل، يترك هامش علوي مقداره 5 سم (141.7 pt) لكليشة الورق وتُحجب الترويسة المضمنة تلقائياً.',
                      ),
                      value: usePreprintedLetterhead,
                      onChanged: (val) {
                        setInternalState(() => usePreprintedLetterhead = val);
                      },
                    ),
                    if (includeInfo && !usePreprintedLetterhead) ...[
                      const SizedBox(height: 16),
                      _buildPosDropdown(
                        'موقع اسم المعمل',
                        posName,
                        (v) => setInternalState(() => posName = v!),
                      ),
                      _buildPosDropdown(
                        'موقع الشعار',
                        posLogo,
                        (v) => setInternalState(() => posLogo = v!),
                      ),
                      _buildPosDropdown(
                        'موقع الهاتف',
                        posPhone,
                        (v) => setInternalState(() => posPhone = v!),
                      ),
                      _buildPosDropdown(
                        'موقع العنوان',
                        posAddress,
                        (v) => setInternalState(() => posAddress = v!),
                      ),
                    ],
                    const SizedBox(height: 32),
                    ElevatedButton(
                      onPressed: () async {
                        await SettingsService().saveLabProfile(
                          name: _labNameController.text.trim(),
                          phone: _labPhoneController.text.trim(),
                          address: _labAddressController.text.trim(),
                          includeInfo: includeInfo,
                          usePreprintedLetterhead: usePreprintedLetterhead,
                          posName: posName,
                          posAddress: posAddress,
                          posPhone: posPhone,
                          posLogo: posLogo,
                        );

                        await AuditService().logAction(
                          action: 'تعديل بيانات المعمل وتخصيص التقرير',
                          dataType: 'Settings',
                          userName: _currentUsername,
                        );
                        if (!context.mounted) return;
                        _refreshFutures();
                        setState(() {});
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('تم حفظ الإعدادات بنجاح'),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(200, 50),
                      ),
                      child: const Text('حفظ جميع البيانات'),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _exportAuditLogs() async {
    setState(() => _isExportingAudit = true);
    try {
      final String? outputPath = await FilePicker.platform.saveFile(
        dialogTitle: 'تصدير سجل العمليات والتدقيق (CSV)',
        fileName: 'audit_logs_${DateTime.now().toIso8601String().replaceAll(':', '-')}.csv',
        type: FileType.custom,
        allowedExtensions: ['csv'],
      );

      if (outputPath != null) {
        final query = _auditSearchQuery.trim();
        final csvContent = await AuditService().exportLogsAsCsv(
          limit: 5000,
          searchQuery: query.isNotEmpty ? query : null,
        );
        final file = File(outputPath);
        await file.writeAsString(csvContent);

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تم تصدير سجل التدقيق بنجاح إلى: $outputPath'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('فشل تصدير سجل التدقيق: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isExportingAudit = false);
      }
    }
  }

  // --- 5. Audit Log Tab ---
  Widget _buildAuditLogTab() {
    final int totalPages = (_auditTotalCount / _auditPageSize).ceil();
    final int displayTotalPages = totalPages > 0 ? totalPages : 1;
    final int startRecord = _auditTotalCount == 0 ? 0 : (_auditCurrentPage * _auditPageSize) + 1;
    final int endRecord = ((_auditCurrentPage + 1) * _auditPageSize).clamp(0, _auditTotalCount);

    return Column(
      children: [
        // Top Toolbar: Search Bar, Stats, Refresh, and Export
        Padding(
          padding: const EdgeInsets.fromLTRB(16.0, 12.0, 16.0, 8.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _auditSearchController,
                      decoration: InputDecoration(
                        isDense: true,
                        prefixIcon: const Icon(Icons.search, size: 20),
                        hintText: 'بحث في سجل التدقيق (بالعملية أو اسم المستخدم)...',
                        suffixIcon: _auditSearchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 18),
                                tooltip: 'مسح البحث',
                                onPressed: () {
                                  _auditSearchController.clear();
                                  setState(() {
                                    _auditSearchQuery = '';
                                    _auditCurrentPage = 0;
                                    _refreshAuditLogs();
                                  });
                                },
                              )
                            : null,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8.0),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 10.0),
                      ),
                      onChanged: (val) {
                        setState(() {
                          _auditSearchQuery = val;
                          _auditCurrentPage = 0;
                          _refreshAuditLogs();
                        });
                      },
                      onSubmitted: (val) {
                        setState(() {
                          _auditSearchQuery = val;
                          _auditCurrentPage = 0;
                          _refreshAuditLogs();
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: _isExportingAudit ? null : _exportAuditLogs,
                    icon: _isExportingAudit
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.download, size: 18),
                    label: const Text('تصدير CSV'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.refresh),
                    tooltip: 'تحديث السجلات',
                    onPressed: () {
                      setState(() {
                        _refreshAuditLogs();
                      });
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _auditSearchQuery.trim().isEmpty
                        ? 'إجمالي السجلات: $_auditTotalCount (عرض $startRecord - $endRecord)'
                        : 'نتائج البحث: $_auditTotalCount سجل (عرض $startRecord - $endRecord)',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.8),
                    ),
                  ),
                  if (_auditSearchQuery.trim().isNotEmpty)
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                      ),
                      icon: const Icon(Icons.filter_alt_off, size: 16),
                      label: const Text('إلغاء التصفية', style: TextStyle(fontSize: 12)),
                      onPressed: () {
                        _auditSearchController.clear();
                        setState(() {
                          _auditSearchQuery = '';
                          _auditCurrentPage = 0;
                          _refreshAuditLogs();
                        });
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        // Log List
        Expanded(
          child: FutureBuilder<List<AuditLogModel>>(
            future: _auditLogsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                  child: Text(
                    'تعذر تحميل سجل العمليات، يرجى المحاولة لاحقاً',
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                );
              }
              if (!snapshot.hasData || snapshot.data!.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _auditSearchQuery.trim().isNotEmpty
                            ? Icons.search_off
                            : Icons.history_toggle_off,
                        size: 48,
                        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.4),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _auditSearchQuery.trim().isNotEmpty
                            ? 'لا توجد سجلات مطابقة للبحث "${_auditSearchQuery.trim()}"'
                            : 'لا توجد سجلات تدقيق حالياً',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                        ),
                      ),
                    ],
                  ),
                );
              }
              final logs = snapshot.data!;
              return ListView.separated(
                itemCount: logs.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final log = logs[index];
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: Theme.of(
                        context,
                      ).primaryColor.withValues(alpha: 0.1),
                      child: const Icon(Icons.history, size: 20),
                    ),
                    title: Text(log.action),
                    subtitle: Text(
                      '${log.userName ?? "User"} • ${SettingsScreen.formatAuditTimestamp(log.timestamp)}',
                    ),
                    trailing: Text(
                      log.dataType ?? '',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
        const Divider(height: 1),
        // Full Pagination Controls Bar
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Row(
            children: [
              // Rows Per Page Selector
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('عناصر الصفحة: ', style: TextStyle(fontSize: 13)),
                  DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      value: _auditPageSize,
                      isDense: true,
                      items: const [
                        DropdownMenuItem(value: 10, child: Text('10')),
                        DropdownMenuItem(value: 25, child: Text('25')),
                        DropdownMenuItem(value: 50, child: Text('50')),
                        DropdownMenuItem(value: 100, child: Text('100')),
                      ],
                      onChanged: (newSize) {
                        if (newSize != null && newSize != _auditPageSize) {
                          setState(() {
                            _auditPageSize = newSize;
                            _auditCurrentPage = 0;
                            _refreshAuditLogs();
                          });
                        }
                      },
                    ),
                  ),
                ],
              ),
              const Spacer(),
              // Page Navigation Controls: First, Previous, Page Indicator, Next, Last
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'صفحة ${_auditCurrentPage + 1} من $displayTotalPages',
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.first_page, size: 20),
                    tooltip: 'الصفحة الأولى',
                    onPressed: _auditCurrentPage > 0
                        ? () {
                            setState(() {
                              _auditCurrentPage = 0;
                              _refreshAuditLogs();
                            });
                          }
                        : null,
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right, size: 20),
                    tooltip: 'الصفحة السابقة',
                    onPressed: _auditCurrentPage > 0
                        ? () {
                            setState(() {
                              _auditCurrentPage--;
                              _refreshAuditLogs();
                            });
                          }
                        : null,
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_left, size: 20),
                    tooltip: 'الصفحة التالية',
                    onPressed: (_auditCurrentPage + 1) < totalPages
                        ? () {
                            setState(() {
                              _auditCurrentPage++;
                              _refreshAuditLogs();
                            });
                          }
                        : null,
                  ),
                  IconButton(
                    icon: const Icon(Icons.last_page, size: 20),
                    tooltip: 'الصفحة الأخيرة',
                    onPressed: (_auditCurrentPage + 1) < totalPages
                        ? () {
                            setState(() {
                              _auditCurrentPage = totalPages - 1;
                              _refreshAuditLogs();
                            });
                          }
                        : null,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  // --- Helper Dialogs ---
  void _showAddEditTestDialog({TestMetadataModel? test}) async {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController(text: test?.name);
    final priceController = TextEditingController(text: test?.price.toString());
    String selectedTemplateType = test?.templateType ?? 'generic';

    List<Map<String, dynamic>> consumption = [];
    if (test != null) {
      consumption = List.from(await TestService().getConsumption(test.id!));
    }

    final allInventory = await InventoryService().getAllItems();

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(test == null ? 'إضافة تحليل جديد' : 'تعديل تحليل'),
          content: SizedBox(
            width: 500,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      controller: nameController,
                      decoration: const InputDecoration(labelText: 'اسم التحليل'),
                      textDirection: TextDirection.rtl,
                      validator: (value) {
                        if (value == null || ArabicUtils.stripDirectionalMarks(value.trim()).isEmpty) {
                          return 'اسم التحليل مطلوب ولا يمكن أن يكون فارغاً';
                        }
                        return null;
                      },
                    ),
                    TextFormField(
                      controller: priceController,
                      decoration: const InputDecoration(labelText: 'السعر'),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'سعر التحليل مطلوب';
                        }
                        final parsed = double.tryParse(value.trim());
                        if (parsed == null || parsed.isNaN || parsed.isInfinite) {
                          return 'يرجى إدخال قيمة رقمية صحيحة للسعر';
                        }
                        if (parsed <= 0) {
                          return 'يجب أن يكون سعر التحليل أكبر من الصفر';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: selectedTemplateType,
                      decoration: const InputDecoration(
                        labelText: 'نوع القالب الطبي (Template Type)',
                        isDense: true,
                      ),
                      items: const [
                        DropdownMenuItem(value: 'generic', child: Text('عام (Generic Table)')),
                        DropdownMenuItem(value: 'urine', child: Text('تحليل بول كامل (Urinalysis)')),
                        DropdownMenuItem(value: 'stool', child: Text('تحليل براز كامل (Stool Analysis)')),
                        DropdownMenuItem(value: 'vitamin_d', child: Text('فيتامين د (Vitamin D)')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() => selectedTemplateType = val);
                        }
                      },
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'استهلاك المخزون (Inventory Consumption)',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const Divider(),
                    ...consumption.map((item) {
                      return ListTile(
                        title: Text(item['item_name'] ?? 'Unknown'),
                        subtitle: Text('الوحدة: ${item['unit'] ?? ''}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 100,
                              child: TextFormField(
                                decoration: const InputDecoration(
                                  isDense: true,
                                  labelText: 'الكمية',
                                ),
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                initialValue: (item['quantity'] ?? item['quantity_consumed'] ?? 1.0).toString(),
                                onChanged: (val) {
                                  final parsed = double.tryParse(val.trim());
                                  item['quantity'] = parsed;
                                },
                                validator: (val) {
                                  if (val == null || val.trim().isEmpty) {
                                    return 'مطلوب';
                                  }
                                  final parsed = double.tryParse(val.trim());
                                  if (parsed == null || parsed.isNaN || parsed.isInfinite) {
                                    return 'غير صالح';
                                  }
                                  if (parsed <= 0) {
                                    return '> 0';
                                  }
                                  return null;
                                },
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.remove_circle_outline,
                                color: Colors.red,
                              ),
                              onPressed: () {
                                setDialogState(() {
                                  consumption.remove(item);
                                });
                              },
                            ),
                          ],
                        ),
                      );
                    }),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<int>(
                      decoration: const InputDecoration(
                        labelText: 'إضافة مادة من المخزون',
                        isDense: true,
                      ),
                      items: allInventory.map((i) {
                        return DropdownMenuItem<int>(
                          value: i['id'],
                          child: Text(i['item_name']),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          final exists = consumption.any(
                            (c) =>
                                (c['inventory_id'] ?? c['inventory_item_id']) ==
                                val,
                          );
                          if (!exists) {
                            final item = allInventory.firstWhere(
                              (i) => i['id'] == val,
                            );
                            setDialogState(() {
                              consumption.add({
                                'inventory_id': val,
                                'item_name': item['item_name'],
                                'unit': item['unit'],
                                'quantity': 1.0,
                              });
                            });
                          }
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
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
                if (formKey.currentState?.validate() != true) {
                  return;
                }
                final name = ArabicUtils.stripDirectionalMarks(nameController.text.trim());
                final price = double.tryParse(priceController.text.trim()) ?? 0;
                if (name.isNotEmpty && price > 0) {
                  int testId;
                  if (test == null) {
                    testId = await TestService().addTest(
                      name,
                      price,
                      templateType: selectedTemplateType,
                    );
                    await AuditService().logAction(
                      action: 'إضافة تحليل: $name ($selectedTemplateType)',
                      dataType: 'Tests',
                      userName: _currentUsername,
                    );
                  } else {
                    testId = test.id!;
                    await TestService().updateTest(
                      testId,
                      name,
                      price,
                      templateType: selectedTemplateType,
                    );
                    await AuditService().logAction(
                      action: 'تعديل تحليل: ${test.name} -> $name ($selectedTemplateType)',
                      dataType: 'Tests',
                      userName: _currentUsername,
                    );
                  }

                  // Update Consumption
                  await TestService().updateConsumption(testId, consumption);

                  if (dialogContext.mounted) {
                    Navigator.pop(dialogContext);
                  }
                  if (!mounted) return;
                  setState(() {});
                }
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      nameController.dispose();
      priceController.dispose();
    });
  }

  void _confirmDeleteTest(TestMetadataModel test) async {
    final isUsed = await TestService().isTestUsed(test.id!);
    if (!mounted) return;

    if (isUsed) {
      showDialog(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('تنبيه: التحليل مستخدم'),
          content: const Text(
            'هذا التحليل مستخدم في سجلات المرضى. لا يمكن حذفه، ولكن يمكنك تعطيله ليكون غير متاح للتسجيلات الجديدة.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('إلغاء'),
            ),
            TextButton(
              onPressed: () async {
                await TestService().disableTest(test.id!);
                await AuditService().logAction(
                  action: 'تعطيل تحليل: ${test.name}',
                  dataType: 'Tests',
                  userName: _currentUsername,
                );
                if (dialogContext.mounted) {
                  Navigator.pop(dialogContext);
                }
                if (!mounted) return;
                _refreshFutures();
                setState(() {});
              },
              child: const Text(
                'تعطيل التحليل',
                style: TextStyle(color: Colors.orange),
              ),
            ),
          ],
        ),
      );
    } else {
      showDialog(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('تأكيد الحذف'),
          content: Text('هل أنت متأكد من حذف التحليل "${test.name}"؟'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('إلغاء'),
            ),
            TextButton(
              onPressed: () async {
                await TestService().deleteTest(test.id!);
                await AuditService().logAction(
                  action: 'حذف تحليل: ${test.name}',
                  dataType: 'Tests',
                  userName: _currentUsername,
                );
                if (dialogContext.mounted) {
                  Navigator.pop(dialogContext);
                }
                if (!mounted) return;
                _refreshFutures();
                setState(() {});
              },
              child: const Text('حذف', style: TextStyle(color: Colors.red)),
            ),
          ],
        ),
      );
    }
  }

  void _showManageTestFieldsDialog(TestMetadataModel test) async {
    final testService = TestService();
    List<Map<String, dynamic>> fields = await testService.getTestFields(test.id!);

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.list_alt, color: Colors.teal),
              const SizedBox(width: 8),
              Expanded(
                child: Text('عناصر فحص: ${test.name} (Test Fields)'),
              ),
            ],
          ),
          content: SizedBox(
            width: 600,
            height: 420,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'العناصر المسجلة للتقرير:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('إضافة عنصر جديد'),
                      onPressed: () {
                        _showAddEditFieldSubDialog(
                          testId: test.id!,
                          onSaved: () async {
                            final updated = await testService.getTestFields(test.id!);
                            setDialogState(() {
                              fields = updated;
                            });
                          },
                        );
                      },
                    ),
                  ],
                ),
                const Divider(),
                Expanded(
                  child: fields.isEmpty
                      ? Center(
                          child: Text(
                            'لا توجد عناصر مخصصة بعد لهذا التحليل.\nالتحاليل القياسية (Stool, Urine, Vitamin D) تستخدم قوالب مدمجة، أو يمكنك إضافة عناصر إضافية هنا.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                            ),
                          ),
                        )
                      : ListView.separated(
                          itemCount: fields.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final item = fields[index];
                            return ListTile(
                              title: Text(item['field_name'] ?? ''),
                              subtitle: Text(
                                'الوحدة: ${item['unit'] ?? '-'} | المعدل الطبيعي: ${item['default_range'] ?? '-'}',
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.edit, size: 18),
                                    onPressed: () {
                                      _showAddEditFieldSubDialog(
                                        testId: test.id!,
                                        field: item,
                                        onSaved: () async {
                                          final updated = await testService.getTestFields(test.id!);
                                          setDialogState(() {
                                            fields = updated;
                                          });
                                        },
                                      );
                                    },
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete, color: Colors.red, size: 18),
                                    onPressed: () async {
                                      final isUsed = await testService.isTestFieldUsed(item['id'] as int);
                                      if (!context.mounted) return;
                                      if (isUsed) {
                                        showDialog(
                                          context: context,
                                          builder: (ctx) => AlertDialog(
                                            title: const Text('تنبيه: عنصر التحليل مستخدم'),
                                            content: Text(
                                              'لا يمكن حذف العنصر "${item['field_name']}" لأنه مرتبط بنتائج فحوصات سابقة للمرضى.',
                                            ),
                                            actions: [
                                              TextButton(
                                                onPressed: () => Navigator.pop(ctx),
                                                child: const Text('حسناً'),
                                              ),
                                            ],
                                          ),
                                        );
                                        return;
                                      }

                                      final bool? confirm = await showDialog<bool>(
                                        context: context,
                                        builder: (ctx) => AlertDialog(
                                          title: const Text('تأكيد حذف عنصر الفحص'),
                                          content: Text('هل أنت متأكد من حذف العنصر "${item['field_name']}" من هذا التحليل؟'),
                                          actions: [
                                            TextButton(
                                              onPressed: () => Navigator.pop(ctx, false),
                                              child: const Text('إلغاء'),
                                            ),
                                            TextButton(
                                              onPressed: () => Navigator.pop(ctx, true),
                                              child: const Text('حذف', style: TextStyle(color: Colors.red)),
                                            ),
                                          ],
                                        ),
                                      );

                                      if (confirm == true) {
                                        try {
                                          await testService.deleteTestField(item['id'] as int);
                                          await AuditService().logAction(
                                            action: 'حذف عنصر تحليل: ${item['field_name']} من التحليل ${test.name}',
                                            dataType: 'Tests',
                                            userName: _currentUsername,
                                          );
                                          final updated = await testService.getTestFields(test.id!);
                                          setDialogState(() {
                                            fields = updated;
                                          });
                                        } catch (e) {
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(content: Text('تعذر حذف العنصر: $e')),
                                            );
                                          }
                                        }
                                      }
                                    },
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('إغلاق'),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddEditFieldSubDialog({
    required int testId,
    Map<String, dynamic>? field,
    required VoidCallback onSaved,
  }) {
    final nameCtrl = TextEditingController(text: field?['field_name']?.toString() ?? '');
    final unitCtrl = TextEditingController(text: field?['unit']?.toString() ?? '');
    final rangeCtrl = TextEditingController(text: field?['default_range']?.toString() ?? '');

    showDialog(
      context: context,
      builder: (subCtx) => AlertDialog(
        title: Text(field == null ? 'إضافة عنصر للتحليل' : 'تعديل عنصر التحليل'),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'اسم العنصر (Field Name)*',
                  hintText: 'e.g. Hemoglobin, WBC, Color',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: unitCtrl,
                decoration: const InputDecoration(
                  labelText: 'الوحدة (Unit)',
                  hintText: 'e.g. g/dL, /cumm, ng/mL',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: rangeCtrl,
                decoration: const InputDecoration(
                  labelText: 'المعدل الطبيعي (Default Range)',
                  hintText: 'e.g. 12.0 - 16.0, Negative',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(subCtx);
            },
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () async {
              final name = nameCtrl.text.trim();
              if (name.isEmpty) return;
              final unit = unitCtrl.text.trim().isEmpty ? null : unitCtrl.text.trim();
              final range = rangeCtrl.text.trim().isEmpty ? null : rangeCtrl.text.trim();

              final testService = TestService();
              if (field == null) {
                await testService.addTestField(testId, name, unit, range);
              } else {
                await testService.updateTestField(field['id'] as int, name, unit, range);
              }

              if (subCtx.mounted) {
                Navigator.pop(subCtx);
              }
              onSaved();
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    ).whenComplete(() {
      nameCtrl.dispose();
      unitCtrl.dispose();
      rangeCtrl.dispose();
    });
  }

  void _showAddEditDoctorDialog({DoctorModel? doctor}) {
    final nameController = TextEditingController(text: doctor?.name);

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(doctor == null ? 'إضافة طبيب جديد' : 'تعديل اسم الطبيب'),
        content: TextField(
          controller: nameController,
          decoration: const InputDecoration(labelText: 'اسم الطبيب'),
          textDirection: TextDirection.rtl,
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
              final name = ArabicUtils.stripDirectionalMarks(nameController.text.trim());
              if (name.isNotEmpty) {
                if (doctor == null) {
                  await DoctorService().addDoctor(name);
                  await AuditService().logAction(
                    action: 'إضافة طبيب: $name',
                    dataType: 'Doctors',
                    userName: _currentUsername,
                  );
                } else {
                  await DoctorService().updateDoctor(doctor.id!, name);
                  await AuditService().logAction(
                    action: 'تعديل طبيب: ${doctor.name} -> $name',
                    dataType: 'Doctors',
                    userName: _currentUsername,
                  );
                }
                if (dialogContext.mounted) {
                  Navigator.pop(dialogContext);
                }
                if (!mounted) return;
                _refreshFutures();
                setState(() {});
              }
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    ).whenComplete(() {
      nameController.dispose();
    });
  }

  void _confirmDeleteDoctor(DoctorModel doctor) async {
    final isUsed = await DoctorService().isDoctorUsed(doctor.id!);
    if (!mounted) return;

    if (isUsed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('لا يمكن حذف هذا الطبيب لأنه مرتبط بسجلات مرضى.'),
        ),
      );
    } else {
      showDialog(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('تأكيد الحذف'),
          content: Text('هل أنت متأكد من حذف الطبيب "${doctor.name}"؟'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('إلغاء'),
            ),
            TextButton(
              onPressed: () async {
                await DoctorService().deleteDoctor(doctor.id!);
                await AuditService().logAction(
                  action: 'حذف طبيب: ${doctor.name}',
                  dataType: 'Doctors',
                  userName: _currentUsername,
                );
                if (dialogContext.mounted) {
                  Navigator.pop(dialogContext);
                }
                if (!mounted) return;
                _refreshFutures();
                setState(() {});
              },
              child: const Text('حذف', style: TextStyle(color: Colors.red)),
            ),
          ],
        ),
      );
    }
  }

  // --- Image Picking ---
  Future<void> _pickImage(String settingKey) async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.image,
    );

    if (result != null && result.files.single.path != null) {
      String sourcePath = result.files.single.path!;
      try {
        String persistedPath = await SettingsScreen.copyImageToAppStorage(sourcePath);
        await SettingsService().saveSetting(settingKey, persistedPath);
        await AuditService().logAction(
          action: 'تغيير صورة $settingKey',
          dataType: 'Settings',
          userName: _currentUsername,
        );
        if (!mounted) return;
        _refreshFutures();
        setState(() {});
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر حفظ صورة الشعار: $e')),
        );
      }
    }
  }

  // --- Helper Widgets ---

  Widget _buildPosDropdown(
    String label,
    String value,
    Function(String?) onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          const SizedBox(width: 16),
          Expanded(
            flex: 2,
            child: DropdownButtonFormField<String>(
              initialValue: value,
              items: const [
                DropdownMenuItem(value: 'top_right', child: Text('أعلى يمين')),
                DropdownMenuItem(value: 'top_center', child: Text('أعلى وسط')),
                DropdownMenuItem(value: 'top_left', child: Text('أعلى يسار')),
                DropdownMenuItem(
                  value: 'bottom_right',
                  child: Text('أسفل يمين'),
                ),
                DropdownMenuItem(
                  value: 'bottom_center',
                  child: Text('أسفل وسط'),
                ),
                DropdownMenuItem(
                  value: 'bottom_left',
                  child: Text('أسفل يسار'),
                ),
              ],
              onChanged: onChanged,
              decoration: const InputDecoration(
                isDense: true,
                border: OutlineInputBorder(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- Users Dialogs ---
  void _showAddEditUserDialog({UserModel? user}) {
    final appProvider = Provider.of<AppProvider>(context, listen: false);
    final currentUsername = appProvider.currentUser?.username ?? '';
    final currentUserId = appProvider.currentUser?.id;
    final isRootAdmin = user?.username.toLowerCase() == 'admin';
    final isCurrentAdminTheRootAdmin = currentUsername.toLowerCase() == 'admin';

    final usernameController = TextEditingController(text: user?.username);
    final passwordController = TextEditingController();
    String role = user?.role ?? 'user';

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContextInternal, setDialogState) {
          return AlertDialog(
            title: Text(user == null ? 'إضافة مستخدم جديد' : 'تعديل مستخدم: ${user.username}'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: usernameController,
                    readOnly: user != null, // Read-only if editing
                    decoration: const InputDecoration(
                      labelText: 'اسم المستخدم',
                    ),
                  ),
                  if (!isRootAdmin || isCurrentAdminTheRootAdmin) ...[
                    TextField(
                      controller: passwordController,
                      decoration: InputDecoration(
                        labelText: user == null
                            ? 'كلمة المرور'
                            : 'كلمة المرور الجديدة (اختياري)',
                      ),
                      obscureText: true,
                    ),
                  ] else ...[
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8.0),
                      child: Text(
                        'لا يمكن تعديل كلمة مرور المشرف الرئيسي إلا عبر حسابه مباشرة.',
                        style: TextStyle(color: Colors.grey, fontSize: 13),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  InputDecorator(
                    decoration: const InputDecoration(labelText: 'الصلاحية'),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: role,
                        isDense: true,
                        items: [
                          const DropdownMenuItem(
                            value: 'admin',
                            child: Text('Admin'),
                          ),
                          if (!isRootAdmin)
                            const DropdownMenuItem(value: 'user', child: Text('User')),
                        ],
                        onChanged: isRootAdmin
                            ? null
                            : (val) {
                                if (val != null) {
                                  setDialogState(() => role = val);
                                }
                              },
                      ),
                    ),
                  ),
                  if (user != null) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.lock_open, color: Colors.orange),
                      label: const Text('إلغاء القفل الأمني وإعادة تعيين المحاولات'),
                      onPressed: () async {
                        final appProvider = Provider.of<AppProvider>(context, listen: false);
                        final activeAdmin = appProvider.currentUser?.username ?? 'Admin';
                        await UserService.clearLockout(
                          user.username,
                          performedByUsername: activeAdmin,
                        );
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext);
                        }
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('تم إلغاء قفل حساب "${user.username}" بنجاح'),
                            backgroundColor: Colors.green,
                          ),
                        );
                        _refreshFutures();
                        setState(() {});
                      },
                    ),
                  ],
                ],
              ),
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
                  if (usernameController.text.trim().isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('اسم المستخدم مطلوب')),
                    );
                    return;
                  }

                  final pwd = passwordController.text;
                  if (user == null || pwd.isNotEmpty) {
                    final complexityError = ClinicalUtils.validatePasswordComplexity(pwd);
                    if (complexityError != null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(complexityError)),
                      );
                      return;
                    }
                  }

                  try {
                    if (user == null) {
                      await UserService().addUser(
                        UserModel(
                          username: usernameController.text.trim(),
                          password: passwordController.text,
                          role: role,
                          fullName: usernameController.text.trim(),
                        ),
                        currentUserId: currentUserId,
                        currentUsername: currentUsername,
                      );
                    } else {
                      await UserService().updateUser(
                        UserModel(
                          id: user.id,
                          username: usernameController.text.trim(),
                          password: passwordController.text.isEmpty
                              ? ''
                              : passwordController.text,
                          role: role,
                          fullName: user.fullName,
                          forcePasswordChange: user.forcePasswordChange,
                        ),
                        isPasswordAlreadyHashed: passwordController.text.isEmpty,
                        currentUserId: currentUserId,
                        currentUsername: currentUsername,
                      );
                    }
                    if (dialogContext.mounted) {
                      Navigator.pop(dialogContext);
                    }
                    if (!mounted) return;
                    _refreshFutures();
                    setState(() {});
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(user == null ? 'تمت إضافة المستخدم بنجاح' : 'تم تعديل المستخدم بنجاح')),
                    );
                  } catch (e) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
                    );
                  }
                },
                child: const Text('حفظ'),
              ),
            ],
          );
        },
      ),
    ).whenComplete(() {
      usernameController.dispose();
      passwordController.dispose();
    });
  }

  void _confirmUnlockUser(UserModel user) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.lock_open, color: Colors.orange.shade800),
            const SizedBox(width: 8),
            const Text('إلغاء قفل الحساب'),
          ],
        ),
        content: Text(
          'هل أنت متأكد من إلغاء القفل الأمني لحساب المستخدم "${user.username}" وإعادة تمكينه من تسجيل الدخول فوراً؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange.shade800,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              final appProvider = Provider.of<AppProvider>(context, listen: false);
              final activeAdmin = appProvider.currentUser?.username ?? 'Admin';

              await UserService.clearLockout(
                user.username,
                performedByUsername: activeAdmin,
              );

              if (dialogContext.mounted) {
                Navigator.pop(dialogContext);
              }

              if (!mounted) return;

              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('تم إلغاء قفل حساب "${user.username}" بنجاح'),
                  backgroundColor: Colors.green,
                ),
              );

              _refreshFutures();
              setState(() {});
            },
            child: const Text('إلغاء القفل'),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteUser(UserModel user) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تأكيد الحذف'),
        content: Text('هل أنت متأكد من حذف المستخدم "${user.username}"؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () async {
              final appProvider = Provider.of<AppProvider>(context, listen: false);
              final currentUserId = appProvider.currentUser?.id;
              final currentUsername = appProvider.currentUser?.username;

              final success = await UserService().deleteUser(
                user.id!,
                currentUserId: currentUserId,
                currentUsername: currentUsername,
              );

              if (dialogContext.mounted) {
                Navigator.pop(dialogContext);
              }

              if (!mounted) return;

              if (success) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('تم حذف المستخدم بنجاح')),
                );
                _refreshFutures();
                setState(() {});
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('لا يمكن حذف هذا المستخدم (المشرف الرئيسي admin أو المسؤول الوحيد أو الحساب النشط)'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            child: const Text('حذف', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}
