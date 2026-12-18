import 'dart:convert';
import 'dart:js_interop';

import 'google_identity.dart';

@JS('myamanahGoogle.pickAccount')
external JSPromise<JSString> _pickAccount(JSString clientId);

Future<String> pickAccount(String clientId) async {
  String raw;
  try {
    raw = (await _pickAccount(clientId.toJS).toDart).toDart;
  } catch (_) {
    throw GooglePickerException('unavailable');
  }
  final data = jsonDecode(raw);
  if (data is Map && data['ok'] == true) {
    return (data['credential'] as String?) ?? '';
  }
  final code = data is Map
      ? (data['error'] as String?) ?? 'unknown'
      : 'unknown';
  throw GooglePickerException(code);
}
