import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/api.dart';
import 'public_links.dart';

const _brand = PdfColor.fromInt(0xFFF59E0B);
const _ink = PdfColor.fromInt(0xFF111827);
const _muted = PdfColor.fromInt(0xFF6B7280);
const _line = PdfColor.fromInt(0xFFE5E7EB);
const _soft = PdfColor.fromInt(0xFFF9FAFB);

Future<Uint8List> buildActivityReportPdf({
  required ProjectInfo project,
  required ActivityInfo activity,
  required List<ActivityAttendee> attendees,
}) async {
  final logo = await _loadLogo(project);
  final banner = await _loadBanner(activity);
  final doc = pw.Document(title: 'Laporan ${activity.refNo}');
  final generated = DateTime.now();
  final total = attendees.fold<double>(
    0,
    (sum, attendee) => sum + attendee.fees,
  );

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      footer: (context) => pw.Container(
        margin: const pw.EdgeInsets.only(top: 12),
        padding: const pw.EdgeInsets.only(top: 6),
        decoration: const pw.BoxDecoration(
          border: pw.Border(top: pw.BorderSide(color: _line, width: 0.7)),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              '${project.iso.isEmpty ? 'MYAMANAH' : project.iso} · Laporan dijana secara automatik',
              style: const pw.TextStyle(fontSize: 7.5, color: _muted),
            ),
            pw.Text(
              'Halaman ${context.pageNumber} / ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 7.5, color: _muted),
            ),
          ],
        ),
      ),
      build: (context) => [
        _header(project, logo, generated),
        if (banner != null) ...[pw.SizedBox(height: 12), _banner(banner)],
        pw.SizedBox(height: 16),
        pw.Text(
          activity.name,
          style: pw.TextStyle(
            fontSize: 15,
            fontWeight: pw.FontWeight.bold,
            color: _ink,
          ),
        ),
        pw.SizedBox(height: 3),
        pw.Text(
          '${activity.refNo} · ${activityStatusLabel(activity.status)}',
          style: const pw.TextStyle(fontSize: 9, color: _muted),
        ),
        pw.SizedBox(height: 14),
        _box('MAKLUMAT AKTIVITI', _activityTable(activity)),
        pw.SizedBox(height: 14),
        _box('KOD QR & PAUTAN AWAM', _publicQr(activity)),
        pw.SizedBox(height: 14),
        _box('REKOD KEHADIRAN', _attendanceTable(activity, attendees, total)),
      ],
    ),
  );
  return doc.save();
}

Future<pw.MemoryImage?> _loadLogo(ProjectInfo project) async {
  if (project.logo.isNotEmpty) {
    try {
      final res = await http.get(resolveApiUri('$kApiBase/project/logo'));
      if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
        return pw.MemoryImage(res.bodyBytes);
      }
    } catch (_) {
      // Fall through to the bundled logo.
    }
  }
  try {
    final data = await rootBundle.load('assets/images/logo_amanah_src.png');
    return pw.MemoryImage(data.buffer.asUint8List());
  } catch (_) {
    return null;
  }
}

Future<pw.MemoryImage?> _loadBanner(ActivityInfo activity) async {
  final photo = activity.photo.trim();
  if (photo.isNotEmpty) {
    try {
      final res = await http.get(
        resolveApiUri('$kApiBase/upload/activity/$photo'),
      );
      if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
        return pw.MemoryImage(res.bodyBytes);
      }
    } catch (_) {
      // Fall through to the bundled banner.
    }
  }
  try {
    final data = await rootBundle.load(
      'assets/images/aktiviti_default_banner.jpg',
    );
    return pw.MemoryImage(data.buffer.asUint8List());
  } catch (_) {
    return null;
  }
}

pw.Widget _banner(pw.MemoryImage image) {
  return pw.ClipRRect(
    horizontalRadius: 8,
    verticalRadius: 8,
    child: pw.Container(
      width: double.infinity,
      height: 120,
      child: pw.Image(image, fit: pw.BoxFit.cover),
    ),
  );
}

pw.Widget _header(
  ProjectInfo project,
  pw.MemoryImage? logo,
  DateTime generated,
) {
  final contact = [
    if (project.ownerTel.isNotEmpty) project.ownerTel,
    if (project.ownerEmail.isNotEmpty) project.ownerEmail,
    if (project.ownerWeb.isNotEmpty) project.ownerWeb,
  ].join(' · ');
  return pw.Container(
    padding: const pw.EdgeInsets.only(bottom: 10),
    decoration: const pw.BoxDecoration(
      border: pw.Border(bottom: pw.BorderSide(color: _brand, width: 2.4)),
    ),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        if (logo != null) ...[
          pw.Image(logo, height: 46, fit: pw.BoxFit.contain),
          pw.SizedBox(width: 12),
        ],
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                project.ownerName.isEmpty ? project.name : project.ownerName,
                style: pw.TextStyle(
                  fontSize: 12.5,
                  fontWeight: pw.FontWeight.bold,
                  color: _ink,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                project.ownerAddress,
                style: const pw.TextStyle(fontSize: 8, color: _muted),
              ),
              if (contact.isNotEmpty) ...[
                pw.SizedBox(height: 1),
                pw.Text(
                  contact,
                  style: const pw.TextStyle(fontSize: 8, color: _muted),
                ),
              ],
            ],
          ),
        ),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Text(
              'LAPORAN AKTIVITI',
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: _ink,
                letterSpacing: 0.8,
              ),
            ),
            pw.SizedBox(height: 3),
            pw.Text(
              'Dijana ${_longDate(generated)} · ${_clock(generated)}',
              style: const pw.TextStyle(fontSize: 8, color: _muted),
            ),
          ],
        ),
      ],
    ),
  );
}

pw.Widget _box(String title, pw.Widget child) {
  return pw.Container(
    width: double.infinity,
    padding: const pw.EdgeInsets.all(12),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: _line, width: 0.8),
      borderRadius: pw.BorderRadius.circular(6),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          title,
          style: pw.TextStyle(
            fontSize: 8.5,
            fontWeight: pw.FontWeight.bold,
            color: _muted,
            letterSpacing: 0.9,
          ),
        ),
        pw.SizedBox(height: 8),
        child,
      ],
    ),
  );
}

pw.Widget _activityTable(ActivityInfo activity) {
  final rows = <(String, String, String, String)>[
    (
      'Nama aktiviti',
      activity.name,
      'Status',
      activityStatusLabel(activity.status),
    ),
    ('Rujukan', activity.refNo, 'Jenis', activity.typeLabel),
    (
      'Pertubuhan',
      activity.lokalitiName.isEmpty ? '-' : activity.lokalitiName,
      'Yuran (RM)',
      activity.fees.toStringAsFixed(2),
    ),
    (
      'Tarikh mula',
      _dateTime(activity.dateStart),
      'Tarikh tamat',
      _dateTime(activity.dateEnd),
    ),
    (
      'Tempat',
      activity.venue.isEmpty ? '-' : activity.venue,
      'Jumlah hadir',
      '${activity.hadir} ahli',
    ),
  ];
  return pw.Table(
    columnWidths: const {
      0: pw.IntrinsicColumnWidth(),
      1: pw.FlexColumnWidth(1.2),
      2: pw.IntrinsicColumnWidth(),
      3: pw.FlexColumnWidth(),
    },
    children: [
      for (final (label1, value1, label2, value2) in rows)
        pw.TableRow(
          children: [
            _kvLabel(label1),
            _kvValue(value1),
            _kvLabel(label2),
            _kvValue(value2),
          ],
        ),
    ],
  );
}

pw.Widget _publicQr(ActivityInfo activity) {
  final url = activityPublicUrl(activity.refNo);
  return pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.center,
    children: [
      pw.Container(
        padding: const pw.EdgeInsets.all(4),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: _line, width: 0.8),
          borderRadius: pw.BorderRadius.circular(4),
        ),
        child: pw.BarcodeWidget(
          barcode: pw.Barcode.qrCode(),
          data: url,
          width: 84,
          height: 84,
          color: _ink,
          backgroundColor: PdfColors.white,
          drawText: false,
        ),
      ),
      pw.SizedBox(width: 12),
      pw.Expanded(
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'Imbas kod QR untuk membuka halaman awam aktiviti ini.',
              style: const pw.TextStyle(fontSize: 8.5, color: _muted),
            ),
            pw.SizedBox(height: 5),
            pw.Text(
              url,
              style: pw.TextStyle(
                fontSize: 9,
                color: _ink,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

pw.Widget _kvLabel(String text) {
  return pw.Padding(
    padding: const pw.EdgeInsets.only(right: 8, top: 3, bottom: 3),
    child: pw.Text(
      text,
      style: const pw.TextStyle(fontSize: 8.5, color: _muted),
    ),
  );
}

pw.Widget _kvValue(String text) {
  return pw.Padding(
    padding: const pw.EdgeInsets.only(right: 16, top: 3, bottom: 3),
    child: pw.Text(
      text,
      style: pw.TextStyle(
        fontSize: 9,
        color: _ink,
        fontWeight: pw.FontWeight.bold,
      ),
    ),
  );
}

pw.Widget _attendanceTable(
  ActivityInfo activity,
  List<ActivityAttendee> attendees,
  double total,
) {
  if (attendees.isEmpty) {
    return pw.Text(
      'Tiada rekod kehadiran untuk aktiviti ini.',
      style: const pw.TextStyle(fontSize: 9, color: _muted),
    );
  }
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      pw.Table(
        columnWidths: const {
          0: pw.FixedColumnWidth(24),
          1: pw.FlexColumnWidth(),
          2: pw.FixedColumnWidth(120),
          3: pw.FixedColumnWidth(64),
        },
        children: [
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: _soft),
            children: [
              _th('#'),
              _th('Nama ahli'),
              _th('Tarikh hadir'),
              _th('Yuran (RM)', align: pw.TextAlign.right),
            ],
          ),
          for (var i = 0; i < attendees.length; i++)
            pw.TableRow(
              children: [
                _td('${i + 1}'),
                _td(attendees[i].name),
                _td(_attendeeDate(attendees[i].date)),
                _td(
                  attendees[i].fees.toStringAsFixed(2),
                  align: pw.TextAlign.right,
                ),
              ],
            ),
        ],
      ),
      pw.SizedBox(height: 8),
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.end,
        children: [
          pw.Text(
            '${attendees.length} rekod · Jumlah kutipan RM ${total.toStringAsFixed(2)}',
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: _ink,
            ),
          ),
        ],
      ),
    ],
  );
}

pw.Widget _th(String text, {pw.TextAlign align = pw.TextAlign.left}) {
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
    child: pw.Text(
      text,
      textAlign: align,
      style: pw.TextStyle(
        fontSize: 8,
        fontWeight: pw.FontWeight.bold,
        color: _muted,
      ),
    ),
  );
}

pw.Widget _td(String text, {pw.TextAlign align = pw.TextAlign.left}) {
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
    child: pw.Text(
      text,
      textAlign: align,
      style: const pw.TextStyle(fontSize: 8.8, color: _ink),
    ),
  );
}

String _dateTime(String raw) {
  final parsed = DateTime.tryParse(raw);
  if (parsed == null) return formatApiDate(raw);
  return '${formatApiDate(raw)} · ${_clock(parsed)}';
}

String _attendeeDate(String raw) => _dateTime(raw);

String _clock(DateTime time) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(time.hour)}:${two(time.minute)}';
}

String _longDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mac',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Ogos',
    'Sep',
    'Okt',
    'Nov',
    'Dis',
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}
