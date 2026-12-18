import 'dart:convert';
import 'dart:js_interop';

import 'firebase_auth.dart';

@JS('myamanahFirebase.configure')
external JSPromise<JSString> _configure(JSString configJson);

@JS('myamanahFirebase.signInEmail')
external JSPromise<JSString> _signInEmail(JSString email, JSString password);

@JS('myamanahFirebase.createEmailAccount')
external JSPromise<JSString> _createEmailAccount(
  JSString email,
  JSString password,
);

@JS('myamanahFirebase.sendVerificationEmail')
external JSPromise<JSString> _sendVerificationEmail();

@JS('myamanahFirebase.updateEmailAndVerify')
external JSPromise<JSString> _updateEmailAndVerify(JSString email);

@JS('myamanahFirebase.sendPasswordReset')
external JSPromise<JSString> _sendPasswordReset(JSString email);

@JS('myamanahFirebase.signInGoogleCredential')
external JSPromise<JSString> _signInGoogleCredential(JSString idToken);

@JS('myamanahFirebase.signInGooglePopup')
external JSPromise<JSString> _signInGooglePopup();

@JS('myamanahFirebase.sendPhoneOtp')
external JSPromise<JSString> _sendPhoneOtp(JSString phoneE164);

@JS('myamanahFirebase.linkPhoneOtp')
external JSPromise<JSString> _linkPhoneOtp(JSString phoneE164);

@JS('myamanahFirebase.verifyPhoneOtp')
external JSPromise<JSString> _verifyPhoneOtp(JSString code);

@JS('myamanahFirebase.getPushToken')
external JSPromise<JSString> _getPushToken();

@JS('myamanahFirebase.reloadAndGetToken')
external JSPromise<JSString> _reloadAndGetToken();

@JS('myamanahFirebase.currentUserInfo')
external JSPromise<JSString> _currentUserInfo();

@JS('myamanahFirebase.signOut')
external JSPromise<JSString> _signOut();

Future<Map<String, dynamic>> _decode(JSPromise<JSString> call) async {
  String raw;
  try {
    raw = (await call.toDart).toDart;
  } catch (_) {
    throw FirebaseAuthException(
      'unavailable',
      'Perkhidmatan Firebase tidak dapat dicapai.',
    );
  }
  final data = jsonDecode(raw);
  if (data is! Map) {
    throw FirebaseAuthException('unknown', 'Respons Firebase tidak sah.');
  }
  final map = Map<String, dynamic>.from(data);
  if (map['ok'] != true) {
    throw FirebaseAuthException(
      (map['error'] as String?) ?? 'unknown',
      (map['message'] as String?) ?? '',
    );
  }
  return map;
}

Future<void> configure(Map<String, dynamic> config) async {
  await _decode(_configure(jsonEncode(config).toJS));
}

Future<FirebaseUserInfo> signInEmail(String email, String password) async {
  final map = await _decode(_signInEmail(email.toJS, password.toJS));
  return FirebaseUserInfo.fromMap(map);
}

Future<FirebaseUserInfo> createEmailAccount(
  String email,
  String password,
) async {
  final map = await _decode(_createEmailAccount(email.toJS, password.toJS));
  return FirebaseUserInfo.fromMap(map);
}

Future<void> sendVerificationEmail() async {
  await _decode(_sendVerificationEmail());
}

Future<FirebaseUserInfo> updateEmailAndVerify(String email) async {
  final map = await _decode(_updateEmailAndVerify(email.toJS));
  return FirebaseUserInfo.fromMap(map);
}

Future<void> sendPasswordReset(String email) async {
  await _decode(_sendPasswordReset(email.toJS));
}

Future<FirebaseUserInfo> signInGoogleCredential(String idToken) async {
  final map = await _decode(_signInGoogleCredential(idToken.toJS));
  return FirebaseUserInfo.fromMap(map);
}

Future<FirebaseUserInfo> signInGooglePopup() async {
  final map = await _decode(_signInGooglePopup());
  return FirebaseUserInfo.fromMap(map);
}

Future<void> sendPhoneOtp(String phoneE164) async {
  await _decode(_sendPhoneOtp(phoneE164.toJS));
}

Future<void> linkPhoneOtp(String phoneE164) async {
  await _decode(_linkPhoneOtp(phoneE164.toJS));
}

Future<FirebaseUserInfo> verifyPhoneOtp(String code) async {
  final map = await _decode(_verifyPhoneOtp(code.toJS));
  return FirebaseUserInfo.fromMap(map);
}

Future<String> pushToken() async {
  final map = await _decode(_getPushToken());
  return (map['token'] as String?) ?? '';
}

Future<FirebaseUserInfo> reloadAndGetToken() async {
  final map = await _decode(_reloadAndGetToken());
  return FirebaseUserInfo.fromMap(map);
}

Future<FirebaseUserInfo?> currentUser() async {
  final map = await _decode(_currentUserInfo());
  if (map['signedIn'] != true) return null;
  return FirebaseUserInfo.fromMap(map);
}

Future<void> signOut() async {
  await _decode(_signOut());
}
