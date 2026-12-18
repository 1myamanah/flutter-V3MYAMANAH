const String kPublicPortalHost = 'myamanah.amanahnegara.my';

String publicPortalBase() {
  final base = Uri.base;
  final scheme = base.scheme.toLowerCase();
  final host = base.host.toLowerCase();
  // QR codes are printed/scanned off-device, so local builds still point at
  // the public portal instead of 127.0.0.1.
  if ((scheme != 'http' && scheme != 'https') ||
      host.isEmpty ||
      host == 'localhost' ||
      host == '127.0.0.1') {
    return 'https://$kPublicPortalHost';
  }
  return base.origin;
}

String activityPublicUrl(String refNo) {
  final parts = refNo
      .trim()
      .split('/')
      .where((part) => part.isNotEmpty)
      .map(Uri.encodeComponent);
  if (parts.isEmpty) return publicPortalBase();
  return '${publicPortalBase()}/${parts.join('/')}';
}
