import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import 'web_compat.dart';

Future<void> reloadPage() async {}

void openExternal(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null) return;
  launchUrl(uri, mode: LaunchMode.externalApplication);
}

String _mimeFor(String name) {
  final lower = name.toLowerCase();
  if (lower.endsWith('.pdf')) return 'application/pdf';
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
  if (lower.endsWith('.webp')) return 'image/webp';
  if (lower.endsWith('.doc')) return 'application/msword';
  if (lower.endsWith('.docx')) {
    return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
  }
  if (lower.endsWith('.xls')) return 'application/vnd.ms-excel';
  if (lower.endsWith('.xlsx')) {
    return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
  }
  if (lower.endsWith('.csv')) return 'text/csv';
  if (lower.endsWith('.txt')) return 'text/plain';
  if (lower.endsWith('.sql')) return 'application/sql';
  return 'application/octet-stream';
}

List<String> _extensions(String accept) {
  final exts = <String>[];
  for (final raw in accept.split(',')) {
    final part = raw.trim().toLowerCase();
    if (part.startsWith('.')) {
      exts.add(part.substring(1));
    } else if (part == 'image/*') {
      exts.addAll(const ['jpg', 'jpeg', 'png', 'webp']);
    }
  }
  return exts;
}

Future<PickedFileResult> pickFileData({
  required String accept,
  required int maxBytes,
  bool camera = false,
}) async {
  try {
    final exts = _extensions(accept);
    final file = await FilePicker.pickFile(
      type: exts.isEmpty ? FileType.any : FileType.custom,
      allowedExtensions: exts.isEmpty ? null : exts,
    );
    if (file == null) return const PickedFileResult();
    final size = file.lengthSync() ?? await file.length() ?? 0;
    if (size > maxBytes) return const PickedFileResult(tooLarge: true);
    final bytes = await file.readAsBytes();
    final name = file.name.isEmpty ? 'fail' : file.name;
    final mime = _mimeFor(name);
    final encoded = base64Encode(Uint8List.fromList(bytes));
    return PickedFileResult(
      file: PickedFileData(
        name: name,
        dataUrl: 'data:$mime;base64,$encoded',
        size: size,
        mime: mime,
      ),
    );
  } catch (_) {
    return const PickedFileResult();
  }
}
