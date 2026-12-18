import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'face_engine.dart';

@JS('myFace.init')
external JSPromise<JSString> _init();

@JS('myFace.describe')
external JSPromise<JSString> _describe(JSString base64);

Future<FaceScan> describe(Uint8List jpeg) async {
  String statusRaw;
  try {
    statusRaw = (await _init().toDart).toDart;
  } catch (_) {
    throw FaceScanException('unavailable');
  }
  final status = jsonDecode(statusRaw);
  if (status is! Map || status['ok'] != true) {
    throw FaceScanException(
      status is Map ? (status['error'] as String?) ?? 'engine' : 'engine',
    );
  }

  String raw;
  try {
    raw = (await _describe(base64Encode(jpeg).toJS).toDart).toDart;
  } catch (_) {
    throw FaceScanException('unavailable');
  }
  final data = jsonDecode(raw);
  if (data is! Map || data['ok'] != true) {
    final code = data is Map
        ? (data['error'] as String?) ?? 'engine'
        : 'engine';
    throw FaceScanException(code);
  }

  final rawDescriptor = data['descriptor'];
  final descriptor = <double>[];
  if (rawDescriptor is List) {
    for (final value in rawDescriptor) {
      if (value is num) descriptor.add(value.toDouble());
    }
  }
  if (descriptor.length != 128) {
    throw FaceScanException('engine', 'descriptor');
  }

  final warnings = <String>[];
  final rawWarnings = data['warnings'];
  if (rawWarnings is List) {
    for (final value in rawWarnings) {
      if (value is String) warnings.add(value);
    }
  }

  double number(Object? value) => value is num ? value.toDouble() : 0;

  return FaceScan(
    descriptor: descriptor,
    score: number(data['score']),
    faceRatio: number(data['faceRatio']),
    brightness: number(data['brightness']),
    sharpness: number(data['sharpness']),
    yaw: number(data['yaw']),
    roll: number(data['roll']),
    glasses: data['glasses'] == true,
    mask: data['mask'] == true,
    warnings: warnings,
  );
}
