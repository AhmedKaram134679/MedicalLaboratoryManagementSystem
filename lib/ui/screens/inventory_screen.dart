import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/inventory_service.dart';
import '../../providers/app_provider.dart';
import '../../models/report_model.dart';
import '../../services/app_log.dart';
import '../../core/localization/app_localizations.dart';
import 'report_preview_screen.dart';


AppLocalizations _l10n(BuildContext context) =>
    AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('ar'));

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => InventoryScreenState();
}

class InventoryScreenState extends State<InventoryScreen> {
  final InventoryService _inventoryService = InventoryService();
  List<Map<String, dynamic>> _items = [];
  List<String> _alerts = [];
  bool _isLoading = true;

  /// Translates inventory category / item type storage keys into localized display strings.
  static String getLocalizedType(String? type, [AppLocalizations? l10n]) {
    if (type == null || type.trim().isEmpty) return '-';
    final normalized = type.trim().toLowerCase();
    if (l10n == null) {
      switch (normalized) {
        case 'chemical':
        case 'كاشف':
          return 'Chemical';
        case 'tool':
        case 'اداة':
        case 'أداة':
          return 'Tool';
        case 'consumable':
        case 'مستهلك':
        case 'مستهلكات':
          return 'Consumable';
        default:
          return type;
      }
    }

    switch (normalized) {
      case 'chemical':
      case 'كاشف':
        return l10n.chemical;
      case 'tool':
      case 'اداة':
      case 'أداة':
        return l10n.tool;
      case 'consumable':
      case 'مستهلك':
      case 'مستهلكات':
        return l10n.consumable;
      default:
        return type;
    }
  }

  /// Translates inventory unit storage keys into localized display strings.
  static String getLocalizedUnit(String? unit, [AppLocalizations? l10n]) {
    if (unit == null || unit.trim().isEmpty) return '';
    final normalized = unit.trim().toLowerCase();
    if (l10n == null) {
      switch (normalized) {
        case 'piece':
        case 'قطعة':
          return 'Piece';
        case 'box':
        case 'علبة':
          return 'Box';
        case 'liter':
        case 'لتر':
          return 'Liter';
        case 'ml':
        case 'مل':
          return 'ml';
        case 'gram':
        case 'جرام':
          return 'Gram';
        default:
          return unit;
      }
    }

    switch (normalized) {
      case 'piece':
      case 'قطعة':
        return l10n.piece;
      case 'box':
      case 'علبة':
        return l10n.box;
      case 'liter':
      case 'لتر':
        return l10n.liter;
      case 'ml':
      case 'مل':
        return l10n.ml;
      case 'gram':
      case 'جرام':
        return l10n.gram;
      default:
        return unit;
    }
  }

  /// Helper formatting quantity with localized unit.
  static String formatQuantityWithUnit(dynamic quantity, String? unit, [AppLocalizations? l10n]) {
    final qtyStr = quantity?.toString() ?? '0';
    final unitStr = getLocalizedUnit(unit, l10n);
    if (unitStr.isEmpty) return qtyStr;
    return '$qtyStr $unitStr';
  }

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  void refreshData() {
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final items = await _inventoryService.getItemsWithStatus();
    final alerts = await _inventoryService.getUrgentAlerts();
    if (!mounted) return;
    setState(() {
      _items = items;
      _alerts = alerts;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = Provider.of<AppProvider>(context).isAdmin;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(isAdmin),
                const SizedBox(height: 24),
                _buildSummaryBar(),
                const SizedBox(height: 24),
                Expanded(child: _buildInventoryTable(isAdmin)),
                const SizedBox(height: 60), // For ticker
              ],
            ),
          ),
          if (_alerts.isNotEmpty)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _buildAlertTicker(),
            ),
        ],
      ),
    );
  }

  Widget _buildHeader(bool isAdmin) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _l10n(context).inventoryManagementTitle,
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              _l10n(context).trackReagentsAndSupplies,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
        Row(
          children: [
            if (isAdmin)
              ElevatedButton.icon(
                onPressed: () => _showItemDialog(),
                icon: const Icon(Icons.add),
                label: Text(_l10n(context).addNewInventoryItem),
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.colorScheme.primary,
                  foregroundColor: Theme.of(context).colorScheme.onPrimary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 15,
                  ),
                ),
              ),
            const SizedBox(width: 12),
            IconButton(
              onPressed: _printReport,
              icon: const Icon(Icons.print),
              tooltip: _l10n(context).printReportAction,
              style: IconButton.styleFrom(backgroundColor: theme.colorScheme.surface),
            ),
            const SizedBox(width: 12),
            IconButton(
              onPressed: _loadData,
              icon: const Icon(Icons.refresh),
              tooltip: _l10n(context).refresh,
              style: IconButton.styleFrom(backgroundColor: theme.colorScheme.surface),
            ),
          ],
        ),
      ],
    );
  }

  void _printReport() {
    final user = Provider.of<AppProvider>(context, listen: false).currentUser;
    final reportL10n = lookupAppLocalizations(const Locale('en'));
    final normalizedData = _items.map((row) {
      final copy = Map<String, dynamic>.from(row);
      copy['category'] = InventoryScreenState.getLocalizedType(row['category']?.toString(), reportL10n);
      copy['unit'] = InventoryScreenState.getLocalizedUnit(row['unit']?.toString(), reportL10n);
      return copy;
    }).toList();

    final report = ReportModel(
      id: 'INV-${DateTime.now().millisecondsSinceEpoch}',
      title: reportL10n.inventoryReportTitle,
      type: ReportType.inventory,
      generatedBy: user?.fullName ?? 'Unknown',
      generatedAt: DateTime.now(),
      status: ReportStatus.draft,
      columns: [
        ReportColumn(title: reportL10n.itemNameColumn, key: 'item_name', width: 150),
        ReportColumn(title: reportL10n.typeColumn, key: 'category'),
        ReportColumn(title: reportL10n.quantityColumn, key: 'quantity', isNumeric: true),
        ReportColumn(title: reportL10n.unitColumn, key: 'unit'),
        ReportColumn(title: reportL10n.statusColumn, key: 'status'),
      ],
      data: normalizedData,
    );

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReportPreviewScreen(report: report),
      ),
    );
  }

  static Color statusColorFor(BuildContext context, String status) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    switch (status) {
      case 'Critical':
        return Theme.of(context).colorScheme.error;
      case 'Warning':
        return isDark ? Colors.amber.shade400 : Colors.amber.shade800;
      case 'Safe':
        return isDark ? Colors.green.shade400 : Colors.green.shade700;
      default:
        return Theme.of(context).colorScheme.outline;
    }
  }

  Widget _buildSummaryBar() {
    int critical = _items.where((i) => i['status'] == 'Critical').length;
    int warning = _items.where((i) => i['status'] == 'Warning').length;
    int safe = _items.where((i) => i['status'] == 'Safe').length;

    return Row(
      children: [
        _buildSummaryCard(
          _l10n(context).safeStatusLabel,
          safe.toString(),
          statusColorFor(context, 'Safe'),
          Icons.check_circle,
        ),
        const SizedBox(width: 16),
        _buildSummaryCard(
          _l10n(context).warningStatusLabel,
          warning.toString(),
          statusColorFor(context, 'Warning'),
          Icons.warning,
        ),
        const SizedBox(width: 16),
        _buildSummaryCard(
          _l10n(context).criticalStatusLabel,
          critical.toString(),
          statusColorFor(context, 'Critical'),
          Icons.error,
        ),
      ],
    );
  }

  Widget _buildSummaryCard(
    String title,
    String value,
    Color color,
    IconData icon,
  ) {
    final theme = Theme.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.3), width: 2),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
                    fontSize: 14,
                  ),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInventoryTable(bool isAdmin) {
    if (_isLoading) return const Center(child: CircularProgressIndicator());

    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: theme.colorScheme.shadow.withValues(alpha: 0.05),
            blurRadius: 10,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SingleChildScrollView(
          child: DataTable(
            headingRowColor: WidgetStateProperty.all(
              Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
            ),
            columns: [
              DataColumn(
                label: Text(
                  _l10n(context).itemNameLabel,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              DataColumn(
                label: Text(
                  _l10n(context).typeLabel,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              DataColumn(
                label: Text(
                  _l10n(context).quantityLabel,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              DataColumn(
                label: Text(
                  _l10n(context).minThresholdLabel,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              DataColumn(
                label: Text(
                  _l10n(context).expiryDateLabel,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              DataColumn(
                label: Text(
                  _l10n(context).status,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              DataColumn(
                label: Text(
                  _l10n(context).actionsColumn,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
            rows: _items.map((item) {
              final isDark = Theme.of(context).brightness == Brightness.dark;
              final status = item['status']?.toString() ?? 'Safe';
              final Color rowColor = (status == 'Critical' || status == 'Warning')
                  ? statusColorFor(context, status).withValues(alpha: isDark ? 0.18 : 0.08)
                  : Colors.transparent;

              final l10n = AppLocalizations.of(context);
              final displayCategory = getLocalizedType(item['category'], l10n);
              final displayQuantity = formatQuantityWithUnit(item['quantity'], item['unit'], l10n);
              final displayThreshold = formatQuantityWithUnit(item['min_threshold'], item['unit'], l10n);

              return DataRow(
                color: WidgetStateProperty.all(rowColor),
                cells: [
                  DataCell(Text(item['item_name'])),
                  DataCell(Text(displayCategory)),
                  DataCell(Text(displayQuantity)),
                  DataCell(Text(displayThreshold)),
                  DataCell(Text(item['expiry_date'] ?? '-')),
                  DataCell(_buildStatusChip(item['status']?.toString() ?? 'Safe')),
                  DataCell(
                    Row(
                      children: [
                        if (isAdmin)
                          IconButton(
                            icon: Icon(
                              Icons.edit,
                              color: Theme.of(context).colorScheme.primary,
                              size: 20,
                            ),
                            onPressed: () => _showItemDialog(item: item),
                          ),
                        if (isAdmin)
                          IconButton(
                            icon: Icon(
                              Icons.delete,
                              color: Theme.of(context).colorScheme.error,
                              size: 20,
                            ),
                            onPressed: () => _confirmDelete(item),
                          ),
                      ],
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusChip(String status) {
    final Color color = statusColorFor(context, status);
    final String label = switch (status) {
      'Critical' => _l10n(context).criticalStatusLabel,
      'Warning' => _l10n(context).warningStatusLabel,
      'Safe' => _l10n(context).safeStatusLabel,
      _ => status,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.5)),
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

  Widget _buildAlertTicker() {
    final tickerText = _alerts.join('   |   ');
    return Container(
      height: 40,
      color: Theme.of(context).colorScheme.error,
      child: _Marquee(
        child: Text(
          tickerText,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onPrimary,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
      ),
    );
  }

  void _showItemDialog({Map<String, dynamic>? item}) {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController(text: item?['item_name']);
    final qtyController = TextEditingController(
      text: item?['quantity']?.toString(),
    );
    final thresholdController = TextEditingController(
      text: item?['min_threshold']?.toString(),
    );
    final expiryController = TextEditingController(text: item?['expiry_date']);

    // Safe mapping for legacy Arabic data
    final typeMapping = {
      'كاشف': 'Chemical',
      'اداة': 'Tool',
      'مستهلكات': 'Consumable',
      'Chemical': 'Chemical',
      'Tool': 'Tool',
      'Consumable': 'Consumable',
    };
    final unitMapping = {
      'قطعة': 'Piece',
      'علبة': 'Box',
      'لتر': 'Liter',
      'مل': 'ml',
      'جرام': 'Gram',
      'Piece': 'Piece',
      'Box': 'Box',
      'Liter': 'Liter',
      'ml': 'ml',
      'Gram': 'Gram',
    };

    String? selectedType =
        typeMapping[item?['category']] ??
        (item?['category'] != null ? 'Consumable' : null);
    String? selectedUnit =
        unitMapping[item?['unit']] ?? (item?['unit'] != null ? 'Piece' : null);

    final Map<String, String> itemTypes = {
      'Chemical': InventoryScreenState.getLocalizedType('Chemical', _l10n(context)),
      'Tool': InventoryScreenState.getLocalizedType('Tool', _l10n(context)),
      'Consumable': InventoryScreenState.getLocalizedType('Consumable', _l10n(context)),
    };
    final Map<String, String> units = {
      'Piece': InventoryScreenState.getLocalizedUnit('Piece', _l10n(context)),
      'Box': InventoryScreenState.getLocalizedUnit('Box', _l10n(context)),
      'Liter': InventoryScreenState.getLocalizedUnit('Liter', _l10n(context)),
      'ml': InventoryScreenState.getLocalizedUnit('ml', _l10n(context)),
      'Gram': InventoryScreenState.getLocalizedUnit('Gram', _l10n(context)),
    };

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(
              item == null ? Icons.add_box : Icons.edit,
              color: Theme.of(context).colorScheme.primary,
              size: 28,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                item == null ? _l10n(context).addNewItemTitle : _l10n(context).editItemTitle,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            IconButton(
              icon: Icon(Icons.info_outline, color: Theme.of(context).colorScheme.primary),
              onPressed: () => _showDataEntryHelp(),
              tooltip: _l10n(context).dataEntryGuidelines,
            ),
          ],
        ),
        content: SizedBox(
          width: 500,
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Divider(),
                  const SizedBox(height: 16),
                  _buildFieldLabel(_l10n(context).itemNameRequiredLabel),
                  TextFormField(
                    controller: nameController,
                    decoration: InputDecoration(
                      hintText: _l10n(context).exampleUrineContainer,
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.inventory_2_outlined),
                      isDense: true,
                    ),
                    validator: (v) =>
                        v == null || v.isEmpty ? _l10n(context).fieldRequiredError : null,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildFieldLabel(_l10n(context).typeRequiredLabel),
                            DropdownButtonFormField<String>(
                              initialValue: selectedType,
                              decoration: const InputDecoration(
                                border: OutlineInputBorder(),
                                prefixIcon: Icon(Icons.category_outlined),
                                isDense: true,
                              ),
                              items: itemTypes.entries
                                  .map(
                                    (entry) => DropdownMenuItem(
                                      value: entry.key,
                                      child: Text(entry.value),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) => selectedType = v,
                              validator: (v) => v == null ? _l10n(context).requiredError : null,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildFieldLabel(_l10n(context).unitRequiredLabel),
                            DropdownButtonFormField<String>(
                              initialValue: selectedUnit,
                              decoration: const InputDecoration(
                                border: OutlineInputBorder(),
                                prefixIcon: Icon(Icons.straighten_outlined),
                                isDense: true,
                              ),
                              items: units.entries
                                  .map(
                                    (entry) => DropdownMenuItem(
                                      value: entry.key,
                                      child: Text(entry.value),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) => selectedUnit = v,
                              validator: (v) => v == null ? _l10n(context).requiredError : null,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildFieldLabel(_l10n(context).currentQuantityRequiredLabel),
                            TextFormField(
                              controller: qtyController,
                              decoration: const InputDecoration(
                                border: OutlineInputBorder(),
                                prefixIcon: Icon(Icons.numbers_outlined),
                                isDense: true,
                              ),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) return _l10n(context).requiredError;
                                final parsed = double.tryParse(v.trim());
                                if (parsed == null || parsed < 0) return _l10n(context).nonNegativeNumberError;
                                return null;
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildFieldLabel(_l10n(context).alertThresholdRequiredLabel),
                            TextFormField(
                              controller: thresholdController,
                              decoration: const InputDecoration(
                                border: OutlineInputBorder(),
                                prefixIcon: Icon(
                                  Icons.notifications_active_outlined,
                                ),
                                isDense: true,
                              ),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) return _l10n(context).requiredError;
                                final parsed = double.tryParse(v.trim());
                                if (parsed == null || parsed < 0) return _l10n(context).nonNegativeNumberError;
                                return null;
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _buildFieldLabel(_l10n(context).expiryDateLabel),
                  TextFormField(
                    controller: expiryController,
                    decoration: const InputDecoration(
                      hintText: 'YYYY-MM-DD',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.calendar_month_outlined),
                      suffixIcon: Icon(Icons.edit_calendar),
                      isDense: true,
                    ),
                    readOnly: true,
                    validator: (value) {
                      if (value != null && value.trim().isNotEmpty) {
                        final parsed = DateTime.tryParse(value.trim());
                        if (parsed == null) {
                          return _l10n(context).invalidDateFormatError;
                        }
                        final now = DateTime.now();
                        final today = DateTime(now.year, now.month, now.day);
                        final expDate = DateTime(parsed.year, parsed.month, parsed.day);
                        if (expDate.isBefore(today)) {
                          return _l10n(context).expiredDateInPastError;
                        }
                      }
                      return null;
                    },
                    onTap: () async {
                      DateTime? initialDate;
                      if (expiryController.text.isNotEmpty) {
                        try {
                          initialDate = DateTime.parse(expiryController.text);
                        } catch (e) {
                          AppLog.warning('Error parsing initial date in InventoryScreen: $e');
                        }
                      }
                      final now = DateTime.now();
                      final today = DateTime(now.year, now.month, now.day);
                      final effectiveInitial = (initialDate != null && initialDate.isAfter(today) && initialDate.isBefore(DateTime(2100)))
                          ? initialDate
                          : today;
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: effectiveInitial,
                        firstDate: today,
                        lastDate: DateTime(2100),
                      );
                      if (!dialogContext.mounted) return;
                      if (picked != null) {
                        expiryController.text = picked.toIso8601String().split(
                          'T',
                        )[0];
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _l10n(context).requiredFieldsAlertNote,
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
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
            child: Text(
              _l10n(context).cancel,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
            onPressed: () async {
              if (formKey.currentState!.validate()) {
                final user = Provider.of<AppProvider>(
                  context,
                  listen: false,
                ).currentUser;
                final parsedQty = double.tryParse(qtyController.text.trim());
                final parsedThreshold =
                    double.tryParse(thresholdController.text.trim());
                if (parsedQty == null ||
                    parsedQty < 0 ||
                    parsedThreshold == null ||
                    parsedThreshold < 0) {
                  return;
                }

                final Map<String, dynamic> data = {
                  'item_name': nameController.text.trim(),
                  'category': selectedType,
                  'quantity': parsedQty,
                  'min_threshold': parsedThreshold,
                  'unit': selectedUnit,
                  'expiry_date': expiryController.text.isEmpty
                      ? null
                      : expiryController.text,
                };

                if (item == null) {
                  await _inventoryService.addItem(
                    data,
                    userName: user?.fullName,
                  );
                } else {
                  await _inventoryService.updateItem(
                    item['id'],
                    data,
                    userName: user?.fullName,
                  );
                }

                if (dialogContext.mounted) {
                  Navigator.pop(dialogContext);
                }
                if (!mounted) return;
                _loadData();
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(_l10n(context).savedSuccessfully)));
              }
            },
            child: Text(_l10n(context).save),
          ),
        ],
      ),
    ).whenComplete(() {
      nameController.dispose();
      qtyController.dispose();
      thresholdController.dispose();
      expiryController.dispose();
    });
  }

  Widget _buildFieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0, top: 4.0),
      child: Text(
        label,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.8),
        ),
      ),
    );
  }

  void _showDataEntryHelp() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.help_outline, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 8),
            Text(_l10n(context).inventoryEntryGuidelines),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _HelpItem(
                title: _l10n(context).helpItemNameTitle,
                description: _l10n(context).helpItemNameDesc,
              ),
              _HelpItem(
                title: _l10n(context).helpTypeTitle,
                description: _l10n(context).helpTypeDesc,
              ),
              _HelpItem(
                title: _l10n(context).helpQuantityTitle,
                description: _l10n(context).helpQuantityDesc,
              ),
              _HelpItem(
                title: _l10n(context).helpUnitTitle,
                description: _l10n(context).helpUnitDesc,
              ),
              _HelpItem(
                title: _l10n(context).helpMinThresholdTitle,
                description: _l10n(context).helpMinThresholdDesc,
              ),
              _HelpItem(
                title: _l10n(context).helpExpiryDateTitle,
                description: _l10n(context).helpExpiryDateDesc,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(_l10n(context).understoodAction),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(Map<String, dynamic> item) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_l10n(context).confirmDeleteTitle),
        content: Text(_l10n(context).confirmDeleteItemNamed('${item['item_name']}')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(_l10n(context).cancel),
          ),
          TextButton(
            onPressed: () async {
              final user = Provider.of<AppProvider>(
                context,
                listen: false,
              ).currentUser;
              try {
                await _inventoryService.deleteItem(
                  item['id'],
                  userName: user?.fullName,
                );
                if (!dialogContext.mounted) return;
                Navigator.pop(dialogContext);
                if (!mounted) return;
                _loadData();
              } catch (e) {
                if (!dialogContext.mounted) return;
                Navigator.pop(dialogContext);
                if (!mounted) return;
                showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: Text(_l10n(context).deleteFailedTitle),
                    content: Text(
                      e.toString().replaceAll('Exception: ', ''),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(_l10n(context).ok),
                      ),
                    ],
                  ),
                );
              }
            },
            child: Text(_l10n(context).delete, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        ],
      ),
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
      if (!mounted) return;
      if (!_scrollController.hasClients) return;
      double maxScroll = _scrollController.position.maxScrollExtent;
      if (maxScroll <= 0) continue;
      await _scrollController.animateTo(
        maxScroll,
        duration: Duration(milliseconds: (maxScroll * 40).toInt()),
        curve: Curves.linear,
      );
      if (!mounted) return;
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
        const SizedBox(width: 800),
        Center(child: widget.child),
        const SizedBox(width: 800),
      ],
    );
  }
}

class _HelpItem extends StatelessWidget {
  final String title;
  final String description;

  const _HelpItem({required this.title, required this.description});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const SizedBox(height: 4),
          Text(
            description,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
