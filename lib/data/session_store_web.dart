import 'package:web/web.dart' as web;

const _key = 'myamanah_session';
const _emailKey = 'myamanah_login_email';

Future<String?> read() async => web.window.localStorage.getItem(_key);

Future<void> write(String token) async =>
    web.window.localStorage.setItem(_key, token);

Future<void> wipe() async => web.window.localStorage.removeItem(_key);

Future<String?> readLoginEmail() async =>
    web.window.localStorage.getItem(_emailKey);

Future<void> writeLoginEmail(String email) async =>
    web.window.localStorage.setItem(_emailKey, email);

Future<void> clearLoginEmail() async =>
    web.window.localStorage.removeItem(_emailKey);
