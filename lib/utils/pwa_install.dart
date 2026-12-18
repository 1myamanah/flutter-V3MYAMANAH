import 'pwa_install_stub.dart'
    if (dart.library.html) 'pwa_install_web.dart'
    as impl;

bool get pwaCanInstall => impl.pwaCanInstall;

bool get pwaIsStandalone => impl.pwaIsStandalone;

Future<bool> promptPwaInstall() => impl.promptPwaInstall();
