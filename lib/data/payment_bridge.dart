import 'payment_bridge_stub.dart'
    if (dart.library.js_interop) 'payment_bridge_web.dart'
    as impl;

void openPaymentGateway(String url) => impl.open(url);
