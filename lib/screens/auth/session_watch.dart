import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../data/api.dart';
import 'login_page.dart';

/// Polls the server session; when it is revoked (e.g. system switched to
/// maintenance mode), clears the local login and returns to the login page.
class SessionWatch extends StatefulWidget {
  const SessionWatch({super.key, required this.child});

  final Widget child;

  @override
  State<SessionWatch> createState() => _SessionWatchState();
}

class _SessionWatchState extends State<SessionWatch> {
  Timer? _timer;
  bool _kicked = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 12), (_) => _check());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _check() async {
    if (_kicked || !mounted) return;
    final token = AppSession.instance.token;
    if (token == null || AppSession.instance.user == null) return;
    try {
      await Api.checkSession(token);
    } on ApiException catch (error) {
      if (!mounted || _kicked) return;
      if (error.status == 401 || error.status == 403) {
        _kicked = true;
        _timer?.cancel();
        AppSession.instance.clear();
        if (!mounted) return;
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const HomePage()),
          (route) => false,
        );
      }
    } catch (_) {
      // Network hiccups must not end the session.
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
