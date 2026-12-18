import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';
import '../../widgets/brand.dart';
import '../../widgets/common.dart';
import 'auth_form.dart';
import 'landing_panel.dart';

class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 1024;
          if (!wide) return const _MobileLogin();
          final leftWidth = (constraints.maxWidth * 0.44)
              .clamp(440.0, 620.0)
              .toDouble();
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: leftWidth, child: const _LoginPane()),
              const Expanded(child: LandingPanel()),
            ],
          );
        },
      ),
    );
  }
}

class _LoginPane extends StatelessWidget {
  const _LoginPane();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      child: Stack(
        children: [
          Positioned(
            left: -120,
            bottom: -140,
            child: SizedBox(
              width: 380,
              height: 380,
              child: LogoWatermark(opacity: 0.035),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(44, 28, 44, 22),
              child: Column(
                children: [
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 392),
                          child: const AuthPanel(),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Text(
                        '© 2026 MYAMANAH',
                        style: T.bodySm.copyWith(
                          fontSize: 10,
                          color: AppColors.faint,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'Portal Ahli | FLUTTER | V1.0',
                        style: T.bodySm.copyWith(
                          fontSize: 10,
                          color: AppColors.faint,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MobileLogin extends StatelessWidget {
  const _MobileLogin();

  Widget _mobileHero() {
    return SizedBox(
      height: 132,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/login_hero.png', fit: BoxFit.cover),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x14000000), Color(0xB30D1526)],
                stops: [0.15, 1],
              ),
            ),
          ),
          const Positioned(
            left: 16,
            bottom: 13,
            child: Row(
              children: [
                LogoMark(size: 26, radius: 8),
                SizedBox(width: 9),
                Wordmark(size: 14, light: true, showMark: false),
              ],
            ),
          ),
          Positioned(
            top: 12,
            left: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
              ),
              child: Text(
                'PORTAL AHLI',
                style: T.micro.copyWith(
                  fontSize: 7.5,
                  letterSpacing: 1.4,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFCF8), Color(0xFFFFF4E4)],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -80,
            top: -60,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.brand.withValues(alpha: 0.14),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            right: -80,
            bottom: -60,
            child: SizedBox(
              width: 300,
              height: 300,
              child: LogoWatermark(opacity: 0.05),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 16, 22, 6),
                  child: Row(
                    children: [
                      const Wordmark(size: 17),
                      const Spacer(),
                      LinkText(
                        label: 'Laman utama',
                        color: AppColors.muted,
                        onTap: () => Navigator.of(context).maybePop(),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 430),
                        child: Container(
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: AppColors.line),
                            boxShadow: AppShadows.lifted,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _mobileHero(),
                              Padding(
                                padding: const EdgeInsets.all(24),
                                child: const AuthPanel(
                                  showWordmark: false,
                                  maintenanceLock: true,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    '© 2026 MYAMANAH',
                    style: T.bodySm.copyWith(
                      fontSize: 10,
                      color: AppColors.faint,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 1024) return const LoginPage();
        return const LandingPage();
      },
    );
  }
}

class LandingPage extends StatelessWidget {
  const LandingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF8EE),
      body: LandingPanel(
        showLoginItem: true,
        onLogin: () =>
            Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const LoginPage())),
      ),
    );
  }
}
