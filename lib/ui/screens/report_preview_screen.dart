import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import '../../core/localization/app_localizations.dart';
import 'package:flutter/services.dart' show ByteData, rootBundle, Uint8List;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import '../../models/report_model.dart';
import '../../providers/app_provider.dart';
import '../../services/app_log.dart';
import '../../services/report_service.dart';
import '../../services/settings_service.dart';
import '../../utils/arabic_utils.dart';
import '../../utils/report_date_formatter.dart';
import '../widgets/report_templates/lab_report_scope.dart';


AppLocalizations _l10n(BuildContext context) =>
    AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('ar'));

class ReportPreviewScreen extends StatefulWidget {
  final ReportModel report;

  const ReportPreviewScreen({super.key, required this.report});

  static const Map<String, String> _legacyArabicSummaryLabels = {
    'البيان': 'Item',
    'القيمة': 'Value',
    'إجمالي المرضى': 'Total Patients',
    'إجمالي التحاليل': 'Total Tests',
    'الإيرادات': 'Revenue',
    'المبالغ المحصلة': 'Collected Amounts',
    'الديون المتبقية': 'Remaining Debts',
    'المبالغ المتبقية': 'Remaining Debts',
    'المبالغ المدفوعة بالزيادة': 'Overpaid Amounts',
    'تقرير المخزون': 'Inventory Report',
    'اسم المادة': 'Item Name',
    'النوع': 'Type',
    'الكمية': 'Quantity',
    'الوحدة (Unit)': 'Unit',
    'الحالة': 'Status',
  };

  /// Normalizes legacy persisted Arabic summary report titles, column headers,
  /// and row labels to English for LTR preview and PDF export.
  static String normalizeSummaryTextForEnglishLtr(String text) {
    final trimmed = text.trim();
    final mapped = _legacyArabicSummaryLabels[trimmed];
    if (mapped != null) return mapped;
    if (trimmed.startsWith('تقرير موجز')) {
      return trimmed.replaceFirst('تقرير موجز', 'Summary Report');
    }
    return text;
  }

  static final RegExp _arabicCharRegex = RegExp(r'[\u0600-\u06FF]');

  /// Returns [pw.TextDirection.rtl] when [text] contains Arabic characters,
  /// otherwise [pw.TextDirection.ltr].
  @visibleForTesting
  static pw.TextDirection dirFor(String text) =>
      _arabicCharRegex.hasMatch(text) ? pw.TextDirection.rtl : pw.TextDirection.ltr;

  /// Applies [ArabicUtils.fix] only when [text] contains Arabic characters.
  @visibleForTesting
  static String formatPdfText(String text) =>
      dirFor(text) == pw.TextDirection.rtl ? ArabicUtils.fix(text) : text;

  static final RegExp _arabicRunRegex = RegExp(r'[\u0600-\u06FF]+(?:\s+[\u0600-\u06FF]+)*');
  static final RegExp _latinRegex = RegExp(r'[A-Za-z0-9]');
  static const int _maxRowChars = 60;

  /// Splits [text] into contiguous Arabic and non-Arabic segments for BiDi PDF rendering.
  @visibleForTesting
  static List<({String text, bool isArabic})> splitBidiSegments(String text) {
    final segments = <({String text, bool isArabic})>[];
    int lastEnd = 0;
    for (final match in _arabicRunRegex.allMatches(text)) {
      if (match.start > lastEnd) {
        segments.add((text: text.substring(lastEnd, match.start), isArabic: false));
      }
      segments.add((text: match.group(0)!, isArabic: true));
      lastEnd = match.end;
    }
    if (lastEnd < text.length) {
      segments.add((text: text.substring(lastEnd), isArabic: false));
    }
    return segments;
  }

  /// Renders [text] for PDF with per-segment Arabic/Latin direction using [pw.Row]
  /// for short mixed strings (`<= _maxRowChars`) and single [pw.Text] otherwise.
  @visibleForTesting
  static pw.Widget buildBidiText(
    String text, {
    required pw.Font font,
    double fontSize = 10,
  }) {
    final dir = dirFor(text);
    final hasArabic = _arabicCharRegex.hasMatch(text);
    final hasLatin = _latinRegex.hasMatch(text);

    if (hasArabic && hasLatin && text.length <= _maxRowChars) {
      final segments = splitBidiSegments(text);
      final ordered = dir == pw.TextDirection.rtl ? segments.reversed.toList() : segments;
      return pw.Row(
        mainAxisSize: pw.MainAxisSize.min,
        children: ordered.map((seg) {
          final segDir = seg.isArabic ? pw.TextDirection.rtl : pw.TextDirection.ltr;
          final segText = seg.isArabic ? ArabicUtils.fix(seg.text) : seg.text;
          return pw.Text(
            segText,
            style: pw.TextStyle(font: font, fontSize: fontSize),
            textDirection: segDir,
          );
        }).toList(),
      );
    }

    return pw.Text(
      formatPdfText(text),
      style: pw.TextStyle(font: font, fontSize: fontSize),
      textDirection: dir,
    );
  }

  /// Builds a summary PDF table cell with per-cell direction, alignment, and BiDi handling.
  @visibleForTesting
  static pw.Widget buildSummaryTableCell(
    String text, {
    required pw.Font font,
    bool isNumeric = false,
    double fontSize = 10,
  }) {
    final dir = dirFor(text);
    final alignment = isNumeric
        ? pw.Alignment.centerRight
        : (dir == pw.TextDirection.rtl ? pw.Alignment.centerRight : pw.Alignment.centerLeft);
    return pw.Align(
      alignment: alignment,
      child: buildBidiText(text, font: font, fontSize: fontSize),
    );
  }

  /// Renders multi-line PDF notes with per-line BiDi direction and alignment (`fontSize = 12`).
  @visibleForTesting
  static pw.Widget buildPdfNotes(
    String notes, {
    required pw.Font font,
    double fontSize = 12,
  }) {
    final lines = notes.split('\n');
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: lines.map((line) {
        final dir = dirFor(line);
        return pw.Align(
          alignment: dir == pw.TextDirection.rtl
              ? pw.Alignment.centerRight
              : pw.Alignment.centerLeft,
          child: buildBidiText(line, font: font, fontSize: fontSize),
        );
      }).toList(),
    );
  }

  /// Builds a preview table cell with per-cell direction and alignment.
  @visibleForTesting
  static Widget buildPreviewCell(
    String text, {
    bool isNumeric = false,
  }) {
    final isRtl = _arabicCharRegex.hasMatch(text);
    final dir = isRtl ? TextDirection.rtl : TextDirection.ltr;
    final alignment = isNumeric
        ? Alignment.centerRight
        : (isRtl ? Alignment.centerRight : Alignment.centerLeft);
    return Align(
      alignment: alignment,
      child: Text(text, textDirection: dir),
    );
  }

  @override
  State<ReportPreviewScreen> createState() => _ReportPreviewScreenState();
}

class _ReportPreviewScreenState extends State<ReportPreviewScreen> {
  late ReportModel _report;
  final TextEditingController _notesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _report = widget.report;
    _notesController.text = _report.notes ?? '';
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(ReportPreviewScreen.normalizeSummaryTextForEnglishLtr(_report.title)),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: _shareReport,
            tooltip: _l10n(context).shareAction,
          ),
          IconButton(
            icon: const Icon(Icons.print),
            onPressed: _printReport,
            tooltip: _l10n(context).print,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: LabReportScope(
              child: Builder(
                builder: (reportContext) => Column(
                  children: [
                    _buildInfoCard(reportContext),
                    Expanded(child: _buildReportTable(reportContext)),
                  ],
                ),
              ),
            ),
          ),
          _buildActionFooter(),
        ],
      ),
    );
  }

  Widget _buildInfoCard(BuildContext context) {
    return Card(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _l10n(context).reportIdLabel(_report.id),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _getStatusColor(
                      _report.status,
                    ).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: _getStatusColor(_report.status)),
                  ),
                  child: Text(
                    _getStatusText(context, _report.status),
                    style: TextStyle(color: _getStatusColor(_report.status)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _l10n(context).createdAtLabel(ReportDateFormatter.formatDateTime(_report.generatedAt)),
                ),
                Text(_l10n(context).createdByLabel(_report.generatedBy)),
              ],
            ),
            if (_report.metadata.isNotEmpty) ...[
              const Divider(),
              ..._report.metadata.entries.map(
                (e) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Text(
                        '${ReportDateFormatter.getMetadataKeyDisplay(e.key, isArabic: false)}: ',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text('${e.value}'),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildReportTable(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(
            Theme.of(context).primaryColor.withValues(alpha: 0.1),
          ),
          columns: _report.columns
              .map(
                (col) => DataColumn(
                  label: Text(
                    ReportPreviewScreen.normalizeSummaryTextForEnglishLtr(col.title),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  numeric: col.isNumeric,
                ),
              )
              .toList(),
          rows: _report.data.map((row) {
            return DataRow(
              cells: _report.columns.map((col) {
                final rawCell = row[col.key]?.toString() ?? '-';
                final normalized = ReportPreviewScreen.normalizeSummaryTextForEnglishLtr(rawCell);
                return DataCell(
                  ReportPreviewScreen.buildPreviewCell(normalized, isNumeric: col.isNumeric),
                );
              }).toList(),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildActionFooter() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.shadow.withValues(alpha: 0.05),
            offset: const Offset(0, -2),
            blurRadius: 10,
          ),
        ],
      ),
      child: Column(
        children: [
          TextField(
            controller: _notesController,
            decoration: InputDecoration(
              labelText: _l10n(context).additionalNotesLabel,
              border: const OutlineInputBorder(),
            ),
            maxLines: 2,
            onChanged: (val) {
              setState(() {
                _report = _report.copyWith(notes: val);
              });
            },
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: (_report.status == ReportStatus.approved &&
                          !Provider.of<AppProvider>(context).isAdmin)
                      ? null
                      : () async {
                              final currentUser = Provider.of<AppProvider>(context, listen: false).currentUser;
                              if (_report.status == ReportStatus.approved) {
                                final bool? confirm = await showDialog<bool>(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    title: Row(
                                      children: [
                                        Icon(Icons.warning_amber_rounded, color: Theme.of(context).colorScheme.tertiary),
                                        const SizedBox(width: 8),
                                        Text(_l10n(context).warningUnapproveReport),
                                      ],
                                    ),
                                    content: Text(
                                      _l10n(context).confirmRevertApprovedReportDesc,
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(ctx, false),
                                        child: Text(_l10n(context).cancel),
                                      ),
                                      ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Theme.of(context).colorScheme.tertiary,
                                          foregroundColor: Theme.of(context).colorScheme.onPrimary,
                                        ),
                                        onPressed: () => Navigator.pop(ctx, true),
                                        child: Text(_l10n(context).yesRevertToDraft),
                                      ),
                                    ],
                                  ),
                                );

                                if (confirm != true) return;
                              }

                              try {
                                final notes = _notesController.text;
                                final activeUser = currentUser?.fullName ?? currentUser?.username ?? 'System';
                                await ReportService().updateReportStatusAndNotes(
                                  id: _report.id,
                                  status: ReportStatus.draft,
                                  notes: notes,
                                  userName: activeUser,
                                  userId: currentUser?.id,
                                );
                                if (!mounted) return;
                                setState(() {
                                  _report = _report.copyWith(
                                    status: ReportStatus.draft,
                                    notes: notes,
                                  );
                                });
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(_l10n(context).savedAsDraftSuccess)),
                                );
                              } catch (e) {
                                if (!mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(_l10n(context).saveErrorWithDetails(e.toString()))),
                                );
                              }
                            },
                      icon: const Icon(Icons.save_as),
                      label: Text(_l10n(context).saveDraftButton),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _report.status == ReportStatus.approved
                          ? null
                          : () async {
                              try {
                                final notes = _notesController.text;
                                final currentUser = Provider.of<AppProvider>(context, listen: false).currentUser;
                                final activeUser = currentUser?.fullName ?? currentUser?.username ?? 'System';
                                await ReportService().updateReportStatusAndNotes(
                                  id: _report.id,
                                  status: ReportStatus.approved,
                                  notes: notes,
                                  userName: activeUser,
                                  userId: currentUser?.id,
                                );
                            if (!mounted) return;
                            setState(() {
                              _report = _report.copyWith(
                                status: ReportStatus.approved,
                                notes: notes,
                              );
                            });
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(_l10n(context).reportApprovedSuccess)),
                            );
                          } catch (e) {
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(_l10n(context).approveErrorWithDetails(e.toString()))),
                            );
                          }
                        },
                  icon: const Icon(Icons.check_circle),
                  label: Text(_l10n(context).approveReportAction),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.secondary,
                    foregroundColor: Theme.of(context).colorScheme.onPrimary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(ReportStatus status) {
    final colorScheme = Theme.of(context).colorScheme;
    switch (status) {
      case ReportStatus.draft:
        return colorScheme.tertiary;
      case ReportStatus.ready:
        return colorScheme.primary;
      case ReportStatus.approved:
        return colorScheme.secondary;
      case ReportStatus.rejected:
        return colorScheme.error;
    }
  }

  String _getStatusText(BuildContext context, ReportStatus status) {
    switch (status) {
      case ReportStatus.draft:
        return _l10n(context).draft;
      case ReportStatus.ready:
        return _l10n(context).readyForApprovalStatus;
      case ReportStatus.approved:
        return _l10n(context).approved;
      case ReportStatus.rejected:
        return _l10n(context).rejected;
    }
  }

  Future<void> _printReport() async {
    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => _generatePdf(format),
    );
  }

  Future<void> _shareReport() async {
    await Printing.sharePdf(
      bytes: await _generatePdf(PdfPageFormat.a4),
      filename: 'report_${_report.id}.pdf',
    );
  }

  Future<Uint8List> _generatePdf(PdfPageFormat format) async {
    final fontData = await rootBundle.load('assets/fonts/Cairo-Regular.ttf');
    final boldFontData = await rootBundle.load('assets/fonts/Cairo-Bold.ttf');
    final fontBytes = Uint8List.fromList(
      fontData.buffer.asUint8List(fontData.offsetInBytes, fontData.lengthInBytes),
    );
    final boldFontBytes = Uint8List.fromList(
      boldFontData.buffer.asUint8List(boldFontData.offsetInBytes, boldFontData.lengthInBytes),
    );
    final usePreprinted = await SettingsService().getUsePreprintedLetterhead();
    final effectivePageFormat = usePreprinted
        ? format.copyWith(
            marginTop: 141.7, // 5 cm top margin for pre-printed letterhead
          )
        : format;

    final params = _SummaryReportPdfParams(
      reportMap: _report.toMap(),
      fontBytes: fontBytes,
      boldFontBytes: boldFontBytes,
      pageWidth: effectivePageFormat.width,
      pageHeight: effectivePageFormat.height,
      marginTop: effectivePageFormat.marginTop,
      marginBottom: effectivePageFormat.marginBottom,
      marginLeft: effectivePageFormat.marginLeft,
      marginRight: effectivePageFormat.marginRight,
    );

    try {
      return await compute(_buildSummaryReportPdfIsolate, params);
    } catch (e) {
      AppLog.warning('[ReportPreviewScreen._generatePdf] Isolate PDF build failed, falling back to direct build: $e');
      return await _buildSummaryReportPdfIsolate(params);
    }
  }
}

class _SummaryReportPdfParams {
  final Map<String, dynamic> reportMap;
  final Uint8List fontBytes;
  final Uint8List boldFontBytes;
  final double pageWidth;
  final double pageHeight;
  final double marginTop;
  final double marginBottom;
  final double marginLeft;
  final double marginRight;

  const _SummaryReportPdfParams({
    required this.reportMap,
    required this.fontBytes,
    required this.boldFontBytes,
    required this.pageWidth,
    required this.pageHeight,
    required this.marginTop,
    required this.marginBottom,
    required this.marginLeft,
    required this.marginRight,
  });
}

Future<Uint8List> _buildSummaryReportPdfIsolate(_SummaryReportPdfParams params) async {
  final report = ReportModel.fromMap(params.reportMap);
  final ttf = pw.Font.ttf(ByteData.sublistView(params.fontBytes));
  final ttfBold = pw.Font.ttf(ByteData.sublistView(params.boldFontBytes));
  final effectivePageFormat = PdfPageFormat(
    params.pageWidth,
    params.pageHeight,
    marginTop: params.marginTop,
    marginBottom: params.marginBottom,
    marginLeft: params.marginLeft,
    marginRight: params.marginRight,
  );

  final pdf = pw.Document();
  pdf.addPage(
    pw.MultiPage(
      pageFormat: effectivePageFormat,
      theme: pw.ThemeData.withFont(base: ttf, bold: ttfBold),
      footer: (pw.Context context) {
        return pw.Container(
          alignment: pw.Alignment.centerLeft,
          margin: const pw.EdgeInsets.only(top: 10),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('MLMS System', style: const pw.TextStyle(fontSize: 10)),
              pw.Text(
                'Page ${context.pageNumber} of ${context.pagesCount}',
                style: const pw.TextStyle(fontSize: 10),
              ),
            ],
          ),
        );
      },
      build: (pw.Context context) {
        return [
          pw.Header(
            level: 0,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Expanded(
                  child: pw.Text(
                    ArabicUtils.fix(ReportPreviewScreen.normalizeSummaryTextForEnglishLtr(report.title)),
                    style: pw.TextStyle(
                      fontSize: 16,
                      fontWeight: pw.FontWeight.bold,
                      font: ttfBold,
                    ),
                    textDirection: pw.TextDirection.ltr,
                    maxLines: 2,
                  ),
                ),
                pw.SizedBox(width: 12),
                pw.Text(
                  'Report ID: ${report.id}',
                  style: const pw.TextStyle(fontSize: 10),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 14),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Row(
                mainAxisSize: pw.MainAxisSize.min,
                children: [
                  pw.Text(
                    'Generated By: ',
                    style: const pw.TextStyle(fontSize: 10),
                    textDirection: pw.TextDirection.ltr,
                  ),
                  pw.Text(
                    ReportPreviewScreen.formatPdfText(report.generatedBy),
                    style: const pw.TextStyle(fontSize: 10),
                    textDirection: ReportPreviewScreen.dirFor(report.generatedBy),
                  ),
                ],
              ),
              pw.Text(
                'Date: ${ReportDateFormatter.formatDateTime(report.generatedAt)}',
                style: const pw.TextStyle(fontSize: 10),
              ),
            ],
          ),
          if (report.metadata.isNotEmpty) ...[
            pw.SizedBox(height: 8),
            ...report.metadata.entries.map(
              (e) {
                final keyDisplay = ReportDateFormatter.getMetadataKeyDisplay(e.key, isArabic: false);
                final valStr = e.value.toString();
                return pw.Row(
                  mainAxisSize: pw.MainAxisSize.min,
                  children: [
                    pw.Text(
                      '$keyDisplay: ',
                      style: const pw.TextStyle(fontSize: 10),
                      textDirection: pw.TextDirection.ltr,
                    ),
                    pw.Text(
                      ReportPreviewScreen.formatPdfText(valStr),
                      style: const pw.TextStyle(fontSize: 10),
                      textDirection: ReportPreviewScreen.dirFor(valStr),
                    ),
                  ],
                );
              },
            ),
          ],
          pw.SizedBox(height: 14),
          pw.TableHelper.fromTextArray(
            context: context,
            headers: report.columns
                .map((c) => ReportPreviewScreen.formatPdfText(
                      ReportPreviewScreen.normalizeSummaryTextForEnglishLtr(c.title),
                    ))
                .toList(),
            data: report.data.map((row) {
              return report.columns.map((col) {
                final normalized = ReportPreviewScreen.normalizeSummaryTextForEnglishLtr(
                  row[col.key]?.toString() ?? '-',
                );
                return ReportPreviewScreen.buildSummaryTableCell(
                  normalized,
                  font: ttf,
                  isNumeric: col.isNumeric,
                );
              }).toList();
            }).toList(),
            border: pw.TableBorder.all(),
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
              fontSize: 10,
              font: ttfBold,
            ),
            headerDecoration: const pw.BoxDecoration(
              color: PdfColors.blueGrey,
            ),
            cellStyle: pw.TextStyle(font: ttf, fontSize: 10),
            cellPadding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            headerDirection: pw.TextDirection.ltr,
            tableDirection: pw.TextDirection.ltr,
          ),
          if (report.notes != null && report.notes!.isNotEmpty) ...[
            pw.SizedBox(height: 20),
            pw.Text(
              ReportPreviewScreen.formatPdfText(lookupAppLocalizations(const Locale('en')).notesColonLabel),
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, font: ttfBold),
              textDirection: pw.TextDirection.ltr,
            ),
            ReportPreviewScreen.buildPdfNotes(report.notes!, font: ttf),
          ],
        ];
      },
    ),
  );

  return pdf.save();
}
