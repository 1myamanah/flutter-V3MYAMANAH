import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'web_compat.dart';

Future<void> reloadPage() async {
  web.window.location.reload();
}

void openExternal(String url) {
  web.window.open(url, '_blank');
}

Future<PickedFileResult> pickFileData({
  required String accept,
  required int maxBytes,
  bool camera = false,
}) async {
  final input = web.document.createElement('input') as web.HTMLInputElement;
  input.type = 'file';
  if (camera) {
    input.accept = 'image/*';
    input.setAttribute('capture', 'environment');
  } else {
    input.accept = accept;
  }
  final completer = Completer<PickedFileResult>();
  input.onchange = ((web.Event _) {
    final files = input.files;
    final file = files == null || files.length == 0 ? null : files.item(0);
    if (file == null) {
      completer.complete(const PickedFileResult());
      return;
    }
    if (file.size > maxBytes) {
      completer.complete(const PickedFileResult(tooLarge: true));
      return;
    }
    final reader = web.FileReader();
    reader.onload = ((web.Event _) {
      final result = reader.result;
      if (result == null) {
        completer.complete(const PickedFileResult());
        return;
      }
      completer.complete(
        PickedFileResult(
          file: PickedFileData(
            name: file.name,
            dataUrl: (result as JSString).toDart,
            size: file.size.toInt(),
            mime: file.type,
          ),
        ),
      );
    }).toJS;
    reader.readAsDataURL(file);
  }).toJS;
  input.click();
  return completer.future;
}
