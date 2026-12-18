import 'package:shared_preferences/shared_preferences.dart';

const _key = 'myamanah_session';
const _emailKey = 'myamanah_login_email';

Future<String?> read() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString(_key);
}

Future<void> write(String token) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_key, token);
}

Future<void> wipe() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.remove(_key);
}

Future<String?> readLoginEmail() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString(_emailKey);
}

Future<void> writeLoginEmail(String email) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_emailKey, email);
}

Future<void> clearLoginEmail() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.remove(_emailKey);
}
