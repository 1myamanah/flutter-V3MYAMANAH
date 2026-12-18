import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/api.dart';
import '../data/mock_data.dart';

const _brand = PdfColor.fromInt(0xFFF59E0B);
const _ink = PdfColor.fromInt(0xFF111827);
const _muted = PdfColor.fromInt(0xFF6B7280);
const _line = PdfColor.fromInt(0xFFE5E7EB);
const _soft = PdfColor.fromInt(0xFFF9FAFB);
const _levels = ['NASIONAL', 'NEGERI', 'KAWASAN', 'CAWANGAN'];

Future<Uint8List> buildMemberProfilePdf({
  required ProjectInfo project,
  required Member member,
  required Map<String, LokalitiInfo> chain,
  required List<UserFee> fees,
  required List<ActivityInfo> activities,
  List<ActivityInfo> mesyuarat = const [],
  required List<AduanInfo> aduan,
  String stateName = '',
  Map<String, String> roles = const {},
  String avatarUrl = '',
}) async {
  final logo = await _loadLogo(project);
  final avatar = await _loadAvatar(avatarUrl);
  final doc = pw.Document(title: 'Profil ${member.name}');
  final generated = DateTime.now();
  final paid = fees
      .where((f) => f.status == 'PAID')
      .fold<double>(0, (sum, f) => sum + f.rm);
  final outstanding = fees
      .where((f) => f.status == 'WAITING')
      .fold<double>(0, (sum, f) => sum + f.rm);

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
              '${project.iso.isEmpty ? 'MYAMANAH' : project.iso} · Profil ahli dijana secara automatik',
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
        _identity(member, avatar),
        pw.SizedBox(height: 14),
        _box('MAKLUMAT AHLI', _profileTable(member, stateName)),
        pw.SizedBox(height: 12),
        _box('HIERARKI PERTUBUHAN', _hierarchyTable(chain, roles)),
        pw.SizedBox(height: 12),
        _box('PEMBAYARAN YURAN', _feeSection(fees, paid, outstanding)),
        pw.SizedBox(height: 12),
        pw.NewPage(freeSpace: 140),
        _box(
          'KEGIATAN DIHADIRI',
          _activitySection(
            activities,
            emptyText: 'Tiada aktiviti dihadiri oleh ahli ini.',
          ),
        ),
        pw.SizedBox(height: 12),
        pw.NewPage(freeSpace: 160),
        _box(
          'MESYUARAT DIHADIRI',
          _activitySection(
            mesyuarat,
            emptyText: 'Tiada mesyuarat dihadiri oleh ahli ini.',
          ),
        ),
        pw.SizedBox(height: 12),
        pw.NewPage(freeSpace: 260),
        _box('ADUAN DICIPTA', _aduanSection(aduan)),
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
              'PROFIL AHLI',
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

Future<pw.MemoryImage?> _loadAvatar(String url) async {
  if (url.trim().isEmpty) return null;
  try {
    final res = await http.get(resolveApiUri(url));
    if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
      return pw.MemoryImage(res.bodyBytes);
    }
  } catch (_) {
    // Avatar is optional; the band renders without it.
  }
  return null;
}

pw.Widget _identity(Member member, pw.MemoryImage? avatar) {
  final meta = [
    if (member.memberNo.isNotEmpty) 'No. Ahli ${member.memberNo}',
    if (member.typeLabel.isNotEmpty) member.typeLabel,
    if (member.role.isNotEmpty) member.role,
  ].join(' · ');
  final statusChip = member.status.isEmpty
      ? null
      : pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: pw.BoxDecoration(
            color: PdfColors.white,
            border: pw.Border.all(color: _line, width: 0.8),
            borderRadius: pw.BorderRadius.circular(3),
          ),
          child: pw.Text(
            'Status keahlian: ${member.status}',
            style: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: _ink,
            ),
          ),
        );
  return pw.Container(
    width: double.infinity,
    padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: pw.BoxDecoration(
      color: _soft,
      border: pw.Border.all(color: _line, width: 0.8),
      borderRadius: pw.BorderRadius.circular(6),
    ),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        if (avatar != null) ...[
          pw.ClipOval(
            child: pw.Image(
              avatar,
              width: 46,
              height: 46,
              fit: pw.BoxFit.cover,
            ),
          ),
          pw.SizedBox(width: 12),
        ],
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                member.name,
                style: pw.TextStyle(
                  fontSize: 15.5,
                  fontWeight: pw.FontWeight.bold,
                  color: _ink,
                ),
              ),
              if (meta.isNotEmpty || statusChip != null) ...[
                pw.SizedBox(height: 4),
                pw.Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: pw.WrapCrossAlignment.center,
                  children: [
                    if (meta.isNotEmpty)
                      pw.Text(
                        meta,
                        style: const pw.TextStyle(fontSize: 9, color: _muted),
                      ),
                    ?statusChip,
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

pw.Widget _profileTable(Member member, String stateName) {
  final rows = <(String, String, String, String)>[
    (
      'No. ahli',
      member.memberNo.isEmpty ? '-' : member.memberNo,
      'No. Kad Pengenalan',
      member.ic.isEmpty ? '-' : member.ic,
    ),
    (
      'Jenis keahlian',
      member.typeLabel.isEmpty ? 'Ahli' : member.typeLabel,
      'Peranan',
      member.role.isEmpty ? '-' : member.role,
    ),
    (
      'Negeri',
      stateName.isEmpty ? '-' : stateName,
      'Tarikh sertai',
      member.joined.isEmpty ? '-' : member.joined,
    ),
    (
      'No. telefon',
      member.phone.isEmpty ? '-' : member.phone,
      'E-mel',
      member.email.isEmpty ? '-' : member.email,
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
                member.address.isEmpty ? '-' : member.address,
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
  Map<String, LokalitiInfo> chain,
  Map<String, String> roles,
) {
  return pw.Table(
    columnWidths: const {
      0: pw.FixedColumnWidth(64),
      1: pw.FlexColumnWidth(2.2),
      2: pw.FlexColumnWidth(0.9),
      3: pw.FixedColumnWidth(80),
    },
    children: [
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: _soft),
        children: [
          _Th('Peringkat'),
          _Th('Nama pertubuhan'),
          _Th('Jawatan'),
          _Th('Rujukan ROS'),
        ],
      ),
      for (final level in _levels)
        pw.TableRow(
          children: [
            _td(level[0] + level.substring(1).toLowerCase()),
            _td(
              chain[level]?.name ?? 'Tidak direkodkan',
              bold: chain[level] != null,
            ),
            _td(_jawatan(roles[level]), bold: _jawatan(roles[level]) != '-'),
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

String _jawatan(String? role) {
  final value = (role ?? '').trim();
  if (value.isEmpty || value.toUpperCase() == 'AHLI') return '-';
  return value;
}

String _clip(String text, int max) {
  if (text.length <= max) return text;
  return '${text.substring(0, max - 3)}...';
}

pw.Widget _feeSection(List<UserFee> fees, double paid, double outstanding) {
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      pw.Row(
        children: [
          _summaryTile('Telah dibayar', 'RM ${paid.toStringAsFixed(2)}'),
          pw.SizedBox(width: 10),
          _summaryTile('Tertunggak', 'RM ${outstanding.toStringAsFixed(2)}'),
        ],
      ),
      pw.SizedBox(height: 8),
      if (fees.isEmpty)
        pw.Text(
          'Tiada rekod bayaran yuran.',
          style: const pw.TextStyle(fontSize: 9, color: _muted),
        )
      else
        pw.Table(
          columnWidths: const {
            0: pw.FlexColumnWidth(2.4),
            1: pw.FixedColumnWidth(74),
            2: pw.FixedColumnWidth(64),
            3: pw.FixedColumnWidth(62),
            4: pw.FixedColumnWidth(56),
          },
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: _soft),
              children: [
                _Th('Yuran'),
                _Th('Tarikh'),
                _Th('Kaedah'),
                _Th('Amaun (RM)', align: pw.TextAlign.right),
                _Th('Status', align: pw.TextAlign.right),
              ],
            ),
            for (final fee in fees)
              pw.TableRow(
                children: [
                  _td(fee.feeName.isEmpty ? 'Yuran' : fee.feeName),
                  _td(formatApiDate(fee.date)),
                  _td(_method(fee.method)),
                  _td(fee.rm.toStringAsFixed(2), align: pw.TextAlign.right),
                  _td(_feeStatus(fee.status), align: pw.TextAlign.right),
                ],
              ),
          ],
        ),
    ],
  );
}

pw.Widget _activitySection(
  List<ActivityInfo> activities, {
  required String emptyText,
}) {
  if (activities.isEmpty) {
    return pw.Text(
      emptyText,
      style: const pw.TextStyle(fontSize: 9, color: _muted),
    );
  }
  return pw.Table(
    columnWidths: const {
      0: pw.FlexColumnWidth(2.6),
      1: pw.FlexColumnWidth(3),
      2: pw.FlexColumnWidth(2.2),
      3: pw.FixedColumnWidth(70),
    },
    children: [
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: _soft),
        children: [
          _Th('Rujukan'),
          _Th('Aktiviti'),
          _Th('Penganjur'),
          _Th('Tarikh'),
        ],
      ),
      for (final activity in activities)
        pw.TableRow(
          children: [
            _td(activity.refNo),
            _td(activity.name),
            _td(
              activity.lokalitiShortName.isEmpty
                  ? '-'
                  : activity.lokalitiShortName,
            ),
            _td(formatApiDate(activity.dateStart)),
          ],
        ),
    ],
  );
}

pw.Widget _aduanSection(List<AduanInfo> aduan) {
  if (aduan.isEmpty) {
    return pw.Text(
      'Tiada aduan dicipta oleh ahli ini.',
      style: const pw.TextStyle(fontSize: 9, color: _muted),
    );
  }
  return pw.Table(
    columnWidths: const {
      0: pw.FlexColumnWidth(2.6),
      1: pw.FlexColumnWidth(3.2),
      2: pw.FixedColumnWidth(58),
      3: pw.FixedColumnWidth(62),
      4: pw.FlexColumnWidth(1.8),
      5: pw.FixedColumnWidth(60),
    },
    children: [
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: _soft),
        children: [
          _Th('Rujukan'),
          _Th('Aduan'),
          _Th('Kategori'),
          _Th('Tarikh'),
          _Th('PIC'),
          _Th('Status', align: pw.TextAlign.right),
        ],
      ),
      for (final item in aduan)
        pw.TableRow(
          children: [
            _td(item.refNo),
            _td(item.title),
            _td(item.typeLabel),
            _td(item.dateLabel),
            _td(item.officer.isEmpty ? '-' : _clip(item.officer, 15)),
            _td(item.statusLabel, align: pw.TextAlign.right),
          ],
        ),
    ],
  );
}

pw.Widget _summaryTile(String label, String value) {
  return pw.Expanded(
    child: pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: pw.BoxDecoration(
        color: _soft,
        border: pw.Border.all(color: _line, width: 0.8),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            label.toUpperCase(),
            style: pw.TextStyle(fontSize: 7, color: _muted, letterSpacing: 0.6),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 10.5,
              fontWeight: pw.FontWeight.bold,
              color: _ink,
            ),
          ),
        ],
      ),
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
  _Th(this.text, {this.align = pw.TextAlign.left});

  final String text;
  final pw.TextAlign align;

  @override
  pw.Widget build(pw.Context context) {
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
}

pw.Widget _td(
  String text, {
  pw.TextAlign align = pw.TextAlign.left,
  bool bold = false,
}) {
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
    child: pw.Text(
      text,
      textAlign: align,
      style: pw.TextStyle(
        fontSize: 8.8,
        color: _ink,
        fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
      ),
    ),
  );
}

String _method(String method) {
  switch (method.toUpperCase()) {
    case 'CASH':
      return 'Tunai';
    case 'CARD':
      return 'Kad';
    case 'E-WALLET':
      return 'E-Wallet';
    case 'FPX':
      return 'FPX';
    default:
      return method.isEmpty ? '-' : method;
  }
}

String _feeStatus(String status) {
  switch (status) {
    case 'PAID':
      return 'Dibayar';
    case 'WAITING':
      return 'Menunggu';
    case 'HOLD':
      return 'Ditahan';
    default:
      return status.isEmpty ? '-' : status;
  }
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
