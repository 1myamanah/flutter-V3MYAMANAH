import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/api.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'file_download.dart';

const _brand = PdfColor.fromInt(0xFFF7921F);
const _ink = PdfColor.fromInt(0xFF111827);
const _muted = PdfColor.fromInt(0xFF6B7280);
const _line = PdfColor.fromInt(0xFFE5E7EB);
const _soft = PdfColor.fromInt(0xFFF9FAFB);
const _green = PdfColor.fromInt(0xFF15803D);
const _greenSoft = PdfColor.fromInt(0xFFE7F6EC);
const _red = PdfColor.fromInt(0xFFB91C1C);
const _redSoft = PdfColor.fromInt(0xFFFDECEC);
const _blue = PdfColor.fromInt(0xFF1D4ED8);
const _blueSoft = PdfColor.fromInt(0xFFE8F0FE);
const _amberSoft = PdfColor.fromInt(0xFFFFF1E0);

String _slug(String value) {
  final text = value
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  return text.isEmpty ? 'senarai' : text;
}

String _stamp(DateTime date) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${date.year}${two(date.month)}${two(date.day)}';
}

Future<ProjectInfo> _project() async =>
    AppSession.instance.project ?? await Api.project();

Future<void> exportListingPdf({
  required BuildContext context,
  required String title,
  required List<String> headers,
  required List<List<String>> rows,
}) async {
  try {
    final project = await _project();
    final bytes = await _buildPdf(project, title, headers, rows);
    await downloadBytes(
      bytes,
      '${_slug(title)}-${_stamp(DateTime.now())}.pdf',
      type: 'application/pdf',
    );
    if (context.mounted) {
      showAppSnack(context, '$title dimuat turun sebagai PDF.');
    }
  } catch (_) {
    if (context.mounted) {
      showAppSnack(
        context,
        '$title gagal dijana sebagai PDF. Sila cuba lagi.',
        error: true,
      );
    }
  }
}

Future<void> exportFinanceLedgerPdf({
  required BuildContext context,
  required String title,
  required List<FinanceTransInfo> rows,
  double openingBalance = 0,
  List<FinanceAccInfo> accounts = const [],
}) async {
  try {
    final project = await _project();
    final bytes = await _buildFinanceLedgerPdf(
      project,
      title,
      rows,
      openingBalance,
      accounts,
    );
    await downloadBytes(
      bytes,
      '${_slug(title)}-${_stamp(DateTime.now())}.pdf',
      type: 'application/pdf',
    );
    if (context.mounted) {
      showAppSnack(context, '$title dimuat turun sebagai PDF.');
    }
  } catch (_) {
    if (context.mounted) {
      showAppSnack(
        context,
        '$title gagal dijana sebagai PDF. Sila cuba lagi.',
        error: true,
      );
    }
  }
}

Future<void> exportListingExcel({
  required BuildContext context,
  required String title,
  required List<String> headers,
  required List<List<String>> rows,
}) async {
  try {
    final bytes = _buildXlsx(title, headers, rows);
    await downloadBytes(
      bytes,
      '${_slug(title)}-${_stamp(DateTime.now())}.xlsx',
      type: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    );
    if (context.mounted) {
      showAppSnack(context, '$title dimuat turun sebagai Excel.');
    }
  } catch (_) {
    if (context.mounted) {
      showAppSnack(
        context,
        '$title gagal dijana sebagai Excel. Sila cuba lagi.',
        error: true,
      );
    }
  }
}

// ---------------------------------------------------------------------------
// PDF
// ---------------------------------------------------------------------------

Future<Uint8List> _buildPdf(
  ProjectInfo project,
  String title,
  List<String> headers,
  List<List<String>> rows,
) async {
  final logo = await _loadLogo(project);
  final doc = pw.Document(title: title);
  final generated = DateTime.now();
  final widths = _columnWidths(headers, rows);

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.all(26),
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
              '${project.iso.isEmpty ? 'MYAMANAH' : project.iso} · $title dijana secara automatik',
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
        _pdfHeader(project, logo, generated, title),
        pw.SizedBox(height: 14),
        pw.Text(
          '${rows.length} rekod dipaparkan',
          style: const pw.TextStyle(fontSize: 8, color: _muted),
        ),
        pw.SizedBox(height: 8),
        pw.TableHelper.fromTextArray(
          headers: [
            for (final header in headers) _pdfText(header.toUpperCase()),
          ],
          data: rows.isEmpty
              ? [
                  [
                    for (var i = 0; i < headers.length; i++)
                      i == 0 ? 'Tiada rekod.' : '',
                  ],
                ]
              : [
                  for (final row in rows)
                    [for (final cell in row) _pdfText(cell)],
                ],
          headerStyle: pw.TextStyle(
            fontSize: 8,
            fontWeight: pw.FontWeight.bold,
            color: _muted,
          ),
          headerDecoration: const pw.BoxDecoration(color: _soft),
          headerAlignment: pw.Alignment.centerLeft,
          cellStyle: const pw.TextStyle(fontSize: 8.3, color: _ink),
          cellPadding: const pw.EdgeInsets.symmetric(
            horizontal: 4,
            vertical: 4,
          ),
          cellAlignments: {
            for (var i = 0; i < headers.length; i++) i: pw.Alignment.centerLeft,
          },
          columnWidths: {
            for (var i = 0; i < headers.length; i++)
              i: pw.FixedColumnWidth(widths[i]),
          },
          border: const pw.TableBorder(
            horizontalInside: pw.BorderSide(color: _line, width: 0.5),
          ),
        ),
      ],
    ),
  );
  return doc.save();
}

/// Rare glyphs such as em dashes render as tofu in the built-in PDF font.
String _pdfText(String value) => value
    .replaceAll('\u2014', '-')
    .replaceAll('\u2013', '-')
    .replaceAll('\u00a0', ' ');

List<double> _columnWidths(List<String> headers, List<List<String>> rows) {
  const tableWidth = 841.89 - 52;
  final desired = <double>[];
  for (var col = 0; col < headers.length; col++) {
    var longest = headers[col].length;
    for (final row in rows) {
      if (col < row.length && row[col].length > longest) {
        longest = row[col].length;
      }
    }
    final textWidth = longest * 4.8;
    final headerWidth = headers[col].length * 5.6;
    final width = (textWidth > headerWidth ? textWidth : headerWidth) + 12;
    desired.add(width.clamp(40.0, 190.0));
  }
  final total = desired.fold<double>(0, (sum, width) => sum + width);
  if (total <= tableWidth) {
    final spare = tableWidth - total;
    return [for (final width in desired) width + spare * (width / total)];
  }
  return [for (final width in desired) width * (tableWidth / total)];
}

Future<pw.MemoryImage?> _loadLogo(ProjectInfo project) async {
  if (project.logo.isEmpty) return null;
  try {
    final res = await http.get(resolveApiUri('$kApiBase/project/logo'));
    if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
      return pw.MemoryImage(res.bodyBytes);
    }
  } catch (_) {
    // Logo is optional; the header renders without it.
  }
  return null;
}

pw.Widget _pdfHeader(
  ProjectInfo project,
  pw.MemoryImage? logo,
  DateTime generated,
  String title,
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
          pw.Image(logo, height: 40, fit: pw.BoxFit.contain),
          pw.SizedBox(width: 12),
        ],
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                project.ownerName.isEmpty ? project.name : project.ownerName,
                style: pw.TextStyle(
                  fontSize: 12,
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
              title.toUpperCase(),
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

String _money(double value) {
  final negative = value < 0;
  final fixed = value.abs().toStringAsFixed(2);
  final parts = fixed.split('.');
  final whole = parts[0];
  final buffer = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) buffer.write(',');
    buffer.write(whole[i]);
  }
  return '${negative ? '-' : ''}${buffer.toString()}.${parts[1]}';
}

String _rm(double value) => 'RM ${_money(value)}';

pw.Widget _ledgerCell(
  pw.Widget child, {
  pw.Alignment alignment = pw.Alignment.centerLeft,
  PdfColor? background,
}) {
  return pw.Container(
    padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
    alignment: alignment,
    decoration: background == null
        ? null
        : pw.BoxDecoration(color: background),
    child: child,
  );
}

pw.Widget _ledgerHeaderText(
  String text,
  PdfColor color, {
  bool bold = true,
  double size = 7.4,
  pw.Alignment alignment = pw.Alignment.centerLeft,
}) {
  return pw.Text(
    _pdfText(text.toUpperCase()),
    textAlign: alignment == pw.Alignment.centerRight
        ? pw.TextAlign.right
        : pw.TextAlign.left,
    style: pw.TextStyle(
      fontSize: size,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
      color: color,
      letterSpacing: 0.4,
    ),
  );
}

List<pw.Widget> _ledgerGroupCells(String title, PdfColor color) {
  return [
    _ledgerCell(pw.SizedBox()),
    _ledgerCell(_ledgerHeaderText(title, color, size: 9)),
    _ledgerCell(pw.SizedBox()),
  ];
}

pw.TableRow _ledgerColumnHeaderRow() {
  pw.Widget cell(String label, {pw.Alignment? align}) => _ledgerCell(
    _ledgerHeaderText(
      label,
      _muted,
      bold: false,
      size: 7,
      alignment: align ?? pw.Alignment.centerLeft,
    ),
    alignment: align ?? pw.Alignment.centerLeft,
    background: _soft,
  );
  return pw.TableRow(
    repeat: true,
    children: [
      cell('Tarikh'),
      cell('Butiran'),
      cell('Jumlah', align: pw.Alignment.centerRight),
      _ledgerCell(pw.SizedBox()),
      cell('Tarikh'),
      cell('Butiran'),
      cell('Jumlah', align: pw.Alignment.centerRight),
    ],
  );
}

List<pw.Widget> _ledgerDataCells(
  FinanceTransInfo? row, {
  required bool income,
  required bool showEmptyMessage,
}) {
  if (row == null) {
    final details = showEmptyMessage
        ? pw.Text(
            'Tiada rekod.',
            style: const pw.TextStyle(fontSize: 7.8, color: _muted),
          )
        : pw.SizedBox();
    return [
      _ledgerCell(pw.SizedBox()),
      _ledgerCell(details),
      _ledgerCell(pw.SizedBox()),
    ];
  }
  final color = income ? _green : _red;
  final detail = pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Text(
        _pdfText(row.note.trim().isEmpty ? '-' : row.note.trim()),
        style: const pw.TextStyle(
          fontSize: 8.1,
          color: _ink,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
      pw.SizedBox(height: 1.5),
      pw.Text(
        _pdfText(
          '${row.transNo.isEmpty ? '-' : row.transNo}  ·  '
          '${row.typeName.isEmpty ? '-' : row.typeName}  ·  '
          '${row.bankAcc.trim().isEmpty ? '-' : row.bankAcc}',
        ),
        style: const pw.TextStyle(fontSize: 6.8, color: _muted),
      ),
    ],
  );
  return [
    _ledgerCell(
      pw.Text(
        _pdfText(row.dateLabel),
        style: const pw.TextStyle(fontSize: 7.5, color: _muted),
      ),
    ),
    _ledgerCell(detail),
    _ledgerCell(
      pw.Text(
        _money(row.amount),
        textAlign: pw.TextAlign.right,
        style: pw.TextStyle(
          fontSize: 8.2,
          fontWeight: pw.FontWeight.bold,
          color: color,
        ),
      ),
      alignment: pw.Alignment.centerRight,
    ),
  ];
}

Future<Uint8List> _buildFinanceLedgerPdf(
  ProjectInfo project,
  String title,
  List<FinanceTransInfo> rows,
  double openingBalance,
  List<FinanceAccInfo> accounts,
) async {
  final logo = await _loadLogo(project);
  final doc = pw.Document(title: title);
  final generated = DateTime.now();
  final income = rows.where((row) => row.isIncome).toList();
  final expense = rows.where((row) => !row.isIncome).toList();
  final totalIncome = income.fold<double>(0, (sum, row) => sum + row.amount);
  final totalExpense = expense.fold<double>(0, (sum, row) => sum + row.amount);
  final balance = openingBalance + totalIncome - totalExpense;
  final rowCount = income.length > expense.length
      ? income.length
      : expense.length;
  final dataRows = rowCount == 0 ? 1 : rowCount;

  pw.Widget summaryBox(
    String label,
    String value, {
    required PdfColor color,
    required PdfColor tint,
    PdfColor? valueColor,
    String? caption,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: pw.BoxDecoration(
        color: const PdfColor.fromInt(0xFFFFFFFF),
        borderRadius: pw.BorderRadius.circular(7),
        border: pw.Border.all(color: _line, width: 0.8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          pw.Row(
            children: [
              pw.Container(
                width: 12,
                height: 12,
                alignment: pw.Alignment.center,
                decoration: pw.BoxDecoration(
                  color: tint,
                  borderRadius: pw.BorderRadius.circular(3),
                ),
                child: pw.Container(
                  width: 5,
                  height: 5,
                  decoration: pw.BoxDecoration(
                    color: color,
                    borderRadius: pw.BorderRadius.circular(1.5),
                  ),
                ),
              ),
              pw.SizedBox(width: 5),
              pw.Expanded(
                child: pw.Text(
                  label,
                  style: const pw.TextStyle(
                    fontSize: 7.2,
                    fontWeight: pw.FontWeight.bold,
                    color: _muted,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 3),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 13,
              fontWeight: pw.FontWeight.bold,
              color: valueColor ?? color,
            ),
          ),
          if (caption != null && caption.isNotEmpty) ...[
            pw.SizedBox(height: 2),
            pw.Text(
              caption,
              style: const pw.TextStyle(fontSize: 6.7, color: _muted),
            ),
          ],
        ],
      ),
    );
  }

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.all(26),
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
              '${project.iso.isEmpty ? 'MYAMANAH' : project.iso} · $title dijana secara automatik',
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
        _pdfHeader(project, logo, generated, title),
        pw.SizedBox(height: 12),
        pw.Wrap(
          spacing: 8,
          runSpacing: 8,
          children: accounts.isEmpty
              ? [
                  pw.SizedBox(
                    width: 191.47,
                    child: summaryBox(
                      'BAKI AKAUN',
                      _rm(0),
                      color: _brand,
                      tint: _amberSoft,
                      valueColor: _ink,
                      caption: 'Tiada akaun bagi pertubuhan ini',
                    ),
                  ),
                ]
              : [
                  for (final acc in accounts)
                    pw.SizedBox(
                      width: 191.47,
                      child: summaryBox(
                        acc.isCash
                            ? 'BAKI TUNAI DI TANGAN'
                            : (acc.bank.isEmpty
                                  ? 'AKAUN BANK'
                                  : acc.bank.toUpperCase()),
                        _rm(acc.balance),
                        color: acc.isCash ? _green : _blue,
                        tint: acc.isCash ? _greenSoft : _blueSoft,
                        valueColor: acc.balance < 0 ? _red : _ink,
                        caption: acc.isCash
                            ? (acc.accNo.isEmpty
                                  ? 'Tunai di tangan'
                                  : acc.accNo)
                            : (acc.accNo.isEmpty
                                  ? 'Belum berdaftar'
                                  : acc.accNo),
                      ),
                    ),
                ],
        ),
        pw.SizedBox(height: 10),
        pw.Text(
          '${income.length} pendapatan · ${expense.length} perbelanjaan · '
          '${rows.length} rekod dipaparkan',
          style: const pw.TextStyle(fontSize: 8, color: _muted),
        ),
        pw.SizedBox(height: 8),
        pw.Table(
          border: const pw.TableBorder(
            horizontalInside: pw.BorderSide(color: _line, width: 0.5),
          ),
          columnWidths: const {
            0: pw.FixedColumnWidth(70),
            1: pw.FixedColumnWidth(252),
            2: pw.FixedColumnWidth(62),
            3: pw.FixedColumnWidth(12),
            4: pw.FixedColumnWidth(70),
            5: pw.FixedColumnWidth(252),
            6: pw.FixedColumnWidth(62),
          },
          children: [
            pw.TableRow(
              repeat: true,
              children: [
                ..._ledgerGroupCells('Pendapatan', _green),
                _ledgerCell(pw.SizedBox()),
                ..._ledgerGroupCells('Perbelanjaan', _red),
              ],
            ),
            _ledgerColumnHeaderRow(),
            pw.TableRow(
              children: [
                _ledgerCell(pw.SizedBox(), background: _soft),
                _ledgerCell(
                  pw.Text(
                    'BAKI SEBELUM',
                    style: const pw.TextStyle(
                      fontSize: 8.1,
                      fontWeight: pw.FontWeight.bold,
                      color: _ink,
                    ),
                  ),
                  background: _soft,
                ),
                _ledgerCell(
                  pw.Text(
                    _rm(openingBalance),
                    textAlign: pw.TextAlign.right,
                    style: const pw.TextStyle(
                      fontSize: 8.2,
                      fontWeight: pw.FontWeight.bold,
                      color: _ink,
                    ),
                  ),
                  alignment: pw.Alignment.centerRight,
                  background: _soft,
                ),
                _ledgerCell(pw.SizedBox()),
                _ledgerCell(pw.SizedBox()),
                _ledgerCell(pw.SizedBox()),
                _ledgerCell(pw.SizedBox()),
              ],
            ),
            for (var i = 0; i < dataRows; i++)
              pw.TableRow(
                verticalAlignment: pw.TableCellVerticalAlignment.top,
                children: [
                  ..._ledgerDataCells(
                    i < income.length ? income[i] : null,
                    income: true,
                    showEmptyMessage: income.isEmpty,
                  ),
                  _ledgerCell(pw.SizedBox()),
                  ..._ledgerDataCells(
                    i < expense.length ? expense[i] : null,
                    income: false,
                    showEmptyMessage: expense.isEmpty,
                  ),
                ],
              ),
          ],
        ),
        pw.SizedBox(height: 10),
        pw.Row(
          children: [
            pw.Expanded(
              child: summaryBox(
                'JUMLAH PENDAPATAN',
                _rm(totalIncome),
                color: _green,
                tint: _greenSoft,
              ),
            ),
            pw.SizedBox(width: 8),
            pw.Expanded(
              child: summaryBox(
                'JUMLAH PERBELANJAAN',
                _rm(totalExpense),
                color: _red,
                tint: _redSoft,
              ),
            ),
            pw.SizedBox(width: 8),
            pw.Expanded(
              child: summaryBox(
                'BAKI BAWA HADAPAN',
                _rm(balance),
                color: balance < 0 ? _red : _green,
                tint: balance < 0 ? _redSoft : _greenSoft,
                caption:
                    'Baki sebelum ${_rm(openingBalance)} + Pendapatan - Perbelanjaan',
              ),
            ),
          ],
        ),
      ],
    ),
  );
  return doc.save();
}

// ---------------------------------------------------------------------------
// Excel (XLSX)
// ---------------------------------------------------------------------------

String _xml(String value) => value
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll('\r', '')
    .replaceAll('\n', ' ');

String _colName(int index) {
  var name = '';
  var value = index + 1;
  while (value > 0) {
    final rem = (value - 1) % 26;
    name = String.fromCharCode(65 + rem) + name;
    value = (value - 1) ~/ 26;
  }
  return name;
}

Uint8List _buildXlsx(
  String title,
  List<String> headers,
  List<List<String>> rows,
) {
  final sheet = StringBuffer()
    ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
    ..write(
      '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">',
    )
    ..write('<sheetViews><sheetView workbookViewId="0">')
    ..write(
      '<pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/>',
    )
    ..write('</sheetView></sheetViews>');

  final widths = <int>[
    for (var col = 0; col < headers.length; col++)
      () {
        var longest = headers[col].length;
        for (final row in rows) {
          if (col < row.length && row[col].length > longest) {
            longest = row[col].length;
          }
        }
        return (longest * 1.1 + 2).clamp(10, 55).round();
      }(),
  ];
  sheet.write('<cols>');
  for (var col = 0; col < widths.length; col++) {
    final ref = col + 1;
    sheet.write(
      '<col min="$ref" max="$ref" width="${widths[col]}" customWidth="1"/>',
    );
  }
  sheet.write('</cols><sheetData>');

  void writeRow(int index, List<String> values, {bool header = false}) {
    final r = index + 1;
    sheet.write('<row r="$r">');
    for (var col = 0; col < values.length; col++) {
      final ref = '${_colName(col)}$r';
      final style = header ? ' s="1"' : '';
      sheet.write(
        '<c r="$ref"$style t="inlineStr"><is><t xml:space="preserve">${_xml(values[col])}</t></is></c>',
      );
    }
    sheet.write('</row>');
  }

  writeRow(0, headers, header: true);
  for (var i = 0; i < rows.length; i++) {
    writeRow(i + 1, rows[i]);
  }
  sheet.write('</sheetData></worksheet>');

  final sheetName = _xml(title.length > 31 ? title.substring(0, 31) : title);

  final contentTypes =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
      '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
      '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
      '</Types>';

  final rootRels =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
      '</Relationships>';

  final workbook =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
      '<sheets><sheet name="$sheetName" sheetId="1" r:id="rId1"/></sheets>'
      '</workbook>';

  final workbookRels =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>'
      '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
      '</Relationships>';

  const styles =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<fonts count="2">'
      '<font><sz val="11"/><name val="Calibri"/></font>'
      '<font><b/><sz val="11"/><color rgb="FFFFFFFF"/><name val="Calibri"/></font>'
      '</fonts>'
      '<fills count="3">'
      '<fill><patternFill patternType="none"/></fill>'
      '<fill><patternFill patternType="gray125"/></fill>'
      '<fill><patternFill patternType="solid"><fgColor rgb="FFF7921F"/><bgColor indexed="64"/></patternFill></fill>'
      '</fills>'
      '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
      '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
      '<cellXfs count="2">'
      '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
      '<xf numFmtId="0" fontId="1" fillId="2" borderId="0" xfId="0" applyFont="1" applyFill="1"/>'
      '</cellXfs>'
      '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>'
      '</styleSheet>';

  final archive = Archive();
  void add(String path, String content) {
    final data = utf8.encode(content);
    archive.addFile(ArchiveFile(path, data.length, data));
  }

  add('[Content_Types].xml', contentTypes);
  add('_rels/.rels', rootRels);
  add('xl/workbook.xml', workbook);
  add('xl/_rels/workbook.xml.rels', workbookRels);
  add('xl/styles.xml', styles);
  add('xl/worksheets/sheet1.xml', sheet.toString());

  return Uint8List.fromList(ZipEncoder().encode(archive));
}

// ---------------------------------------------------------------------------
// Shared header date helpers
// ---------------------------------------------------------------------------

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

// ---------------------------------------------------------------------------
// Header buttons
// ---------------------------------------------------------------------------

class ListingExportButtons extends StatefulWidget {
  const ListingExportButtons({
    super.key,
    required this.title,
    required this.headers,
    required this.rows,
    this.pdfExport,
  });

  final String title;
  final List<String> Function() headers;
  final List<List<String>> Function() rows;
  final Future<void> Function(BuildContext context, String title)? pdfExport;

  @override
  State<ListingExportButtons> createState() => _ListingExportButtonsState();
}

class _ListingExportButtonsState extends State<ListingExportButtons> {
  bool _pdfBusy = false;
  bool _excelBusy = false;

  Future<void> _export({required bool pdf}) async {
    if (_pdfBusy || _excelBusy) return;
    setState(() {
      if (pdf) {
        _pdfBusy = true;
      } else {
        _excelBusy = true;
      }
    });
    try {
      if (pdf) {
        final custom = widget.pdfExport;
        if (custom != null) {
          await custom(context, widget.title);
        } else {
          await exportListingPdf(
            context: context,
            title: widget.title,
            headers: widget.headers(),
            rows: widget.rows(),
          );
        }
      } else {
        await exportListingExcel(
          context: context,
          title: widget.title,
          headers: widget.headers(),
          rows: widget.rows(),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _pdfBusy = false;
          _excelBusy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _ExportIconButton(
          icon: Icons.picture_as_pdf_outlined,
          tooltip: 'Muat turun PDF',
          busy: _pdfBusy,
          onTap: () => _export(pdf: true),
        ),
        const SizedBox(width: 8),
        _ExportIconButton(
          asset: 'assets/images/excel_logo.png',
          tooltip: 'Muat turun Excel',
          busy: _excelBusy,
          onTap: () => _export(pdf: false),
        ),
      ],
    );
  }
}

class _ExportIconButton extends StatelessWidget {
  const _ExportIconButton({
    this.icon,
    this.asset,
    required this.tooltip,
    required this.onTap,
    this.busy = false,
  });

  final IconData? icon;
  final String? asset;
  final String tooltip;
  final VoidCallback onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(10);
    return Tooltip(
      message: tooltip,
      child: MouseRegion(
        cursor: busy ? SystemMouseCursors.basic : SystemMouseCursors.click,
        child: SizedBox(
          width: 38,
          height: 38,
          child: Material(
            color: Colors.white,
            borderRadius: radius,
            child: InkWell(
              borderRadius: radius,
              onTap: busy ? null : onTap,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  border: Border.all(color: AppColors.line),
                ),
                alignment: Alignment.center,
                child: busy
                    ? const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : asset != null
                    ? Image.asset(
                        asset!,
                        width: 16,
                        height: 16,
                        fit: BoxFit.contain,
                      )
                    : Icon(
                        icon ?? Icons.download_rounded,
                        size: 16,
                        color: AppColors.inkSoft,
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
