import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/patient_model.dart';
import '../services/settings_service.dart';
import '../utils/arabic_utils.dart';
import '../utils/clinical_utils.dart';
import '../utils/service_localization.dart';
import 'app_log.dart';
import 'audit_service.dart';
import 'pdf_font_cache.dart';
import 'pdf_save_helpers.dart';

/// Builds and caches patient payment receipts and financial summary tables.
class PdfReceiptBuilder {
  const PdfReceiptBuilder({
    PdfFontCache fontCache = const PdfFontCache(),
  }) : _fontCache = fontCache;

  final PdfFontCache _fontCache;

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
    final cacheDir = await _fontCache.getCacheDir();

    final String cacheKey =
        'receipt_${patient.id ?? 'new'}_${(updatedAt ?? 'now').replaceAll(':', '-')}.pdf';
    final file = File(p.join(cacheDir.path, cacheKey));

    if (file.existsSync()) {
      return file;
    }

    await _fontCache.cleanupCache(cacheDir);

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
    final regularFontBytes = await _fontCache.getRegularFontBytes();
    final boldFontBytes = await _fontCache.getBoldFontBytes();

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
      action: AuditActionCode.receiptIssued,
      actionCode: AuditActionCode.receiptIssued,
      params: {'patientName': patient.name, 'total': total, 'paid': paid, 'remaining': remaining},
      dataType: 'Receipts',
      userName: userName ?? 'System',
    );

    return file;
  }

  pw.Widget blueprintInfoCellWithLabel(String label, String value) {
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
              PdfSaveHelpers.fix(value),
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
              textDirection: pw.TextDirection.rtl,
              softWrap: true,
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget blueprintTableHeader(String text) {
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

  pw.Widget blueprintVerticalCell(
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

  pw.Widget blueprintTableCell(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(4),
      child: pw.Text(
        PdfSaveHelpers.fix(text),
        textAlign: pw.TextAlign.center,
        style: const pw.TextStyle(fontSize: 10),
        textDirection: pw.TextDirection.rtl,
        softWrap: true,
      ),
    );
  }

  pw.Widget financialSummaryRow(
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
  const builder = PdfReceiptBuilder();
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
                  PdfSaveHelpers.fix(params.labName),
                  style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
                  textDirection: pw.TextDirection.rtl,
                ),
                if (params.labAddress.isNotEmpty)
                  pw.Text(
                    PdfSaveHelpers.fix(params.labAddress),
                    style: const pw.TextStyle(fontSize: 10),
                    textDirection: pw.TextDirection.rtl,
                  ),
                if (params.labPhone.isNotEmpty)
                  pw.Text(
                    PdfSaveHelpers.fix('هاتف: ${params.labPhone}'),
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
                  builder.blueprintInfoCellWithLabel('Patient Name: ', patient.name),
                  builder.blueprintInfoCellWithLabel('Transaction Date: ', params.visitDate),
                ],
              ),
              pw.TableRow(
                children: [
                  pw.Row(
                    children: [
                      builder.blueprintVerticalCell('Patient ID:', patient.dailyId.toString(), width: 60),
                      pw.VerticalDivider(width: 1),
                      builder.blueprintVerticalCell('Mobile:', patient.phone ?? '', width: 80),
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
                  builder.blueprintInfoCellWithLabel(
                    'Referred By: ',
                    ArabicUtils.formatDoctorName(params.referredDoctor ?? ''),
                  ),
                ],
              ),
              if (patient.address != null && patient.address!.isNotEmpty)
                pw.TableRow(
                  children: [
                    builder.blueprintInfoCellWithLabel('Address: ', patient.address!),
                    builder.blueprintInfoCellWithLabel('File No: ', patient.fileNo ?? '-'),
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
                  builder.blueprintTableHeader('#'),
                  builder.blueprintTableHeader('Test Name'),
                  builder.blueprintTableHeader('Price'),
                ],
              ),
              ...List.generate(params.selectedTests.length, (index) {
                final test = params.selectedTests[index];
                final priceVal = (test['price'] is num)
                    ? (test['price'] as num).toStringAsFixed(2)
                    : (test['price']?.toString() ?? '0.00');
                return pw.TableRow(
                  children: [
                    builder.blueprintTableCell('${index + 1}'),
                    builder.blueprintTableCell(test['name'] ?? ''),
                    builder.blueprintTableCell(priceVal),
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
                    builder.financialSummaryRow('Total Amount', params.total),
                    builder.financialSummaryRow('Discount', params.discount),
                    builder.financialSummaryRow('Paid Amount', params.paid),
                    if (params.paid > (params.total - params.discount))
                      builder.financialSummaryRow(
                        'Overpayment / Change',
                        params.paid - (params.total - params.discount),
                        isBold: true,
                      ),
                    pw.Divider(),
                    builder.financialSummaryRow('Remaining Amount', params.remaining, isBold: true),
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
