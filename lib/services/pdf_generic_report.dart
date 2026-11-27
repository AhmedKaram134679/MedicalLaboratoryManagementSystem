import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/patient_model.dart';
import '../services/settings_service.dart';
import '../utils/clinical_utils.dart';
import 'app_log.dart';
import 'pdf_font_cache.dart';
import 'pdf_save_helpers.dart';

/// Builds and caches generic (non-template) clinical PDF reports.
class PdfGenericReportBuilder {
  const PdfGenericReportBuilder({
    PdfFontCache fontCache = const PdfFontCache(),
  }) : _fontCache = fontCache;

  final PdfFontCache _fontCache;

  Future<File> generateTestReport({
    required PatientModel patient,
    required String testName,
    required List<Map<String, dynamic>> results,
    String? comment,
    int? patientTestId,
    String? status,
    String? updatedAt,
    String? doctorName,
    String? address,
  }) async {
    final cacheDir = await _fontCache.getCacheDir();

    final settings = SettingsService();
    final headerPath = await settings.getReportHeaderPath();
    final footerPath = await settings.getReportFooterPath();
    final labName = await settings.getLabName() ?? SettingsService.defaultLabName;
    final labAddress = await settings.getLabAddress() ?? '';
    final labPhone = await settings.getLabPhone() ?? '';
    final labLogoPath = await settings.getLabLogoPath();
    final includeLabInfo = await settings.getReportIncludeInfo();
    final posName = await settings.getReportPosLabName();
    final posAddress = await settings.getReportPosLabAddress();
    final posPhone = await settings.getReportPosLabPhone();
    final posLogo = await settings.getReportPosLabLogo();

    final settingsFingerprint = PdfFontCache.computeReportSettingsFingerprint(
      labName: labName,
      labAddress: labAddress,
      labPhone: labPhone,
      labLogoPath: labLogoPath,
      headerPath: headerPath,
      footerPath: footerPath,
      includeLabInfo: includeLabInfo,
      posName: posName,
      posAddress: posAddress,
      posPhone: posPhone,
      posLogo: posLogo,
    );

    // Generate a secure cache key
    // Invalidate if: Results change, status changes, test name changes, or lab settings change
    final String cacheKey =
        'report_${patientTestId ?? 'unknown'}_${status ?? 'Draft'}_${(updatedAt ?? 'unknown').replaceAll(':', '-')}_${testName}_$settingsFingerprint.pdf';
    final file = File(p.join(cacheDir.path, cacheKey));

    if (file.existsSync()) {
      return file;
    }

    await _fontCache.cleanupCache(cacheDir);

    // Load raw asset bytes on main isolate before offloading full PDF construction + layout + save
    final Uint8List? logoBytes = (labLogoPath != null && File(labLogoPath).existsSync())
        ? await File(labLogoPath).readAsBytes()
        : null;
    final Uint8List? headerBytes =
        (headerPath != null && headerPath.isNotEmpty && File(headerPath).existsSync())
            ? await File(headerPath).readAsBytes()
            : null;
    final Uint8List? footerBytes =
        (footerPath != null && footerPath.isNotEmpty && File(footerPath).existsSync())
            ? await File(footerPath).readAsBytes()
            : null;

    final regularFontBytes = await _fontCache.getRegularFontBytes();
    final boldFontBytes = await _fontCache.getBoldFontBytes();

    final isolateParams = _GenericReportIsolateParams(
      patientMap: patient.toMap(),
      testName: testName,
      results: results,
      comment: comment,
      labName: labName,
      labAddress: labAddress,
      labPhone: labPhone,
      includeLabInfo: includeLabInfo,
      posName: posName,
      posAddress: posAddress,
      posPhone: posPhone,
      posLogo: posLogo,
      logoBytes: logoBytes,
      headerBytes: headerBytes,
      footerBytes: footerBytes,
      regularFontBytes: regularFontBytes,
      boldFontBytes: boldFontBytes,
    );

    Uint8List pdfBytes;
    try {
      pdfBytes = await compute(_buildGenericReportPdfIsolate, isolateParams);
    } catch (e) {
      AppLog.warning('[PdfService.generateTestReport] Isolate build failed, falling back to direct build: $e');
      pdfBytes = await _buildGenericReportPdfIsolate(isolateParams);
    }

    await file.writeAsBytes(pdfBytes);
    return file;
  }

  /// Builds the generic (non-template) clinical report layout in standardized
  /// English Left-to-Right (LTR) format aligned with specialized report templates.
  pw.Widget buildGenericReportContent({
    required PatientModel patient,
    required String testName,
    required List<Map<String, dynamic>> results,
    String? comment,
    pw.Widget? headerWidget,
    pw.Widget? footerWidget,
  }) {
    final ageText = (patient.age != null && patient.age! > 0) ? '${patient.age} y' : '-';
    final sexText = ClinicalUtils.formatGenderForPdf(patient.gender);
    final dateText = patient.createdAt.toIso8601String().split('T')[0];

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        // Header
        if (headerWidget != null) headerWidget,
        pw.Divider(thickness: 2, color: PdfColors.blueGrey),

        pw.SizedBox(height: 20),

        // Patient Info Bar (English LTR, aligned with template layout)
        pw.Container(
          padding: const pw.EdgeInsets.all(12),
          decoration: const pw.BoxDecoration(
            color: PdfColors.grey100,
            borderRadius: pw.BorderRadius.all(pw.Radius.circular(8)),
          ),
          child: pw.Column(
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Expanded(
                    child: pw.Text(
                      'Name: ${ClinicalUtils.sanitizePdfText(patient.name)}',
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                      textDirection: pw.TextDirection.ltr,
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Text(
                      'Patient ID: ${patient.dailyId}',
                      textAlign: pw.TextAlign.center,
                      textDirection: pw.TextDirection.ltr,
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Text(
                      'Date: $dateText',
                      textAlign: pw.TextAlign.right,
                      textDirection: pw.TextDirection.ltr,
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 8),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Expanded(
                    child: pw.Text(
                      'Age: $ageText',
                      textDirection: pw.TextDirection.ltr,
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Text(
                      'Sex: $sexText',
                      textAlign: pw.TextAlign.center,
                      textDirection: pw.TextDirection.ltr,
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Text(
                      'Mobile: ${ClinicalUtils.sanitizePdfText(patient.phone ?? '-')}',
                      textAlign: pw.TextAlign.right,
                      textDirection: pw.TextDirection.ltr,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 30),

        // Test Title
        pw.Center(
          child: pw.Container(
            padding: const pw.EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 5,
            ),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: PdfColors.blue, width: 2),
              ),
            ),
            child: pw.Text(
              ClinicalUtils.sanitizePdfText(testName),
              style: pw.TextStyle(
                fontSize: 18,
                fontWeight: pw.FontWeight.bold,
              ),
              textDirection: pw.TextDirection.ltr,
            ),
          ),
        ),
        pw.SizedBox(height: 25),

        // Results Table
        pw.Table(
          border: pw.TableBorder.symmetric(
            inside: const pw.BorderSide(color: PdfColors.grey300),
            outside: const pw.BorderSide(color: PdfColors.grey400),
          ),
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.blue50),
              children: [
                PdfSaveHelpers.tableHeader('Test', textDirection: pw.TextDirection.ltr),
                PdfSaveHelpers.tableHeader('Result', textDirection: pw.TextDirection.ltr),
                PdfSaveHelpers.tableHeader('Unit', textDirection: pw.TextDirection.ltr),
                PdfSaveHelpers.tableHeader('Reference Range', textDirection: pw.TextDirection.ltr),
              ],
            ),
            ...results.map(
              (r) => pw.TableRow(
                children: [
                  PdfSaveHelpers.tableCell(
                    ClinicalUtils.sanitizePdfText((r['field_name'] ?? '').toString()),
                    textDirection: pw.TextDirection.ltr,
                  ),
                  PdfSaveHelpers.tableCell(
                    ClinicalUtils.sanitizePdfText((r['result_value'] ?? '').toString()),
                    isAbnormal: r['is_abnormal'] == 1,
                    textDirection: pw.TextDirection.ltr,
                  ),
                  PdfSaveHelpers.tableCell(
                    ClinicalUtils.sanitizePdfText((r['unit'] ?? '').toString()),
                    textDirection: pw.TextDirection.ltr,
                  ),
                  PdfSaveHelpers.tableCell(
                    ClinicalUtils.sanitizePdfText((r['normal_range'] ?? '-').toString()),
                    textDirection: pw.TextDirection.ltr,
                  ),
                ],
              ),
            ),
          ],
        ),

        if (comment != null && comment.isNotEmpty) ...[
          pw.SizedBox(height: 20),
          pw.Text(
            'Comment:',
            style: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 12,
            ),
            textDirection: pw.TextDirection.ltr,
          ),
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey200),
            ),
            child: pw.Text(
              ClinicalUtils.sanitizePdfText(comment),
              style: const pw.TextStyle(fontSize: 11),
              textDirection: pw.TextDirection.ltr,
            ),
          ),
        ],

        pw.Spacer(),
        pw.Divider(color: PdfColors.grey200),
        if (footerWidget != null) footerWidget,
      ],
    );
  }
}

class _GenericReportIsolateParams {
  final Map<String, dynamic> patientMap;
  final String testName;
  final List<Map<String, dynamic>> results;
  final String? comment;
  final String labName;
  final String labAddress;
  final String labPhone;
  final bool includeLabInfo;
  final String posName;
  final String posAddress;
  final String posPhone;
  final String posLogo;
  final Uint8List? logoBytes;
  final Uint8List? headerBytes;
  final Uint8List? footerBytes;
  final Uint8List? regularFontBytes;
  final Uint8List? boldFontBytes;

  const _GenericReportIsolateParams({
    required this.patientMap,
    required this.testName,
    required this.results,
    this.comment,
    required this.labName,
    required this.labAddress,
    required this.labPhone,
    required this.includeLabInfo,
    required this.posName,
    required this.posAddress,
    required this.posPhone,
    required this.posLogo,
    this.logoBytes,
    this.headerBytes,
    this.footerBytes,
    this.regularFontBytes,
    this.boldFontBytes,
  });
}

Future<Uint8List> _buildGenericReportPdfIsolate(_GenericReportIsolateParams params) async {
  const builder = PdfGenericReportBuilder();
  final cairoRegular = params.regularFontBytes != null
      ? pw.Font.ttf(ByteData.sublistView(params.regularFontBytes!))
      : pw.Font.helvetica();
  final cairoBold = params.boldFontBytes != null
      ? pw.Font.ttf(ByteData.sublistView(params.boldFontBytes!))
      : pw.Font.helveticaBold();

  final patient = PatientModel.fromMap(params.patientMap);
  final nameWidget = pw.Text(
    PdfSaveHelpers.fix(params.labName),
    style: pw.TextStyle(
      fontSize: 22,
      fontWeight: pw.FontWeight.bold,
      color: PdfColors.blue900,
    ),
    textDirection: pw.TextDirection.ltr,
  );
  final addressWidget = pw.Text(
    PdfSaveHelpers.fix(params.labAddress),
    style: const pw.TextStyle(fontSize: 10),
    textDirection: pw.TextDirection.ltr,
  );
  final phoneWidget = pw.Text(
    'Tel: ${params.labPhone}',
    style: const pw.TextStyle(fontSize: 10),
    textDirection: pw.TextDirection.ltr,
  );

  pw.Widget? logoWidget;
  if (params.logoBytes != null) {
    final logoImage = pw.MemoryImage(params.logoBytes!);
    logoWidget = pw.Container(
      height: 80,
      width: 80,
      child: pw.Image(logoImage, fit: pw.BoxFit.contain),
    );
  }

  pw.Widget headerWidget;
  pw.Widget footerWidget;
  if (!params.includeLabInfo) {
    headerWidget = pw.SizedBox(height: 100);
    footerWidget = pw.SizedBox(height: 50);
  } else if (params.headerBytes != null) {
    headerWidget = pw.Container(
      height: 100,
      width: double.infinity,
      child: pw.Image(pw.MemoryImage(params.headerBytes!), fit: pw.BoxFit.fill),
    );
    footerWidget = params.footerBytes != null
        ? pw.Container(
            height: 50,
            width: double.infinity,
            child: pw.Image(pw.MemoryImage(params.footerBytes!), fit: pw.BoxFit.fill),
          )
        : pw.SizedBox(height: 20);
  } else {
    headerWidget = PdfSaveHelpers.buildDynamicSection(
      {
        'name': {'pos': params.posName, 'widget': nameWidget},
        'address': {'pos': params.posAddress, 'widget': addressWidget},
        'phone': {'pos': params.posPhone, 'widget': phoneWidget},
        'logo': {'pos': params.posLogo, 'widget': logoWidget},
      },
      true,
    );
    footerWidget = params.footerBytes != null
        ? pw.Container(
            height: 50,
            width: double.infinity,
            child: pw.Image(pw.MemoryImage(params.footerBytes!), fit: pw.BoxFit.fill),
          )
        : PdfSaveHelpers.buildDynamicSection(
            {
              'name': {'pos': params.posName, 'widget': nameWidget},
              'address': {'pos': params.posAddress, 'widget': addressWidget},
              'phone': {'pos': params.posPhone, 'widget': phoneWidget},
              'logo': {'pos': params.posLogo, 'widget': logoWidget},
            },
            false,
          );
  }

  final pdf = pw.Document();
  pdf.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      theme: pw.ThemeData.withFont(base: cairoRegular, bold: cairoBold),
      build: (context) => builder.buildGenericReportContent(
        patient: patient,
        testName: params.testName,
        results: params.results,
        comment: params.comment,
        headerWidget: headerWidget,
        footerWidget: footerWidget,
      ),
    ),
  );
  return await pdf.save();
}
