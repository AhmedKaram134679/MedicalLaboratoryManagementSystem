import 'package:flutter/material.dart';
import '../../core/localization/app_localizations.dart';
import '../../models/report_model.dart';
import '../../utils/arabic_utils.dart';
import '../../utils/report_date_formatter.dart';

class ReportFilterBar extends StatefulWidget {
  final Function(
    ReportType? type,
    ReportStatus? status,
    DateTime? startDate,
    DateTime? endDate,
    int? doctorId,
    int? testId,
  )
  onFilterChanged;

  final List<Map<String, dynamic>> doctors;
  final List<Map<String, dynamic>> tests;

  const ReportFilterBar({
    super.key,
    required this.onFilterChanged,
    required this.doctors,
    required this.tests,
  });

  /// Validates whether the given start date and end date constitute a valid boundary range (start <= end).
  static bool isValidDateRange(DateTime? start, DateTime? end) {
    if (start == null || end == null) return true;
    final startDay = DateTime(start.year, start.month, start.day);
    final endDay = DateTime(end.year, end.month, end.day);
    return !startDay.isAfter(endDay);
  }

  /// Formats a [DateTime] into a fixed-width zero-padded 'yyyy-MM-dd' string.
  static String formatDate(DateTime? date, {String placeholder = ''}) {
    if (date == null) return placeholder;
    return ReportDateFormatter.formatDate(date);
  }

  @override
  State<ReportFilterBar> createState() => _ReportFilterBarState();
}

class _ReportFilterBarState extends State<ReportFilterBar> {
  bool _isExpanded = false;
  ReportType? _selectedType;
  ReportStatus? _selectedStatus;
  DateTime? _startDate;
  DateTime? _endDate;
  int? _selectedDoctorId;
  int? _selectedTestId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('ar'));
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.filter_list),
            title: Text(l10n.filterResults),
            trailing: IconButton(
              icon: Icon(_isExpanded ? Icons.expand_less : Icons.expand_more),
              onPressed: () => setState(() => _isExpanded = !_isExpanded),
            ),
          ),
          if (_isExpanded)
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<ReportType>(
                          decoration: InputDecoration(
                            labelText: l10n.reportType,
                            border: const OutlineInputBorder(),
                            prefixIcon: const Icon(Icons.category),
                          ),
                          initialValue: _selectedType,
                          items: [
                            DropdownMenuItem(value: null, child: Text(l10n.all)),
                            DropdownMenuItem(
                              value: ReportType.inventory,
                              child: Text(l10n.inventory),
                            ),
                            DropdownMenuItem(
                              value: ReportType.financial,
                              child: Text(l10n.financial),
                            ),
                            DropdownMenuItem(
                              value: ReportType.tests,
                              child: Text(l10n.tests),
                            ),
                            DropdownMenuItem(
                              value: ReportType.daily,
                              child: Text(l10n.daily),
                            ),
                            DropdownMenuItem(
                              value: ReportType.monthly,
                              child: Text(l10n.monthly),
                            ),
                          ],
                          onChanged: (value) {
                            setState(() => _selectedType = value);
                            _applyFilters();
                          },
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: DropdownButtonFormField<ReportStatus>(
                          decoration: InputDecoration(
                            labelText: l10n.reportStatus,
                            border: const OutlineInputBorder(),
                            prefixIcon: const Icon(Icons.info_outline),
                          ),
                          initialValue: _selectedStatus,
                          items: [
                            DropdownMenuItem(value: null, child: Text(l10n.all)),
                            DropdownMenuItem(
                              value: ReportStatus.draft,
                              child: Text(l10n.draft),
                            ),
                            DropdownMenuItem(
                              value: ReportStatus.ready,
                              child: Text(l10n.ready),
                            ),
                            DropdownMenuItem(
                              value: ReportStatus.approved,
                              child: Text(l10n.approved),
                            ),
                            DropdownMenuItem(
                              value: ReportStatus.rejected,
                              child: Text(l10n.rejected),
                            ),
                          ],
                          onChanged: (value) {
                            setState(() => _selectedStatus = value);
                            _applyFilters();
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          decoration: InputDecoration(
                            labelText: l10n.referredDoctor,
                            border: const OutlineInputBorder(),
                            prefixIcon: const Icon(Icons.person),
                          ),
                          initialValue: _selectedDoctorId,
                          items: [
                            DropdownMenuItem(
                              value: null,
                              child: Text(l10n.allDoctors),
                            ),
                            ...widget.doctors.map(
                              (d) => DropdownMenuItem(
                                value: d['id'] as int,
                                child: Text(ArabicUtils.formatDoctorName(d['name'])),
                              ),
                            ),
                          ],
                          onChanged: (value) {
                            setState(() => _selectedDoctorId = value);
                            _applyFilters();
                          },
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          decoration: InputDecoration(
                            labelText: l10n.tests,
                            border: const OutlineInputBorder(),
                            prefixIcon: const Icon(Icons.science),
                          ),
                          initialValue: _selectedTestId,
                          items: [
                            DropdownMenuItem(
                              value: null,
                              child: Text(l10n.allTests),
                            ),
                            ...widget.tests.map(
                              (t) => DropdownMenuItem(
                                value: t['id'] as int,
                                child: Text(t['name']),
                              ),
                            ),
                          ],
                          onChanged: (value) {
                            setState(() => _selectedTestId = value);
                            _applyFilters();
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // Date Range Filter
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _startDate ?? (_endDate ?? DateTime.now()),
                              firstDate: DateTime(2000),
                              lastDate: _endDate ?? DateTime(2100),
                            );
                            if (picked != null) {
                              if (_endDate != null && picked.isAfter(_endDate!)) {
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(l10n.startDateAfterEndDate),
                                    backgroundColor: Theme.of(context).colorScheme.error,
                                  ),
                                );
                                return;
                              }
                              if (!mounted) return;
                              setState(() => _startDate = picked);
                              _applyFilters();
                            }
                          },
                          icon: const Icon(Icons.date_range),
                          label: Text(
                            _startDate == null
                                ? l10n.startDate
                                : ReportFilterBar.formatDate(_startDate),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _endDate ?? (_startDate ?? DateTime.now()),
                              firstDate: _startDate ?? DateTime(2000),
                              lastDate: DateTime(2100),
                            );
                            if (picked != null) {
                              if (_startDate != null && picked.isBefore(_startDate!)) {
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(l10n.endDateBeforeStartDate),
                                    backgroundColor: Theme.of(context).colorScheme.error,
                                  ),
                                );
                                return;
                              }
                              if (!mounted) return;
                              setState(() => _endDate = picked);
                              _applyFilters();
                            }
                          },
                          icon: const Icon(Icons.date_range),
                          label: Text(
                            _endDate == null
                                ? l10n.endDate
                                : ReportFilterBar.formatDate(_endDate),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // Reset Button
                  TextButton.icon(
                    onPressed: () {
                      setState(() {
                        _selectedType = null;
                        _selectedStatus = null;
                        _startDate = null;
                        _endDate = null;
                        _selectedDoctorId = null;
                        _selectedTestId = null;
                      });
                      _applyFilters();
                    },
                    icon: const Icon(Icons.clear_all),
                    label: Text(l10n.resetFilters),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  void _applyFilters() {
    widget.onFilterChanged(
      _selectedType,
      _selectedStatus,
      _startDate,
      _endDate,
      _selectedDoctorId,
      _selectedTestId,
    );
  }
}
