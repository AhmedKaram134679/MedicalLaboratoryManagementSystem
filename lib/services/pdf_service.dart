import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path/path.dart' as p;
import 'package:intl/intl.dart';
import '../models/patient_model.dart';
import '../services/settings_service.dart';
import '../utils/arabic_utils.dart';
import '../utils/clinical_utils.dart';
import 'audit_service.dart';
import 'app_log.dart';

class PdfService {
  const PdfService();

  static pw.Font? _regularFont;
  static pw.Font? _boldFont;
  static Uint8List? _regularFontBytes;
  static Uint8List? _boldFontBytes;

  @visibleForTesting
  static void resetFontCache() {
    _regularFont = null;
    _boldFont = null;
    _regularFontBytes = null;
    _boldFontBytes = null;
  }

  Future<Uint8List?> _getRegularFontBytes() async {
    if (_regularFontBytes != null) return _regularFontBytes;
    try {
      final data = await _loadFontBytes("assets/fonts/Cairo-Regular.ttf");
      _regularFontBytes = Uint8List.fromList(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      return _regularFontBytes;
    } catch (e) {
      AppLog.warning('[PdfService._getRegularFontBytes] Fallback to standard PDF font: $e');
      return null;
    }
  }

  Future<Uint8List?> _getBoldFontBytes() async {
    if (_boldFontBytes != null) return _boldFontBytes;
    try {
      final data = await _loadFontBytes("assets/fonts/Cairo-Bold.ttf");
      _boldFontBytes = Uint8List.fromList(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      return _boldFontBytes;
    } catch (e) {
      AppLog.warning('[PdfService._getBoldFontBytes] Fallback to standard PDF bold font: $e');
      return null;
    }
  }

  @visibleForTesting
  static void setMockFonts({pw.Font? regular, pw.Font? bold}) {
    _regularFont = regular;
    _boldFont = bold;
  }

  /// Loads raw font bytes from rootBundle or file fallback (e.g. during headless unit testing).
  static Future<ByteData> _loadFontBytes(String assetPath) async {
    try {
      return await rootBundle.load(assetPath);
    } catch (e) {
      AppLog.warning('[PdfService._loadFontBytes] rootBundle load failed for "$assetPath", attempting local file fallback: $e');
      final file = File(assetPath);
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        return ByteData.sublistView(bytes);
      }
      rethrow;
    }
  }

  /// Parses raw font bytes into TrueType [pw.Font] in a background isolate or fallback.
  static Future<pw.Font> _parseFontInIsolate(ByteData data) async {
    try {
      final Uint8List bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      return await compute(_parseFontFromBytes, bytes);
    } catch (e) {
      AppLog.warning('[PdfService] Isolate font parsing failed, falling back to direct Font.ttf: $e');
      return pw.Font.ttf(data);
    }
  }

  /// Loads and caches regular TrueType font (Cairo/fallback) for PDF typography.
  Future<pw.Font> _getRegularFont() async {
    if (_regularFont != null) return _regularFont!;
    try {
      final data = await _loadFontBytes("assets/fonts/Cairo-Regular.ttf");
      _regularFont = await _parseFontInIsolate(data);
      return _regularFont!;
    } catch (e, stack) {
      AppLog.error("PdfService._getRegularFont: Failed to load Cairo-Regular.ttf, falling back to standard font: $e", e, stack);
      return pw.Font.helvetica();
    }
  }

  /// Loads and caches bold TrueType font (Cairo/fallback) for PDF typography.
  Future<pw.Font> _getBoldFont() async {
    if (_boldFont != null) return _boldFont!;
    try {
      final data = await _loadFontBytes("assets/fonts/Cairo-Bold.ttf");
      _boldFont = await _parseFontInIsolate(data);
      return _boldFont!;
    } catch (e, stack) {
      AppLog.error("PdfService._getBoldFont: Failed to load Cairo-Bold.ttf, falling back to standard font: $e", e, stack);
      return pw.Font.helveticaBold();
    }
  }

  /// Public accessor for verifying and certifying regular TrueType font loading.
  @visibleForTesting
  Future<pw.Font> getRegularFont() => _getRegularFont();

  /// Public accessor for verifying and certifying bold TrueType font loading.
  @visibleForTesting
  Future<pw.Font> getBoldFont() => _getBoldFont();

  /// Verifies that embedded TrueType fonts (Cairo-Regular and Cairo-Bold) can be loaded,
  /// parsed by pdf `pw.Font.ttf`, and successfully rendered in a pdf document.
  Future<bool> verifyFontsLoaded() async {
    try {
      final reg = await _getRegularFont();
      final bold = await _getBoldFont();
      final doc = pw.Document(theme: pw.ThemeData.withFont(base: reg, bold: bold));
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (ctx) => pw.Column(
            children: [
              pw.Text('Cairo / Arial Typography Certification', style: pw.TextStyle(font: bold)),
              pw.Text('فحص وتحقق من تحميل خط تروتايب العربي Cairo بنجاح', style: pw.TextStyle(font: reg)),
            ],
          ),
        ),
      );
      final bytes = await doc.save();
      return bytes.isNotEmpty;
    } catch (e, stack) {
      AppLog.error("PdfService.verifyFontsLoaded failed: $e", e, stack);
      return false;
    }
  }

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
    final tempDir = await getTemporaryDirectory();
    final cacheDir = Directory(p.join(tempDir.path, 'pdf_cache'));
    if (!cacheDir.existsSync()) {
      cacheDir.createSync(recursive: true);
    }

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

    final settingsFingerprint = computeReportSettingsFingerprint(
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

    await _cleanupCache(cacheDir);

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

    final regularFontBytes = await _getRegularFontBytes();
    final boldFontBytes = await _getBoldFontBytes();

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
  @visibleForTesting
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
                _tableHeader('Test', textDirection: pw.TextDirection.ltr),
                _tableHeader('Result', textDirection: pw.TextDirection.ltr),
                _tableHeader('Unit', textDirection: pw.TextDirection.ltr),
                _tableHeader('Reference Range', textDirection: pw.TextDirection.ltr),
              ],
            ),
            ...results.map(
              (r) => pw.TableRow(
                children: [
                  _tableCell(
                    ClinicalUtils.sanitizePdfText((r['field_name'] ?? '').toString()),
                    textDirection: pw.TextDirection.ltr,
                  ),
                  _tableCell(
                    ClinicalUtils.sanitizePdfText((r['result_value'] ?? '').toString()),
                    isAbnormal: r['is_abnormal'] == 1,
                    textDirection: pw.TextDirection.ltr,
                  ),
                  _tableCell(
                    ClinicalUtils.sanitizePdfText((r['unit'] ?? '').toString()),
                    textDirection: pw.TextDirection.ltr,
                  ),
                  _tableCell(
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

  Future<File> generateTemplateReport({
    required dynamic template,
    int? patientTestId,
    String? status,
    String? updatedAt,
  }) async {
    final tempDir = await getTemporaryDirectory();
    final cacheDir = Directory(p.join(tempDir.path, 'pdf_cache'));
    if (!cacheDir.existsSync()) {
      cacheDir.createSync(recursive: true);
    }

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

    final settingsFingerprint = computeReportSettingsFingerprint(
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
    final contentDigest = computeTemplateContentDigest(template);

    final String cacheKey =
        'template_report_${patientTestId ?? 'unknown'}_${status ?? 'Draft'}_${(updatedAt ?? 'unknown').replaceAll(':', '-')}_${contentDigest}_$settingsFingerprint.pdf';
    final file = File(p.join(cacheDir.path, cacheKey));

    if (file.existsSync()) {
      return file;
    }

    await _cleanupCache(cacheDir);

    final regularFontBytes = await _getRegularFontBytes();
    final boldFontBytes = await _getBoldFontBytes();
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
  }) {
    final payload = [
      'name=$labName',
      'addr=$labAddress',
      'phone=$labPhone',
      'logo=${labLogoPath ?? ''}',
      'hdr=${headerPath ?? ''}',
      'ftr=${footerPath ?? ''}',
      'inc=$includeLabInfo',
      'pre=$usePreprintedLetterhead',
      'pName=${posName ?? ''}',
      'pAddr=${posAddress ?? ''}',
      'pPhone=${posPhone ?? ''}',
      'pLogo=${posLogo ?? ''}',
    ].join('|');
    return sha256.convert(utf8.encode(payload)).toString().substring(0, 16);
  }

  /// Computes a deterministic SHA-256 digest of a template's live [resultsBuffer],
  /// persisted [results], and [comment] so any edit immediately invalidates stale
  /// cached PDFs even when [updatedAt] or [status] has not yet changed.
  @visibleForTesting
  static String computeTemplateContentDigest(dynamic template) {
    final buffer = StringBuffer();

    try {
      final dynamic rawBuffer = template.resultsBuffer;
      if (rawBuffer is Map) {
        final keys = rawBuffer.keys.map((k) => k.toString()).toList()..sort();
        buffer.write('buf:');
        for (final k in keys) {
          buffer.write('$k=${rawBuffer[k] ?? ''};');
        }
      }
    } catch (_) {
      // Template does not expose resultsBuffer
    }

    try {
      final dynamic rawResults = template.results;
      if (rawResults is List) {
        buffer.write('|res:');
        for (final item in rawResults) {
          if (item is Map) {
            final keys = item.keys.map((k) => k.toString()).toList()..sort();
            for (final k in keys) {
              buffer.write('$k=${item[k] ?? ''},');
            }
            buffer.write(';');
          } else {
            buffer.write('$item;');
          }
        }
      }
    } catch (_) {
      // Template does not expose results
    }

    try {
      final dynamic rawComment = template.comment;
      if (rawComment != null) {
        buffer.write('|cmt:$rawComment');
      }
    } catch (_) {
      // Template does not expose comment
    }

    return sha256.convert(utf8.encode(buffer.toString())).toString().substring(0, 16);
  }

  Future<void> _cleanupCache(Directory cacheDir) async {
    try {
      if (!cacheDir.existsSync()) return;

      final List<FileSystemEntity> entities = cacheDir.listSync();
      final now = DateTime.now();

      // 1. Delete files older than 24 hours
      for (var file in entities) {
        if (file is File && file.existsSync()) {
          try {
            final stat = file.statSync();
            if (now.difference(stat.modified).inHours > 24) {
              file.deleteSync();
            }
          } catch (e) {
            AppLog.warning('Error cleaning single cache file: $e');
          }
        }
      }

      // 2. Limit total cache size to 100MB
      final remainingFiles = cacheDir.listSync().whereType<File>().where((f) => f.existsSync()).toList();
      remainingFiles.sort((a, b) {
        try {
          return b.statSync().modified.compareTo(a.statSync().modified);
        } catch (e) {
          AppLog.warning('Error comparing cache file timestamps: $e');
          return 0;
        }
      }); // Newest first

      int totalSize = 0;
      for (var file in remainingFiles) {
        if (file.existsSync()) {
          try {
            totalSize += file.lengthSync();
            if (totalSize > 100 * 1024 * 1024) {
              // 100 MB
              file.deleteSync();
            }
          } catch (e) {
            AppLog.warning('Error handling size-limited cache file: $e');
          }
        }
      }
    } catch (e) {
      AppLog.error('Error cleaning PDF cache: $e');
    }
  }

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
  }) async {
    final tempDir = await getTemporaryDirectory();
    final cacheDir = Directory(p.join(tempDir.path, 'pdf_cache'));
    if (!cacheDir.existsSync()) {
      cacheDir.createSync(recursive: true);
    }

    final String cacheKey =
        'receipt_${patient.id ?? 'new'}_${(updatedAt ?? 'now').replaceAll(':', '-')}.pdf';
    final file = File(p.join(cacheDir.path, cacheKey));

    if (file.existsSync()) {
      return file;
    }

    await _cleanupCache(cacheDir);

    // Load settings and asset bytes on main isolate before offloading full PDF construction + layout + save
    final settings = SettingsService();
    final labName =
        await settings.getLabName() ?? SettingsService.defaultLabName;
    final labPhone = await settings.getLabPhone() ?? '';
    final labAddress = await settings.getLabAddress() ?? '';
    final logoPath = await settings.getLabLogoPath();

    final Uint8List? logoBytes = (logoPath != null &&
            logoPath.isNotEmpty &&
            File(logoPath).existsSync())
        ? await File(logoPath).readAsBytes()
        : null;

    final String visitDate = DateFormat('dd/MM/yyyy').format(patient.createdAt);
    final regularFontBytes = await _getRegularFontBytes();
    final boldFontBytes = await _getBoldFontBytes();

    final isolateParams = _ReceiptIsolateParams(
      patientMap: patient.toMap(),
      selectedTests: selectedTests,
      total: total,
      discount: discount,
      paid: paid,
      remaining: remaining,
      referredDoctor: referredDoctor,
      visitDate: visitDate,
      labName: labName,
      labPhone: labPhone,
      labAddress: labAddress,
      logoBytes: logoBytes,
      regularFontBytes: regularFontBytes,
      boldFontBytes: boldFontBytes,
    );

    Uint8List pdfBytes;
    try {
      pdfBytes = await compute(_buildReceiptPdfIsolate, isolateParams);
    } catch (e) {
      AppLog.warning('[PdfService.generateReceipt] Isolate build failed, falling back to direct build: $e');
      pdfBytes = await _buildReceiptPdfIsolate(isolateParams);
    }

    await file.writeAsBytes(pdfBytes);

    // Audit log receipt generation
    await AuditService().logAction(
      action: 'إصدار إيصال مالي للمريض "${patient.name}" (المبلغ: $total، المدفوع: $paid، المتبقي: $remaining)',
      dataType: 'Receipts',
      userName: userName ?? 'System',
    );

    return file;
  }

  pw.Widget _blueprintInfoCellWithLabel(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(6),
      child: pw.Row(
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.Expanded(
            child: pw.Text(
              _fix(value),
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
              textDirection: pw.TextDirection.rtl,
              softWrap: true,
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _blueprintTableHeader(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 2),
      child: pw.Text(
        text,
        textAlign: pw.TextAlign.center,
        style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11),
        textDirection: pw.TextDirection.rtl,
        softWrap: true,
      ),
    );
  }

  pw.Widget _blueprintVerticalCell(
    String label,
    String value, {
    double? width,
  }) {
    return pw.Container(
      width: width,
      padding: const pw.EdgeInsets.all(4),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(label, style: const pw.TextStyle(fontSize: 10), softWrap: true),
          pw.Text(
            value,
            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            softWrap: true,
          ),
        ],
      ),
    );
  }

  pw.Widget _blueprintTableCell(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(4),
      child: pw.Text(
        _fix(text),
        textAlign: pw.TextAlign.center,
        style: const pw.TextStyle(fontSize: 10),
        textDirection: pw.TextDirection.rtl,
        softWrap: true,
      ),
    );
  }

  @visibleForTesting
  pw.Widget buildBlueprintTableCellForTesting(String text) => _blueprintTableCell(text);

  @visibleForTesting
  pw.Widget buildBlueprintTableHeaderForTesting(String text) => _blueprintTableHeader(text);

  @visibleForTesting
  pw.Widget buildBlueprintInfoCellWithLabelForTesting(String label, String value) =>
      _blueprintInfoCellWithLabel(label, value);

  @visibleForTesting
  pw.Widget buildBlueprintVerticalCellForTesting(String label, String value, {double? width}) =>
      _blueprintVerticalCell(label, value, width: width);

  pw.Widget _financialSummaryRow(
    String label,
    double value, {
    bool isBold = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
          pw.Text(
            value.toStringAsFixed(2),
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _tableCell(
    String text, {
    bool isHeader = false,
    bool isAbnormal = false,
    pw.TextDirection textDirection = pw.TextDirection.rtl,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(5),
      child: pw.Text(
        textDirection == pw.TextDirection.ltr ? text : _fix(text),
        textAlign: pw.TextAlign.center,
        style: pw.TextStyle(
          fontSize: 11,
          fontWeight: (isHeader || isAbnormal)
              ? pw.FontWeight.bold
              : pw.FontWeight.normal,
          color: PdfColors.black,
        ),
        textDirection: textDirection,
      ),
    );
  }

  pw.Widget _tableHeader(
    String text, {
    pw.TextDirection textDirection = pw.TextDirection.rtl,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(8),
      child: pw.Text(
        textDirection == pw.TextDirection.ltr ? text : _fix(text),
        style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11),
        textAlign: pw.TextAlign.center,
        textDirection: textDirection,
      ),
    );
  }

  String _fix(String? text) {
    return ClinicalUtils.normalizePdfText(text);
  }

  @visibleForTesting
  String fixPdfText(String? text) => _fix(text);

  pw.Widget _buildDynamicSection(
    Map<String, Map<String, dynamic>> items,
    bool isTop,
  ) {
    List<pw.Widget> leftItems = [];
    List<pw.Widget> centerItems = [];
    List<pw.Widget> rightItems = [];

    items.forEach((key, value) {
      final pos = value['pos'] as String;
      final widget = value['widget'] as pw.Widget?;
      if (widget == null) return;

      if (pos.startsWith(isTop ? 'top_' : 'bottom_')) {
        if (pos.endsWith('_left')) leftItems.add(widget);
        if (pos.endsWith('_center')) centerItems.add(widget);
        if (pos.endsWith('_right')) rightItems.add(widget);
      }
    });

    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      crossAxisAlignment:
          pw.CrossAxisAlignment.center, // Align vertically center
      children: [
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisSize: pw.MainAxisSize.min,
          children: leftItems,
        ),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          mainAxisSize: pw.MainAxisSize.min,
          children: centerItems,
        ),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          mainAxisSize: pw.MainAxisSize.min,
          children: rightItems,
        ),
      ],
    );
  }

  @visibleForTesting
  static Future<Uint8List> safeSavePdfForTesting(pw.Document pdf) => _safeSavePdf(pdf);

  static Future<Uint8List> _safeSavePdf(pw.Document pdf) async {
    try {
      return await compute(_savePdfDocument, pdf);
    } catch (e) {
      AppLog.warning('[PdfService] Isolate compute failed, falling back to direct pdf.save(): $e');
      return await pdf.save();
    }
  }
}

Future<Uint8List> _savePdfDocument(pw.Document pdf) async {
  return await pdf.save();
}

pw.Font _parseFontFromBytes(Uint8List bytes) {
  return pw.Font.ttf(ByteData.sublistView(bytes));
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
  const service = PdfService();
  final cairoRegular = params.regularFontBytes != null
      ? pw.Font.ttf(ByteData.sublistView(params.regularFontBytes!))
      : pw.Font.helvetica();
  final cairoBold = params.boldFontBytes != null
      ? pw.Font.ttf(ByteData.sublistView(params.boldFontBytes!))
      : pw.Font.helveticaBold();

  final patient = PatientModel.fromMap(params.patientMap);
  final nameWidget = pw.Text(
    service._fix(params.labName),
    style: pw.TextStyle(
      fontSize: 22,
      fontWeight: pw.FontWeight.bold,
      color: PdfColors.blue900,
    ),
    textDirection: pw.TextDirection.ltr,
  );
  final addressWidget = pw.Text(
    service._fix(params.labAddress),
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
    headerWidget = service._buildDynamicSection(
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
        : service._buildDynamicSection(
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
      build: (context) => service.buildGenericReportContent(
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

class _TemplateReportIsolateParams {
  final dynamic template;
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
      build: (context) {
        final content = params.template.buildPdf(context, cairoRegular, cairoBold);
        if (content is List<pw.Widget>) {
          return content;
        }
        return [content as pw.Widget];
      },
    ),
  );
  return await pdf.save();
}

class _ReceiptIsolateParams {
  final Map<String, dynamic> patientMap;
  final List<Map<String, dynamic>> selectedTests;
  final double total;
  final double discount;
  final double paid;
  final double remaining;
  final String? referredDoctor;
  final String visitDate;
  final String labName;
  final String labPhone;
  final String labAddress;
  final Uint8List? logoBytes;
  final Uint8List? regularFontBytes;
  final Uint8List? boldFontBytes;

  const _ReceiptIsolateParams({
    required this.patientMap,
    required this.selectedTests,
    required this.total,
    required this.discount,
    required this.paid,
    required this.remaining,
    this.referredDoctor,
    required this.visitDate,
    required this.labName,
    required this.labPhone,
    required this.labAddress,
    this.logoBytes,
    this.regularFontBytes,
    this.boldFontBytes,
  });
}

Future<Uint8List> _buildReceiptPdfIsolate(_ReceiptIsolateParams params) async {
  const service = PdfService();
  final cairoRegular = params.regularFontBytes != null
      ? pw.Font.ttf(ByteData.sublistView(params.regularFontBytes!))
      : pw.Font.helvetica();
  final cairoBold = params.boldFontBytes != null
      ? pw.Font.ttf(ByteData.sublistView(params.boldFontBytes!))
      : pw.Font.helveticaBold();

  final patient = PatientModel.fromMap(params.patientMap);
  final pw.ImageProvider? logoImage =
      params.logoBytes != null ? pw.MemoryImage(params.logoBytes!) : null;

  final pdf = pw.Document();
  pdf.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      theme: pw.ThemeData.withFont(base: cairoRegular, bold: cairoBold),
      build: (context) {
        return [
          pw.Center(
            child: pw.Column(
              children: [
                pw.Text(
                  service._fix(params.labName),
                  style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
                  textDirection: pw.TextDirection.rtl,
                ),
                if (params.labAddress.isNotEmpty)
                  pw.Text(
                    service._fix(params.labAddress),
                    style: const pw.TextStyle(fontSize: 10),
                    textDirection: pw.TextDirection.rtl,
                  ),
                if (params.labPhone.isNotEmpty)
                  pw.Text(
                    service._fix('هاتف: ${params.labPhone}'),
                    style: const pw.TextStyle(fontSize: 10),
                    textDirection: pw.TextDirection.rtl,
                  ),
                if (logoImage != null)
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(top: 8),
                    child: pw.Container(
                      height: 60,
                      child: pw.Image(logoImage, fit: pw.BoxFit.contain),
                    ),
                  ),
              ],
            ),
          ),
          pw.SizedBox(height: 30),
          pw.Table(
            border: pw.TableBorder.all(),
            columnWidths: {
              0: const pw.FlexColumnWidth(1),
              1: const pw.FlexColumnWidth(1.2),
            },
            children: [
              pw.TableRow(
                children: [
                  service._blueprintInfoCellWithLabel('Patient Name: ', patient.name),
                  service._blueprintInfoCellWithLabel('Transaction Date: ', params.visitDate),
                ],
              ),
              pw.TableRow(
                children: [
                  pw.Row(
                    children: [
                      service._blueprintVerticalCell('Patient ID:', patient.dailyId.toString(), width: 60),
                      pw.VerticalDivider(width: 1),
                      service._blueprintVerticalCell('Mobile:', patient.phone ?? '', width: 80),
                      pw.VerticalDivider(width: 1),
                      pw.Expanded(
                        child: pw.Padding(
                          padding: const pw.EdgeInsets.all(6),
                          child: pw.Text(
                            (patient.age != null && patient.age! > 0)
                                ? 'Age / Gender : ${patient.age} y / ${ClinicalUtils.formatGenderForPdf(patient.gender)}'
                                : 'Age / Gender : - / ${ClinicalUtils.formatGenderForPdf(patient.gender)}',
                            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                  service._blueprintInfoCellWithLabel(
                    'Referred By: ',
                    ArabicUtils.formatDoctorName(params.referredDoctor ?? ''),
                  ),
                ],
              ),
              if (patient.address != null && patient.address!.isNotEmpty)
                pw.TableRow(
                  children: [
                    service._blueprintInfoCellWithLabel('Address: ', patient.address!),
                    service._blueprintInfoCellWithLabel('File No: ', patient.fileNo ?? '-'),
                  ],
                ),
            ],
          ),
          pw.SizedBox(height: 25),
          pw.Table(
            border: pw.TableBorder.all(),
            columnWidths: {
              0: const pw.FlexColumnWidth(0.5),
              1: const pw.FlexColumnWidth(3.0),
              2: const pw.FlexColumnWidth(1.2),
            },
            children: [
              pw.TableRow(
                children: [
                  service._blueprintTableHeader('#'),
                  service._blueprintTableHeader('Test Name'),
                  service._blueprintTableHeader('Price'),
                ],
              ),
              ...List.generate(params.selectedTests.length, (index) {
                final test = params.selectedTests[index];
                final priceVal = (test['price'] is num)
                    ? (test['price'] as num).toStringAsFixed(2)
                    : (test['price']?.toString() ?? '0.00');
                return pw.TableRow(
                  children: [
                    service._blueprintTableCell('${index + 1}'),
                    service._blueprintTableCell(test['name'] ?? ''),
                    service._blueprintTableCell(priceVal),
                  ],
                );
              }),
            ],
          ),
          pw.SizedBox(height: 40),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.end,
            children: [
              pw.Container(
                width: 200,
                child: pw.Column(
                  children: [
                    service._financialSummaryRow('Total Amount', params.total),
                    service._financialSummaryRow('Discount', params.discount),
                    service._financialSummaryRow('Paid Amount', params.paid),
                    if (params.paid > (params.total - params.discount))
                      service._financialSummaryRow(
                        'Overpayment / Change',
                        params.paid - (params.total - params.discount),
                        isBold: true,
                      ),
                    pw.Divider(),
                    service._financialSummaryRow('Remaining Amount', params.remaining, isBold: true),
                  ],
                ),
              ),
            ],
          ),
          pw.Spacer(),
          pw.Align(
            alignment: pw.Alignment.bottomRight,
            child: pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 20, right: 20),
              child: pw.Text(
                'Signature',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12),
              ),
            ),
          ),
        ];
      },
    ),
  );
  return await pdf.save();
}
