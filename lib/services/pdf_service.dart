import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/patient_model.dart';
import '../ui/widgets/report_templates/report_template.dart';
import 'pdf_font_cache.dart';
import 'pdf_generic_report.dart';
import 'pdf_receipt_builder.dart';
import 'pdf_save_helpers.dart';
import 'pdf_template_report.dart';

export 'pdf_font_cache.dart';
export 'pdf_generic_report.dart';
export 'pdf_receipt_builder.dart';
export 'pdf_save_helpers.dart';
export 'pdf_template_report.dart';

/// Backward-compatible facade for PDF generation, font caching, cache
/// fingerprinting, receipt rendering, and isolate-safe serialization.
class PdfService {
  const PdfService();

  static const PdfFontCache _fontCache = PdfFontCache();
  static const PdfGenericReportBuilder _genericBuilder = PdfGenericReportBuilder(fontCache: _fontCache);
  static const PdfTemplateReportBuilder _templateBuilder = PdfTemplateReportBuilder(fontCache: _fontCache);
  static const PdfReceiptBuilder _receiptBuilder = PdfReceiptBuilder(fontCache: _fontCache);

  @visibleForTesting
  static void resetFontCache() => PdfFontCache.resetFontCache();

  @visibleForTesting
  static void setMockFonts({pw.Font? regular, pw.Font? bold}) =>
      PdfFontCache.setMockFonts(regular: regular, bold: bold);

  /// Public accessor for verifying and certifying regular TrueType font loading.
  @visibleForTesting
  Future<pw.Font> getRegularFont() => _fontCache.getRegularFont();

  /// Public accessor for verifying and certifying bold TrueType font loading.
  @visibleForTesting
  Future<pw.Font> getBoldFont() => _fontCache.getBoldFont();

  /// Verifies that embedded TrueType fonts (Cairo-Regular and Cairo-Bold) can be loaded,
  /// parsed by pdf `pw.Font.ttf`, and successfully rendered in a pdf document.
  Future<bool> verifyFontsLoaded() => _fontCache.verifyFontsLoaded();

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
  }) =>
      _genericBuilder.generateTestReport(
        patient: patient,
        testName: testName,
        results: results,
        comment: comment,
        patientTestId: patientTestId,
        status: status,
        updatedAt: updatedAt,
        doctorName: doctorName,
        address: address,
      );

  /// Builds the generic (non-template) clinical report layout in standardized
  /// English Left-to-Right (LTR) format aligned with specialized report templates.
  @visibleForTesting
  pw.Widget buildGenericReportContent({
    required PatientModel patient,
    required String testName,
    required List<Map<String, dynamic>> results,
    String? comment,
    pw.Widget? headerWidget,
    pw.Widget? footerWidget,
  }) =>
      _genericBuilder.buildGenericReportContent(
        patient: patient,
        testName: testName,
        results: results,
        comment: comment,
        headerWidget: headerWidget,
        footerWidget: footerWidget,
      );

  Future<File> generateTemplateReport({
    required ReportTemplate template,
    int? patientTestId,
    String? status,
    String? updatedAt,
  }) =>
      _templateBuilder.generateTemplateReport(
        template: template,
        patientTestId: patientTestId,
        status: status,
        updatedAt: updatedAt,
      );

  /// Computes a deterministic SHA-256 fingerprint of laboratory header, branding,
  /// `includeLabInfo`, letterhead, and `report_pos_*` positioning settings so any
  /// setting change immediately invalidates cached PDFs.
  @visibleForTesting
  static String computeReportSettingsFingerprint({
    required String labName,
    required String labAddress,
    required String labPhone,
    String? labLogoPath,
    String? headerPath,
    String? footerPath,
    required bool includeLabInfo,
    bool usePreprintedLetterhead = false,
    String? posName,
    String? posAddress,
    String? posPhone,
    String? posLogo,
  }) =>
      PdfFontCache.computeReportSettingsFingerprint(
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

  /// Computes a deterministic SHA-256 digest of a template's live [resultsBuffer],
  /// persisted [results], and [comment] so any edit immediately invalidates stale
  /// cached PDFs even when [updatedAt] or [status] has not yet changed.
  @visibleForTesting
  static String computeTemplateContentDigest(ReportTemplate template) =>
      PdfFontCache.computeTemplateContentDigest(template);

  Future<File> generateReceipt({
    required PatientModel patient,
    required List<Map<String, dynamic>> selectedTests,
    required double total,
    required double discount,
    required double paid,
    required double remaining,
    String? referredDoctor,
    String? updatedAt,
    String? userName,
  }) =>
      _receiptBuilder.generateReceipt(
        patient: patient,
        selectedTests: selectedTests,
        total: total,
        discount: discount,
        paid: paid,
        remaining: remaining,
        referredDoctor: referredDoctor,
        updatedAt: updatedAt,
        userName: userName,
      );

  @visibleForTesting
  pw.Widget buildBlueprintTableCellForTesting(String text) =>
      _receiptBuilder.blueprintTableCell(text);

  @visibleForTesting
  pw.Widget buildBlueprintTableHeaderForTesting(String text) =>
      _receiptBuilder.blueprintTableHeader(text);

  @visibleForTesting
  pw.Widget buildBlueprintInfoCellWithLabelForTesting(String label, String value) =>
      _receiptBuilder.blueprintInfoCellWithLabel(label, value);

  @visibleForTesting
  pw.Widget buildBlueprintVerticalCellForTesting(String label, String value, {double? width}) =>
      _receiptBuilder.blueprintVerticalCell(label, value, width: width);

  @visibleForTesting
  String fixPdfText(String? text) => PdfSaveHelpers.fix(text);

  @visibleForTesting
  static Future<Uint8List> safeSavePdfForTesting(pw.Document pdf) =>
      PdfSaveHelpers.safeSavePdf(pdf);
}
