import 'google_identity_stub.dart'
    if (dart.library.js_interop) 'google_identity_web.dart'
    as impl;

class GooglePickerException implements Exception {
  GooglePickerException(this.code);

  final String code;

  @override
  String toString() => 'GooglePickerException($code)';
}

// Opens Google's account chooser for accounts signed in on the device.
// Returns the Google ID credential (JWT) or throws GooglePickerException.
Future<String> pickGoogleAccount(String clientId) => impl.pickAccount(clientId);
