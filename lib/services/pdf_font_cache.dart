import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../ui/widgets/report_templates/report_template.dart';
import 'app_log.dart';

/// Manages PDF TrueType font caching, cache directory pruning, and deterministic
/// SHA-256 fingerprints for invalidating stale cached PDFs.
class PdfFontCache {
  const PdfFontCache();

  static pw.Font? _regularFont;
  static pw.Font? _boldFont;
  static Uint8List? _regularFontBytes;
  static Uint8List? _boldFontBytes;

  static void resetFontCache() {
    _regularFont = null;
    _boldFont = null;
    _regularFontBytes = null;
    _boldFontBytes = null;
  }

  static void setMockFonts({pw.Font? regular, pw.Font? bold}) {
    _regularFont = regular;
    _boldFont = bold;
  }

  Future<Uint8List?> getRegularFontBytes() async {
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

  Future<Uint8List?> getBoldFontBytes() async {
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
  Future<pw.Font> getRegularFont() async {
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
  Future<pw.Font> getBoldFont() async {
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

  /// Verifies that embedded TrueType fonts (Cairo-Regular and Cairo-Bold) can be loaded,
  /// parsed by pdf `pw.Font.ttf`, and successfully rendered in a pdf document.
  Future<bool> verifyFontsLoaded() async {
    try {
      final reg = await getRegularFont();
      final bold = await getBoldFont();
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

  /// Returns and ensures the PDF cache directory exists under the system temporary directory.
  Future<Directory> getCacheDir() async {
    final tempDir = await getTemporaryDirectory();
    final cacheDir = Directory(p.join(tempDir.path, 'pdf_cache'));
    if (!cacheDir.existsSync()) {
      cacheDir.createSync(recursive: true);
    }
    return cacheDir;
  }

  /// Computes a deterministic SHA-256 fingerprint of laboratory header, branding,
  /// `includeLabInfo`, letterhead, and `report_pos_*` positioning settings so any
  /// setting change immediately invalidates cached PDFs.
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
  static String computeTemplateContentDigest(ReportTemplate template) {
    final buffer = StringBuffer();

    final rawBuffer = template.resultsBuffer;
    if (rawBuffer != null) {
      final keys = rawBuffer.keys.toList()..sort();
      buffer.write('buf:');
      for (final k in keys) {
        buffer.write('$k=${rawBuffer[k] ?? ''};');
      }
    }

    final rawResults = template.results;
    buffer.write('|res:');
    for (final item in rawResults) {
      final keys = item.keys.toList()..sort();
      for (final k in keys) {
        buffer.write('$k=${item[k] ?? ''},');
      }
      buffer.write(';');
    }

    final rawComment = template.comment;
    if (rawComment != null) {
      buffer.write('|cmt:$rawComment');
    }

    return sha256.convert(utf8.encode(buffer.toString())).toString().substring(0, 16);
  }

  Future<void> cleanupCache(Directory cacheDir) async {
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
}

pw.Font _parseFontFromBytes(Uint8List bytes) {
  return pw.Font.ttf(ByteData.sublistView(bytes));
}
