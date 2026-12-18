import 'package:web/web.dart' as web;

void open(String url) {
  web.window.location.assign(url);
}

String? takeParam(String name) {
  final uri = Uri.parse(web.window.location.href);
  final value = uri.queryParameters[name];
  if (value == null) {
    return null;
  }
  final params = Map<String, String>.from(uri.queryParameters)..remove(name);
  final path = uri.path.isEmpty ? '/' : uri.path;
  final query = params.isEmpty ? '' : '?${Uri(queryParameters: params).query}';
  web.window.history.replaceState(null, '', '$path$query');
  return value;
}
