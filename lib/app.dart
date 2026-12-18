import 'package:material_ui/material_ui.dart';

import 'screens/auth/confirm_page.dart';
import 'screens/auth/payment_return_page.dart';
import 'screens/auth/session_gate.dart';
import 'screens/auth/session_watch.dart';
import 'screens/public/activity_public_page.dart';
import 'theme/app_theme.dart';

class MyAmanahApp extends StatelessWidget {
  const MyAmanahApp({super.key});

  static Widget _homeFor(Uri uri) {
    final path = uri.path.toLowerCase().replaceAll(RegExp(r'/+$'), '');
    if (path == '/konfirmasi' || path == '/confirm') {
      return ConfirmPage(token: uri.queryParameters['token'] ?? '');
    }
    if (path == '/bayaran' || path == '/pembayaran') {
      return PaymentReturnPage(
        billCode: uri.queryParameters['billcode'] ?? '',
        orderId: uri.queryParameters['order_id'] ?? '',
        statusId: uri.queryParameters['status_id'] ?? '',
      );
    }
    final ref = _activityRef(uri, path);
    if (ref != null) return ActivityPublicPage(refNo: ref);
    return const SessionGate();
  }

  static String? _activityRef(Uri uri, String path) {
    final queryRef = uri.queryParameters['ref']?.trim() ?? '';
    if (queryRef.isNotEmpty && (path == '/aktiviti' || path == '/activity')) {
      return queryRef;
    }
    final segments = uri.pathSegments
        .where((segment) => segment.trim().isNotEmpty)
        .toList();
    if (segments.length == 2 &&
        RegExp(r'^[A-Za-z0-9]{2,24}$').hasMatch(segments[0]) &&
        RegExp(r'^[A-Za-z0-9]{4,32}$').hasMatch(segments[1])) {
      return '${segments[0]}/${segments[1]}';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MYAMANAH · Sistem Pengurusan Ahli',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: SessionWatch(child: _homeFor(Uri.base)),
      builder: (context, child) => ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
        child: child ?? const SizedBox.shrink(),
      ),
    );
  }
}
