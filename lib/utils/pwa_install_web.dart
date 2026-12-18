// ignore: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

extension type _PwaApi(JSObject _) implements JSObject {
  external bool canInstall();
  external bool isStandalone();
  external JSPromise<JSBoolean> prompt();
}

_PwaApi? get _api {
  final value = globalContext.getProperty<JSAny?>('myamanahPwa'.toJS);
  if (value == null || !value.isA<JSObject>()) return null;
  return _PwaApi(value as JSObject);
}

bool get pwaCanInstall {
  try {
    return _api?.canInstall() ?? false;
  } catch (_) {
    return false;
  }
}

bool get pwaIsStandalone {
  try {
    return html.window.matchMedia('(display-mode: standalone)').matches ||
        (_api?.isStandalone() ?? false);
  } catch (_) {
    return false;
  }
}

Future<bool> promptPwaInstall() async {
  final api = _api;
  if (api == null) return false;
  try {
    final result = await api.prompt().toDart;
    return result.toDart;
  } catch (_) {
    return false;
  }
}
