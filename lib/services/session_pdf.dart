import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart';
import 'package:share_plus/share_plus.dart';
import '../screens/training_screen.dart';
import '../theme/app_colors.dart';
import '../widgets/custom_snackbar.dart';

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

String _hm(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// The saved session as label/value lines, shared by the PDF and Share.
List<(String, String)> sessionFacts(TrainingSession s) => [
      ('Dog', s.dogName),
      ('Date', '${s.date.day} ${_months[s.date.month - 1]} ${s.date.year}'),
      ('Time', '${_hm(s.startTime)}${s.finishTime == null ? '' : '–${_hm(s.finishTime!)}'}'),
      ('Duration', s.duration ?? 'Not recorded'),
      ('Location', s.location.isEmpty ? 'Not set' : s.location),
      ('Weather', s.weather.isEmpty ? 'Not recorded' : s.weather),
      ('Purpose', s.purpose.isEmpty ? 'Not set' : s.purpose),
    ];

String sessionText(TrainingSession s) => [
      s.title,
      for (final f in sessionFacts(s)) '${f.$1}: ${f.$2}',
      for (final k in s.recordedSkills) ...[
        '',
        k.skillName,
        for (final e in k.exercises) '  • ${e.name} × ${e.repetitions}',
      ],
      if (s.rewards.isNotEmpty) 'Rewards: ${s.rewards.join(', ')}',
      if (s.equipment.isNotEmpty) 'Equipment: ${s.equipment.join(', ')}',
      if (s.notes.isNotEmpty) ...['', s.notes],
    ].join('\n');

/// The built-in PDF font only covers Latin-1.
String _latin(String t) => t
    .replaceAll(RegExp('[–—]'), '-')
    .replaceAll(RegExp('[‘’]'), "'")
    .replaceAll(RegExp('[“”]'), '"')
    .replaceAll('•', '-')
    .replaceAll(RegExp(r'[^\x00-\xFF]'), '?');

Future<Uint8List> buildSessionPdf(TrainingSession s) {
  const green = PdfColor.fromInt(0xFF2F5D45);
  pw.Widget head(String t) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
        child: pw.Text(t,
            style: pw.TextStyle(color: green, fontSize: 12, fontWeight: pw.FontWeight.bold)),
      );
  final doc = pw.Document();
  doc.addPage(pw.MultiPage(
    build: (_) => [
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text('ULVENIK',
              style: pw.TextStyle(color: green, fontSize: 13, fontWeight: pw.FontWeight.bold, letterSpacing: 2)),
          pw.Text('TRAIN. RECORD. PROGRESS.',
              style: const pw.TextStyle(color: PdfColors.grey600, fontSize: 8, letterSpacing: 1)),
        ],
      ),
      pw.SizedBox(height: 4),
      pw.Divider(color: green, thickness: 1.2),
      pw.SizedBox(height: 8),
      pw.Text(_latin(s.title),
          style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 10),
      for (final f in sessionFacts(s))
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 3),
          child: pw.Row(children: [
            pw.SizedBox(
                width: 90,
                child: pw.Text(f.$1, style: const pw.TextStyle(color: PdfColors.grey700))),
            pw.Expanded(child: pw.Text(_latin(f.$2))),
          ]),
        ),
      if (s.recordedSkills.isNotEmpty) head('SKILLS & EXERCISES'),
      for (final k in s.recordedSkills) ...[
        pw.Text(_latin(k.skillName), style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
        for (final e in k.exercises)
          pw.Text(_latin(
              '   - ${e.name}: ${e.repetitions} ${e.repetitions == 1 ? 'rep' : 'reps'}')),
        pw.SizedBox(height: 4),
      ],
      if (s.rewards.isNotEmpty) ...[head('REWARDS'), pw.Text(_latin(s.rewards.join(', ')))],
      if (s.equipment.isNotEmpty) ...[
        head('EQUIPMENT'),
        pw.Text(_latin(s.equipment.join(', ')))
      ],
      if (s.notes.isNotEmpty) ...[head('NOTES'), pw.Paragraph(text: _latin(s.notes))],
      if ((s.photoCount ?? 0) > 0 || (s.videoCount ?? 0) > 0) ...[
        head('MEDIA'),
        pw.Text(_latin('Attached media: ${s.photoCount ?? 0} photo(s), ${s.videoCount ?? 0} video(s)')),
      ],
    ],
  ));
  return doc.save();
}

/// Preview of the exported file, with the phone's own save/share options.
class SessionPdfScreen extends StatelessWidget {
  final Uint8List bytes;
  final String fileName;
  const SessionPdfScreen({super.key, required this.bytes, required this.fileName});

  Future<void> _shareFile(BuildContext context) async {
    try {
      final dir = await getTemporaryDirectory();
      final safeName = fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
      final file = File('${dir.path}/$safeName');
      await file.writeAsBytes(bytes, flush: true);
      final box = context.findRenderObject() as RenderBox?;
      final origin = box != null ? box.localToGlobal(Offset.zero) & box.size : null;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/pdf', name: safeName)],
          sharePositionOrigin: origin,
        ),
      );
    } catch (_) {
      if (context.mounted) {
        AppSnackbar.show(
          context,
          title: 'Share Unavailable',
          message: 'Could not open the system share sheet for this PDF.',
          type: SnackbarType.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.backgroundObsidian,
        appBar: AppBar(
          backgroundColor: AppColors.backgroundObsidian,
          foregroundColor: AppColors.primaryTextOffWhite,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Back',
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          title: const Text('PDF preview'),
          actions: [
            IconButton(
              tooltip: 'Save or share',
              icon: const Icon(Icons.ios_share_outlined),
              onPressed: () => _shareFile(context),
            ),
          ],
        ),
        body: PdfViewer.data(bytes, sourceName: fileName),
      );
}

/// A branded PDF from a title, label/value facts and titled sections of lines.
Future<Uint8List> buildRecordPdf(String title, List<(String, String)> facts, List<(String, List<String>)> sections) {
  const green = PdfColor.fromInt(0xFF2F5D45);
  final doc = pw.Document();
  doc.addPage(pw.MultiPage(
    build: (_) => [
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text('ULVENIK', style: pw.TextStyle(color: green, fontSize: 13, fontWeight: pw.FontWeight.bold, letterSpacing: 2)),
          pw.Text('TRAIN. RECORD. PROGRESS.', style: const pw.TextStyle(color: PdfColors.grey600, fontSize: 8, letterSpacing: 1)),
        ],
      ),
      pw.SizedBox(height: 4),
      pw.Divider(color: green, thickness: 1.2),
      pw.SizedBox(height: 8),
      pw.Text(_latin(title), style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 10),
      for (final f in facts)
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 3),
          child: pw.Row(children: [
            pw.SizedBox(width: 90, child: pw.Text(f.$1, style: const pw.TextStyle(color: PdfColors.grey700))),
            pw.Expanded(child: pw.Text(_latin(f.$2))),
          ]),
        ),
      for (final s in sections) ...[
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
          child: pw.Text(_latin(s.$1.toUpperCase()),
              style: pw.TextStyle(color: green, fontSize: 12, fontWeight: pw.FontWeight.bold)),
        ),
        for (final l in s.$2) pw.Paragraph(text: _latin(l), margin: const pw.EdgeInsets.only(bottom: 3)),
      ],
    ],
  ));
  return doc.save();
}
