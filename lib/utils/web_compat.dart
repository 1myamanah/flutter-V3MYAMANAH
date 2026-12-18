import 'web_compat_native.dart'
    if (dart.library.js_interop) 'web_compat_web.dart'
    as impl;

class PickedFileData {
  const PickedFileData({
    required this.name,
    required this.dataUrl,
    required this.size,
    required this.mime,
  });

  final String name;
  final String dataUrl;
  final int size;
  final String mime;
}

class PickedFileResult {
  const PickedFileResult({this.file, this.tooLarge = false});

  final PickedFileData? file;
  final bool tooLarge;
}

Future<void> reloadPage() => impl.reloadPage();

void openExternal(String url) => impl.openExternal(url);

Future<PickedFileResult> pickFileData({
  required String accept,
  required int maxBytes,
  bool camera = false,
}) =>
    impl.pickFileData(accept: accept, maxBytes: maxBytes, camera: camera);
