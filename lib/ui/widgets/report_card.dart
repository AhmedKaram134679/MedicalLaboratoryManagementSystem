import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/localization/app_localizations.dart';
import '../../models/report_model.dart';

class ReportCard extends StatelessWidget {
  final ReportModel report;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onPrint;

  const ReportCard({
    super.key,
    required this.report,
    required this.onTap,
    this.onEdit,
    this.onDelete,
    this.onPrint,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('ar'));
    return Card(
      elevation: 2, // Slight elevation for depth
      margin: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Icon based on Report Type
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _getTypeColor(context, report.type).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      _getTypeIcon(report.type),
                      color: _getTypeColor(context, report.type),
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 16),

                  // Title and ID
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          report.title,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '#${report.id}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                            fontFamily: 'Courier',
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Status Badge
                  _buildStatusBadge(context, report.status, l10n),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 8),

              // Metadata Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildMetaInfo(
                    context,
                    Icons.calendar_today,
                    DateFormat('yyyy-MM-dd').format(report.generatedAt),
                  ),
                  _buildMetaInfo(context, Icons.person_outline, report.generatedBy),
                  if (report.itemCount > 0)
                    _buildMetaInfo(
                      context,
                      Icons.list_alt,
                      l10n.items(report.itemCount),
                    ),
                ],
              ),

              // Action Buttons Row (if any actions provided)
              if (onEdit != null || onDelete != null || onPrint != null) ...[
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (onPrint != null)
                      IconButton(
                        icon: const Icon(Icons.print_outlined, size: 20),
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        tooltip: l10n.print,
                        onPressed: onPrint,
                      ),
                    if (onEdit != null && report.status == ReportStatus.draft)
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 20),
                        color: Theme.of(context).colorScheme.primary,
                        tooltip: l10n.edit,
                        onPressed: onEdit,
                      ),
                    if (onDelete != null && report.status == ReportStatus.draft)
                      IconButton(
                        icon: const Icon(Icons.delete_outline, size: 20),
                        color: Theme.of(context).colorScheme.error,
                        tooltip: l10n.delete,
                        onPressed: onDelete,
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBadge(BuildContext context, ReportStatus status, [AppLocalizations? l10n]) {
    final effectiveL10n = l10n ?? AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('ar'));
    final colorScheme = Theme.of(context).colorScheme;
    Color color;
    String text;
    switch (status) {
      case ReportStatus.draft:
        color = colorScheme.tertiary;
        text = effectiveL10n.draft;
        break;
      case ReportStatus.ready:
        color = colorScheme.primary;
        text = effectiveL10n.ready;
        break;
      case ReportStatus.approved:
        color = colorScheme.secondary;
        text = effectiveL10n.approved;
        break;
      case ReportStatus.rejected:
        color = colorScheme.error;
        text = effectiveL10n.rejected;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildMetaInfo(BuildContext context, IconData icon, String text) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      children: [
        Icon(icon, size: 14, color: muted),
        const SizedBox(width: 4),
        Text(text, style: TextStyle(fontSize: 12, color: muted)),
      ],
    );
  }

  Color _getTypeColor(BuildContext context, ReportType type) {
    final colorScheme = Theme.of(context).colorScheme;
    switch (type) {
      case ReportType.inventory:
        return colorScheme.tertiary;
      case ReportType.financial:
        return colorScheme.secondary;
      case ReportType.tests:
        return colorScheme.primary;
      case ReportType.daily:
        return colorScheme.primary;
      case ReportType.monthly:
        return colorScheme.secondary;
      case ReportType.custom:
        return colorScheme.tertiary;
      default:
        return colorScheme.onSurfaceVariant;
    }
  }

  IconData _getTypeIcon(ReportType type) {
    switch (type) {
      case ReportType.inventory:
        return Icons.inventory_2_outlined;
      case ReportType.financial:
        return Icons.attach_money;
      case ReportType.tests:
        return Icons.biotech;
      case ReportType.daily:
        return Icons.today;
      case ReportType.monthly:
        return Icons.calendar_month;
      case ReportType.custom:
        return Icons.dashboard_customize;
      default:
        return Icons.description_outlined;
    }
  }
}
