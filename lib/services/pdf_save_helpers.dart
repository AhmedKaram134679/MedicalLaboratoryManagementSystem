import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../utils/clinical_utils.dart';
import 'app_log.dart';

/// Shared PDF document serialization, text normalization, and layout helpers.
class PdfSaveHelpers {
  const PdfSaveHelpers();

  static String fix(String? text) {
    return ClinicalUtils.normalizePdfText(text);
  }

  static pw.Widget tableCell(
    String text, {
    bool isHeader = false,
    bool isAbnormal = false,
    pw.TextDirection textDirection = pw.TextDirection.rtl,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(5),
      child: pw.Text(
        textDirection == pw.TextDirection.ltr ? text : fix(text),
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

  static pw.Widget tableHeader(
    String text, {
    pw.TextDirection textDirection = pw.TextDirection.rtl,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(8),
      child: pw.Text(
        textDirection == pw.TextDirection.ltr ? text : fix(text),
        style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11),
        textAlign: pw.TextAlign.center,
        textDirection: textDirection,
      ),
    );
  }

  static pw.Widget buildDynamicSection(
    Map<String, Map<String, dynamic>> items,
    bool isTop,
  ) {
    final List<pw.Widget> leftItems = [];
    final List<pw.Widget> centerItems = [];
    final List<pw.Widget> rightItems = [];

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

  static Future<Uint8List> safeSavePdf(pw.Document pdf) async {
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
