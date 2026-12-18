import 'firebase_auth_stub.dart'
    if (dart.library.js_interop) 'firebase_auth_web.dart'
    as impl;

class FirebaseAuthException implements Exception {
  FirebaseAuthException(this.code, [this.message = '']);

  final String code;
  final String message;

  @override
  String toString() => 'FirebaseAuthException($code, $message)';
}

class FirebaseUserInfo {
  const FirebaseUserInfo({
    this.uid = '',
    this.email = '',
    this.emailVerified = false,
    this.phoneNumber = '',
    this.displayName = '',
    this.idToken = '',
  });

  final String uid;
  final String email;
  final bool emailVerified;
  final String phoneNumber;
  final String displayName;
  final String idToken;

  factory FirebaseUserInfo.fromMap(Map<String, dynamic> map) {
    return FirebaseUserInfo(
      uid: (map['uid'] as String?) ?? '',
      email: (map['email'] as String?) ?? '',
      emailVerified: map['emailVerified'] == true,
      phoneNumber: (map['phoneNumber'] as String?) ?? '',
      displayName: (map['displayName'] as String?) ?? '',
      idToken: (map['idToken'] as String?) ?? '',
    );
  }
}

class FirebaseBridge {
  FirebaseBridge._();

  static Future<void> configure(Map<String, dynamic> config) =>
      impl.configure(config);

  static Future<FirebaseUserInfo> signInEmail(String email, String password) =>
      impl.signInEmail(email, password);

  static Future<FirebaseUserInfo> createEmailAccount(
    String email,
    String password,
  ) => impl.createEmailAccount(email, password);

  static Future<void> sendVerificationEmail() => impl.sendVerificationEmail();

  static Future<FirebaseUserInfo> updateEmailAndVerify(String email) =>
      impl.updateEmailAndVerify(email);

  static Future<void> sendPasswordReset(String email) =>
      impl.sendPasswordReset(email);

  static Future<FirebaseUserInfo> signInGoogleCredential(String idToken) =>
      impl.signInGoogleCredential(idToken);

  static Future<FirebaseUserInfo> signInGooglePopup() =>
      impl.signInGooglePopup();

  static Future<void> sendPhoneOtp(String phoneE164) =>
      impl.sendPhoneOtp(phoneE164);

  static Future<void> linkPhoneOtp(String phoneE164) =>
      impl.linkPhoneOtp(phoneE164);

  static Future<FirebaseUserInfo> verifyPhoneOtp(String code) =>
      impl.verifyPhoneOtp(code);

  static Future<String> pushToken() => impl.pushToken();

  static Future<FirebaseUserInfo> reloadAndGetToken() =>
      impl.reloadAndGetToken();

  static Future<FirebaseUserInfo?> currentUser() => impl.currentUser();

  static Future<void> signOut() => impl.signOut();
}
