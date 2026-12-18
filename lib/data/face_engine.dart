import 'dart:typed_data';

import 'face_engine_stub.dart'
    if (dart.library.js_interop) 'face_engine_web.dart'
    as impl;

class FaceScanException implements Exception {
  FaceScanException(this.code, [this.detail = '']);

  final String code;
  final String detail;

  bool get engineUnavailable => code == 'unavailable' || code == 'engine';

  @override
  String toString() => 'FaceScanException($code)';
}

class FaceScan {
  const FaceScan({
    required this.descriptor,
    this.score = 0,
    this.faceRatio = 0,
    this.brightness = 0,
    this.sharpness = 0,
    this.yaw = 0,
    this.roll = 0,
    this.glasses = false,
    this.mask = false,
    this.warnings = const [],
  });

  final List<double> descriptor;
  final double score;
  final double faceRatio;
  final double brightness;
  final double sharpness;
  final double yaw;
  final double roll;
  final bool glasses;
  final bool mask;
  final List<String> warnings;
}

// Runs detection on-device. Throws FaceScanException when the engine or the
// scan quality makes the photo unusable for identification.
Future<FaceScan> describeFace(Uint8List jpeg) => impl.describe(jpeg);

// Blocking quality problems, ordered by how much they hurt recognition.
String? faceScanIssue(FaceScan scan) {
  final w = scan.warnings;
  if (w.contains('blur')) {
    return 'Gambar kabur. Pegang peranti dengan stabil dan imbas semula.';
  }
  if (w.contains('dark')) {
    return 'Cahaya terlalu gelap. Cari tempat lebih terang dan imbas semula.';
  }
  if (w.contains('bright')) {
    return 'Cahaya terlalu terang. Elakkan lampu terus ke wajah dan imbas semula.';
  }
  if (w.contains('yaw')) {
    return 'Pandang terus ke kamera dengan wajah menghadap hadapan.';
  }
  if (w.contains('far')) {
    return 'Dekatkan wajah anda ke kamera sehingga memenuhi bingkai.';
  }
  return null;
}

String faceScanError(FaceScanException error) {
  switch (error.code) {
    case 'no-face':
      return 'Wajah tidak dikesan. Pastikan seluruh wajah kelihatan di dalam bingkai.';
    case 'multi-face':
      return 'Lebih daripada satu wajah dikesan. Pastikan hanya anda di dalam bingkai.';
    case 'unavailable':
    case 'engine':
      return 'Enjin pengenalan muka tidak dapat dimuatkan. Log masuk dengan e-mel dan muka.';
    default:
      return 'Imbasan muka gagal. Sila imbas semula.';
  }
}
