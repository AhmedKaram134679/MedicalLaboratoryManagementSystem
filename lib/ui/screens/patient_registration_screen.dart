import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/localization/app_localizations.dart';
import '../../providers/app_provider.dart';
import '../../models/patient_model.dart';
import '../../models/test_metadata_model.dart';
import '../../utils/clinical_utils.dart';
import '../../utils/arabic_utils.dart';
import '../../services/patient_service.dart';
import '../../services/test_service.dart';
import 'package:printing/printing.dart';
import '../../services/pdf_service.dart';
import '../../models/doctor_model.dart';
import '../../services/doctor_service.dart';
import '../../services/app_log.dart';


AppLocalizations _l10n(BuildContext context) =>
    AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('ar'));

class PatientRegistrationScreen extends StatefulWidget {
  final int? editPatientId;
  final Function(int)? onNavigate;
  const PatientRegistrationScreen({super.key, this.editPatientId, this.onNavigate});

  static String? validatePhoneNumber(String? value, {AppLocalizations? l10n}) {
    if (value == null || value.trim().isEmpty) {
      return null; // Phone is optional in patient registration
    }
    final trimmed = value.trim();
    // Allow digits and optional leading '+'
    final phoneRegex = RegExp(r'^\+?[0-9]{7,15}$');
    if (!phoneRegex.hasMatch(trimmed)) {
      return (l10n ?? lookupAppLocalizations(const Locale('en'))).invalidPhoneNumberError;
    }
    return null;
  }

  @override
  State<PatientRegistrationScreen> createState() =>
      _PatientRegistrationScreenState();
}

class _PatientRegistrationScreenState extends State<PatientRegistrationScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _fileNoController = TextEditingController();
  final _ageController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _discountController = TextEditingController(text: '0');
  final _paidController = TextEditingController(text: '0');
  final _newDoctorController = TextEditingController();

  String _gender = 'Male';
  bool _isWhatsapp = false;
  int _nextDailyId = 1;

  List<DoctorModel> _doctors = [];
  int? _selectedDoctorId;
  bool _isAddingNewDoctor = false;

  List<TestMetadataModel> _availableTests = [];
  List<TestMetadataModel?> _selectedTests = [
    null,
    null,
    null,
  ]; // Default 3 slots slots as requested

  double _total = 0;

  final _notesController = TextEditingController();
  bool _isPrintingReceipt = true;

  String get _safeGender {
    if (_gender == 'Male' || _gender == 'Female') return _gender;
    return 'Male';
  }

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _fileNoController.dispose();
    _ageController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _discountController.dispose();
    _paidController.dispose();
    _newDoctorController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  static String? validatePhoneNumber(String? value, {AppLocalizations? l10n}) =>
      PatientRegistrationScreen.validatePhoneNumber(value, l10n: l10n);

  void _loadInitialData() async {
    await _loadTests(); // Await to ensure tests are loaded before setting selected
    if (!mounted) return;
    _loadDoctors();

    if (widget.editPatientId != null) {
      _loadPatientForEdit(widget.editPatientId!);
    } else {
      _loadNextDailyId();
    }
  }

  Future<void> _loadTests() async {
    final tests = await TestService().getAllTests();
    if (!mounted) return;
    setState(() => _availableTests = tests);
  }

  void _loadPatientForEdit(int id) async {
    final patient = await PatientService().getPatient(id);
    if (!mounted || patient == null) return;

    final patientTests = await PatientService().getPatientTests(id);
    if (!mounted) return;

    // Populate tests
    List<TestMetadataModel?> loadedTests = [];
    for (var pt in patientTests) {
      try {
        var meta = _availableTests.firstWhere((t) => t.id == pt['test_id']);
        loadedTests.add(meta);
      } catch (e) {
        // Test might be disabled or deleted
      }
    }

    // Pad to 3
    while (loadedTests.length < 3) {
      loadedTests.add(null);
    }

    double totalDiscount = 0;
    double totalPaid = 0;
    for (var pt in patientTests) {
      totalDiscount += (pt['discount'] as num).toDouble();
      totalPaid += (pt['paid'] as num).toDouble();
    }

    double sum = 0;
    for (var test in loadedTests) {
      if (test != null) sum += test.price;
    }

    if (!mounted) return;

    setState(() {
      _nextDailyId = patient.dailyId;
      _nameController.text = patient.name;
      _fileNoController.text = patient.fileNo ?? '';
      _ageController.text = (patient.age != null && patient.age! > 0) ? patient.age.toString() : '';

      // Normalize gender value
      String dbGender = patient.gender.trim();
      if (dbGender == 'ذكر' || dbGender == 'Male') {
        _gender = 'Male';
      } else if (dbGender == 'أنثى' || dbGender == 'Female') {
        _gender = 'Female';
      } else {
        _gender = 'Male'; // Default fallback
      }

      _phoneController.text = patient.phone ?? '';
      _addressController.text = patient.address ?? '';
      _isWhatsapp = patient.isWhatsapp;
      _selectedDoctorId = patient.doctorId;
      _notesController.text = patient.notes ?? '';

      _selectedTests = loadedTests;
      _total = sum;
      _discountController.text = totalDiscount.toString();
      _paidController.text = totalPaid.toString();
    });
  }

  void _loadDoctors() async {
    final doctors = await DoctorService().getAllDoctors();
    if (!mounted) return;
    setState(() => _doctors = doctors);
  }

  void _loadNextDailyId() async {
    final id = await PatientService().getNextDailyId();
    if (!mounted) return;
    setState(() => _nextDailyId = id);
  }

  void _calculateTotal() {
    double sum = 0;
    for (var test in _selectedTests) {
      if (test != null) sum += test.price;
    }
    setState(() => _total = sum);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final parsedDiscount = double.tryParse(_discountController.text.trim());
    final discount = (parsedDiscount != null && parsedDiscount >= 0) ? parsedDiscount : 0.0;
    final netTotal = max(_total - discount, 0.0);
    final parsedPaid = double.tryParse(_paidController.text.trim());
    final paid = (parsedPaid != null && parsedPaid >= 0) ? parsedPaid : 0.0;
    final remaining = max(netTotal - paid, 0.0);
    final overpayment = max(paid - netTotal, 0.0);

    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _l10n(context).registration,
                  style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 32),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 2,
                      child: Column(
                        children: [
                          _buildPatientInfoCard(),
                          const SizedBox(height: 24),
                          _buildTestsCard(),
                        ],
                      ),
                    ),
                    const SizedBox(width: 24),
                    Expanded(
                      flex: 1,
                      child: _buildBillingCard(
                        discount,
                        netTotal,
                        paid,
                        remaining,
                        overpayment: overpayment,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPatientInfoCard() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _l10n(context).basicInfoSection,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    initialValue: _nextDailyId.toString(),
                    key: Key('daily_id_$_nextDailyId'),
                    readOnly: true,
                    decoration: InputDecoration(
                      labelText: AppLocalizations.of(context)?.patientDailyId ?? 'Patient ID (Daily)',
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.tag),
                      fillColor: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: TextFormField(
                    controller: _nameController,
                    decoration: InputDecoration(
                      labelText: _l10n(context).patientNameLabel,
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.person),
                    ),
                    validator: (v) => v!.isEmpty ? _l10n(context).pleaseEnterNameError : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _fileNoController,
              decoration: InputDecoration(
                                labelText: _l10n(context).fileNoOptionalLabel,
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.description_outlined),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _ageController,
                    decoration: InputDecoration(
                      labelText: _l10n(context).ageLabel,
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.calendar_today),
                    ),
                    keyboardType: TextInputType.number,
                    validator: (v) {
                      if (v != null && v.trim().isNotEmpty) {
                        final parsed = int.tryParse(v.trim());
                        if (parsed == null || parsed < 0 || parsed > 150) {
                          return _l10n(context).invalidAgeRangeError;
                        }
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _safeGender,
                    decoration: InputDecoration(
                      labelText: _l10n(context).typeLabel,
                      border: const OutlineInputBorder(),
                    ),
                    items: [
                      DropdownMenuItem(
                        value: 'Male',
                        child: Text(_l10n(context).maleWithArabic),
                      ),
                      DropdownMenuItem(
                        value: 'Female',
                        child: Text(_l10n(context).femaleWithArabic),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _gender = v);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int?>(
                    initialValue: _selectedDoctorId,
                    decoration: InputDecoration(
                      labelText: _l10n(context).referringDoctorLabel,
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.medical_services_outlined),
                    ),
                    isExpanded: true,
                    items: [
                      DropdownMenuItem(value: null, child: Text(_l10n(context).noneLabel)),
                      ..._doctors.map(
                        (d) =>
                            DropdownMenuItem(value: d.id, child: Text(ArabicUtils.formatDoctorName(d.name))),
                      ),
                      DropdownMenuItem(
                        value: -1,
                        child: Row(
                          children: [
                            const Icon(Icons.add, size: 18),
                            const SizedBox(width: 8),
                            Text(_l10n(context).addNewDoctor),
                          ],
                        ),
                      ),
                    ],
                    onChanged: (v) {
                      if (v == -1) {
                        setState(() {
                          _isAddingNewDoctor = true;
                          _selectedDoctorId = null;
                        });
                      } else {
                        setState(() {
                          _isAddingNewDoctor = false;
                          _selectedDoctorId = v;
                        });
                      }
                    },
                  ),
                ),
                if (_isAddingNewDoctor) ...[
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextFormField(
                      controller: _newDoctorController,
                      decoration: InputDecoration(
                        labelText: _l10n(context).newDoctorName,
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: Icon(Icons.check, color: Theme.of(context).colorScheme.secondary),
                          onPressed: () async {
                            if (_newDoctorController.text.isNotEmpty) {
                              final id = await DoctorService().addDoctor(
                                ArabicUtils.stripDirectionalMarks(_newDoctorController.text.trim()),
                              );
                              if (!mounted) return;
                              _loadDoctors();
                              setState(() {
                                _selectedDoctorId = id;
                                _isAddingNewDoctor = false;
                                _newDoctorController.clear();
                              });
                            }
                          },
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _phoneController,
              decoration: InputDecoration(
                labelText: _l10n(context).phoneNumber,
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.phone),
              ),
              keyboardType: TextInputType.phone,
              validator: (v) => validatePhoneNumber(v, l10n: _l10n(context)),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _addressController,
              decoration: InputDecoration(
                labelText: _l10n(context).addressWithEnglish,
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.location_on_outlined),
              ),
            ),
            const SizedBox(height: 8),
            CheckboxListTile(
              title: Text(_l10n(context).whatsappNumberQuestion),
              value: _isWhatsapp,
              onChanged: (v) => setState(() => _isWhatsapp = v!),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _notesController,
              decoration: InputDecoration(
                labelText: _l10n(context).clinicalNotesLabel,
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.note_alt_outlined),
                alignLabelWithHint: true,
              ),
              maxLines: 3,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTestsCard() {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _l10n(context).requestedTestsLabel,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 20),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _selectedTests.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                return Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: DropdownButtonFormField<TestMetadataModel>(
                        initialValue: _selectedTests[index],
                        decoration: InputDecoration(
                          labelText: _l10n(context).testNumberLabel(index + 1),
                          border: const OutlineInputBorder(),
                        ),
                        items: _availableTests
                            .map(
                              (t) => DropdownMenuItem(
                                value: t,
                                child: Text(t.name),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          setState(() => _selectedTests[index] = v);
                          _calculateTotal();
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 1,
                      child: TextFormField(
                        initialValue:
                            _selectedTests[index]?.price.toString() ?? '0',
                        key: Key('price_${_selectedTests[index]?.id}_$index'),
                        readOnly: true,
                        decoration: InputDecoration(
                          labelText: _l10n(context).priceLabel,
                          border: const OutlineInputBorder(),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.error),
                      onPressed: () => setState(() {
                        _selectedTests.removeAt(index);
                        _calculateTotal();
                      }),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 24),
            Center(
              child: ElevatedButton.icon(
                onPressed: () => setState(() => _selectedTests.add(null)),
                icon: const Icon(Icons.add),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 16,
                  ),
                ),
                label: Text(_l10n(context).addTestAction),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBillingCard(
    double discount,
    double netTotal,
    double paid,
    double remaining, {
    double overpayment = 0.0,
  }) {
    return Card(
      elevation: 0,
      color: Theme.of(context).primaryColor.withAlpha(
        (255 * 0.05).round(),
      ), // Changed from withOpacity to withAlpha
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: Theme.of(context).primaryColor.withAlpha(
            (255 * 0.2).round(),
          ), // Changed from withOpacity to withAlpha
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          children: [
            Text(_l10n(context).billingSummaryTitle, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 20),
            _buildSummaryRow(
              _l10n(context).testsTotalLabel,
              _total.toStringAsFixed(2),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _discountController,
              decoration: InputDecoration(
                labelText: _l10n(context).discount,
                border: const OutlineInputBorder(),
              ),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              validator: (v) {
                if (v != null && v.trim().isNotEmpty) {
                  final parsed = double.tryParse(v.trim());
                  if (parsed == null || parsed < 0) {
                    return _l10n(context).discountNonNegativeError;
                  }
                  if (parsed > _total) {
                    return _l10n(context).discountExceedsTotalError(_total.toStringAsFixed(2));
                  }
                }
                return null;
              },
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            _buildSummaryRow(
              _l10n(context).netTotalLabel,
              netTotal.toStringAsFixed(2),
              isBold: true,
            ),
            const Divider(height: 32),
            TextFormField(
              controller: _paidController,
              decoration: InputDecoration(
                labelText: _l10n(context).paid,
                border: const OutlineInputBorder(),
              ),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              validator: (v) {
                if (v != null && v.trim().isNotEmpty) {
                  final parsed = double.tryParse(v.trim());
                  if (parsed == null || parsed < 0) {
                    return _l10n(context).paidNonNegativeError;
                  }
                }
                return null;
              },
              onChanged: (_) => setState(() {}),
            ),
            const Divider(height: 32),
            _buildSummaryRow(
              _l10n(context).remaining,
              remaining > 0
                  ? _l10n(context).remainingDueValue(remaining.toStringAsFixed(2))
                  : overpayment > 0
                      ? _l10n(context).overpaymentRefundValue(overpayment.toStringAsFixed(2))
                      : _l10n(context).settledZeroValue,
              isBold: true,
              color: remaining > 0
                  ? Theme.of(context).colorScheme.error
                  : overpayment > 0
                      ? Theme.of(context).colorScheme.secondary
                      : Theme.of(context).colorScheme.onSurface,
            ),
            const SizedBox(height: 12),
            CheckboxListTile(
              title: Text(_l10n(context).printReceiptAction),
              value: _isPrintingReceipt,
              onChanged: (v) => setState(() => _isPrintingReceipt = v!),
              contentPadding: EdgeInsets.zero,
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _savePatient,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).primaryColor,
                  foregroundColor: Theme.of(context).colorScheme.onPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  _isPrintingReceipt
                      ? (widget.editPatientId != null
                            ? _l10n(context).updateAndPrintAction
                            : _l10n(context).saveAndPrintAction)
                      : (widget.editPatientId != null
                            ? _l10n(context).updateDataAction
                            : _l10n(context).saveAndRegisterAction),
                  style: const TextStyle(fontSize: 18),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _savePatient() async {
    if (_formKey.currentState!.validate()) {
      if (_selectedTests.where((t) => t != null).isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_l10n(context).selectAtLeastOneTest)),
        );
        return;
      }

      final ageText = _ageController.text.trim();
      int? parsedAge;
      if (ageText.isNotEmpty) {
        parsedAge = int.tryParse(ageText);
        if (parsedAge == null || parsedAge < 0 || parsedAge > 150) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(_l10n(context).enterValidAgeRange)),
          );
          return;
        }
      }

      final patient = PatientModel(
        id: widget.editPatientId, // Keep ID if editing
        dailyId: _nextDailyId,
        fileNo: _fileNoController.text.isEmpty ? null : _fileNoController.text,
        name: _nameController.text,
        age: parsedAge,
        gender: _gender,
        phone: _phoneController.text,
        address: _addressController.text.isEmpty ? null : _addressController.text,
        isWhatsapp: _isWhatsapp,
        doctorId: _selectedDoctorId,
        notes: _notesController.text.isEmpty ? null : _notesController.text,
        createdAt: DateTime.now(),
      );

      final currentUsername = Provider.of<AppProvider>(context, listen: false).currentUser?.username;

      try {
        // Prepare tests for Sync
        List<Map<String, dynamic>> testsToSync = [];

        final parsedDiscount = double.tryParse(_discountController.text.trim());
        final double rawDiscount = (parsedDiscount != null && parsedDiscount >= 0) ? parsedDiscount : 0.0;
        final double globalDiscount = _total > 0 ? rawDiscount.clamp(0.0, _total) : 0.0;
        final parsedPaid = double.tryParse(_paidController.text.trim());
        final double globalPaid = (parsedPaid != null && parsedPaid >= 0) ? parsedPaid : 0.0;

        final validTests = _selectedTests.whereType<TestMetadataModel>().toList();
        final distributed = ClinicalUtils.distributeFinancials(
          prices: validTests.map((t) => t.price).toList(),
          total: _total,
          globalDiscount: globalDiscount,
          globalPaid: globalPaid,
        );

        for (int i = 0; i < validTests.length; i++) {
          final test = validTests[i];
          final dist = distributed[i];
          testsToSync.add({
            'test_id': test.id,
            'total_price': dist['price'],
            'discount': dist['discount'],
            'paid': dist['paid'],
          });
        }

        // Check if modifying tests will delete existing entered results
        if (widget.editPatientId != null) {
          final newTestIds = testsToSync.map((t) => t['test_id'] as int).toList();
          final activeResultsCount = await PatientService().countActiveResultsForRemovedTests(
            widget.editPatientId!,
            newTestIds,
          );
          if (activeResultsCount > 0) {
            if (!mounted) return;
            final bool? proceed = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, color: Theme.of(context).colorScheme.tertiary),
                    const SizedBox(width: 8),
                    Text(_l10n(context).confirmModifyTests),
                  ],
                ),
                content: Text(
                  _l10n(context).confirmRemoveTestsWithResults(activeResultsCount),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: Text(_l10n(context).cancel),
                  ),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
                    child: Text(_l10n(context).yesDeleteAndContinue),
                  ),
                ],
              ),
            );
            if (proceed != true) return;
          }
        }

        // Save patient and sync tests in ONE single atomic transaction
        int patientId;
        if (widget.editPatientId != null) {
          final old = await PatientService().getPatient(widget.editPatientId!);
          if (!mounted) return;
          final ageText = _ageController.text.trim();
          final parsedAge = ageText.isNotEmpty ? int.tryParse(ageText) : null;
          final updatedPatient = PatientModel(
            id: old!.id,
            dailyId: old.dailyId,
            fileNo: _fileNoController.text.isEmpty
                ? null
                : _fileNoController.text,
            name: _nameController.text,
            age: parsedAge,
            gender: _gender,
            phone: _phoneController.text,
            address: _addressController.text.isEmpty ? null : _addressController.text,
            isWhatsapp: _isWhatsapp,
            doctorId: _selectedDoctorId,
            notes: _notesController.text.isEmpty ? null : _notesController.text,
            createdAt: old.createdAt,
          );
          patientId = await PatientService().savePatientWithTests(updatedPatient, testsToSync);
        } else {
          patientId = await PatientService().savePatientWithTests(patient, testsToSync);
        }

        if (!mounted) return;

        if (_isPrintingReceipt) {
          // Call print service
          final parsedDiscount = double.tryParse(_discountController.text.trim());
          final double globalDiscount = (parsedDiscount != null && parsedDiscount >= 0) ? parsedDiscount : 0.0;
          final parsedPaid = double.tryParse(_paidController.text.trim());
          final double globalPaid = (parsedPaid != null && parsedPaid >= 0) ? parsedPaid : 0.0;
          double netTotal = max(_total - globalDiscount, 0.0);
          double remaining = max(netTotal - globalPaid, 0.0);

          List<Map<String, dynamic>> receiptTests = [];
          for (var t in _selectedTests) {
            if (t != null) {
              receiptTests.add({'name': t.name, 'price': t.price});
            }
          }

          try {
            // Re-fetch persisted patient from database to guarantee accurate persisted dailyId
            final persistedPatient = await PatientService().getPatient(patientId) ?? patient;

            String? doctorName;
            if (_selectedDoctorId != null) {
              try {
                doctorName = _doctors
                    .firstWhere((d) => d.id == _selectedDoctorId)
                    .name;
              } catch (e) {
                AppLog.warning('Referred doctor lookup fallback: $e');
              }
            }

            final pdfFile = await const PdfService().generateReceipt(
              patient: persistedPatient,
              selectedTests: receiptTests,
              total: _total,
              discount: globalDiscount,
              paid: globalPaid,
              remaining: remaining,
              referredDoctor: doctorName,
              updatedAt: persistedPatient.updatedAt,
              userName: currentUsername,
            );
            if (!mounted) return;

            await Printing.layoutPdf(
              onLayout: (format) => pdfFile.readAsBytes(),
              name: 'Receipt_${persistedPatient.dailyId}.pdf',
            );

            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(_l10n(context).savedAndPrinting)),
            );
          } catch (e) {
            AppLog.error('Printing error: $e');
            if (mounted) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(_l10n(context).printErrorWithDetails(e.toString()))));
            }
          }
        } else {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(_l10n(context).patientAndTestsSaved),
            ),
          );
        }

        if (widget.editPatientId != null) {
          if (widget.onNavigate != null) {
            widget.onNavigate!(1); // Navigate back to Patients Management tab
          } else if (Navigator.canPop(context)) {
            Navigator.pop(context);
          }
        } else {
          _resetForm();
        }
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(_l10n(context).saveErrorWithDetails(e.toString()))));
      }
    }
  }

  void _resetForm() {
    _formKey.currentState!.reset();
    _nameController.clear();
    _fileNoController.clear();
    _ageController.clear();
    _phoneController.clear();
    _discountController.text = '0';
    _paidController.text = '0';
    _newDoctorController.clear();
    setState(() {
      _gender = 'Male';
      _isWhatsapp = false;
      _selectedTests = [null, null, null];
      _selectedDoctorId = null;
      _isAddingNewDoctor = false;
      _total = 0;
      _notesController.clear();
      _isPrintingReceipt = true;
    });
    _loadNextDailyId();
  }

  Widget _buildSummaryRow(
    String label,
    String value, {
    bool isBold = false,
    Color? color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
              fontSize: isBold ? 18 : 14,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
