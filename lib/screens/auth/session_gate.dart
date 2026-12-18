import 'package:material_ui/material_ui.dart';

import '../../data/api.dart';
import '../../data/session_store.dart';
import '../../theme/app_theme.dart';
import '../app_shell.dart';
import '../mobile/member_mobile_page.dart';
import 'login_page.dart';

/// Restores a remembered login before showing the app; falls back to login.
class SessionGate extends StatefulWidget {
  const SessionGate({super.key});

  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  Widget? _resolved;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    final token = await sessionRead();
    if (!mounted) return;
    if (token == null || token.isEmpty) {
      setState(() => _resolved = const HomePage());
      return;
    }
    try {
      final result = await Api.resumeSession(token);
      AppSession.instance.start(result);
      if (!mounted) return;
      setState(() => _resolved = _shellFor(result.user.type));
    } on ApiException catch (error) {
      if (error.status != null) {
        // The server rejected the token (expired or revoked): forget it.
        await sessionWipe();
      }
      if (!mounted) return;
      setState(() => _resolved = const HomePage());
    } catch (_) {
      if (!mounted) return;
      setState(() => _resolved = const HomePage());
    }
  }

  Widget _shellFor(String type) {
    if (type == 'AHLI') return const MemberMobilePage();
    return const AppShell();
  }

  @override
  Widget build(BuildContext context) {
    return _resolved ?? const _BootScreen();
  }
}

class _BootScreen extends StatelessWidget {
  const _BootScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF8EE),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/images/logo_amanah_src.png',
              height: 126,
              fit: BoxFit.contain,
            ),
            const SizedBox(height: 10),
            Text(
              'RAHMAH · INTEGRITI · MADANI',
              style: T.bodySm.copyWith(
                fontSize: 10.5,
                color: AppColors.faint,
                letterSpacing: 2.2,
              ),
            ),
            const SizedBox(height: 26),
            SizedBox(
              width: 118,
              height: 3,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: const LinearProgressIndicator(
                  minHeight: 3,
                  backgroundColor: Color(0xFFFFE7C8),
                  color: AppColors.brand,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Menyambung semula sesi anda...',
              style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}
