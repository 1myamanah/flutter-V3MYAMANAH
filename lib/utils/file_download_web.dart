// ignore: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;

Future<void> downloadFile(String url, String filename) async {
  final anchor = html.AnchorElement(href: url)
    ..download = filename
    ..style.display = 'none';
  html.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
}

Future<void> downloadBytes(
  List<int> bytes,
  String filename,
  String type,
) async {
  final blob = html.Blob([bytes], type);
  downloadFile(html.Url.createObjectUrlFromBlob(blob), filename);
}
