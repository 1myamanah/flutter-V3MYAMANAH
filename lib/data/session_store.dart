import 'session_store_stub.dart'
    if (dart.library.js_interop) 'session_store_web.dart'
    as impl;

// Persists the server session token so the user stays logged in between visits.
Future<String?> sessionRead() => impl.read();

Future<void> sessionWrite(String token) => impl.write(token);

Future<void> sessionWipe() => impl.wipe();

// Remembers the Google account e-mail so the login form can pre-fill it.
Future<String?> loginEmailRead() => impl.readLoginEmail();

Future<void> loginEmailWrite(String email) => impl.writeLoginEmail(email);

Future<void> loginEmailClear() => impl.clearLoginEmail();
