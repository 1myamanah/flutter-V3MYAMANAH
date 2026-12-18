import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/api.dart';

const _brand = PdfColor.fromInt(0xFFF59E0B);
const _ink = PdfColor.fromInt(0xFF111827);
const _muted = PdfColor.fromInt(0xFF6B7280);
const _line = PdfColor.fromInt(0xFFE5E7EB);
const _soft = PdfColor.fromInt(0xFFF9FAFB);
const _danger = PdfColor.fromInt(0xFFEF4444);
const _levels = ['NASIONAL', 'NEGERI', 'KAWASAN', 'CAWANGAN'];

Future<Uint8List> buildLokalitiProfilePdf({
  required ProjectInfo project,
  required LokalitiInfo lokaliti,
  required List<LokalitiPerson> people,
  required Map<String, LokalitiInfo> chain,
}) async {
  final logo = await _loadLogo(project);
  final doc = pw.Document(title: 'Maklumat ${lokaliti.name}');
  final generated = DateTime.now();
  LokalitiPerson? setiausaha;
  for (final person in people) {
    final role = person.roleName.toUpperCase();
    if (role == 'SETIAUSAHA') {
      setiausaha = person;
      break;
    }
    if (role.contains('SETIAUSAHA')) setiausaha ??= person;
  }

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
              '${project.iso.isEmpty ? 'MYAMANAH' : project.iso} · Maklumat pertubuhan dijana secara automatik',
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
        pw.SizedBox(height: 16),
        _identity(lokaliti),
        pw.SizedBox(height: 14),
        _box('MAKLUMAT PERTUBUHAN', _infoSection(lokaliti)),
        pw.SizedBox(height: 12),
        _box('HIERARKI PERTUBUHAN', _hierarchyTable(lokaliti, chain)),
        pw.SizedBox(height: 12),
        _box('SETIAUSAHA PERTUBUHAN', _setiausahaSection(setiausaha)),
        pw.SizedBox(height: 12),
        pw.NewPage(freeSpace: 180),
        _box('SENARAI PIMPINAN', _peopleSection(people)),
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
              'MAKLUMAT PERTUBUHAN',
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

pw.Widget _identity(LokalitiInfo lokaliti) {
  final meta = [
    if (lokaliti.rosRef.isNotEmpty) lokaliti.rosRef,
    _title(lokaliti.typeName),
    if (lokaliti.name2.isNotEmpty) lokaliti.name2,
  ].join(' · ');
  return pw.Container(
    width: double.infinity,
    padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: pw.BoxDecoration(
      color: _soft,
      border: pw.Border.all(color: _line, width: 0.8),
      borderRadius: pw.BorderRadius.circular(6),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          lokaliti.name,
          style: pw.TextStyle(
            fontSize: 15.5,
            fontWeight: pw.FontWeight.bold,
            color: _ink,
          ),
        ),
        if (meta.isNotEmpty) ...[
          pw.SizedBox(height: 4),
          pw.Text(meta, style: const pw.TextStyle(fontSize: 9, color: _muted)),
        ],
      ],
    ),
  );
}

pw.Widget _infoSection(LokalitiInfo lokaliti) {
  final rows = <(String, String, String, String)>[
    (
      'No. rujukan ROS',
      lokaliti.rosRef.isEmpty ? '-' : lokaliti.rosRef,
      'Nama pendek',
      lokaliti.name2.isEmpty ? '-' : lokaliti.name2,
    ),
    (
      'Jenis pertubuhan',
      _title(lokaliti.typeName),
      'Induk',
      lokaliti.parentShortName.isEmpty ? '-' : lokaliti.parentShortName,
    ),
    (
      'No. telefon',
      lokaliti.tel.isEmpty ? '-' : lokaliti.tel,
      'E-mel',
      lokaliti.email.isEmpty ? '-' : lokaliti.email,
    ),
  ];
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      pw.Table(
        columnWidths: const {
          0: pw.IntrinsicColumnWidth(),
          1: pw.FlexColumnWidth(1.1),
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
      ),
      pw.SizedBox(height: 6),
      pw.Container(
        decoration: const pw.BoxDecoration(
          border: pw.Border(top: pw.BorderSide(color: _line, width: 0.6)),
        ),
        padding: const pw.EdgeInsets.only(top: 6),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.SizedBox(
              width: 60,
              child: pw.Text(
                'Alamat',
                style: const pw.TextStyle(fontSize: 8.5, color: _muted),
              ),
            ),
            pw.Expanded(
              child: pw.Text(
                lokaliti.address.isEmpty ? '-' : lokaliti.address,
                style: pw.TextStyle(
                  fontSize: 9,
                  color: _ink,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

pw.Widget _hierarchyTable(
  LokalitiInfo lokaliti,
  Map<String, LokalitiInfo> chain,
) {
  final levels = <String>[
    for (final level in _levels)
      if (chain.containsKey(level)) level,
  ];
  if (!levels.contains(lokaliti.typeName.toUpperCase())) {
    levels.add(lokaliti.typeName.toUpperCase());
  }
  return pw.Table(
    columnWidths: const {
      0: pw.FixedColumnWidth(74),
      1: pw.FlexColumnWidth(3),
      2: pw.FixedColumnWidth(90),
    },
    children: [
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: _soft),
        children: [
          _Th('Peringkat'),
          _Th('Nama pertubuhan'),
          _Th('Rujukan ROS'),
        ],
      ),
      for (final level in levels)
        pw.TableRow(
          children: [
            _td(_title(level)),
            _td(
              chain[level]?.name ?? 'Tidak direkodkan',
              bold: chain[level] != null,
            ),
            _td(
              chain[level] == null || chain[level]!.rosRef.isEmpty
                  ? '-'
                  : chain[level]!.rosRef,
            ),
          ],
        ),
    ],
  );
}

pw.Widget _setiausahaSection(LokalitiPerson? setiausaha) {
  if (setiausaha == null) {
    return pw.Text(
      'TIADA SETIAUSAHA, SILA DAFTAR',
      style: pw.TextStyle(
        fontSize: 9,
        fontWeight: pw.FontWeight.bold,
        color: _danger,
      ),
    );
  }
  final contact = [
    if (setiausaha.tel.isNotEmpty) setiausaha.tel,
    if (setiausaha.email.isNotEmpty) setiausaha.email,
  ].join(' · ');
  return pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Expanded(
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              setiausaha.name,
              style: pw.TextStyle(
                fontSize: 10.5,
                fontWeight: pw.FontWeight.bold,
                color: _ink,
              ),
            ),
            if (contact.isNotEmpty) ...[
              pw.SizedBox(height: 2),
              pw.Text(
                contact,
                style: const pw.TextStyle(fontSize: 8.5, color: _muted),
              ),
            ],
          ],
        ),
      ),
      pw.Text(
        _title(setiausaha.roleName),
        style: pw.TextStyle(
          fontSize: 8.5,
          fontWeight: pw.FontWeight.bold,
          color: _muted,
        ),
      ),
    ],
  );
}

pw.Widget _peopleSection(List<LokalitiPerson> people) {
  if (people.isEmpty) {
    return pw.Text(
      'Tiada pimpinan direkodkan untuk pertubuhan ini.',
      style: const pw.TextStyle(fontSize: 9, color: _muted),
    );
  }
  return pw.Table(
    columnWidths: const {
      0: pw.FlexColumnWidth(2.6),
      1: pw.FlexColumnWidth(2.2),
      2: pw.FlexColumnWidth(1.6),
      3: pw.FlexColumnWidth(2.4),
    },
    children: [
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: _soft),
        children: [
          _Th('Nama'),
          _Th('Jawatan'),
          _Th('No. telefon'),
          _Th('E-mel'),
        ],
      ),
      for (final person in people)
        pw.TableRow(
          children: [
            _td(person.name, bold: true),
            _td(_title(person.roleName)),
            _td(person.tel.isEmpty ? '-' : person.tel),
            _td(person.email.isEmpty ? '-' : person.email),
          ],
        ),
    ],
  );
}

String _title(String value) {
  return value
      .toLowerCase()
      .split(' ')
      .map(
        (word) =>
            word.isEmpty ? word : word[0].toUpperCase() + word.substring(1),
      )
      .join(' ');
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

class _Th extends pw.StatelessWidget {
  _Th(this.text);

  final String text;

  @override
  pw.Widget build(pw.Context context) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 8,
          fontWeight: pw.FontWeight.bold,
          color: _muted,
        ),
      ),
    );
  }
}

pw.Widget _td(String text, {bool bold = false}) {
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
    child: pw.Text(
      text,
      style: pw.TextStyle(
        fontSize: 8.8,
        color: _ink,
        fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
      ),
    ),
  );
}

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
