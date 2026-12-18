import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;

Future<void> downloadFile(String url, String filename) async {
  try {
    final res = await http.get(Uri.parse(url));
    if (res.statusCode < 200 || res.statusCode >= 300) return;
    await FilePicker.saveFile(fileName: filename, bytes: res.bodyBytes);
  } catch (_) {}
}

Future<void> downloadBytes(
  List<int> bytes,
  String filename,
  String type,
) async {
  try {
    await FilePicker.saveFile(
      fileName: filename,
      bytes: Uint8List.fromList(bytes),
      mimeType: type,
    );
  } catch (_) {}
}
