import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;

/// Typed contract implemented by all clinical report templates
/// (`UrinalysisTemplate`, `StoolTemplate`, `VitaminDTemplate`).
abstract class ReportTemplate {
  List<Map<String, dynamic>> get results;
  Map<String, String>? get resultsBuffer;
  String? get comment;

  Widget buildUI(BuildContext context);
  List<pw.Widget> buildPdf(pw.Context context, pw.Font regularFont, pw.Font boldFont);
}
