import 'dart:async';
import 'package:flutter/material.dart';
import '../../utils/service_localization.dart';
import '../../core/localization/app_localizations.dart';
import 'package:provider/provider.dart';
import '../../providers/app_provider.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:lab_managment_system/utils/report_date_formatter.dart';
import '../../utils/arabic_utils.dart';
import '../../models/report_model.dart';
import '../../services/report_service.dart';
import '../../services/statistics_service.dart';
import '../../services/database_service.dart';
import '../widgets/report_card.dart';
import '../widgets/report_filter_bar.dart';
import 'report_preview_screen.dart';


AppLocalizations _l10n(BuildContext context) =>
    AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('ar'));

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  /// Generates and persists a custom analytics report using the active session user.
  static Future<ReportModel> generateCustomReport({
    BuildContext? context,
    AppProvider? appProvider,
    String? currentUsername,
    required String title,
    required StatisticsService statsService,
    required ReportService reportService,
    DateTime? startDate,
    DateTime? endDate,
    int? doctorId,
    int? testId,
    String? generatedBy,
  }) async {
    final provider = appProvider ?? (context != null ? Provider.of<AppProvider>(context, listen: false) : null);
    final currentUser = provider?.currentUser;
    final username = currentUsername ?? currentUser?.username.trim();
    final fullName = currentUser?.fullName?.trim();
    final fallbackUser = (username != null && username.isNotEmpty)
        ? username
        : ((fullName != null && fullName.isNotEmpty) ? fullName : 'Admin');
    final effectiveGeneratedBy = generatedBy ?? fallbackUser;

    final start = startDate ?? DateTime.now().subtract(const Duration(days: 30));
    final end = endDate ?? DateTime.now();
    final stats = await statsService.getAnalyticsData(
      start: start,
      end: end,
      doctorId: doctorId,
      testId: testId,
    );

    final reportL10n = lookupAppLocalizations(const Locale('en'));
    final report = ReportModel(
      id: 'RPT-${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      type: ReportType.custom,
      generatedBy: effectiveGeneratedBy,
      generatedAt: DateTime.now(),
      status: ReportStatus.approved,
      metadata: {
        'start_date': ReportDateFormatter.formatDate(start),
        'end_date': ReportDateFormatter.formatDate(end),
        if (doctorId != null) 'doctor_id': doctorId.toString(),
        if (testId != null) 'test_id': testId.toString(),
      },
      columns: [
        ReportColumn(
          title: reportL10n.statementColumn,
          key: 'label',
          width: 200,
        ),
        ReportColumn(
          title: reportL10n.valueColumn,
          key: 'value',
          isNumeric: true,
        ),
      ],
      data: [
        {'label': reportL10n.totalPatientsLabel, 'value': stats['patientCount']},
        {'label': reportL10n.totalTestsLabel, 'value': stats['testTotal']},
        {'label': reportL10n.revenuesLabel, 'value': (stats['revenue'] as num?)?.toStringAsFixed(2) ?? '0.00'},
        {'label': reportL10n.collectedAmountsLabel, 'value': (stats['paid'] as num?)?.toStringAsFixed(2) ?? '0.00'},
        {'label': reportL10n.remainingDebtsLabel, 'value': (stats['remaining'] as num?)?.toStringAsFixed(2) ?? '0.00'},
        {'label': reportL10n.overpaidAmountsLabel, 'value': (stats['overpaid'] as num?)?.toStringAsFixed(2) ?? '0.00'},
      ],
      itemCount: 6,
    );

    await reportService.createReport(report);
    return report;
  }

  @override
  State<ReportsScreen> createState() => ReportsScreenState();
}

class ReportsScreenState extends State<ReportsScreen> {
  // Services
  final ReportService _reportService = ReportService();
  final StatisticsService _statsService = StatisticsService();

  // State
  List<ReportModel> _reports = [];
  bool _isLoading = true;
  String _searchQuery = '';
  ReportType? _filterType;
  ReportStatus? _filterStatus;
  DateTime? _filterStartDate;
  DateTime? _filterEndDate;
  int? _filterDoctorId;
  int? _filterTestId;

  List<Map<String, dynamic>> _doctors = [];
  List<Map<String, dynamic>> _testsMetadata = [];

  // Analytics State
  DateTime _anaStartDate = DateTime.now().subtract(const Duration(days: 30));
  DateTime _anaEndDate = DateTime.now();

  late Future<Map<String, dynamic>> _analyticsDataFuture;
  late Future<List<Map<String, dynamic>>> _revenueHistoryFuture;
  late Future<List<Map<String, dynamic>>> _testsFrequencyFuture;
  late Future<List<Map<String, dynamic>>> _patientsPerDoctorFuture;

  Timer? _debounceTimer;

  String get _currentUsername {
    final user = Provider.of<AppProvider>(context, listen: false).currentUser;
    final username = user?.username.trim();
    if (username != null && username.isNotEmpty) {
      return username;
    }
    final fullName = user?.fullName?.trim();
    if (fullName != null && fullName.isNotEmpty) {
      return fullName;
    }
    return 'Admin';
  }

  Future<ReportModel> generateAndSaveCustomReport(String title, {String? generatedBy}) {
    return ReportsScreen.generateCustomReport(
      context: context,
      title: title,
      statsService: _statsService,
      reportService: _reportService,
      startDate: _anaStartDate,
      endDate: _anaEndDate,
      doctorId: _filterDoctorId,
      testId: _filterTestId,
      generatedBy: generatedBy,
    );
  }

  @override
  void initState() {
    super.initState();
    _refreshAnalyticsFutures();
    _loadInitialData();
  }

  void _refreshAnalyticsFutures() {
    _analyticsDataFuture = _statsService.getAnalyticsData(
      start: _anaStartDate,
      end: _anaEndDate,
      doctorId: _filterDoctorId,
      testId: _filterTestId,
    );
    _revenueHistoryFuture = _statsService.getRevenueHistory(
      start: _anaStartDate,
      end: _anaEndDate,
    );
    _testsFrequencyFuture = _statsService.getTestsFrequency(
      start: _anaStartDate,
      end: _anaEndDate,
    );
    _patientsPerDoctorFuture = _statsService.getPatientsPerDoctor(
      start: _anaStartDate,
      end: _anaEndDate,
    );
  }

  void refreshData() {
    _refreshAnalyticsFutures();
    _loadReports();
    _loadFilterData();
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    await _loadReports();
    await _loadFilterData();
  }

  Future<void> _loadFilterData() async {
    final db = await DatabaseService().database;
    final doctors = await db.query('doctors', columns: ['id', 'name']);
    final tests = await db.query(
      'tests_metadata',
      columns: ['id', 'name'],
      where: 'is_active = 1',
    );
    if (!mounted) return;
    setState(() {
      _doctors = doctors;
      _testsMetadata = tests;
    });
  }

  Future<void> _loadReports() async {
    setState(() => _isLoading = true);
    final reports = await _reportService.getReports(
      searchQuery: _searchQuery,
      type: _filterType,
      status: _filterStatus,
      startDate: _filterStartDate,
      endDate: _filterEndDate,
      doctorId: _filterDoctorId,
      testId: _filterTestId,
    );
    if (!mounted) return;
    setState(() {
      _reports = reports;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: theme.colorScheme.surface,
        appBar: AppBar(
          title: Text(_l10n(context).reportsAndAnalyticsTitle),
          bottom: TabBar(
            tabs: [
              Tab(
                text: _l10n(context).reportsLibraryTab,
                icon: const Icon(Icons.library_books),
              ),
              Tab(text: _l10n(context).analyticsTab, icon: const Icon(Icons.analytics)),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: () {
                _loadReports();
                _loadFilterData();
              },
            ),
          ],
        ),
        body: TabBarView(
          children: [_buildReportsLibrary(), _buildAnalyticsTab()],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _showCreateReportDialog,
          icon: const Icon(Icons.add_chart),
          label: Text(_l10n(context).createReport),
        ),
      ),
    );
  }

  // --- Tab 1: Reports Library ---
  Widget _buildReportsLibrary() {
    return Column(
      children: [
        // Search Bar
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: TextField(
            decoration: InputDecoration(
              hintText: _l10n(context).searchReportHint,
              prefixIcon: const Icon(Icons.search),
              border: const OutlineInputBorder(),
              filled: true,
              fillColor: Theme.of(context).cardColor,
            ),
            onChanged: (value) {
              _searchQuery = value;
              _debounceTimer?.cancel();
              _debounceTimer = Timer(const Duration(milliseconds: 300), () {
                if (mounted) {
                  _loadReports();
                }
              });
            },
          ),
        ),

        // Filter Bar
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: ReportFilterBar(
            doctors: _doctors,
            tests: _testsMetadata,
            onFilterChanged: (type, status, start, end, docId, testId) {
              setState(() {
                _filterType = type;
                _filterStatus = status;
                _filterStartDate = start;
                _filterEndDate = end;
                _filterDoctorId = docId;
                _filterTestId = testId;
                _refreshAnalyticsFutures();
              });
              _loadReports();
            },
          ),
        ),

        const Divider(height: 32),

        // Reports List
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _reports.isEmpty
              ? _buildEmptyState()
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _reports.length,
                  itemBuilder: (context, index) {
                    final report = _reports[index];
                    final isAdmin = Provider.of<AppProvider>(context).isAdmin;
                    return ReportCard(
                      report: report,
                      onTap: () => _navigateToPreview(report),
                      onPrint: () => _navigateToPreview(report),
                      onEdit: report.status == ReportStatus.draft
                          ? () => _editReport(report)
                          : null,
                      onDelete: (isAdmin && report.status == ReportStatus.draft)
                          ? () => _deleteReport(report)
                          : null,
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.inbox,
            size: 64,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.35),
          ),
          const SizedBox(height: 16),
          Text(
            _l10n(context).noMatchingReports,
            style: TextStyle(
              fontSize: 18,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () {
              setState(() {
                _searchQuery = '';
                _filterType = null;
                _filterStatus = null;
                _filterStartDate = null;
                _filterEndDate = null;
                _filterDoctorId = null;
                _filterTestId = null;
              });
              _loadReports();
            },
            child: Text(_l10n(context).clearFilters),
          ),
        ],
      ),
    );
  }

  // --- Tab 2: Analytics ---
  Widget _buildAnalyticsTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildAnalyticsHeader(),
          const SizedBox(height: 24),
          FutureBuilder<Map<String, dynamic>>(
            future: _analyticsDataFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                  child: Text(_l10n(context).errorLoadingData, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                );
              }
              final data = snapshot.data!;

              return Column(
                children: [
                  _buildFinancialSummary(context, data),
                  const SizedBox(height: 24),
                  _buildStatsGrid(data),
                  const SizedBox(height: 32),
                  _buildChartsSection(),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildAnalyticsHeader() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            Icon(Icons.date_range, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 12),
            Text(
              _l10n(context).analysisTimeRange,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: () async {
                final range = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100),
                  initialDateRange: DateTimeRange(
                    start: _anaStartDate,
                    end: _anaEndDate,
                  ),
                );
                if (!mounted) return;
                if (range != null) {
                  setState(() {
                    _anaStartDate = range.start;
                    _anaEndDate = range.end;
                    _refreshAnalyticsFutures();
                  });
                }
              },
              icon: const Icon(Icons.edit_calendar),
              label: Text(
                ReportDateFormatter.formatDateRange(_anaStartDate, _anaEndDate),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsGrid(Map<String, dynamic> data) {
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 4,
      crossAxisSpacing: 16,
      mainAxisSpacing: 16,
      childAspectRatio: 1.5,
      children: [
        _buildStatCard(
          _l10n(context).totalPatientsLabel,
          data['patientCount'].toString(),
          Icons.people,
          Theme.of(context).colorScheme.secondary,
        ),
        _buildStatCard(
          _l10n(context).totalTestsLabel,
          data['testTotal'].toString(),
          Icons.science,
          Theme.of(context).colorScheme.primary,
        ),
        _buildStatCard(
          _l10n(context).approvedResultsLabel,
          data['testApproved'].toString(),
          Icons.check_circle,
          Theme.of(context).colorScheme.secondary,
        ),
        _buildStatCard(
          _l10n(context).awaitingApprovalLabel,
          data['testCompleted'].toString(),
          Icons.pending_actions,
          Theme.of(context).colorScheme.tertiary,
        ),
      ],
    );
  }

  Widget _buildStatCard(
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(color: Theme.of(context).colorScheme.shadow.withValues(alpha: 0.08), blurRadius: 4),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          Text(
            label,
            style: TextStyle(
              color: theme.textTheme.bodySmall?.color?.withValues(alpha: 0.7),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFinancialSummary(
    BuildContext context,
    Map<String, dynamic> data,
  ) {
    return Container(
      padding: const EdgeInsets.all(24.0),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.shadow.withValues(alpha: 0.08),
            blurRadius: 10,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.monetization_on, color: Theme.of(context).colorScheme.secondary),
              const SizedBox(width: 8),
              Text(
                ArabicUtils.formatReportTitle(_l10n(context).financialSummaryTitle),
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              if (data['overpaid'] > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Theme.of(context).colorScheme.tertiary.withValues(alpha: 0.18)
                        : Theme.of(context).colorScheme.tertiary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _l10n(context).overpaidSummaryLabel('${data['overpaid']}'),
                    style: TextStyle(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Theme.of(context).colorScheme.onTertiaryContainer
                          : Theme.of(context).colorScheme.tertiary,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              _buildStatBox(
                context,
                _l10n(context).netRevenueLabel,
                data['revenue'].toStringAsFixed(2),
                Theme.of(context).colorScheme.primary,
              ),
              Container(width: 1, height: 50, color: Theme.of(context).dividerColor),
              _buildStatBox(
                context,
                _l10n(context).collectedAmountsLabel,
                data['paid'].toStringAsFixed(2),
                Theme.of(context).colorScheme.secondary,
              ),
              Container(width: 1, height: 50, color: Theme.of(context).dividerColor),
              _buildStatBox(
                context,
                _l10n(context).remainingDebtsLabel,
                data['remaining'].toStringAsFixed(2),
                Theme.of(context).colorScheme.error,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatBox(
    BuildContext context,
    String label,
    String value,
    Color color,
  ) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChartsSection() {
    return Column(
      children: [
        _buildWeeklyRevenueChart(),
        const SizedBox(height: 24),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _buildTopTestsChart()),
            const SizedBox(width: 24),
            Expanded(child: _buildPatientsPerDoctorChart()),
          ],
        ),
      ],
    );
  }

  Widget _buildWeeklyRevenueChart() {
    return Container(
      height: 400,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.shadow.withValues(alpha: 0.08),
            blurRadius: 10,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _l10n(context).revenueTrendForPeriod,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 24),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _revenueHistoryFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Text(_l10n(context).errorLoadingRevenueTrend, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final stats = snapshot.data!;
                if (stats.isEmpty) {
                  return Center(
                    child: Text(_l10n(context).noDataForPeriodMsg),
                  );
                }

                return LineChart(
                  LineChartData(
                    gridData: const FlGridData(
                      show: true,
                      drawVerticalLine: false,
                    ),
                    titlesData: FlTitlesData(
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 60,
                          getTitlesWidget: (value, meta) => Text(
                            value.toStringAsFixed(0),
                            style: const TextStyle(fontSize: 10),
                          ),
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          getTitlesWidget: (value, meta) {
                            int index = value.toInt();
                            if (index >= 0 && index < stats.length) {
                              // Only show some labels if many days
                              if (stats.length > 10 &&
                                  index % (stats.length ~/ 5) != 0) {
                                return const SizedBox();
                              }
                              String date = stats[index]['date'];
                              return Padding(
                                padding: const EdgeInsets.only(top: 8.0),
                                child: Text(
                                  date.substring(5),
                                  style: const TextStyle(fontSize: 9),
                                ),
                              );
                            }
                            return const SizedBox();
                          },
                        ),
                      ),
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    lineBarsData: [
                      LineChartBarData(
                        spots: stats
                            .asMap()
                            .entries
                            .map(
                              (e) => FlSpot(
                                e.key.toDouble(),
                                (e.value['revenue'] as num).toDouble(),
                              ),
                            )
                            .toList(),
                        isCurved: true,
                        color: Theme.of(context).colorScheme.primary,
                        barWidth: 3,
                        dotData: const FlDotData(show: true),
                        belowBarData: BarAreaData(
                          show: true,
                          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopTestsChart() {
    return Container(
      height: 400,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.shadow.withValues(alpha: 0.08),
            blurRadius: 10,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _l10n(context).top10RequestedTests,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 24),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _testsFrequencyFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Text(_l10n(context).errorLoadingTopTests, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final tests = snapshot.data!;
                if (tests.isEmpty) {
                  return Center(child: Text(_l10n(context).noDataAvailable));
                }

                int touchedChartIndex = -1;
                return StatefulBuilder(
                  builder: (context, setChartState) {
                    return PieChart(
                      PieChartData(
                        pieTouchData: PieTouchData(
                          touchCallback: (FlTouchEvent event, pieTouchResponse) {
                            setChartState(() {
                              if (!event.isInterestedForInteractions ||
                                  pieTouchResponse == null ||
                                  pieTouchResponse.touchedSection == null) {
                                touchedChartIndex = -1;
                                return;
                              }
                              touchedChartIndex = pieTouchResponse
                                  .touchedSection!
                                  .touchedSectionIndex;
                            });
                          },
                        ),
                        sectionsSpace: 2,
                        centerSpaceRadius: 40,
                        sections: tests.asMap().entries.map((e) {
                          final isTouched = e.key == touchedChartIndex;
                          final cs = Theme.of(context).colorScheme;
                          final palette = <Color>[
                            cs.primary,
                            cs.secondary,
                            cs.tertiary,
                            cs.error,
                            cs.primaryContainer,
                            cs.secondaryContainer,
                            cs.tertiaryContainer,
                            cs.inversePrimary,
                          ];
                          final sliceColor = palette[e.key % palette.length];
                          final titleColor =
                              ThemeData.estimateBrightnessForColor(sliceColor) == Brightness.dark
                                  ? cs.onPrimary
                                  : cs.onSurface;
                          return PieChartSectionData(
                            color: sliceColor,
                            value: (e.value['count'] as num).toDouble(),
                            title: isTouched
                                ? '${e.value['name']}\n${e.value['count']}'
                                : '${e.value['count']}',
                            radius: isTouched ? 70 : 60,
                            titleStyle: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: titleColor,
                            ),
                          );
                        }).toList(),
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

  Widget _buildPatientsPerDoctorChart() {
    return Container(
      height: 400,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.shadow.withValues(alpha: 0.08),
            blurRadius: 10,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            ArabicUtils.formatReportTitle(_l10n(context).patientsByDoctorTitle),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 24),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _patientsPerDoctorFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Text(_l10n(context).errorLoadingPatientDistribution, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final data = snapshot.data!;
                if (data.isEmpty) {
                  return Center(child: Text(_l10n(context).noDataAvailable));
                }

                return BarChart(
                  BarChartData(
                    gridData: const FlGridData(show: false),
                    titlesData: FlTitlesData(
                      leftTitles: const AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 40,
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          getTitlesWidget: (value, meta) {
                            int index = value.toInt();
                            if (index >= 0 && index < data.length) {
                              return Padding(
                                padding: const EdgeInsets.only(top: 8.0),
                                child: Text(
                                  data[index]['name'] ?? _l10n(context).statusUnknown,
                                  style: const TextStyle(fontSize: 9),
                                ),
                              );
                            }
                            return const SizedBox();
                          },
                        ),
                      ),
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    barGroups: data.asMap().entries.map((e) {
                      return BarChartGroupData(
                        x: e.key,
                        barRods: [
                          BarChartRodData(
                            toY: (e.value['count'] as num).toDouble(),
                            color: Theme.of(context).colorScheme.secondary,
                            width: 16,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // --- Actions ---
  void _navigateToPreview(ReportModel report) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ReportPreviewScreen(report: report)),
    ).then((_) => _loadReports()); // Reload on return in case of status change
  }

  void _showCreateReportDialog() {
    // For now, let's allow creating a "Snapshot" report of current analytics
    final formKey = GlobalKey<FormState>();
    final titleController = TextEditingController(
      text: ArabicUtils.sanitizeReportTitleForStorage(
        lookupAppLocalizations(const Locale('en'))
            .summaryReportDefaultTitle(DateTime.now().toLocal().toString().substring(0, 16)),
      ),
    );
    showDialog(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          title: Text(_l10n(context).saveCurrentReportTitle),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _l10n(context).savePeriodStatsDescription,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  decoration: InputDecoration(
                    labelText: _l10n(context).reportTitle,
                    border: const OutlineInputBorder(),
                  ),
                  controller: titleController,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return _l10n(context).pleaseEnterReportTitle;
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogCtx);
              },
              child: Text(_l10n(context).cancel),
            ),
            ElevatedButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) {
                  return;
                }
                final title = ArabicUtils.sanitizeReportTitleForStorage(titleController.text);
                await generateAndSaveCustomReport(title);
                if (dialogCtx.mounted) {
                  Navigator.pop(dialogCtx);
                }
                if (!mounted) return;
                _loadReports();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(_l10n(context).reportSavedSuccessMsg)),
                );
              },
              child: Text(_l10n(context).save),
            ),
          ],
        );
      },
    ).whenComplete(() {
      titleController.dispose();
    });
  }

  void _editReport(ReportModel report) {
    final formKey = GlobalKey<FormState>();
    final titleController = TextEditingController(text: report.title);
    final notesController = TextEditingController(text: report.notes ?? '');

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_l10n(context).editReportTitle),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: titleController,
                decoration: InputDecoration(
                  labelText: _l10n(context).reportTitle,
                  border: const OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return _l10n(context).pleaseEnterReportTitle;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: notesController,
                decoration: InputDecoration(
                  labelText: _l10n(context).additionalNotesLabel,
                  border: const OutlineInputBorder(),
                ),
                maxLines: 3,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
            },
            child: Text(_l10n(context).cancel),
          ),
          ElevatedButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) {
                return;
              }
              final updatedReport = report.copyWith(
                title: titleController.text.trim(),
                notes: notesController.text.trim(),
              );
              await _reportService.updateReport(updatedReport);
              if (dialogContext.mounted) {
                Navigator.pop(dialogContext);
              }
              if (!mounted) return;
              _loadReports();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(_l10n(context).reportUpdatedSuccessMsg)),
              );
            },
            child: Text(_l10n(context).saveChangesAction),
          ),
        ],
      ),
    ).whenComplete(() {
      titleController.dispose();
      notesController.dispose();
    });
  }

  void _deleteReport(ReportModel report) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(_l10n(context).confirmDeleteTitle),
        content: Text(_l10n(context).confirmDeleteReportPermanent(report.title)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: Text(_l10n(context).cancel),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(dialogCtx).colorScheme.error,
              foregroundColor: Theme.of(dialogCtx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: Text(_l10n(context).confirmDeleteTitle),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    if (!mounted) return;

    final currentUser = Provider.of<AppProvider>(context, listen: false).currentUser;
    try {
      await _reportService.deleteReport(
        report.id,
        userName: _currentUsername,
        userId: currentUser?.id,
      );
      if (!mounted) return;
      _loadReports();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_l10n(context).reportDeletedSuccess(report.title))));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ServiceLocalization.translateError(e, l10n: _l10n(context))),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }
}
