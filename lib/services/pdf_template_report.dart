import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../services/settings_service.dart';
import '../ui/widgets/report_templates/report_template.dart';
import 'app_log.dart';
import 'pdf_font_cache.dart';

/// Builds and caches specialized template-based clinical PDF reports.
class PdfTemplateReportBuilder {
  const PdfTemplateReportBuilder({
    PdfFontCache fontCache = const PdfFontCache(),
  }) : _fontCache = fontCache;

  final PdfFontCache _fontCache;

  Future<File> generateTemplateReport({
    required ReportTemplate template,
    int? patientTestId,
    String? status,
    String? updatedAt,
  }) async {
    final cacheDir = await _fontCache.getCacheDir();

    final settings = SettingsService();
    final headerPath = await settings.getReportHeaderPath();
    final footerPath = await settings.getReportFooterPath();
    final labName = await settings.getLabName() ?? SettingsService.defaultLabName;
    final labAddress = await settings.getLabAddress() ?? '';
    final labPhone = await settings.getLabPhone() ?? '';
    final labLogoPath = await settings.getLabLogoPath();

    final bool includeLabInfo = await settings.getReportIncludeInfo();
    final bool usePreprintedLetterhead = await settings.getUsePreprintedLetterhead();
    final String posName = await settings.getReportPosLabName();
    final String posAddress = await settings.getReportPosLabAddress();
    final String posPhone = await settings.getReportPosLabPhone();
    final String posLogo = await settings.getReportPosLabLogo();
    final double topMargin = usePreprintedLetterhead ? 141.7 : 36.0;

    final settingsFingerprint = PdfFontCache.computeReportSettingsFingerprint(
      labName: labName,
      labAddress: labAddress,
      labPhone: labPhone,
      labLogoPath: labLogoPath,
      headerPath: headerPath,
      footerPath: footerPath,
      includeLabInfo: includeLabInfo,
      usePreprintedLetterhead: usePreprintedLetterhead,
      posName: posName,
      posAddress: posAddress,
      posPhone: posPhone,
      posLogo: posLogo,
    );
    final contentDigest = PdfFontCache.computeTemplateContentDigest(template);

    final String cacheKey =
        'template_report_${patientTestId ?? 'unknown'}_${status ?? 'Draft'}_${(updatedAt ?? 'unknown').replaceAll(':', '-')}_${contentDigest}_$settingsFingerprint.pdf';
    final file = File(p.join(cacheDir.path, cacheKey));

    if (file.existsSync()) {
      return file;
    }

    await _fontCache.cleanupCache(cacheDir);

    final regularFontBytes = await _fontCache.getRegularFontBytes();
    final boldFontBytes = await _fontCache.getBoldFontBytes();
    final isolateParams = _TemplateReportIsolateParams(
      template: template,
      topMargin: topMargin,
      regularFontBytes: regularFontBytes,
      boldFontBytes: boldFontBytes,
    );

    Uint8List pdfBytes;
    try {
      pdfBytes = await compute(_buildTemplateReportPdfIsolate, isolateParams);
    } catch (e) {
      AppLog.warning('[PdfService.generateTemplateReport] Isolate build failed, falling back to direct build: $e');
      pdfBytes = await _buildTemplateReportPdfIsolate(isolateParams);
    }

    await file.writeAsBytes(pdfBytes);
    return file;
  }
}

class _TemplateReportIsolateParams {
  final ReportTemplate template;
  final double topMargin;
  final Uint8List? regularFontBytes;
  final Uint8List? boldFontBytes;

  const _TemplateReportIsolateParams({
    required this.template,
    required this.topMargin,
    this.regularFontBytes,
    this.boldFontBytes,
  });
}

Future<Uint8List> _buildTemplateReportPdfIsolate(_TemplateReportIsolateParams params) async {
  final cairoRegular = params.regularFontBytes != null
      ? pw.Font.ttf(ByteData.sublistView(params.regularFontBytes!))
      : pw.Font.helvetica();
  final cairoBold = params.boldFontBytes != null
      ? pw.Font.ttf(ByteData.sublistView(params.boldFontBytes!))
      : pw.Font.helveticaBold();

  final pdf = pw.Document();
  pdf.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: pw.EdgeInsets.fromLTRB(30, params.topMargin, 30, 30),
      theme: pw.ThemeData.withFont(base: cairoRegular, bold: cairoBold),
      build: (context) => params.template.buildPdf(context, cairoRegular, cairoBold),
    ),
  );
  return await pdf.save();
}
