import 'firebase_auth.dart';

Never _unsupported() => throw FirebaseAuthException('unavailable');

Future<void> configure(Map<String, dynamic> config) async => _unsupported();

Future<FirebaseUserInfo> signInEmail(String email, String password) async =>
    _unsupported();

Future<FirebaseUserInfo> createEmailAccount(
  String email,
  String password,
) async => _unsupported();

Future<void> sendVerificationEmail() async => _unsupported();

Future<FirebaseUserInfo> updateEmailAndVerify(String email) async =>
    _unsupported();

Future<void> sendPasswordReset(String email) async => _unsupported();

Future<FirebaseUserInfo> signInGoogleCredential(String idToken) async =>
    _unsupported();

Future<FirebaseUserInfo> signInGooglePopup() async => _unsupported();

Future<void> sendPhoneOtp(String phoneE164) async => _unsupported();

Future<void> linkPhoneOtp(String phoneE164) async => _unsupported();

Future<FirebaseUserInfo> verifyPhoneOtp(String code) async => _unsupported();

Future<String> pushToken() async => _unsupported();

Future<FirebaseUserInfo> reloadAndGetToken() async => _unsupported();

Future<FirebaseUserInfo?> currentUser() async => _unsupported();

Future<void> signOut() async => _unsupported();
