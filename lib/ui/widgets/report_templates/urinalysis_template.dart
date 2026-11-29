import 'dart:io';
import 'package:flutter/material.dart';
import 'package:lab_managment_system/utils/clinical_utils.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../../models/patient_model.dart';
import '../../../services/app_log.dart';
import '../../../services/settings_service.dart';
import '../../../utils/arabic_utils.dart';
import '../../../core/localization/app_localizations.dart';
import 'lab_report_scope.dart';
import 'report_template.dart';

class UrinalysisTemplate implements ReportTemplate {
  final PatientModel patient;
  final int patientTestId;
  @override
  final List<Map<String, dynamic>> results;
  final String? doctorName;
  final Map<String, dynamic> labSettings;
  final bool isEditable;
  final Function(String fieldName, String value)? onResultChanged;
  @override
  final Map<String, String>? resultsBuffer;
  @override
  final String? comment;

  UrinalysisTemplate({
    required this.patient,
    required this.patientTestId,
    required this.results,
    required this.labSettings,
    this.doctorName,
    this.isEditable = false,
    this.onResultChanged,
    this.resultsBuffer,
    this.comment,
  });

  // --- UI Rendering ---

  @override
  Widget buildUI(BuildContext context) {
    return LabReportScope(
      child: Container(
        padding: const EdgeInsets.all(24),
        color: Colors.white,
        child: SingleChildScrollView(
          child: Column(
            children: [
              _buildUIHeader(),
              const SizedBox(height: 20),
              _buildUIPatientInfo(context),
              const SizedBox(height: 15),
              _buildUITitle(context),
              const SizedBox(height: 20),
              _buildUITable(context),
              if (comment != null && comment!.trim().isNotEmpty) ...[
                const SizedBox(height: 15),
                _buildUIComment(context),
              ],
              const SizedBox(height: 40),
              _buildUISignature(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUIHeader() {
    final bool includeInfo = labSettings['includeLabInfo'] ?? false;
    if (!includeInfo) return const SizedBox(height: 80);

    final labName = labSettings['labName'] ?? SettingsService.defaultLabName;
    final labAddress = labSettings['labAddress'] ?? '';
    final labPhone = labSettings['labPhone'] ?? '';
    final logoPath = labSettings['labLogo'] as String?;

    final nameWidget = Text(
      labName,
      style: const TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.bold,
        color: Colors.blue,
      ),
    );
    final addressWidget = Text(labAddress);
    final phoneWidget = Text('Tel: $labPhone');

    Widget? logoWidget;
    if (logoPath != null &&
        logoPath.isNotEmpty &&
        File(logoPath).existsSync()) {
      logoWidget = Image.file(
        File(logoPath),
        width: 70,
        height: 70,
        fit: BoxFit.contain,
      );
    } else {
      logoWidget = const Icon(Icons.biotech, size: 60, color: Colors.blue);
    }

    final posName =
        labSettings['report_pos_lab_name'] as String? ?? 'top_right';
    final posAddress =
        labSettings['report_pos_lab_address'] as String? ?? 'top_center';
    final posPhone =
        labSettings['report_pos_lab_phone'] as String? ?? 'top_left';
    final posLogo = labSettings['report_pos_lab_logo'] as String? ?? 'top_left';

    final items = {
      'name': {'pos': posName, 'widget': nameWidget},
      'address': {'pos': posAddress, 'widget': addressWidget},
      'phone': {'pos': posPhone, 'widget': phoneWidget},
      'logo': {'pos': posLogo, 'widget': logoWidget},
    };

    return Column(
      children: [
        _buildUIDynamicRow(items, true),
        const SizedBox(height: 8),
        _buildUIDynamicRow(items, false),
      ],
    );
  }

  Widget _buildUIDynamicRow(
    Map<String, Map<String, dynamic>> items,
    bool isTop,
  ) {
    List<Widget> leftWidgets = [];
    List<Widget> centerWidgets = [];
    List<Widget> rightWidgets = [];

    items.forEach((key, val) {
      final pos = (val['pos'] as String?) ?? '';
      final w = val['widget'] as Widget?;
      if (w == null) return;

      if (pos.startsWith(isTop ? 'top_' : 'bottom_')) {
        if (pos.endsWith('_left')) leftWidgets.add(w);
        if (pos.endsWith('_center')) centerWidgets.add(w);
        if (pos.endsWith('_right')) rightWidgets.add(w);
      }
    });

    if (leftWidgets.isEmpty && centerWidgets.isEmpty && rightWidgets.isEmpty) {
      return const SizedBox.shrink();
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: leftWidgets,
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: centerWidgets,
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: rightWidgets,
        ),
      ],
    );
  }

  Widget _buildUIPatientInfo(BuildContext context) {
    const borderColor = LabReportScope.borderColor;
    final ageText = (patient.age != null && patient.age! > 0) ? '${patient.age} y' : '-';
    return Container(
      decoration: BoxDecoration(border: Border.all(color: borderColor)),
      padding: const EdgeInsets.all(8),
      child: Column(
        children: [
          Row(
            children: [
              _uiInfoItem('Name:', patient.name),
              const SizedBox(width: 10),
              _uiInfoItem('Sex:', ClinicalUtils.formatGenderForPdf(patient.gender)),
              const SizedBox(width: 10),
              _uiInfoItem('Age:', ageText),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              _uiInfoItem('Address:', (patient.address != null && patient.address!.trim().isNotEmpty) ? patient.address! : '-'),
              const SizedBox(width: 10),
              _uiInfoItem('Mobile:', patient.phone ?? ''),
              const SizedBox(width: 10),
              _uiInfoItem('ID:', '${patient.dailyId}'),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              _uiInfoItem('Referred by:', ArabicUtils.formatDoctorName(doctorName ?? ''), flex: 3),
              const SizedBox(width: 8),
              _uiInfoItem(
                'Registered:',
                patient.createdAt.toIso8601String().split('T')[0],
                flex: 2,
              ),
              const SizedBox(width: 8),
              _uiInfoItem('PID:', (patient.fileNo != null && patient.fileNo!.trim().isNotEmpty) ? patient.fileNo! : '-', flex: 1),
            ],
          ),
        ],
      ),
    );
  }

  Widget _uiInfoItem(String label, String value, {int flex = 1}) {
    return Expanded(
      flex: flex,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 11),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUITitle(BuildContext context) {
    const borderColor = LabReportScope.borderColor;
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 8),
        decoration: BoxDecoration(
          border: Border.all(color: borderColor, width: 2),
        ),
        child: const Text(
          'Urinalysis',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Widget _buildUITable(BuildContext context) {
    const borderColor = LabReportScope.borderColor;
    const testHeader = 'Test';
    const resultHeader = 'Result';
    const refHeader = 'Reference Range';
    return Table(
      border: const TableBorder(
        top: BorderSide(color: borderColor),
        bottom: BorderSide(color: borderColor),
        left: BorderSide(color: borderColor),
        right: BorderSide(color: borderColor),
      ),
      columnWidths: const {
        0: FlexColumnWidth(2.5),
        1: FlexColumnWidth(2),
        2: FlexColumnWidth(2),
      },
      children: [
        // Header Row
        const TableRow(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: borderColor)),
          ),
          children: [
            Padding(
              padding: EdgeInsets.all(8),
              child: Text(
                testHeader,
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(8),
              child: Text(
                resultHeader,
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(8),
              child: Text(
                refHeader,
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        ..._buildSectionRows(context, 'Physical examination:', [
          'Volume',
          'Aspect',
          'Color',
          'Deposit',
        ]),
        ..._buildSectionRows(context, 'Chemical examination:', [
          'Reaction ( PH )',
          'Sp.Gr',
          'Albumin',
          'Glucose',
          'ketone',
          'Bilirubin',
          'Urobilinogen',
          'Nitrite',
          'Blood',
          'Leucocytes',
        ]),
        ..._buildSectionRows(context, 'Microscopic examination:', [
          'Pus cells',
          'RBCs',
          'Epithelial Cells',
          'Crystals',
          'Castes',
          'Amorphous',
          'Ova',
          'Other',
        ]),
      ],
    );
  }

  List<TableRow> _buildSectionRows(BuildContext context, String sectionTitle, List<String> fields) {
    final displaySectionTitle = sectionTitle;
    List<TableRow> rows = [];
    rows.add(
      TableRow(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
            child: Text(
              displaySectionTitle,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
          const SizedBox(),
          const SizedBox(),
        ],
      ),
    );

    for (var f in fields) {
      final resultData = results.firstWhere(
        (r) => r['field_name'].toString().toLowerCase() == f.toLowerCase(),
        orElse: () => <String, dynamic>{'field_name': f, 'unit': '', 'default_range': ''},
      );
      rows.add(_buildUIResultRow(context, resultData));
    }
    return rows;
  }

  TableRow _buildUIResultRow(BuildContext context, Map<String, dynamic> r) {
    final String fieldName = r['field_name'];
    final String bufferKey = '${patientTestId}_$fieldName';

    // Single source of truth: check buffer, fallback to DB results
    String value = '';
    if (resultsBuffer != null &&
        resultsBuffer!.containsKey(bufferKey) &&
        resultsBuffer![bufferKey]!.isNotEmpty) {
      value = resultsBuffer![bufferKey]!;
    } else {
      value = r['result_value']?.toString() ?? '';
    }

    final String refRange = getDefaultRange(fieldName);
    const defaultTextColor = LabReportScope.textColor;
    final style = getSmartColor(value, refRange, defaultTextColor);
    final displayLabel = fieldName == 'Castes' ? 'Casts' : fieldName;

    return TableRow(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Text(displayLabel),
        ),
        Padding(
          padding: const EdgeInsets.all(4),
          child: isEditable
              ? TextFormField(
                  key: ValueKey('${patientTestId}_$fieldName'),
                  initialValue: value,
                  style: style,
                  textAlign: TextAlign.center,
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    border: InputBorder.none,
                    hintText: '...',
                  ),
                  onChanged: (v) => onResultChanged?.call(fieldName, v),
                )
              : Center(child: Text(value, style: style)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Text(
            refRange,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12),
          ),
        ),
      ],
    );
  }

  Widget _buildUIComment(BuildContext context) {
    const borderColor = LabReportScope.borderColor;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(border: Border.all(color: borderColor)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Comment:',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
          ),
          const SizedBox(height: 4),
          Text(comment ?? ''),
        ],
      ),
    );
  }

  Widget _buildUISignature() {
    return const Align(
      alignment: Alignment.centerRight,
      child: Padding(
        padding: EdgeInsets.only(right: 40),
        child: Text(
          'Signature',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontStyle: FontStyle.italic,
          ),
        ),
      ),
    );
  }

  // --- PDF Rendering ---

  @override
  List<pw.Widget> buildPdf(pw.Context context, pw.Font regular, pw.Font bold) {
    return [
      _buildPdfHeader(),
      pw.SizedBox(height: 8),
      _buildPdfPatientInfo(regular, bold),
      pw.SizedBox(height: 6),
      _buildPdfTitle(bold),
      pw.SizedBox(height: 8),
      _buildPdfTable(regular, bold),
      if (comment != null && comment!.trim().isNotEmpty) ...[
        pw.SizedBox(height: 6),
        _buildPdfComment(regular, bold),
      ],
      pw.SizedBox(height: 16),
      _buildPdfSignature(bold),
    ];
  }

  pw.Widget _buildPdfHeader() {
    final bool usePreprinted =
        labSettings['use_preprinted_letterhead'] == true ||
        labSettings['use_preprinted_letterhead'] == 'true';
    if (usePreprinted) return pw.SizedBox.shrink();

    final bool includeInfo = labSettings['includeLabInfo'] ?? false;
    if (!includeInfo) return pw.SizedBox(height: 50);

    final labName = labSettings['labName'] ?? SettingsService.defaultLabName;
    final labAddress = labSettings['labAddress'] ?? '';
    final labPhone = labSettings['labPhone'] ?? '';
    final logoPath = labSettings['labLogo'] as String?;

    final nameWidget = pw.Text(
      ClinicalUtils.normalizePdfText(labName),
      style: pw.TextStyle(
        fontSize: 16,
        fontWeight: pw.FontWeight.bold,
        color: PdfColors.black,
      ),
      textDirection: pw.TextDirection.rtl,
    );
    final addressWidget = pw.Text(
      ClinicalUtils.normalizePdfText(labAddress),
      style: const pw.TextStyle(fontSize: 8.5),
      textDirection: pw.TextDirection.rtl,
    );
    final phoneWidget = pw.Text(
      ClinicalUtils.normalizePdfText('Tel: $labPhone'),
      style: const pw.TextStyle(fontSize: 8.5),
      textDirection: pw.TextDirection.rtl,
    );

    pw.Widget? logoWidget;
    if (logoPath != null &&
        logoPath.isNotEmpty &&
        File(logoPath).existsSync()) {
      try {
        final logoImage = pw.MemoryImage(File(logoPath).readAsBytesSync());
        logoWidget = pw.Container(
          height: 48,
          width: 48,
          child: pw.Image(logoImage, fit: pw.BoxFit.contain),
        );
      } catch (e) {
        AppLog.warning('[UrinalysisTemplate._buildPdfHeader] Failed to load lab logo from "$logoPath": $e');
        logoWidget = null;
      }
    }

    final posName =
        labSettings['report_pos_lab_name'] as String? ?? 'top_right';
    final posAddress =
        labSettings['report_pos_lab_address'] as String? ?? 'top_center';
    final posPhone =
        labSettings['report_pos_lab_phone'] as String? ?? 'top_left';
    final posLogo = labSettings['report_pos_lab_logo'] as String? ?? 'top_left';

    final items = {
      'name': {'pos': posName, 'widget': nameWidget},
      'address': {'pos': posAddress, 'widget': addressWidget},
      'phone': {'pos': posPhone, 'widget': phoneWidget},
      'logo': {'pos': posLogo, 'widget': logoWidget},
    };

    return pw.Column(
      children: [
        _buildPdfDynamicRow(items, true),
        pw.SizedBox(height: 4),
        _buildPdfDynamicRow(items, false),
      ],
    );
  }

  pw.Widget _buildPdfDynamicRow(
    Map<String, Map<String, dynamic>> items,
    bool isTop,
  ) {
    List<pw.Widget> leftWidgets = [];
    List<pw.Widget> centerWidgets = [];
    List<pw.Widget> rightWidgets = [];

    items.forEach((key, val) {
      final pos = (val['pos'] as String?) ?? '';
      final w = val['widget'] as pw.Widget?;
      if (w == null) return;

      if (pos.startsWith(isTop ? 'top_' : 'bottom_')) {
        if (pos.endsWith('_left')) leftWidgets.add(w);
        if (pos.endsWith('_center')) centerWidgets.add(w);
        if (pos.endsWith('_right')) rightWidgets.add(w);
      }
    });

    if (leftWidgets.isEmpty && centerWidgets.isEmpty && rightWidgets.isEmpty) {
      return pw.SizedBox.shrink();
    }

    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: leftWidgets,
        ),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: centerWidgets,
        ),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: rightWidgets,
        ),
      ],
    );
  }

  pw.Widget _buildPdfPatientInfo(pw.Font regular, pw.Font bold) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.black, width: 0.8),
      ),
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: pw.Column(
        children: [
          pw.Row(
            children: [
              _pdfInfoItem('Name:', patient.name, bold, regular),
              pw.SizedBox(width: 8),
              _pdfInfoItem('Sex:', ClinicalUtils.formatGenderForPdf(patient.gender), bold, regular),
              pw.SizedBox(width: 8),
              _pdfInfoItem(
                'Age:',
                (patient.age != null && patient.age! > 0) ? '${patient.age} y' : '-',
                bold,
                regular,
              ),
            ],
          ),
          pw.SizedBox(height: 3),
          pw.Row(
            children: [
              _pdfInfoItem('Address:', (patient.address != null && patient.address!.trim().isNotEmpty) ? patient.address! : '-', bold, regular),
              pw.SizedBox(width: 8),
              _pdfInfoItem('Mobile:', patient.phone ?? '', bold, regular),
              pw.SizedBox(width: 8),
              _pdfInfoItem('ID:', '${patient.dailyId}', bold, regular),
            ],
          ),
          pw.SizedBox(height: 3),
          pw.Row(
            children: [
              _pdfInfoItem('Referred by:', ArabicUtils.formatDoctorName(doctorName ?? ''), bold, regular),
              pw.SizedBox(width: 8),
              _pdfInfoItem(
                'Registered:',
                patient.createdAt.toIso8601String().split('T')[0],
                bold,
                regular,
              ),
              pw.SizedBox(width: 8),
              _pdfInfoItem('PID:', (patient.fileNo != null && patient.fileNo!.trim().isNotEmpty) ? patient.fileNo! : '-', bold, regular),
            ],
          ),
        ],
      ),
    );
  }

  pw.Widget _pdfInfoItem(
    String label,
    String value,
    pw.Font bold,
    pw.Font regular,
  ) {
    return pw.Expanded(
      child: pw.Row(
        children: [
          pw.Text(label, style: pw.TextStyle(font: bold, fontSize: 8.5)),
          pw.SizedBox(width: 3),
          pw.Expanded(
            child: pw.Text(
              ClinicalUtils.normalizePdfText(value),
              style: pw.TextStyle(font: regular, fontSize: 8.5),
              textDirection: pw.TextDirection.rtl,
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildPdfTitle(pw.Font bold) {
    return pw.Center(
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 24, vertical: 4),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColors.black, width: 1.5),
        ),
        child: pw.Text(
          'Urinalysis',
          style: pw.TextStyle(fontSize: 14, font: bold),
        ),
      ),
    );
  }

  pw.Widget _buildPdfTable(pw.Font regular, pw.Font bold) {
    return pw.Table(
      border: const pw.TableBorder(
        top: pw.BorderSide(color: PdfColors.black, width: 0.8),
        bottom: pw.BorderSide(color: PdfColors.black, width: 0.8),
        left: pw.BorderSide(color: PdfColors.black, width: 0.8),
        right: pw.BorderSide(color: PdfColors.black, width: 0.8),
        horizontalInside: pw.BorderSide.none,
        verticalInside: pw.BorderSide.none,
      ),
      columnWidths: const {
        0: pw.FlexColumnWidth(2.5),
        1: pw.FlexColumnWidth(2),
        2: pw.FlexColumnWidth(2),
      },
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(
            border: pw.TableBorder(
              bottom: pw.BorderSide(color: PdfColors.black, width: 0.8),
            ),
          ),
          children: [
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              child: pw.Text('Test', style: pw.TextStyle(font: bold, fontSize: 9)),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              child: pw.Center(
                child: pw.Text('Result', style: pw.TextStyle(font: bold, fontSize: 9)),
              ),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              child: pw.Center(
                child: pw.Text(
                  'Reference Range',
                  style: pw.TextStyle(font: bold, fontSize: 9),
                ),
              ),
            ),
          ],
        ),
        ..._buildPdfSectionRows(
          'Physical examination:',
          ['Volume', 'Aspect', 'Color', 'Deposit'],
          regular,
          bold,
        ),
        ..._buildPdfSectionRows(
          'Chemical examination:',
          [
            'Reaction ( PH )',
            'Sp.Gr',
            'Albumin',
            'Glucose',
            'ketone',
            'Bilirubin',
            'Urobilinogen',
            'Nitrite',
            'Blood',
            'Leucocytes',
          ],
          regular,
          bold,
        ),
        ..._buildPdfSectionRows(
          'Microscopic examination:',
          [
            'Pus cells',
            'RBCs',
            'Epithelial Cells',
            'Crystals',
            'Castes',
            'Amorphous',
            'Ova',
            'Other',
          ],
          regular,
          bold,
        ),
        ..._buildPdfCustomFieldsRows(regular, bold),
      ],
    );
  }

  List<pw.TableRow> _buildPdfCustomFieldsRows(pw.Font regular, pw.Font bold) {
    final standardFields = {
      'volume', 'aspect', 'color', 'deposit',
      'reaction ( ph )', 'sp.gr', 'albumin', 'glucose', 'ketone',
      'bilirubin', 'urobilinogen', 'nitrite', 'blood', 'leucocytes',
      'pus cells', 'rbcs', 'epithelial cells', 'crystals', 'castes',
      'amorphous', 'ova', 'other',
    };

    final customResults = results.where((r) {
      final name = r['field_name']?.toString().toLowerCase() ?? '';
      return name.isNotEmpty && !standardFields.contains(name);
    }).toList();

    if (customResults.isEmpty) return [];

    List<pw.TableRow> rows = [];
    rows.add(
      pw.TableRow(
        children: [
          pw.Padding(
            padding: const pw.EdgeInsets.fromLTRB(6, 4, 6, 1),
            child: pw.Text(
              'Additional / Custom tests:',
              style: pw.TextStyle(
                font: bold,
                fontSize: 8.5,
                decoration: pw.TextDecoration.underline,
              ),
            ),
          ),
          pw.SizedBox(),
          pw.SizedBox(),
        ],
      ),
    );

    for (var r in customResults) {
      final String rawFieldName = r['field_name'] ?? '';
      final String bufferKey = '${patientTestId}_$rawFieldName';
      final String rawVal = (resultsBuffer != null && resultsBuffer!.containsKey(bufferKey))
          ? resultsBuffer![bufferKey]!
          : (r['result_value']?.toString() ?? '');
      final String rawRefRange = r['normal_range']?.toString() ?? r['default_range']?.toString() ?? '-';

      final String fieldName = ClinicalUtils.sanitizePdfText(rawFieldName);
      final String val = ClinicalUtils.sanitizePdfText(rawVal);
      final String refRange = ClinicalUtils.sanitizePdfText(rawRefRange);
      final style = _getPdfSmartStyle(val, refRange, regular, bold);

      rows.add(
        pw.TableRow(
          children: [
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              child: pw.Text(fieldName, style: pw.TextStyle(font: regular, fontSize: 8)),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
              child: pw.Center(child: pw.Text(val, style: style)),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              child: pw.Center(
                child: pw.Text(refRange, style: pw.TextStyle(font: regular, fontSize: 8)),
              ),
            ),
          ],
        ),
      );
    }
    return rows;
  }

  List<pw.TableRow> _buildPdfSectionRows(
    String sectionTitle,
    List<String> fields,
    pw.Font regular,
    pw.Font bold,
  ) {
    List<pw.TableRow> rows = [];
    rows.add(
      pw.TableRow(
        children: [
          pw.Padding(
            padding: const pw.EdgeInsets.fromLTRB(6, 4, 6, 1),
            child: pw.Text(
              sectionTitle,
              style: pw.TextStyle(
                font: bold,
                fontSize: 8.5,
                decoration: pw.TextDecoration.underline,
              ),
            ),
          ),
          pw.SizedBox(),
          pw.SizedBox(),
        ],
      ),
    );

    for (var f in fields) {
      final String bufferKey = '${patientTestId}_$f';

      // Single source of truth: check buffer, fallback to DB results
      String rawValue = '';
      if (resultsBuffer != null &&
          resultsBuffer!.containsKey(bufferKey) &&
          resultsBuffer![bufferKey]!.isNotEmpty) {
        rawValue = resultsBuffer![bufferKey]!;
      } else {
        final match = results.firstWhere(
          (r) => r['field_name'].toString().toLowerCase() == f.toLowerCase(),
          orElse: () => <String, dynamic>{},
        );
        rawValue = match['result_value']?.toString() ?? '';
      }

      final String value = ClinicalUtils.sanitizePdfText(rawValue);
      final String refRange = ClinicalUtils.sanitizePdfText(getDefaultRange(f));
      final style = _getPdfSmartStyle(value, refRange, regular, bold);

      rows.add(
        pw.TableRow(
          children: [
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 1.5,
              ),
              child: pw.Text(f == 'Castes' ? 'Casts' : f, style: pw.TextStyle(font: regular, fontSize: 8)),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
              child: pw.Center(child: pw.Text(value, style: style)),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 1.5,
              ),
              child: pw.Center(
                child: pw.Text(refRange, style: pw.TextStyle(font: regular, fontSize: 8)),
              ),
            ),
          ],
        ),
      );
    }
    return rows;
  }

  pw.Widget _buildPdfComment(pw.Font regular, pw.Font bold) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text('Comment:', style: pw.TextStyle(font: bold, fontSize: 8.5)),
        pw.SizedBox(height: 2),
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(4),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.black, width: 0.5),
          ),
          child: pw.Text(
            ClinicalUtils.normalizePdfText(comment!),
            style: pw.TextStyle(font: regular, fontSize: 8),
            textDirection: pw.TextDirection.rtl,
          ),
        ),
      ],
    );
  }

  pw.Widget _buildPdfSignature(pw.Font bold) {
    return pw.Align(
      alignment: pw.Alignment.centerRight,
      child: pw.Padding(
        padding: const pw.EdgeInsets.only(right: 30),
        child: pw.Text(
          'Signature',
          style: pw.TextStyle(font: bold, fontSize: 9, fontStyle: pw.FontStyle.italic),
        ),
      ),
    );
  }

  // --- Logic ---

  static String getLocalizedParameterName(String field, [AppLocalizations? l10n]) {
    if (l10n == null) {
      return field == 'Castes' ? 'Casts' : field;
    }
    final normalized = field.trim().toLowerCase();
    switch (normalized) {
      case 'volume':
        return l10n.volume;
      case 'aspect':
        return l10n.aspect;
      case 'color':
        return l10n.color;
      case 'deposit':
        return l10n.deposit;
      case 'reaction ( ph )':
      case 'reaction (ph)':
      case 'reaction ph':
      case 'reaction':
        return l10n.reactionPh;
      case 'sp.gr':
      case 'sp.gr.':
      case 'spgr':
        return l10n.spGr;
      case 'albumin':
        return l10n.albumin;
      case 'glucose':
        return l10n.glucose;
      case 'ketone':
        return l10n.ketone;
      case 'bilirubin':
        return l10n.bilirubin;
      case 'urobilinogen':
        return l10n.urobilinogen;
      case 'nitrite':
        return l10n.nitrite;
      case 'blood':
        return l10n.blood;
      case 'leucocytes':
      case 'leukocytes':
        return l10n.leucocytes;
      case 'pus cells':
        return l10n.pusCells;
      case 'rbcs':
      case 'rbc':
        return l10n.rbcs;
      case 'epithelial cells':
        return l10n.epithelialCells;
      case 'crystals':
        return l10n.crystals;
      case 'castes':
      case 'casts':
        return l10n.castes;
      case 'amorphous':
        return l10n.amorphous;
      case 'ova':
        return l10n.ova;
      case 'other':
        return l10n.other;
      default:
        return field == 'Castes' ? 'Casts' : field;
    }
  }

  static String getLocalizedSectionTitle(String sectionTitle, [AppLocalizations? l10n]) {
    if (l10n == null) return sectionTitle;
    final normalized = sectionTitle.trim().toLowerCase();
    if (normalized.contains('physical')) {
      return l10n.physicalExamination;
    } else if (normalized.contains('chemical')) {
      return l10n.chemicalExamination;
    } else if (normalized.contains('microscopic')) {
      return l10n.microscopicExamination;
    }
    return sectionTitle;
  }

  static String getDefaultRange(String field) {
    const defaults = {
      'Volume': '>400 ml / day',
      'Aspect': 'Clear',
      'Color': 'Yellow',
      'Deposit': 'Nil',
      'Reaction ( PH )': 'Acidic',
      'Sp.Gr': '1015 - 1025',
      'Albumin': 'Nil',
      'Glucose': 'Nil',
      'ketone': 'Nil',
      'Bilirubin': 'Nil',
      'Urobilinogen': 'Normal Trace',
      'Nitrite': 'Nil',
      'Blood': 'Nil',
      'Leucocytes': 'Nil',
      'Pus cells': '0 - 5 / HPF',
      'RBCs': '0 - 5 / HPF',
      'Epithelial Cells': 'Nil',
      'Crystals': 'Nil',
      'Castes': 'Nil',
      'Amorphous': 'Nil',
      'Ova': 'Nil',
      'Other': 'Nil',
    };
    return defaults[field] ?? '';
  }

  static TextStyle getSmartColor(String value, String ref, [Color? defaultColor]) {
    return ClinicalUtils.getSmartColor(value, ref, defaultColor);
  }

  static pw.TextStyle getPdfSmartStyle(
    String value,
    String ref,
    pw.Font regular,
    pw.Font bold,
  ) {
    return ClinicalUtils.getPdfSmartStyle(value, ref, regular, bold);
  }

  pw.TextStyle _getPdfSmartStyle(
    String value,
    String ref,
    pw.Font regular,
    pw.Font bold,
  ) {
    return ClinicalUtils.getPdfSmartStyle(value, ref, regular, bold);
  }
}
