import 'mydid_bridge_stub.dart'
    if (dart.library.js_interop) 'mydid_bridge_web.dart'
    as impl;

// Navigates the browser to the MYDigitalID SSO page (same tab).
void myDigitalIdOpen(String url) => impl.open(url);

// Reads and removes a query parameter left by the MYDigitalID callback.
String? myDigitalIdTakeParam(String name) => impl.takeParam(name);
