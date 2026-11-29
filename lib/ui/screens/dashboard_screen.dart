import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/localization/app_localizations.dart';
import '../../services/app_log.dart';
import '../../services/statistics_service.dart';
import '../../utils/arabic_utils.dart';
import 'package:intl/intl.dart' as intl;

AppLocalizations _l10n(BuildContext context) =>
    AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('ar'));

class DashboardScreen extends StatefulWidget {
  final Function(int, {Map<String, dynamic>? data})? onNavigate;
  final StatisticsService? statisticsService;
  final bool isVisible;
  const DashboardScreen({super.key, this.onNavigate, this.statisticsService, this.isVisible = true});

  static String formatTimestamp(dynamic timestamp, {String pattern = 'HH:mm'}) {
    if (timestamp == null) return '-';
    final str = timestamp.toString().trim();
    if (str.isEmpty || str == '-') return '-';

    try {
      final parsed = DateTime.parse(str).toLocal();
      return intl.DateFormat(pattern).format(parsed);
    } catch (e) {
      // Documented fallback: if timestamp is already formatted as HH:mm or non-ISO
      AppLog.warning('[DashboardScreen.formatTimestamp] Non-ISO timestamp "$str", using HH:mm fallback: $e');
      if (str.length >= 5 && str.contains(':')) {
        return str.substring(0, 5);
      }
      return str;
    }
  }

  @override
  State<DashboardScreen> createState() => DashboardScreenState();
}

class DashboardScreenState extends State<DashboardScreen> with WidgetsBindingObserver {
  late final StatisticsService _statsService;
  Timer? _refreshTimer;
  Future<List<Map<String, dynamic>>>? _cachedAlertsFuture;
  Future<Map<String, dynamic>>? _cachedDashboardStatsFuture;
  Future<List<Map<String, dynamic>>>? _cachedPendingTestsFuture;
  Future<List<Map<String, dynamic>>>? _cachedTodayPatientsFuture;
  bool _isPaused = false;
  bool _isDisposed = false;

  bool get _shouldRunTimer => widget.isVisible && !_isPaused && !_isDisposed;

  @override
  void initState() {
    super.initState();
    _statsService = widget.statisticsService ?? StatisticsService();
    WidgetsBinding.instance.addObserver(this);
    refreshData();
    if (widget.isVisible) {
      _startTimer();
    }
  }

  @override
  void didUpdateWidget(covariant DashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isVisible != widget.isVisible) {
      if (widget.isVisible) {
        _startTimer();
        refreshData();
      } else {
        _refreshTimer?.cancel();
        _refreshTimer = null;
      }
    }
  }

  void _startTimer() {
    _refreshTimer?.cancel();
    if (!_shouldRunTimer) return;
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      if (mounted && _shouldRunTimer) {
        refreshData();
      } else {
        timer.cancel();
      }
    });
  }

  void pauseTimer() {
    _refreshTimer?.cancel();
    _refreshTimer = null;
  }

  void resumeTimer() {
    if (_shouldRunTimer) {
      _startTimer();
    }
  }

  bool get isTimerActive => _refreshTimer?.isActive ?? false;

  void refreshData() {
    if (mounted) {
      setState(() {
        _cachedAlertsFuture = _statsService.getAlerts();
        _cachedDashboardStatsFuture = _statsService.getDashboardStats();
        _cachedPendingTestsFuture = _statsService.getPendingTests();
        _cachedTodayPatientsFuture = _statsService.getTodayPatientsDetails();
      });
    } else {
      _cachedAlertsFuture = _statsService.getAlerts();
      _cachedDashboardStatsFuture = _statsService.getDashboardStats();
      _cachedPendingTestsFuture = _statsService.getPendingTests();
      _cachedTodayPatientsFuture = _statsService.getTodayPatientsDetails();
    }
  }

  void _refreshAlerts() {
    if (mounted) {
      setState(() {
        _cachedAlertsFuture = _statsService.getAlerts();
      });
    } else {
      _cachedAlertsFuture = _statsService.getAlerts();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _isPaused = true;
      _refreshTimer?.cancel();
      _refreshTimer = null;
    } else if (state == AppLifecycleState.resumed) {
      _isPaused = false;
      if (widget.isVisible) {
        _startTimer();
        refreshData();
      }
    }
  }

  @override
  void deactivate() {
    _refreshTimer?.cancel();
    _refreshTimer = null;
    super.deactivate();
  }

  @override
  void dispose() {
    _isDisposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _refreshTimer?.cancel();
    _refreshTimer = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 24.0,
              vertical: 20.0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(),
                const SizedBox(height: 24),
                _buildSummaryCards(),
                const SizedBox(height: 24),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 3, child: _buildMainTables()),
                      const SizedBox(width: 24),
                      Expanded(flex: 1, child: _buildAlertsSection()),
                    ],
                  ),
                ),
                const SizedBox(height: 60), // Space for ticker
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _buildNotificationTicker(),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _l10n(context).dashboard,
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              _l10n(context).liveLabStatusSubtitle(intl.DateFormat('yyyy/MM/dd').format(DateTime.now())),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
        IconButton(
          onPressed: () {
            setState(() {
              refreshData();
            });
          },
          icon: const Icon(Icons.refresh),
          style: IconButton.styleFrom(backgroundColor: theme.cardColor),
        ),
      ],
    );
  }

  Widget _buildSummaryCards() {
    return FutureBuilder<Map<String, dynamic>>(
      future: _cachedDashboardStatsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LinearProgressIndicator();
        }
        if (snapshot.hasError) {
          return Center(
            child: Text(_l10n(context).errorLoadingStats, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          );
        }
        if (!snapshot.hasData) {
          return const LinearProgressIndicator();
        }
        final data = snapshot.data!;
        return Row(
          children: [
            _buildStatCard(
              _l10n(context).todayPatientsStat,
              data['patients'].toString(),
              Icons.people,
              Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: 16),
            _buildStatCard(
              _l10n(context).todayTestsStat,
              data['tests'].toString(),
              Icons.science,
              Theme.of(context).colorScheme.tertiary,
            ),
            const SizedBox(width: 16),
            _buildStatCard(
              _l10n(context).pendingResultsStat,
              data['pending'].toString(),
              Icons.pending_actions,
              Theme.of(context).colorScheme.secondary,
            ),
            const SizedBox(width: 16),
            _buildStatCard(
              _l10n(context).todayRevenueStat,
              data['paid'] is num
                  ? (data['paid'] as num).toStringAsFixed(1)
                  : data['paid'].toString(),
              Icons.account_balance_wallet,
              Theme.of(context).colorScheme.secondary,
            ),
            const SizedBox(width: 16),
            _buildStatCard(
              _l10n(context).todayDebtsStat,
              data['remaining'] is num
                  ? (data['remaining'] as num).toStringAsFixed(1)
                  : data['remaining'].toString(),
              Icons.money_off,
              Theme.of(context).colorScheme.error,
            ),
          ],
        );
      },
    );
  }

  Widget _buildStatCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    final theme = Theme.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: theme.cardColor,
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
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 12),
            Text(
              title,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMainTables() {
    final theme = Theme.of(context);
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: TabBar(
              tabs: [
                Tab(text: _l10n(context).pendingTestsSection),
                Tab(text: _l10n(context).patientsRegisteredToday),
              ],
              labelColor: theme.colorScheme.primary,
              unselectedLabelColor: theme.unselectedWidgetColor,
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: TabBarView(
              children: [_buildPendingTestsTable(), _buildTodayPatientsTable()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPendingTestsTable() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _cachedPendingTestsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Text(_l10n(context).errorLoadingPendingTests, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final tests = snapshot.data!;
        return _buildCardTable(
          columns: ['ID', _l10n(context).patientColumn, _l10n(context).testColumn, _l10n(context).statusColumn, _l10n(context).timeColumn],
          rows: tests
              .map(
                (t) => [
                  t['id'].toString(),
                  t['patient_name'],
                  t['test_name'],
                  _buildStatusChip(t['status']),
                  DashboardScreen.formatTimestamp(t['created_at']),
                ],
              )
              .toList(),
          onRowTap: (index) {
            final test = tests[index];
            widget.onNavigate?.call(
              3,
              data: {
                'patient_id': test['patient_id'],
                'patient_test_id': test['id'],
              },
            );
          },
        );
      },
    );
  }

  Widget _buildTodayPatientsTable() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _cachedTodayPatientsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Text(_l10n(context).errorLoadingTodayPatients, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final patients = snapshot.data!;
        return _buildCardTable(
          columns: ['ID', _l10n(context).patientColumn, _l10n(context).testsColumn, _l10n(context).doctorColumn, _l10n(context).statusColumn],
          rows: patients
              .map(
                (p) => [
                  p['id'].toString(),
                  p['name'],
                  p['test_count'].toString(),
                  p['doctor_name'] != null && p['doctor_name'].toString().isNotEmpty
                      ? ArabicUtils.formatDoctorName(p['doctor_name'].toString())
                      : _l10n(context).noneLabel,
                  _buildStatusChip(p['overall_status']),
                ],
              )
              .toList(),
          onRowTap: (index) {
            widget.onNavigate?.call(2);
          },
        );
      },
    );
  }

  Widget _buildCardTable({
    required List<String> columns,
    required List<List<dynamic>> rows,
    Function(int)? onRowTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: SingleChildScrollView(
        child: DataTable(
          showCheckboxColumn: false,
          columns: columns
              .map(
                (c) => DataColumn(
                  label: Text(
                    c,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              )
              .toList(),
          rows: rows.asMap().entries.map((entry) {
            return DataRow(
              onSelectChanged: (_) => onRowTap?.call(entry.key),
              cells: entry.value
                  .map(
                    (cell) =>
                        DataCell(cell is Widget ? cell : Text(cell.toString())),
                  )
                  .toList(),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildStatusChip(String? status) {
    final l10n = _l10n(context);
    Color color = Theme.of(context).colorScheme.onSurfaceVariant;
    if (status == 'Pending' || status == 'incomplete') color = Theme.of(context).colorScheme.tertiary;
    if (status == 'Draft') color = Theme.of(context).colorScheme.primary;
    if (status == 'Completed') color = Theme.of(context).colorScheme.secondary;
    if (status == 'Approved' || status == 'complete') color = Theme.of(context).colorScheme.secondary;

    final String label;
    if (status == 'complete') {
      label = l10n.statusComplete;
    } else if (status == 'incomplete') {
      label = l10n.statusIncomplete;
    } else {
      label = status ?? l10n.statusUnknown;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildAlertsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _l10n(context).alertsNotificationCenter,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _cachedAlertsFuture,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _l10n(context).errorLoadingAlerts,
                        style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12),
                      ),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        key: const Key('alerts_section_retry_button'),
                        onPressed: _refreshAlerts,
                        icon: const Icon(Icons.refresh, size: 16),
                        label: Text(_l10n(context).retryAction),
                      ),
                    ],
                  ),
                );
              }
              if (!snapshot.hasData) return const SizedBox();
              final alerts = snapshot.data!;
              if (alerts.isEmpty) {
                return Center(
                  child: Text(
                    _l10n(context).noAlertsCurrently,
                    style: TextStyle(color: Theme.of(context).hintColor),
                  ),
                );
              }
              final totalAlerts = alerts.length;
              final displayAlerts = alerts.take(10).toList();
              final hasMore = totalAlerts > 10;

              // Extract total pending tests count indicator if available
              int? totalPendingTests;
              for (var a in alerts) {
                if (a['type'] == 'test_status' && a['data'] != null && a['data']['total_pending_tests'] != null) {
                  totalPendingTests = a['data']['total_pending_tests'] as int?;
                  break;
                }
              }

              return Column(
                children: [
                  if (totalPendingTests != null || hasMore)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8.0),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        alignment: WrapAlignment.center,
                        children: [
                          if (hasMore)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                _l10n(context).showingTopAlertsCount(totalAlerts),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                              ),
                            ),
                          if (totalPendingTests != null)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.tertiary.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Theme.of(context).colorScheme.tertiary.withValues(alpha: 0.4)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.pending_actions, size: 14, color: Theme.of(context).colorScheme.tertiary),
                                  const SizedBox(width: 4),
                                  Text(
                                    _l10n(context).totalPendingTestsCount(totalPendingTests),
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: Theme.of(context).colorScheme.tertiary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  Expanded(
                    child: ListView.separated(
                      itemCount: displayAlerts.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final alert = displayAlerts[index];
                        final isWarning = alert['severity'] == 'warning';
                        final cardBg = isWarning
                            ? Theme.of(context).colorScheme.error.withValues(alpha: 0.1)
                            : Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.4);
                        final cardBorder = isWarning
                            ? Theme.of(context).colorScheme.error.withValues(alpha: 0.3)
                            : Theme.of(context).colorScheme.primary.withValues(alpha: 0.3);
                        final iconColor = isWarning
                            ? Theme.of(context).colorScheme.error
                            : Theme.of(context).colorScheme.primary;

                        return InkWell(
                          onTap: () {
                            if (alert['data'] != null) {
                              widget.onNavigate?.call(3, data: alert['data']);
                            }
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: cardBorder),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  isWarning ? Icons.report : Icons.info,
                                  color: iconColor,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    alert['message'],
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Theme.of(context).colorScheme.onSurface,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildNotificationTicker() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _cachedAlertsFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Container(
            height: 40,
            color: Theme.of(context).colorScheme.errorContainer,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.error_outline, size: 16, color: Theme.of(context).colorScheme.error),
                const SizedBox(width: 8),
                Text(
                  _l10n(context).errorLoadingAlertTicker,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onErrorContainer,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  key: const Key('notification_ticker_retry_button'),
                  icon: Icon(Icons.refresh, size: 16, color: Theme.of(context).colorScheme.error),
                  onPressed: _refreshAlerts,
                  tooltip: _l10n(context).retryAction,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
          );
        }
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return const SizedBox();
        }
        final alerts = snapshot.data!;
        final totalAlerts = alerts.length;
        final displayAlerts = alerts.take(10).toList();
        final hasMore = totalAlerts > 10;
        final summaryBadge = hasMore ? _l10n(context).showingTopAlertsBadge(totalAlerts) : '';

        // Extract total pending tests count indicator if available
        int? totalPendingTests;
        for (var a in alerts) {
          if (a['type'] == 'test_status' && a['data'] != null && a['data']['total_pending_tests'] != null) {
            totalPendingTests = a['data']['total_pending_tests'] as int?;
            break;
          }
        }
        final pendingBadge = totalPendingTests != null ? _l10n(context).totalPendingBadge(totalPendingTests) : '';

        final tickerText = displayAlerts.map((a) => a['message']).join('   |   ') + summaryBadge + pendingBadge;

        return Container(
          height: 40,
          color: Theme.of(context).colorScheme.primary,
          child: _Marquee(
            child: Text(
              tickerText,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onPrimary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Marquee extends StatefulWidget {
  final Widget child;
  const _Marquee({required this.child});

  @override
  State<_Marquee> createState() => _MarqueeState();
}

class _MarqueeState extends State<_Marquee>
    with SingleTickerProviderStateMixin {
  late ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _startScrolling());
  }

  void _startScrolling() async {
    while (mounted) {
      await Future.delayed(const Duration(seconds: 1));
      if (!mounted || !_scrollController.hasClients) return;
      double maxScroll = _scrollController.position.maxScrollExtent;
      if (maxScroll <= 0) continue;
      await _scrollController.animateTo(
        maxScroll,
        duration: Duration(milliseconds: (maxScroll * 40).toInt()),
        curve: Curves.linear,
      );
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.jumpTo(0);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      controller: _scrollController,
      scrollDirection: Axis.horizontal,
      children: [
        const SizedBox(width: 1000), // Start from offset
        widget.child,
        const SizedBox(width: 1000), // Buffer
      ],
    );
  }
}
