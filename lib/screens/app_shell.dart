import 'package:material_ui/material_ui.dart';

import '../data/api.dart';
import '../theme/app_theme.dart';
import 'auth/login_page.dart';
import 'nav.dart';
import 'pages/aktiviti_page.dart';
import 'pages/activity_edit_page.dart';
import 'pages/aduan_page.dart';
import 'pages/backup_page.dart';
import 'pages/dashboard_page.dart';
import 'pages/keahlian_page.dart';
import 'pages/kewangan_page.dart';
import 'pages/notifikasi_page.dart';
import 'pages/organisasi_page.dart';
import 'pages/pengguna_page.dart';
import 'pages/pertubuhan_page.dart';
import 'pages/profil_page.dart';
import 'pages/sistem_page.dart';
import 'pages/tetapan_page.dart';
import 'pages/yuran_page.dart';
import 'shell/sidebar.dart';
import 'shell/topbar.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  AppPage _page = AppPage.utama;
  bool _activityEditing = false;
  ActivityInfo? _activityEdit;
  String _keahlianStatus = '';
  String? _aktivitiStart;
  String? _aktivitiEnd;

  bool get _inActivityEditor =>
      _activityEditing &&
      (_page == AppPage.aktiviti || _page == AppPage.mesyuarat);

  void _navigate(AppPage page) {
    final management = AppSession.instance.user?.isTeamManagement ?? false;
    final restricted = page == AppPage.pertubuhan || page == AppPage.aduan;
    if (!management && restricted) {
      _scaffoldKey.currentState?.closeDrawer();
      return;
    }
    _scaffoldKey.currentState?.closeDrawer();
    if (page == _page) {
      if (_activityEditing) {
        setState(() {
          _activityEditing = false;
          _activityEdit = null;
        });
      }
      return;
    }
    setState(() {
      _page = page;
      _activityEditing = false;
      _activityEdit = null;
      _keahlianStatus = '';
      _aktivitiStart = null;
      _aktivitiEnd = null;
    });
  }

  void _openFiltered(
    AppPage page, {
    String? status,
    String? start,
    String? end,
  }) {
    final management = AppSession.instance.user?.isTeamManagement ?? false;
    final restricted = page == AppPage.pertubuhan || page == AppPage.aduan;
    if (!management && restricted) {
      _scaffoldKey.currentState?.closeDrawer();
      return;
    }
    _scaffoldKey.currentState?.closeDrawer();
    setState(() {
      _page = page;
      _activityEditing = false;
      _activityEdit = null;
      _keahlianStatus = status ?? '';
      _aktivitiStart = start;
      _aktivitiEnd = end;
    });
  }

  void _openActivityEditor([ActivityInfo? activity]) {
    setState(() {
      _activityEditing = true;
      _activityEdit = activity;
    });
  }

  void _closeActivityEditor() {
    setState(() {
      _activityEditing = false;
      _activityEdit = null;
    });
  }

  void _logout() {
    AppSession.instance.clear();
    Navigator.of(context).pushAndRemoveUntil(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 280),
        pageBuilder: (_, animation, _) => const LoginPage(),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
      (route) => false,
    );
  }

  Widget _pageWidget() {
    switch (_page) {
      case AppPage.utama:
        return DashboardPage(
          onNavigate: _navigate,
          onOpenFiltered: _openFiltered,
        );
      case AppPage.pertubuhan:
        return const PertubuhanPage();
      case AppPage.keahlian:
        return KeahlianPage(initialStatus: _keahlianStatus);
      case AppPage.yuran:
        return const YuranPage();
      case AppPage.mesyuarat:
        if (_activityEditing) {
          return ActivityEditPage(
            activity: _activityEdit,
            embedded: true,
            group: 'MESYUARAT',
            onDone: (_) => _closeActivityEditor(),
          );
        }
        return AktivitiPage(
          group: 'MESYUARAT',
          onCreate: () => _openActivityEditor(),
          onEdit: _openActivityEditor,
        );
      case AppPage.aktiviti:
        if (_activityEditing) {
          return ActivityEditPage(
            activity: _activityEdit,
            embedded: true,
            onDone: (_) => _closeActivityEditor(),
          );
        }
        return AktivitiPage(
          onCreate: () => _openActivityEditor(),
          onEdit: _openActivityEditor,
          initialStart: _aktivitiStart,
          initialEnd: _aktivitiEnd,
        );
      case AppPage.kewangan:
        return const KewanganPage();
      case AppPage.aduan:
        return const AduanPage();
      case AppPage.notifikasi:
        return const NotifikasiPage();
      case AppPage.organisasi:
        return const OrganisasiPage();
      case AppPage.pengguna:
        return const PenggunaPage();
      case AppPage.backup:
        return const BackupPage();
      case AppPage.sistem:
        return const SistemPage();
      case AppPage.profil:
        return const ProfilPage();
      case AppPage.tetapan:
        return const TetapanPage();
    }
  }

  Widget _scrollBody(bool mobile) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(mobile ? 16 : 28, 24, mobile ? 16 : 28, 40),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1340),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.012),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            child: KeyedSubtree(
              key: ValueKey(
                '${_page.name}-$_inActivityEditor-${AppSession.instance.scopeId}-$_keahlianStatus-${_aktivitiStart ?? ''}-${_aktivitiEnd ?? ''}',
              ),
              child: _pageWidget(),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final mobile = width < 860;

    if (mobile) {
      return Scaffold(
        key: _scaffoldKey,
        backgroundColor: AppColors.bg,
        drawer: Drawer(
          width: 292,
          backgroundColor: AppColors.sidebar,
          shape: const RoundedRectangleBorder(),
          child: SafeArea(
            child: AppSidebar(
              current: _page,
              onSelect: _navigate,
              drawer: true,
              onLogout: _logout,
            ),
          ),
        ),
        body: Column(
          children: [
            AppTopbar(
              page: _page,
              mobile: true,
              onOpenMenu: () => _scaffoldKey.currentState?.openDrawer(),
              onNavigate: _navigate,
              onScopeChanged: () => setState(() {}),
            ),
            Expanded(child: _scrollBody(true)),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSidebar(current: _page, onSelect: _navigate, onLogout: _logout),
          Expanded(
            child: Column(
              children: [
                AppTopbar(
                  page: _page,
                  mobile: false,
                  onOpenMenu: () {},
                  onNavigate: _navigate,
                  onScopeChanged: () => setState(() {}),
                ),
                Expanded(child: _scrollBody(false)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
