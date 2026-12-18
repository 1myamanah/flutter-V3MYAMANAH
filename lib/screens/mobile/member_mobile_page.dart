import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../../data/api.dart';
import '../../data/face_engine.dart';
import '../../data/mock_data.dart';
import '../../data/payment_bridge.dart';
import '../../theme/app_theme.dart';
import '../../utils/phone.dart';
import '../../utils/web_compat.dart';
import '../../widgets/activity_status.dart';
import '../../widgets/brand.dart';
import '../../widgets/common.dart';
import 'aduan_mobile_page.dart';
import '../../widgets/face_capture.dart';
import '../../widgets/member_avatar.dart';
import '../../widgets/mykad_field.dart';
import '../auth/login_page.dart';
import '../pages/activity_view_page.dart';
import '../pages/notifikasi_page.dart';

class MemberMobilePage extends StatefulWidget {
  const MemberMobilePage({super.key});

  @override
  State<MemberMobilePage> createState() => _MemberMobilePageState();
}

class _MemberMobilePageState extends State<MemberMobilePage> {
  int _tab = 0;
  bool _feesOutstandingOnly = false;
  int? _activitiesLokalitiFilter;
  String _activitiesLokalitiLabel = '';
  bool _complaintsOpenOnly = false;

  List<ActivityInfo> _upcoming = const [];
  bool _loadingActivities = true;
  String? _activityError;
  double _feesOutstanding = 0;
  int _feesWaiting = 0;
  List<Complaint>? _liveComplaints;
  bool _loadingComplaints = true;
  List<LokalitiMembership> _lokalitis = const [];
  int? _currentLokalitiId;
  int _notiUnread = 0;

  LiveUser? get _user => AppSession.instance.user;

  List<Complaint> get _baseComplaints =>
      _liveComplaints ?? (_user == null ? complaints : const <Complaint>[]);

  List<Complaint> get _myComplaints =>
      _baseComplaints.where((c) => c.status != 'Selesai').toList();

  @override
  void initState() {
    super.initState();
    _loadActivities();
    _loadFees();
    _loadComplaints();
    _loadLokalitis();
    _loadNoti();
  }

  Future<void> _loadNoti() async {
    final user = _user;
    if (user == null) return;
    try {
      final items = await Api.myNotifications(user: user.id);
      if (!mounted) return;
      setState(() => _notiUnread = items.where((n) => !n.read).length);
    } catch (_) {
      // The badge keeps its previous value when the list cannot be loaded.
    }
  }

  Future<void> _openNotifications() async {
    await Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => const _NotifikasiShell()));
    if (mounted) _loadNoti();
  }

  Future<void> _loadLokalitis() async {
    final user = _user;
    if (user == null) return;
    try {
      final profile = await Api.profileLokaliti(user: user.id);
      if (!mounted) return;
      final current = profile.lokaliti;
      final items = [...profile.lokalitis];
      if (current != null && !items.any((item) => item.id == current.id)) {
        items.add(
          LokalitiMembership(
            id: current.id,
            name: current.name,
            iso: current.iso,
            typeName: current.typeName,
            roleName: '',
            status: 'ACTIVE',
          ),
        );
      }
      setState(() {
        _lokalitis = items;
        _currentLokalitiId = current?.id;
      });
    } catch (_) {
      // The home box falls back to the primary lokaliti on the session user.
    }
  }

  Future<void> _loadComplaints() async {
    final user = _user;
    if (user == null) {
      if (mounted) setState(() => _loadingComplaints = false);
      return;
    }
    try {
      final items = await Api.complaints(user: user.id);
      if (!mounted) return;
      setState(() {
        _liveComplaints = items.map((a) => a.toComplaint()).toList();
        _loadingComplaints = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingComplaints = false);
    }
  }

  Future<void> _loadFees() async {
    final user = _user;
    if (user == null) return;
    try {
      final fees = await Api.userFees(user: user.id);
      if (!mounted) return;
      final waiting = fees.where((fee) => fee.awaitingPayment).toList();
      setState(() {
        _feesWaiting = waiting.length;
        _feesOutstanding = waiting.fold(0, (sum, fee) => sum + fee.rm);
      });
    } catch (_) {
      // The yuran tab surfaces its own load error; the summary simply stays at RM 0.
    }
  }

  Future<void> _loadActivities() async {
    final user = _user;
    if (user == null) return;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final until = today.add(const Duration(days: 7));
    String iso(DateTime date) =>
        '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
    setState(() {
      _loadingActivities = true;
      _activityError = null;
    });
    try {
      final list = await Api.activities(
        user: user.id,
        start: iso(today),
        end: iso(until),
      );
      if (!mounted) return;
      setState(() {
        _upcoming = list;
        _loadingActivities = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _activityError = error.message;
        _loadingActivities = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _activityError = 'Aktiviti tidak dapat dimuatkan.';
        _loadingActivities = false;
      });
    }
  }

  Future<void> _openActivity(ActivityInfo activity) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) =>
            ActivityViewPage(activityId: activity.id, initial: activity),
      ),
    );
    if (mounted) _loadActivities();
  }

  void _goHome() {
    setState(() => _tab = 0);
    _loadActivities();
    _loadFees();
    _loadComplaints();
    _loadLokalitis();
    _loadNoti();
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

  void _clearTabFilters() {
    _feesOutstandingOnly = false;
    _activitiesLokalitiFilter = null;
    _activitiesLokalitiLabel = '';
    _complaintsOpenOnly = false;
  }

  void _selectTab(int index) {
    if (index == _tab) {
      if (index == 0) _goHome();
      return;
    }
    setState(() {
      _clearTabFilters();
      _tab = index;
    });
  }

  void _openOutstandingFees() {
    setState(() {
      _clearTabFilters();
      _feesOutstandingOnly = true;
      _tab = 2;
    });
  }

  void _openFilteredActivities(int lokalitiId, String lokalitiLabel) {
    setState(() {
      _clearTabFilters();
      _activitiesLokalitiFilter = lokalitiId > 0 ? lokalitiId : null;
      _activitiesLokalitiLabel = lokalitiId > 0 ? lokalitiLabel : '';
      _tab = 3;
    });
  }

  void _openActiveComplaints() {
    setState(() {
      _clearTabFilters();
      _complaintsOpenOnly = true;
      _tab = 4;
    });
  }

  Widget _tabView(LiveUser user) {
    return switch (_tab) {
      1 => _ProfileTab(user: user, onLogout: _logout),
      2 => _YuranTab(
        user: user,
        initialOutstandingOnly: _feesOutstandingOnly,
      ),
      3 => _AktivitiTab(
        activities: _upcoming,
        loading: _loadingActivities,
        error: _activityError,
        onOpen: _openActivity,
        onRetry: _loadActivities,
        initialLokalitiId: _activitiesLokalitiFilter,
        initialLokalitiLabel: _activitiesLokalitiLabel,
      ),
      4 => _AduanTab(
        complaints: _baseComplaints,
        loading: _loadingComplaints,
        initialOpenOnly: _complaintsOpenOnly,
      ),
      _ => _HomeTab(
        user: user,
        lokalitis: _lokalitis,
        currentLokalitiId: _currentLokalitiId,
        activities: _upcoming,
        activitiesLoading: _loadingActivities,
        activitiesError: _activityError,
        onOpenActivity: _openActivity,
        onRetryActivities: _loadActivities,
        complaints: _myComplaints,
        feesOutstanding: _feesOutstanding,
        feesWaiting: _feesWaiting,
        onSeeActivities: () => _selectTab(3),
        onSeeComplaints: () => _selectTab(4),
        onOpenFees: _openOutstandingFees,
        onOpenActivities: _openFilteredActivities,
        onOpenComplaints: _openActiveComplaints,
      ),
    };
  }

  Widget _desktopScaffold(LiveUser user) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _MemberSidebar(
            current: _tab,
            onSelect: _selectTab,
            onHome: () {
              setState(() => _tab = 0);
              _goHome();
            },
            onLogout: _logout,
          ),
          Expanded(
            child: Column(
              children: [
                _MemberTopbar(
                  tab: _tab,
                  user: user,
                  onProfile: () => _selectTab(1),
                  onLogout: _logout,
                ),
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1000),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder: (child, animation) =>
                            FadeTransition(opacity: animation, child: child),
                        child: KeyedSubtree(
                          key: ValueKey<int>(_tab),
                          child: _tabView(user),
                        ),
                      ),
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

  @override
  Widget build(BuildContext context) {
    final user = _user;
    if (user == null) return const LoginPage();

    if (MediaQuery.sizeOf(context).width >= 1024) {
      return _desktopScaffold(user);
    }

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _Header(
              user: user,
              notiUnread: _notiUnread,
              onNotifications: _openNotifications,
              onProfile: () => _selectTab(1),
              onHome: () {
                _goHome();
                reloadPage();
              },
            ),
            Expanded(
              child: Stack(
                children: [
                  const Positioned.fill(child: _AmanahWatermark()),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    layoutBuilder: (currentChild, previousChildren) => Stack(
                      fit: StackFit.expand,
                      alignment: Alignment.topCenter,
                      children: [...previousChildren, ?currentChild],
                    ),
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.01),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    ),
                    child: KeyedSubtree(
                      key: ValueKey<int>(_tab),
                      child: _tabView(user),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _BottomNav(
        index: _tab,
        onSelect: _selectTab,
      ),
    );
  }
}

class _AmanahWatermark extends StatelessWidget {
  const _AmanahWatermark();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Center(
        child: FractionallySizedBox(
          widthFactor: 0.78,
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Opacity(
              opacity: 0.08,
              child: Image.asset(
                'assets/images/logo_amanah_src.png',
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Header + bottom navigation
// ---------------------------------------------------------------------------

const _lokalitiTypeOrder = ['NASIONAL', 'NEGERI', 'KAWASAN', 'CAWANGAN'];

int _lokalitiTypeRank(String typeName) {
  final index = _lokalitiTypeOrder.indexOf(typeName.toUpperCase());
  return index < 0 ? _lokalitiTypeOrder.length : index;
}

String _shortName(String name, {int limit = 15}) {
  final trimmed = name.trim();
  if (trimmed.length <= limit) return trimmed;
  return '${trimmed.substring(0, limit - 1)}…';
}

class _Header extends StatelessWidget {
  const _Header({
    required this.user,
    required this.notiUnread,
    required this.onNotifications,
    required this.onProfile,
    required this.onHome,
  });

  final LiveUser user;
  final int notiUnread;
  final VoidCallback onNotifications;
  final VoidCallback onProfile;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 9, 8, 9),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: [
          InkWell(
            onTap: onHome,
            borderRadius: BorderRadius.circular(10),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 2),
              child: Wordmark(size: 15, markSize: 29),
            ),
          ),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Flexible(
                  child: InkWell(
                    onTap: onProfile,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 6,
                      ),
                      child: Text(
                        _shortName(user.name, limit: 20),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.h3.copyWith(
                          fontSize: 12,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                IconButton(
                  onPressed: onNotifications,
                  tooltip: 'Notifikasi',
                  visualDensity: VisualDensity.compact,
                  icon: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      const Icon(
                        Icons.notifications_none_rounded,
                        size: 21,
                        color: AppColors.muted,
                      ),
                      if (notiUnread > 0)
                        Positioned(
                          top: -5,
                          right: -6,
                          child: Container(
                            width: 15,
                            height: 15,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppColors.danger,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 1.5,
                              ),
                            ),
                            child: Text(
                              notiUnread > 99 ? '99' : '$notiUnread',
                              style: const TextStyle(
                                fontFamily: T.font,
                                fontSize: 8,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                height: 1,
                              ),
                            ),
                          ),
                        ),
                    ],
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

class _NotifikasiShell extends StatelessWidget {
  const _NotifikasiShell();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              height: 56,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(bottom: BorderSide(color: AppColors.line)),
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: 'Kembali',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      size: 20,
                      color: AppColors.inkSoft,
                    ),
                  ),
                  Text(
                    'NOTIFIKASI',
                    style: T.micro.copyWith(fontSize: 10, color: AppColors.ink),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
                child: const NotifikasiPage(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  static const _items = <(IconData, String)>[
    (Icons.home_rounded, 'HOME'),
    (Icons.person_rounded, 'PROFIL'),
    (Icons.payments_rounded, 'YURAN'),
    (Icons.local_activity_rounded, 'AKTIVITI'),
    (Icons.support_agent_rounded, 'ADUAN'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.line)),
        boxShadow: [
          BoxShadow(
            color: Color(0x0F101828),
            blurRadius: 18,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 4),
          child: Row(
            children: [
              for (var i = 0; i < _items.length; i++)
                Expanded(child: _navItem(i, _items[i].$1, _items[i].$2)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navItem(int i, IconData icon, String label) {
    final active = i == index;
    return InkWell(
      onTap: () => onSelect(i),
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
              decoration: BoxDecoration(
                color: active ? AppColors.brandSoft : Colors.transparent,
                borderRadius: BorderRadius.circular(99),
              ),
              child: Icon(
                icon,
                size: 19,
                color: active ? AppColors.brandDeep : AppColors.faint,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              style: TextStyle(
                fontFamily: T.font,
                fontSize: 8.5,
                fontWeight: active ? FontWeight.w800 : FontWeight.w700,
                letterSpacing: 0.4,
                color: active ? AppColors.brandDeep : AppColors.faint,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const _memberMenus = <(IconData, String, String, Color)>[
  (Icons.home_rounded, 'UTAMA', 'Papan Pemuka Ahli', AppColors.brand),
  (Icons.person_rounded, 'PROFIL', 'Profil Saya', AppColors.info),
  (Icons.payments_rounded, 'YURAN', 'Yuran Keahlian', AppColors.teal),
  (Icons.local_activity_rounded, 'AKTIVITI', 'Aktiviti Saya', AppColors.rose),
  (Icons.support_agent_rounded, 'ADUAN', 'Aduan Saya', AppColors.danger),
];

class _MemberSidebar extends StatelessWidget {
  const _MemberSidebar({
    required this.current,
    required this.onSelect,
    required this.onHome,
    required this.onLogout,
  });

  final int current;
  final ValueChanged<int> onSelect;
  final VoidCallback onHome;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final user = AppSession.instance.user;
    return Container(
      width: 264,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.sidebarTop, AppColors.sidebarBottom],
        ),
        border: Border(right: BorderSide(color: Color(0xFF1C2B48))),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -90,
            bottom: 40,
            child: SizedBox(
              width: 240,
              height: 240,
              child: LogoWatermark(color: AppColors.brand, opacity: 0.05),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 22),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: InkWell(
                  onTap: onHome,
                  borderRadius: BorderRadius.circular(10),
                  child: Row(
                    children: [
                      const LogoMark(size: 36, radius: 11),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Wordmark(
                              size: 17,
                              light: true,
                              showMark: false,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'PARTI AMANAH NEGARA',
                              style: T.micro.copyWith(
                                fontSize: 7,
                                letterSpacing: 1.4,
                                color: Colors.white.withValues(alpha: 0.36),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 26),
              Padding(
                padding: const EdgeInsets.fromLTRB(26, 0, 26, 10),
                child: Text(
                  'MENU AHLI',
                  style: T.micro.copyWith(
                    fontSize: 8,
                    letterSpacing: 1.6,
                    color: Colors.white.withValues(alpha: 0.34),
                  ),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(top: 2, bottom: 8),
                  child: Column(
                    children: [
                      for (var i = 0; i < _memberMenus.length; i++) _navItem(i),
                    ],
                  ),
                ),
              ),
              if (user != null) _userCard(user),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    Expanded(
                      child: _utilityButton(
                        icon: Icons.support_agent_rounded,
                        label: 'Bantuan',
                        tooltip: 'Bantuan urus setia',
                        onTap: () => showAppSnack(
                          context,
                          'Hubungi urus setia: admin@myamanah.my',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _utilityButton(
                        icon: Icons.logout_rounded,
                        label: 'Keluar',
                        tooltip: 'Log keluar',
                        danger: true,
                        onTap: onLogout,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Center(
                child: Text(
                  'MY AMANAH · v1.0',
                  style: T.micro.copyWith(
                    fontSize: 8,
                    letterSpacing: 1.4,
                    color: Colors.white.withValues(alpha: 0.22),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ],
      ),
    );
  }

  Widget _navItem(int index) {
    final (icon, label, _, color) = _memberMenus[index];
    final active = current == index;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 3),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          hoverColor: Colors.white.withValues(alpha: 0.05),
          onTap: () => onSelect(index),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 170),
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: active ? Colors.white : Colors.transparent,
              borderRadius: BorderRadius.circular(13),
              boxShadow: active
                  ? const [
                      BoxShadow(
                        color: Color(0x3D000000),
                        blurRadius: 18,
                        offset: Offset(0, 8),
                      ),
                    ]
                  : const [],
            ),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: active ? color : color.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(9),
                    border: active
                        ? null
                        : Border.all(color: color.withValues(alpha: 0.24)),
                  ),
                  child: Icon(
                    icon,
                    size: 17,
                    color: active ? Colors.white : color,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.micro.copyWith(
                      fontSize: 9.5,
                      letterSpacing: 1.1,
                      color: active
                          ? AppColors.ink
                          : Colors.white.withValues(alpha: 0.62),
                    ),
                  ),
                ),
                if (active)
                  Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _userCard(LiveUser user) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.brand.withValues(alpha: 0.9),
              ),
              child: MemberAvatar(
                name: user.name,
                size: 33,
                photoUrl: facePhotoUrl(user.id, user.faceRegisteredAt),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.label.copyWith(
                      fontSize: 11.5,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    user.typeLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.bodySm.copyWith(
                      fontSize: 9.5,
                      color: Colors.white.withValues(alpha: 0.5),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.verified_rounded,
              size: 16,
              color: AppColors.brand.withValues(alpha: 0.85),
            ),
          ],
        ),
      ),
    );
  }

  Widget _utilityButton({
    required IconData icon,
    required String label,
    required String tooltip,
    VoidCallback? onTap,
    bool danger = false,
  }) {
    final color = danger
        ? const Color(0xFFFF8A80)
        : Colors.white.withValues(alpha: 0.62);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(11),
          child: Container(
            height: 38,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 15, color: color),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: T.label.copyWith(fontSize: 10, color: color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MemberTopbar extends StatelessWidget {
  const _MemberTopbar({
    required this.tab,
    required this.user,
    required this.onProfile,
    required this.onLogout,
  });

  final int tab;
  final LiveUser user;
  final VoidCallback onProfile;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 74,
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(bottom: BorderSide(color: AppColors.line)),
        boxShadow: [
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.02),
            blurRadius: 8,
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 26),
      child: Row(
        children: [
          Text(
            'MYAMANAH',
            style: T.micro.copyWith(fontSize: 8.5, color: AppColors.faint),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              '/',
              style: T.bodySm.copyWith(fontSize: 10, color: AppColors.faint),
            ),
          ),
          Text(
            _memberMenus[tab].$2,
            style: T.micro.copyWith(fontSize: 9.5, color: AppColors.ink),
          ),
          const SizedBox(width: 18),
          Text(
            _memberMenus[tab].$3,
            style: T.h3.copyWith(fontSize: 13, color: AppColors.inkSoft),
          ),
          const Spacer(),
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: onProfile,
              child: Row(
                children: [
                  MemberAvatar(
                    name: user.name,
                    size: 36,
                    photoUrl: facePhotoUrl(user.id, user.faceRegisteredAt),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.name,
                        style: T.label.copyWith(
                          fontSize: 12,
                          color: AppColors.ink,
                        ),
                      ),
                      Text(
                        user.typeLabel,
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
          const SizedBox(width: 12),
          Container(width: 1, height: 26, color: AppColors.line),
          const SizedBox(width: 6),
          IconButton(
            onPressed: onLogout,
            tooltip: 'Log keluar',
            icon: const Icon(
              Icons.logout_rounded,
              size: 19,
              color: AppColors.muted,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Home
// ---------------------------------------------------------------------------

class _HomeTab extends StatefulWidget {
  const _HomeTab({
    required this.user,
    required this.lokalitis,
    this.currentLokalitiId,
    required this.activities,
    required this.activitiesLoading,
    required this.activitiesError,
    required this.onOpenActivity,
    required this.onRetryActivities,
    required this.complaints,
    required this.feesOutstanding,
    required this.feesWaiting,
    required this.onSeeActivities,
    required this.onSeeComplaints,
    required this.onOpenFees,
    required this.onOpenActivities,
    required this.onOpenComplaints,
  });

  final LiveUser user;
  final List<LokalitiMembership> lokalitis;
  final int? currentLokalitiId;
  final List<ActivityInfo> activities;
  final bool activitiesLoading;
  final String? activitiesError;
  final ValueChanged<ActivityInfo> onOpenActivity;
  final VoidCallback onRetryActivities;
  final List<Complaint> complaints;
  final double feesOutstanding;
  final int feesWaiting;
  final VoidCallback onSeeActivities;
  final VoidCallback onSeeComplaints;
  final VoidCallback onOpenFees;
  final void Function(int lokalitiId, String lokalitiLabel) onOpenActivities;
  final VoidCallback onOpenComplaints;

  @override
  State<_HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<_HomeTab> {
  int? _selectedId;

  List<LokalitiMembership> get _lokalities {
    final items = widget.lokalitis;
    if (items.isNotEmpty) return items;
    final user = widget.user;
    if (user.lokalitiName != null && user.lokalitiName!.isNotEmpty) {
      return [
        LokalitiMembership(
          id: 0,
          name: user.lokalitiName!,
          iso: '',
          typeName: user.lokalitiType ?? '',
          roleName: '',
          status: '',
        ),
      ];
    }
    return const [];
  }

  int _defaultSelection(List<LokalitiMembership> items) {
    for (final item in items) {
      if (item.id > 0 && item.typeName.toUpperCase() == 'KAWASAN') {
        return item.id;
      }
    }
    return items.isEmpty ? 0 : items.first.id;
  }

  @override
  void initState() {
    super.initState();
    _selectedId = _defaultSelection(_lokalities);
  }

  @override
  void didUpdateWidget(covariant _HomeTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    final items = _lokalities;
    if (!items.any((item) => item.id == _selectedId)) {
      _selectedId = _defaultSelection(items);
    }
  }

  Widget _lokalitiSelector(
    List<LokalitiMembership> items,
    LokalitiMembership? selected,
  ) {
    return InkWell(
      onTap: items.length > 1 ? () => _pickLokaliti(items) : null,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.roseSoft,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.rose.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.location_on_outlined,
              size: 16,
              color: AppColors.rose,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    selected?.name.toUpperCase() ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.label.copyWith(
                      fontSize: 10.5,
                      letterSpacing: 0.3,
                      color: AppColors.rose,
                    ),
                  ),
                  if ((selected?.typeName ?? '').isNotEmpty)
                    Text(
                      selected!.typeName,
                      style: T.bodySm.copyWith(
                        fontSize: 9.5,
                        color: AppColors.rose.withValues(alpha: 0.8),
                      ),
                    ),
                ],
              ),
            ),
            if (items.length > 1) ...[
              const SizedBox(width: 8),
              Text(
                'TUKAR',
                style: T.micro.copyWith(
                  fontSize: 9,
                  letterSpacing: 0.8,
                  color: AppColors.rose,
                ),
              ),
              const SizedBox(width: 3),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 17,
                color: AppColors.rose,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _pickLokaliti(List<LokalitiMembership> items) async {
    final ordered = [...items];
    final pos = {for (var i = 0; i < ordered.length; i++) ordered[i].id: i};
    ordered.sort((a, b) {
      final byType = _lokalitiTypeRank(a.typeName)
          .compareTo(_lokalitiTypeRank(b.typeName));
      return byType != 0 ? byType : pos[a.id]!.compareTo(pos[b.id]!);
    });
    final picked = await showAppDialog<int>(
      context,
      title: 'Pilih Pertubuhan',
      subtitle: 'Senarai aktiviti 7 hari ditapis mengikut pertubuhan dipilih.',
      width: 440,
      actions: [
        GhostButton(label: 'Batal', onTap: () => Navigator.of(context).pop()),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < ordered.length; i++) ...[
            if (i > 0) const SizedBox(height: 6),
            InkWell(
              onTap: () => Navigator.of(context).pop(ordered[i].id),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: ordered[i].id == _selectedId
                      ? AppColors.brandSoft
                      : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: ordered[i].id == _selectedId
                        ? AppColors.brand
                        : AppColors.line,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      ordered[i].id == _selectedId
                          ? Icons.check_circle_rounded
                          : Icons.location_on_outlined,
                      size: 18,
                      color: ordered[i].id == _selectedId
                          ? AppColors.brandDeep
                          : AppColors.faint,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ordered[i].name2.isNotEmpty
                                ? ordered[i].name2
                                : ordered[i].name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: T.label.copyWith(
                              fontSize: 12.5,
                              color: AppColors.ink,
                            ),
                          ),
                          if (ordered[i].roleName.isNotEmpty ||
                              ordered[i].typeName.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                if (ordered[i].roleName.isNotEmpty)
                                  StatusChip(
                                    label: ordered[i].roleName.toUpperCase(),
                                    tone: StatusTone.warning,
                                    showDot: false,
                                  ),
                                if (ordered[i].typeName.isNotEmpty)
                                  Text(
                                    ordered[i].typeName,
                                    style: T.bodySm.copyWith(
                                      fontSize: 10.5,
                                      color: AppColors.faint,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (ordered[i].id == widget.currentLokalitiId) ...[
                      const SizedBox(width: 8),
                      StatusChip(
                        label: 'SEMASA',
                        tone: StatusTone.info,
                        showDot: false,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => _selectedId = picked);
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final lokalities = _lokalities;
    final selected = lokalities.isEmpty
        ? null
        : lokalities.firstWhere(
            (item) => item.id == _selectedId,
            orElse: () => lokalities.first,
          );
    final activities = selected == null || selected.id <= 0
        ? widget.activities
        : widget.activities
              .where((activity) => activity.locality == selected.id)
              .toList(growable: false);
    final outstandingLabel =
        'RM ${widget.feesOutstanding % 1 == 0 ? widget.feesOutstanding.toStringAsFixed(0) : widget.feesOutstanding.toStringAsFixed(2)}';
    final stamp =
        AppSession.instance.faceStampFor(user.id) ?? user.faceRegisteredAt;
    final avatarUrl = stamp == null || stamp.isEmpty
        ? null
        : signedApiUrl(
            '$kApiBase/face-photo?user=${user.id}&v=${Uri.encodeQueryComponent(stamp)}',
          );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Selamat kembali,',
                      style: T.bodySm.copyWith(fontSize: 13),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _shortName(user.name, limit: 20),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.h1.copyWith(fontSize: 23, letterSpacing: -0.7),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              MemberAvatar(name: user.name, size: 58, photoUrl: avatarUrl),
            ],
          ),
          const SizedBox(height: 9),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              StatusChip(
                label: user.type.toUpperCase(),
                tone: StatusTone.brand,
              ),
              if (user.roleName != null && user.roleName!.isNotEmpty)
                StatusChip(
                  label: user.roleName!.toUpperCase(),
                  tone: StatusTone.warning,
                  showDot: false,
                ),
              StatusChip(
                label: 'NO AHLI : ${user.refNo}',
                tone: StatusTone.info,
                showDot: false,
              ),
            ],
          ),
          if (lokalities.isNotEmpty) ...[
            const SizedBox(height: 10),
            _lokalitiSelector(lokalities, selected),
          ],
          const SizedBox(height: 18),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _SummaryTile(
                    label: 'YURAN TERTUNGGAK',
                    value: outstandingLabel,
                    caption: widget.feesWaiting == 0
                        ? 'Tiada tunggakan'
                        : '${widget.feesWaiting} yuran menunggu',
                    icon: Icons.payments_rounded,
                    tint: AppColors.warningSoft,
                    color: AppColors.warning,
                    onTap: widget.onOpenFees,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SummaryTile(
                    label: 'AKTIVITI SAYA',
                    value: '${activities.length}',
                    caption: '7 hari akan datang',
                    icon: Icons.local_activity_rounded,
                    tint: AppColors.infoSoft,
                    color: AppColors.info,
                    onTap: () => widget.onOpenActivities(
                      selected?.id ?? 0,
                      selected?.name ?? '',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SummaryTile(
                    label: 'ADUAN SAYA',
                    value: '${widget.complaints.length}',
                    caption: 'Dalam tindakan',
                    icon: Icons.support_agent_rounded,
                    tint: AppColors.roseSoft,
                    color: AppColors.rose,
                    onTap: widget.onOpenComplaints,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _SectionHeading(
            title: 'AKTIVITI 7 HARI KE HADAPAN',
            action: 'Lihat semua',
            onAction: widget.onSeeActivities,
          ),
          const SizedBox(height: 10),
          if (widget.activitiesLoading && activities.isEmpty)
            const _ActivityLoadingTile()
          else if (widget.activitiesError != null)
            _ActivityErrorTile(
              message: widget.activitiesError!,
              onRetry: widget.onRetryActivities,
            )
          else if (activities.isEmpty)
            _EmptyState(
              icon: Icons.local_activity_outlined,
              title: 'Tiada aktiviti terdekat',
              message: selected == null || selected.id <= 0
                  ? 'Aktiviti pertubuhan anda dalam 7 hari akan datang akan dipaparkan di sini.'
                  : 'Tiada aktiviti terdekat bagi pertubuhan dipilih dalam 7 hari akan datang.',
            )
          else
            _ActivityList(
              activities: activities,
              onOpen: widget.onOpenActivity,
            ),
          const SizedBox(height: 12),
          _SectionHeading(
            title: 'ADUAN SAYA',
            action: 'Lihat semua',
            onAction: widget.onSeeComplaints,
          ),
          const SizedBox(height: 10),
          if (widget.complaints.isEmpty)
            const _EmptyState(
              icon: Icons.support_agent_outlined,
              title: 'Tiada aduan direkod',
              message: 'Aduan yang anda hantar akan dipaparkan di sini.',
            )
          else
            _ComplaintList(complaints: widget.complaints),
        ],
      ),
    );
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.label,
    required this.value,
    required this.caption,
    required this.icon,
    required this.tint,
    required this.color,
    this.onTap,
  });

  final String label;
  final String value;
  final String caption;
  final IconData icon;
  final Color tint;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.fromLTRB(11, 11, 11, 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.line),
            boxShadow: AppShadows.card,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 15, color: color),
              ),
              const SizedBox(height: 9),
              Text(
                value,
                style: T.number.copyWith(fontSize: 19, letterSpacing: -0.5),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 2,
                style: T.micro.copyWith(
                  fontSize: 8.5,
                  letterSpacing: 0.6,
                  height: 1.3,
                  color: AppColors.inkSoft,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: T.bodySm.copyWith(fontSize: 9.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MobileFilterOption {
  const _MobileFilterOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
}

class _MobileFilterBar extends StatelessWidget {
  const _MobileFilterBar({required this.options});

  final List<_MobileFilterOption> options;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0) const SizedBox(width: 7),
            Material(
              color: options[i].selected
                  ? AppColors.brandDeep
                  : Colors.white,
              shape: StadiumBorder(
                side: BorderSide(
                  color: options[i].selected
                      ? AppColors.brandDeep
                      : AppColors.line,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: options[i].onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  child: Text(
                    options[i].label,
                    style: T.label.copyWith(
                      fontSize: 11,
                      color: options[i].selected
                          ? Colors.white
                          : AppColors.inkSoft,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Profil
// ---------------------------------------------------------------------------

class _ProfileTab extends StatefulWidget {
  const _ProfileTab({required this.user, required this.onLogout});

  final LiveUser user;
  final VoidCallback onLogout;

  @override
  State<_ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<_ProfileTab> {
  late final TextEditingController _name;
  late final TextEditingController _email;
  late final TextEditingController _tel;
  late final TextEditingController _mykad;
  late final TextEditingController _address;
  late String _displayName;
  bool _saving = false;
  bool _recordingFace = false;
  bool _loadingLokaliti = true;
  String? _lokalitiError;
  LokalitiProfile? _lokalitiProfile;
  bool _loadingIvoter = true;
  String? _ivoterError;
  IvoterRecord? _ivoter;
  Map<String, String> _errors = const {};

  @override
  void initState() {
    super.initState();
    final user = widget.user;
    _name = TextEditingController(text: user.name);
    _email = TextEditingController(text: user.email);
    _tel = TextEditingController(text: formatNationalPhone(user.tel));
    _mykad = TextEditingController(text: user.mykad);
    _address = TextEditingController(text: user.address);
    _displayName = user.name;
    _loadLokaliti();
    _loadIvoter();
  }

  Future<void> _loadIvoter() async {
    try {
      final record = await Api.profileIvoter(user: widget.user.id);
      if (!mounted) return;
      setState(() {
        _ivoter = record;
        _loadingIvoter = false;
        _ivoterError = null;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _ivoter = null;
        _loadingIvoter = false;
        _ivoterError = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _ivoter = null;
        _loadingIvoter = false;
        _ivoterError = 'Maklumat iVoters tidak dapat dimuatkan.';
      });
    }
  }

  void _reloadIvoter() {
    setState(() {
      _loadingIvoter = true;
      _ivoterError = null;
    });
    _loadIvoter();
  }

  Future<void> _loadLokaliti() async {
    try {
      final profile = await Api.profileLokaliti(user: widget.user.id);
      if (!mounted) return;
      setState(() {
        _lokalitiProfile = profile;
        _loadingLokaliti = false;
        _lokalitiError = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingLokaliti = false;
        _lokalitiError = 'Pertubuhan tidak dapat dimuatkan.';
      });
    }
  }

  List<LokalitiMembership> _sortedLokalitis(List<LokalitiMembership> items) {
    final list = [...items];
    final pos = {for (var i = 0; i < list.length; i++) list[i].id: i};
    list.sort((a, b) {
      final byType = _lokalitiTypeRank(a.typeName)
          .compareTo(_lokalitiTypeRank(b.typeName));
      return byType != 0 ? byType : pos[a.id]!.compareTo(pos[b.id]!);
    });
    return list;
  }

  Future<void> _changeLokaliti() async {
    final data = _lokalitiProfile;
    final current = data?.lokaliti;
    final currents = data != null && data.lokalitis.isNotEmpty
        ? _sortedLokalitis(data.lokalitis)
        : (current == null
              ? const <LokalitiMembership>[]
              : [
                  LokalitiMembership(
                    id: current.id,
                    name: current.name,
                    iso: current.iso,
                    typeName: current.typeName,
                    roleName: '',
                    status: 'ACTIVE',
                  ),
                ]);
    final formKey = GlobalKey<_ChangeLokalitiFormState>();
    final inserted = await showAppDialog<int>(
      context,
      title: 'Tukar Pertubuhan',
      subtitle: 'Pilih pertubuhan baharu bagi peringkat NASIONAL, NEGERI, KAWASAN atau CAWANGAN.',
      width: 460,
      barrierDismissible: false,
      child: _ChangeLokalitiForm(
        key: formKey,
        userId: widget.user.id,
        currentName: current?.name ?? 'Belum dikaitkan',
        currents: currents,
      ),
      actions: [
        GhostButton(label: 'Batal', onTap: () => Navigator.of(context).pop()),
        PrimaryButton(
          label: 'Simpan Pertukaran',
          icon: Icons.save_rounded,
          onTap: () => formKey.currentState?.submit(),
        ),
      ],
    );
    if (inserted == null || !mounted) return;
    setState(() {
      _loadingLokaliti = true;
      _lokalitiError = null;
    });
    await _loadLokaliti();
    if (!mounted) return;
    showAppSnack(
      context,
      'Pertukaran pertubuhan disimpan — $inserted pertubuhan baharu ditambah.',
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _tel.dispose();
    _mykad.dispose();
    _address.dispose();
    super.dispose();
  }

  String? get _facePhotoUrl {
    final stamp =
        AppSession.instance.faceStampFor(widget.user.id) ??
        widget.user.faceRegisteredAt;
    if (stamp == null || stamp.isEmpty) return null;
    return signedApiUrl(
      '$kApiBase/face-photo?user=${widget.user.id}&v=${Uri.encodeQueryComponent(stamp)}',
    );
  }

  Widget _lokalitiEntry(LokalitiMembership item) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: AppColors.brandSoft,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.location_city_rounded,
            size: 19,
            color: AppColors.brandDeep,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.name,
                style: T.h3.copyWith(fontSize: 13.5, color: AppColors.ink),
              ),
              if (item.typeName.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  item.typeName,
                  style: T.bodySm.copyWith(
                    fontSize: 10.5,
                    color: AppColors.faint,
                  ),
                ),
              ],
              if (item.roleName.isNotEmpty &&
                  item.roleName.toUpperCase() != 'AHLI') ...[
                const SizedBox(height: 2),
                Text(
                  item.roleName,
                  style: T.bodySm.copyWith(
                    fontSize: 10.5,
                    color: AppColors.brandDeep,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (item.iso.isNotEmpty)
          StatusChip(label: item.iso, tone: StatusTone.brand),
      ],
    );
  }

  Widget _lokalitiCard() {
    final data = _lokalitiProfile;
    final lok = data?.lokaliti;
    final pending = data?.pending;
    final list = _sortedLokalitis(
      data?.lokalitis ?? const <LokalitiMembership>[],
    );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'PERTUBUHAN SAYA',
            style: T.micro.copyWith(
              fontSize: 10,
              letterSpacing: 1.1,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 12),
          if (_loadingLokaliti)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (_lokalitiError != null) ...[
            Text(
              _lokalitiError!,
              style: T.bodySm.copyWith(fontSize: 11, color: AppColors.danger),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: GhostButton(
                label: 'Cuba lagi',
                small: true,
                onTap: () {
                  setState(() {
                    _loadingLokaliti = true;
                    _lokalitiError = null;
                  });
                  _loadLokaliti();
                },
              ),
            ),
          ] else if (lok == null && list.isEmpty)
            Text(
              'Anda belum dikaitkan dengan pertubuhan.',
              style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.faint),
            )
          else ...[
            if (list.isNotEmpty)
              for (var i = 0; i < list.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                _lokalitiEntry(list[i]),
              ]
            else if (lok != null)
              _lokalitiEntry(
                LokalitiMembership(
                  id: lok.id,
                  name: lok.name,
                  iso: lok.iso,
                  typeName: lok.typeName,
                  roleName: '',
                  status: 'ACTIVE',
                ),
              ),
          ],
          if (pending != null) ...[
            const SizedBox(height: 12),
            InfoBanner(
              text:
                  'Permohonan tukar ke ${pending.name} sedang menunggu kelulusan.',
              icon: Icons.hourglass_top_rounded,
              tone: StatusTone.warning,
            ),
          ],
          const SizedBox(height: 16),
          PrimaryButton(
            label: pending == null ? 'TUKAR PERTUBUHAN' : 'MENUNGGU KELULUSAN',
            icon: pending == null
                ? Icons.swap_horiz_rounded
                : Icons.hourglass_top_rounded,
            expand: true,
            onTap: pending == null ? _changeLokaliti : null,
          ),
        ],
      ),
    );
  }

  Widget _ivoterSection(String title, Widget child) {
    return Container(
      padding: const EdgeInsets.fromLTRB(11, 9, 11, 11),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: T.micro.copyWith(
              fontSize: 9,
              letterSpacing: 0.9,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(height: 7),
          child,
        ],
      ),
    );
  }

  Widget _ivoterTag(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.line),
      ),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label: ',
              style: T.bodySm.copyWith(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: AppColors.muted,
              ),
            ),
            TextSpan(
              text: value.isEmpty ? '—' : value,
              style: T.bodySm.copyWith(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ivoterRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 64,
            child: Text(
              label,
              style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.faint),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: T.bodySm.copyWith(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                height: 1.35,
                color: AppColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _ivoterWithCode(String name, String code) {
    if (name.isEmpty && code.isEmpty) return '—';
    if (code.isEmpty) return name;
    if (name.isEmpty) return code;
    return '$name ($code)';
  }

  Widget _ivoterIdentity(IvoterRecord record) {
    final name = record.name.isEmpty ? _displayName : record.name;
    final mykad = record.kpBaru.isEmpty ? widget.user.mykad : record.kpBaru;
    final dob = formatApiDate(record.tarikhLahir);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        MemberAvatar(name: name, size: 54, photoUrl: _facePhotoUrl),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: T.h3.copyWith(fontSize: 14.5, color: AppColors.ink),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 5,
                children: [
                  if (mykad.isNotEmpty)
                    StatusChip(
                      label: mykad,
                      tone: StatusTone.neutral,
                      showDot: false,
                      fontSize: 10,
                    ),
                  StatusChip(
                    label: 'TARIKH LAHIR : $dob',
                    tone: StatusTone.neutral,
                    showDot: false,
                    fontSize: 10,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  List<String> _ivoterStatuses(IvoterRecord record) {
    final seen = <String>{};
    final statuses = <String>[];
    for (final culaan in record.culaans) {
      for (final status in culaan.statuses) {
        final label = status.trim();
        if (label.isNotEmpty && seen.add(label)) statuses.add(label);
      }
    }
    return statuses;
  }

  Widget _ivoterStatusBadge(String status) {
    return StatusChip(
      label: status,
      tone: StatusTone.brand,
      showDot: false,
      fontSize: 10,
    );
  }

  Widget _ivoterDetails(IvoterRecord record) {
    final voting = record.votingInfo.where((item) => !item.isEmpty).toList();
    final statuses = _ivoterStatuses(record);
    final sections = <Widget>[
      _ivoterSection(
        'VOTING INFO',
        voting.isEmpty
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tiada maklumat undian.',
                    style: T.bodySm.copyWith(
                      fontSize: 11,
                      color: AppColors.faint,
                    ),
                  ),
                  if (statuses.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 5,
                      children: [
                        for (final status in statuses)
                          _ivoterStatusBadge(status),
                      ],
                    ),
                  ],
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < voting.length; i++) ...[
                    if (i > 0) const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _ivoterTag('No. Rumah', voting[i].noRumah),
                        _ivoterTag('No. Siri', voting[i].noSiri),
                        _ivoterTag('No. Saluran', voting[i].noSaluran),
                        Wrap(
                          spacing: 6,
                          runSpacing: 5,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            _ivoterTag('PM ID', voting[i].pmId),
                            if (i == 0)
                              for (final status in statuses)
                                _ivoterStatusBadge(status),
                          ],
                        ),
                      ],
                    ),
                  ],
                ],
              ),
      ),
      _ivoterSection(
        'LOKALITI VOTER',
        record.lokaliti.isEmpty
            ? Text(
                'Tiada maklumat lokaliti voter.',
                style: T.bodySm.copyWith(
                  fontSize: 11,
                  color: AppColors.faint,
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < record.lokaliti.length; i++) ...[
                    if (i > 0) const Padding(
                      padding: EdgeInsets.symmetric(vertical: 6),
                      child: Divider(height: 1, color: AppColors.line),
                    ),
                    _ivoterRow('Negeri', record.lokaliti[i].negeriName.isEmpty
                        ? '—'
                        : record.lokaliti[i].negeriName),
                    _ivoterRow(
                      'Parlimen',
                      _ivoterWithCode(
                        record.lokaliti[i].parlimenName,
                        record.lokaliti[i].parlimenKod,
                      ),
                    ),
                    _ivoterRow(
                      'DUN',
                      _ivoterWithCode(
                        record.lokaliti[i].dunName,
                        record.lokaliti[i].dunKod,
                      ),
                    ),
                    _ivoterRow(
                      'DM',
                      _ivoterWithCode(
                        record.lokaliti[i].dmName,
                        record.lokaliti[i].dmKod,
                      ),
                    ),
                    _ivoterRow(
                      'Lokaliti',
                      _ivoterWithCode(
                        record.lokaliti[i].lokalitiName,
                        record.lokaliti[i].lokalitiKod,
                      ),
                    ),
                  ],
                ],
              ),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < sections.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          sections[i],
        ],
      ],
    );
  }

  Widget _ivoterCard() {
    final record = _ivoter;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'MAKLUMAT iVOTERS',
            style: T.micro.copyWith(
              fontSize: 10,
              letterSpacing: 1.1,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 12),
          if (_loadingIvoter)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (_ivoterError != null) ...[
            Text(
              _ivoterError!,
              style: T.bodySm.copyWith(fontSize: 11, color: AppColors.danger),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: GhostButton(
                label: 'Cuba lagi',
                small: true,
                onTap: _reloadIvoter,
              ),
            ),
          ] else if (record == null)
            Text(
              'Rekod iVoters tidak ditemui.',
              style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.faint),
            )
          else ...[
            _ivoterIdentity(record),
            const SizedBox(height: 14),
            const Divider(height: 1, color: AppColors.line),
            const SizedBox(height: 14),
            _ivoterDetails(record),
          ],
        ],
      ),
    );
  }

  void _clearError(String key) {
    if (!_errors.containsKey(key)) return;
    setState(() => _errors = Map.of(_errors)..remove(key));
  }

  Future<void> _recordFace() async {
    if (_recordingFace) return;
    final bytes = await pickFaceCapture(context);
    if (bytes == null || !mounted) return;
    setState(() => _recordingFace = true);
    FaceScan? scan;
    try {
      scan = await describeFace(bytes);
    } on FaceScanException catch (error) {
      if (!mounted) return;
      if (!error.engineUnavailable) {
        setState(() => _recordingFace = false);
        showAppSnack(context, faceScanError(error), error: true);
        return;
      }
    }
    if (!mounted) return;
    if (scan != null) {
      final issue = faceScanIssue(scan);
      if (issue != null) {
        setState(() => _recordingFace = false);
        showAppSnack(context, issue, error: true);
        return;
      }
    }
    try {
      final enrollment = await Api.registerFace(
        userId: widget.user.id,
        image: bytes,
        descriptor: scan?.descriptor,
      );
      if (!mounted) return;
      AppSession.instance.faceRecorded(widget.user.id, enrollment.registeredAt);
      setState(() => _recordingFace = false);
      showAppSnack(
        context,
        scan == null
            ? 'Foto muka direkod. Pengenalan automatik tidak tersedia pada pelayar ini.'
            : 'Muka direkod (${enrollment.samples} sampel). Rakam semula dengan cermin mata atau pelitup untuk ketepatan lebih baik.',
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _recordingFace = false);
      showAppSnack(context, error.message, error: true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _recordingFace = false);
      showAppSnack(
        context,
        'Rekod muka gagal disimpan. Sila cuba lagi.',
        error: true,
      );
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final previousMykad = _mykad.text.trim();
    setState(() {
      _saving = true;
      _errors = const {};
    });
    try {
      final updated = await Api.updateProfile(
        user: widget.user.id,
        name: _name.text.trim().toUpperCase(),
        email: _email.text.trim(),
        tel: _tel.text.trim(),
        mykad: _mykad.text.trim(),
        address: _address.text.trim(),
      );
      if (!mounted) return;
      AppSession.instance.updateUser(updated);
      setState(() {
        _saving = false;
        _displayName = updated.name;
        _name.text = updated.name;
        _email.text = updated.email;
        _tel.text = formatNationalPhone(updated.tel);
        _mykad.text = updated.mykad;
        _address.text = updated.address;
      });
      if (updated.mykad.trim() != previousMykad) {
        _reloadIvoter();
      }
      showAppSnack(context, 'Profil anda telah dikemas kini.');
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _errors = error.errors;
      });
      if (error.errors.isEmpty) {
        showAppSnack(context, error.message, error: true);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnack(
        context,
        'Ralat tidak dijangka. Sila cuba lagi.',
        error: true,
      );
    }
  }

  Widget _logoutBox() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
        boxShadow: AppShadows.card,
      ),
      child: PrimaryButton(
        label: 'LOG KELUAR',
        icon: Icons.logout_rounded,
        color: AppColors.danger,
        expand: true,
        onTap: widget.onLogout,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionHeading(title: 'PROFIL AHLI'),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.line),
              boxShadow: AppShadows.card,
            ),
            child: Column(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    MemberAvatar(
                      name: _displayName,
                      size: 64,
                      photoUrl: _facePhotoUrl,
                    ),
                    Positioned(
                      right: -4,
                      bottom: -4,
                      child: InkWell(
                        onTap: _recordingFace ? null : _recordFace,
                        customBorder: const CircleBorder(),
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.line),
                            boxShadow: AppShadows.card,
                          ),
                          child: _recordingFace
                              ? const Padding(
                                  padding: EdgeInsets.all(6),
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(
                                  Icons.camera_alt_rounded,
                                  size: 13,
                                  color: AppColors.brandDeep,
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  _displayName,
                  textAlign: TextAlign.center,
                  style: T.h2.copyWith(fontSize: 16),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    if (user.mykad.isNotEmpty)
                      StatusChip(
                        label: user.mykad,
                        tone: StatusTone.neutral,
                        showDot: false,
                      ),
                    StatusChip(
                      label: 'AHLI SEJAK : ${user.joinedLabel}',
                      tone: StatusTone.neutral,
                      showDot: false,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    StatusChip(
                      label: 'NO AHLI : ${user.refNo}',
                      tone: StatusTone.neutral,
                      showDot: false,
                    ),
                    StatusChip(
                      label: user.type.toUpperCase(),
                      tone: StatusTone.brand,
                    ),
                    StatusChip(label: user.statusLabel),
                  ],
                ),
              ],
            ),
          ),
          if (MediaQuery.sizeOf(context).width < 1024) ...[
            const SizedBox(height: 12),
            _logoutBox(),
          ],
          const SizedBox(height: 12),
          _lokalitiCard(),
          const SizedBox(height: 12),
          _ivoterCard(),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.line),
              boxShadow: AppShadows.card,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'MAKLUMAT PROFIL',
                  style: T.micro.copyWith(
                    fontSize: 10,
                    letterSpacing: 1.1,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 12),
                AppTextField(
                  label: 'Nama penuh',
                  controller: _name,
                  inputFormatters: const [UpperCaseTextFormatter()],
                  errorText: _errors['name'],
                  onChanged: (_) => _clearError('name'),
                ),
                const SizedBox(height: 12),
                AppTextField(
                  label: 'E-mel',
                  hint: 'youremail@gmail.com',
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  errorText: _errors['email'],
                  onChanged: (_) => _clearError('email'),
                ),
                const SizedBox(height: 12),
                PhoneTextField(
                  label: 'Telefon',
                  controller: _tel,
                  errorText: _errors['tel'],
                  onChanged: (_) => _clearError('tel'),
                ),
                const SizedBox(height: 12),
                MyKadField(
                  controller: _mykad,
                  errorText: _errors['mykad'],
                  onChanged: (_) => _clearError('mykad'),
                ),
                const SizedBox(height: 12),
                AppTextField(
                  label: 'Alamat',
                  controller: _address,
                  maxLines: 3,
                  errorText: _errors['address'],
                  onChanged: (_) => _clearError('address'),
                ),
                const SizedBox(height: 16),
                PrimaryButton(
                  label: 'Simpan Perubahan',
                  icon: Icons.check_rounded,
                  expand: true,
                  busy: _saving,
                  onTap: _save,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          FaceRecordTile(
            userId: user.id,
            registeredAt: user.faceRegisteredAt,
            onRecorded: () => setState(() {}),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Yuran
// ---------------------------------------------------------------------------

class _YuranTab extends StatefulWidget {
  const _YuranTab({
    required this.user,
    this.initialOutstandingOnly = false,
  });

  final LiveUser user;
  final bool initialOutstandingOnly;

  @override
  State<_YuranTab> createState() => _YuranTabState();
}

class _YuranTabState extends State<_YuranTab> {
  List<UserFee>? _fees;
  String? _error;
  late bool _outstandingOnly;

  @override
  void initState() {
    super.initState();
    _outstandingOnly = widget.initialOutstandingOnly;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _fees = null;
      _error = null;
    });
    try {
      final fees = await Api.userFees(user: widget.user.id);
      if (!mounted) return;
      setState(() => _fees = fees);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Ralat memuatkan sejarah pembayaran.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final fees = _fees;
    final waitingFees = fees
        ?.where((fee) => fee.awaitingPayment)
        .toList(growable: false);
    final visibleFees = _outstandingOnly ? waitingFees : fees;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionHeading(title: 'YURAN KEAHLIAN'),
          const SizedBox(height: 10),
          _MobileFilterBar(
            options: [
              _MobileFilterOption(
                label: 'Semua',
                selected: !_outstandingOnly,
                onTap: () => setState(() => _outstandingOnly = false),
              ),
              _MobileFilterOption(
                label: waitingFees == null
                    ? 'Tertunggak'
                    : 'Tertunggak (${waitingFees.length})',
                selected: _outstandingOnly,
                onTap: () => setState(() => _outstandingOnly = true),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFFFB44A), AppColors.brand],
              ),
              borderRadius: BorderRadius.circular(18),
              boxShadow: AppShadows.brand,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'YURAN TAHUNAN',
                        style: T.micro.copyWith(
                          fontSize: 9,
                          letterSpacing: 1.1,
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'RM 5',
                        style: T.number.copyWith(
                          fontSize: 30,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Setahun',
                        style: T.bodySm.copyWith(
                          fontSize: 11,
                          color: Colors.white.withValues(alpha: 0.92),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.account_balance_wallet_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.brandTint,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.brand.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 17,
                  color: AppColors.brandDeep,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    'Sila jelaskan yuran melalui bendahari atau teruskan dengan bayaran secara online.',
                    style: T.bodySm.copyWith(
                      fontSize: 11.5,
                      height: 1.45,
                      color: AppColors.inkSoft,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          _SectionHeading(
            title: _outstandingOnly
                ? 'YURAN TERTUNGGAK'
                : 'SEJARAH PEMBAYARAN',
          ),
          const SizedBox(height: 10),
          if (_error != null)
            _ActivityErrorTile(message: _error!, onRetry: _load)
          else if (fees == null)
            const _ActivityLoadingTile()
          else if (fees.isEmpty)
            const _EmptyState(
              icon: Icons.receipt_long_rounded,
              title: 'Belum ada rekod pembayaran',
              message: 'Rekod yuran anda akan dipaparkan di sini selepas pembayaran disahkan.',
            )
          else if (visibleFees == null || visibleFees.isEmpty)
            const _EmptyState(
              icon: Icons.task_alt_rounded,
              title: 'Tiada yuran tertunggak',
              message: 'Semua rekod yuran anda telah dibayar.',
            )
          else
            for (final fee in visibleFees) ...[
              _FeeCard(
                fee: fee,
                onPay: fee.awaitingPayment ? () => _payFee(fee) : null,
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }

  Future<void> _payFee(UserFee fee) async {
    final (statusLabel, statusTone) = _feeStatus(fee.status);
    final formKey = GlobalKey<_PayOnlineFormState>();
    final done = await showAppDialog<FeePayResult>(
      context,
      title: 'Bayaran Online',
      subtitle: fee.feeName,
      width: 420,
      actions: [
        GhostButton(label: 'Batal', onTap: () => Navigator.of(context).pop()),
        PrimaryButton(
          label: 'Bayar RM ${fee.rm.toStringAsFixed(2)}',
          icon: Icons.payments_rounded,
          onTap: () => formKey.currentState?.submit(),
        ),
      ],
      child: _PayOnlineForm(
        key: formKey,
        fee: fee,
        statusLabel: statusLabel,
        statusTone: statusTone,
      ),
    );
    if (done == null || !mounted) return;
    if (done.paymentUrl.isNotEmpty) {
      await _showToyyibPayPrompt(done.paymentUrl);
      if (mounted) _load();
      return;
    }
    showAppSnack(context, 'Status bayaran ${fee.feeName} dikemas kini.');
    _load();
  }

  Future<void> _showToyyibPayPrompt(String url) async {
    final proceed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.5),
      builder: (dialogContext) {
        return PopScope(
          canPop: false,
          child: Dialog(
            insetPadding: const EdgeInsets.all(20),
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const LogoMark(size: 34),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Pembayaran ToyyibPay',
                            style: T.h3.copyWith(fontSize: 17),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.brandTint,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.brand.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Text(
                        'ANDA AKAN DIBAWA KE ANTARAMUKA GERBANG BAYARAN ONLINE TOYYIBPAY, SILA KEKAL SEHINGGA SELESAI. JANGAN REFRESH ATAU TUTUP PAGE INI.',
                        style: T.body.copyWith(
                          fontSize: 13,
                          height: 1.55,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    PrimaryButton(
                      label: 'Teruskan ke ToyyibPay',
                      icon: Icons.open_in_new_rounded,
                      expand: true,
                      onTap: () => Navigator.of(dialogContext).pop(true),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
    if (proceed == true) {
      openPaymentGateway(url);
    }
  }
}

class _PayOnlineForm extends StatefulWidget {
  const _PayOnlineForm({
    super.key,
    required this.fee,
    required this.statusLabel,
    required this.statusTone,
  });

  final UserFee fee;
  final String statusLabel;
  final StatusTone statusTone;

  @override
  State<_PayOnlineForm> createState() => _PayOnlineFormState();
}

class _PayOnlineFormState extends State<_PayOnlineForm> {
  bool _busy = false;
  String? _error;

  Future<void> submit() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await Api.payUserFeeOnline(fee: widget.fee.id);
      if (!mounted) return;
      Navigator.of(context).pop(result);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Ralat tidak dijangka. Sila cuba lagi.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final fee = widget.fee;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null) ...[
          InfoBanner(
            text: _error!,
            icon: Icons.error_outline_rounded,
            tone: StatusTone.danger,
          ),
          const SizedBox(height: 14),
        ],
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.bg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              KeyValue(label: 'Yuran', value: fee.feeName),
              KeyValue(label: 'Tarikh', value: formatApiDate(fee.date)),
              KeyValue(
                label: 'Jumlah',
                value: 'RM ${fee.rm.toStringAsFixed(2)}',
              ),
              KeyValue(
                label: 'Status',
                value: '',
                trailing: StatusChip(
                  label: widget.statusLabel,
                  tone: widget.statusTone,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        InfoBanner(
          text: _busy
              ? 'Menyediakan gerbang pembayaran ToyyibPay...'
              : 'Anda akan dihubungkan ke gerbang pembayaran FPX untuk melengkapkan bayaran.',
        ),
      ],
    );
  }
}

(String, StatusTone) _feeStatus(String status) => switch (status) {
  'WAITING' => ('Menunggu', StatusTone.warning),
  'PAID' => ('Dibayar', StatusTone.success),
  'HOLD' => ('Ditahan', StatusTone.danger),
  _ => ('Belum Bayar', StatusTone.neutral),
};

String _feeMethod(String method) => switch (method) {
  'CASH' => 'Tunai',
  'FPX' => 'FPX',
  'CARD' => 'Kad',
  'E-WALLET' => 'E-Wallet',
  _ => '',
};

class _FeeCard extends StatelessWidget {
  const _FeeCard({required this.fee, this.onPay});

  final UserFee fee;
  final VoidCallback? onPay;

  @override
  Widget build(BuildContext context) {
    final (statusLabel, statusTone) = _feeStatus(fee.status);
    final method = _feeMethod(fee.method);
    final detail = method.isEmpty
        ? formatApiDate(fee.date)
        : '${formatApiDate(fee.date)} · $method';
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
        boxShadow: AppShadows.card,
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: fee.awaitingPayment
                  ? AppColors.warningSoft
                  : AppColors.successSoft,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              Icons.receipt_long_rounded,
              size: 19,
              color: fee.awaitingPayment
                  ? AppColors.warning
                  : AppColors.success,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fee.feeName.isEmpty ? 'Yuran Keahlian' : fee.feeName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: T.label.copyWith(fontSize: 12, color: AppColors.ink),
                ),
                const SizedBox(height: 3),
                Text(
                  detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.bodySm.copyWith(
                    fontSize: 10,
                    color: AppColors.faint,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'RM ${fee.rm.toStringAsFixed(2)}',
                style: T.number.copyWith(fontSize: 13, color: AppColors.ink),
              ),
              const SizedBox(height: 5),
              StatusChip(label: statusLabel, tone: statusTone),
            ],
          ),
          if (onPay != null) ...[
            const SizedBox(width: 9),
            Tooltip(
              message: 'Bayar yuran',
              child: InkWell(
                onTap: onPay,
                customBorder: const CircleBorder(),
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: const BoxDecoration(
                    color: AppColors.brandDeep,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.payments_rounded,
                    size: 16,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Aktiviti + Aduan
// ---------------------------------------------------------------------------

class _AktivitiTab extends StatefulWidget {
  const _AktivitiTab({
    required this.activities,
    required this.loading,
    required this.error,
    required this.onOpen,
    required this.onRetry,
    this.initialLokalitiId,
    this.initialLokalitiLabel = '',
  });

  final List<ActivityInfo> activities;
  final bool loading;
  final String? error;
  final ValueChanged<ActivityInfo> onOpen;
  final VoidCallback onRetry;
  final int? initialLokalitiId;
  final String initialLokalitiLabel;

  @override
  State<_AktivitiTab> createState() => _AktivitiTabState();
}

class _AktivitiTabState extends State<_AktivitiTab> {
  bool _expanded = false;
  late int _lokalitiId;
  late String _lokalitiLabel;

  bool get _hasLokalitiFilter => (widget.initialLokalitiId ?? 0) > 0;

  String get _activeLokalitiLabel {
    if (_lokalitiLabel.isNotEmpty) return _lokalitiLabel;
    for (final activity in widget.activities) {
      if (activity.locality == _lokalitiId) {
        return activity.lokalitiShortName.isNotEmpty
            ? activity.lokalitiShortName
            : activity.lokalitiName;
      }
    }
    return 'Pertubuhan dipilih';
  }

  @override
  void initState() {
    super.initState();
    _lokalitiId = (widget.initialLokalitiId ?? 0) > 0
        ? widget.initialLokalitiId!
        : 0;
    _lokalitiLabel = widget.initialLokalitiLabel;
  }

  @override
  Widget build(BuildContext context) {
    final allActivities = widget.activities;
    final activities = _lokalitiId > 0
        ? allActivities
              .where((activity) => activity.locality == _lokalitiId)
              .toList(growable: false)
        : allActivities;
    final visible = activities.take(_expanded ? 5 : 3);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionHeading(title: 'AKTIVITI 7 HARI KE HADAPAN'),
          const SizedBox(height: 10),
          if (_hasLokalitiFilter) ...[
            _MobileFilterBar(
              options: [
                _MobileFilterOption(
                  label: 'Semua',
                  selected: _lokalitiId <= 0,
                  onTap: () => setState(() {
                    _lokalitiId = 0;
                    _expanded = false;
                  }),
                ),
                _MobileFilterOption(
                  label: _activeLokalitiLabel,
                  selected: _lokalitiId > 0,
                  onTap: () => setState(() {
                    _lokalitiId = widget.initialLokalitiId!;
                    _expanded = false;
                  }),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          if (widget.loading && activities.isEmpty)
            const _ActivityLoadingTile()
          else if (widget.error != null)
            _ActivityErrorTile(message: widget.error!, onRetry: widget.onRetry)
          else if (activities.isEmpty)
            _EmptyState(
              icon: Icons.local_activity_outlined,
              title: 'Tiada aktiviti terdekat',
              message: _lokalitiId > 0
                  ? 'Tiada aktiviti terdekat bagi $_activeLokalitiLabel dalam 7 hari akan datang.'
                  : 'Aktiviti pertubuhan anda dan pertubuhan induk dalam 7 hari akan datang akan dipaparkan di sini.',
            )
          else ...[
            for (final activity in visible) ...[
              _ActivityCard(
                activity: activity,
                onTap: () => widget.onOpen(activity),
              ),
              const SizedBox(height: 10),
            ],
            if (!_expanded && activities.length > 3)
              _ShowMoreLink(
                label: 'Papar 5 aktiviti terkini',
                onTap: () => setState(() => _expanded = true),
              ),
          ],
        ],
      ),
    );
  }
}

class _ShowMoreLink extends StatelessWidget {
  const _ShowMoreLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(99),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: T.label.copyWith(
                    fontSize: 11.5,
                    color: AppColors.brandDeep,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.expand_more_rounded,
                  size: 16,
                  color: AppColors.brandDeep,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ActivityList extends StatefulWidget {
  const _ActivityList({required this.activities, required this.onOpen});

  final List<ActivityInfo> activities;
  final ValueChanged<ActivityInfo> onOpen;

  @override
  State<_ActivityList> createState() => _ActivityListState();
}

class _ActivityListState extends State<_ActivityList> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final activities = widget.activities;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final activity in activities.take(_expanded ? 5 : 3)) ...[
          _ActivityCard(
            activity: activity,
            onTap: () => widget.onOpen(activity),
          ),
          const SizedBox(height: 10),
        ],
        if (!_expanded && activities.length > 3)
          _ShowMoreLink(
            label: 'Papar 5 aktiviti terkini',
            onTap: () => setState(() => _expanded = true),
          ),
      ],
    );
  }
}

class _ActivityLoadingTile extends StatelessWidget {
  const _ActivityLoadingTile();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 30),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: const Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2.2),
        ),
      ),
    );
  }
}

class _ActivityErrorTile extends StatelessWidget {
  const _ActivityErrorTile({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 16,
                color: AppColors.danger,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: T.bodySm.copyWith(
                    fontSize: 11.5,
                    height: 1.45,
                    color: AppColors.inkSoft,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          GhostButton(
            label: 'Cuba lagi',
            icon: Icons.refresh_rounded,
            small: true,
            onTap: onRetry,
          ),
        ],
      ),
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({required this.activity, required this.onTap});

  final ActivityInfo activity;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final daysToStart = activity.daysToStart;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.line),
            boxShadow: AppShadows.card,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppColors.brandSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.local_activity_rounded,
                      size: 17,
                      color: AppColors.brandDeep,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _shortName(activity.name, limit: 25),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: T.h3.copyWith(fontSize: 13, height: 1.35),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ActivityStatusChip(status: activity.status),
                ],
              ),
              const SizedBox(height: 9),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.calendar_today_rounded,
                      size: 12,
                      color: AppColors.faint,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      activity.fullScheduleLabel,
                      maxLines: 2,
                      style: T.bodySm.copyWith(fontSize: 11, height: 1.4),
                    ),
                  ),
                  if (daysToStart != null && daysToStart >= 0) ...[
                    const SizedBox(width: 6),
                    StatusChip(
                      label: daysToStart == 0
                          ? 'Hari ini'
                          : '$daysToStart hari lagi',
                      tone: daysToStart < 3
                          ? StatusTone.danger
                          : StatusTone.neutral,
                      showDot: daysToStart < 3,
                      blinkDot: daysToStart < 3,
                      fontSize: 9,
                    ),
                  ],
                ],
              ),
              if (activity.venue.isNotEmpty) ...[
                const SizedBox(height: 5),
                Row(
                  children: [
                    const Icon(
                      Icons.place_outlined,
                      size: 13,
                      color: AppColors.faint,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        activity.venue,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.bodySm.copyWith(fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    activity.refNo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.bodySm.copyWith(
                      fontSize: 10.5,
                      color: AppColors.faint,
                    ),
                  ),
                  if (activity.type.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    StatusChip(
                      label: activity.typeIso.isNotEmpty
                          ? activity.typeIso
                          : _shortName(activity.type, limit: 20),
                      tone: StatusTone.brand,
                      showDot: false,
                    ),
                  ],
                  const Spacer(),
                  const SizedBox(width: 8),
                  if (activity.attended) ...[
                    const Icon(
                      Icons.check_circle_rounded,
                      size: 13,
                      color: AppColors.success,
                    ),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    '${activity.hadir} hadir',
                    style: T.label.copyWith(
                      fontSize: 11,
                      color: AppColors.inkSoft,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AduanTab extends StatefulWidget {
  const _AduanTab({
    required this.complaints,
    required this.loading,
    this.initialOpenOnly = false,
  });

  final List<Complaint> complaints;
  final bool loading;
  final bool initialOpenOnly;

  @override
  State<_AduanTab> createState() => _AduanTabState();
}

class _AduanTabState extends State<_AduanTab> {
  late bool _openOnly;

  @override
  void initState() {
    super.initState();
    _openOnly = widget.initialOpenOnly;
  }

  void _newComplaint(BuildContext context) {
    var type = 'TERBUKA';
    var priority = 'Sederhana';
    showAppDialog<void>(
      context,
      title: 'Aduan Baharu',
      subtitle: 'Aduan akan didaftarkan atas nama anda.',
      width: 540,
      actions: [
        GhostButton(label: 'Batal', onTap: () => Navigator.of(context).pop()),
        PrimaryButton(
          label: 'Hantar Aduan',
          icon: Icons.send_rounded,
          onTap: () {
            Navigator.of(context).pop();
            showAppSnack(
              context,
              'Aduan dihantar dan akan ditugaskan kepada urus setia.',
            );
          },
        ),
      ],
      child: StatefulBuilder(
        builder: (dialogContext, setState) => Column(
          children: [
            AppTextField(
              label: 'Tajuk aduan',
              hint: 'Ringkasan ringkas aduan',
              controller: TextEditingController(),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Kategori',
                        style: T.label.copyWith(
                          fontSize: 12,
                          color: AppColors.inkSoft,
                        ),
                      ),
                      const SizedBox(height: 8),
                      AppDropdown(
                        value: type,
                        width: double.infinity,
                        items: const [
                          'TERBUKA',
                          'SYSTEM',
                          'DISPLIN',
                          'ORGANISASI',
                        ],
                        onChanged: (v) => setState(() => type = v ?? type),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Keutamaan',
                        style: T.label.copyWith(
                          fontSize: 12,
                          color: AppColors.inkSoft,
                        ),
                      ),
                      const SizedBox(height: 8),
                      AppDropdown(
                        value: priority,
                        width: double.infinity,
                        items: const ['Rendah', 'Sederhana', 'Tinggi'],
                        onChanged: (v) =>
                            setState(() => priority = v ?? priority),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            AppTextField(
              label: 'Butiran aduan',
              hint: 'Terangkan isu dengan jelas...',
              maxLines: 4,
              controller: TextEditingController(),
            ),
            const SizedBox(height: 14),
            const InfoBanner(
              text: 'Urus setia akan menghubungi anda dalam tempoh 3 hari bekerja.',
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final complaints = _openOnly
        ? widget.complaints
              .where((complaint) => complaint.status != 'Selesai')
              .toList(growable: false)
        : widget.complaints;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'ADUAN SAYA',
                  style: T.micro.copyWith(
                    fontSize: 10,
                    letterSpacing: 1.1,
                    color: AppColors.ink,
                  ),
                ),
              ),
              PrimaryButton(
                label: 'ADUAN',
                icon: Icons.add_rounded,
                small: true,
                onTap: () => _newComplaint(context),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _MobileFilterBar(
            options: [
              _MobileFilterOption(
                label: 'Semua',
                selected: !_openOnly,
                onTap: () => setState(() => _openOnly = false),
              ),
              _MobileFilterOption(
                label: 'Dalam Tindakan',
                selected: _openOnly,
                onTap: () => setState(() => _openOnly = true),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (widget.loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 30),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                ),
              ),
            )
          else if (complaints.isEmpty)
            _EmptyState(
              icon: Icons.support_agent_outlined,
              title: _openOnly
                  ? 'Tiada aduan dalam tindakan'
                  : 'Tiada aduan direkod',
              message: _openOnly
                  ? 'Aduan yang telah selesai tidak dipaparkan di bawah tapisan ini.'
                  : 'Aduan yang anda hantar akan dipaparkan di sini.',
            )
          else
            _ComplaintList(complaints: complaints),
        ],
      ),
    );
  }
}

class _ComplaintList extends StatefulWidget {
  const _ComplaintList({required this.complaints});

  final List<Complaint> complaints;

  @override
  State<_ComplaintList> createState() => _ComplaintListState();
}

class _ComplaintListState extends State<_ComplaintList> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final complaints = widget.complaints;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final complaint in complaints.take(_expanded ? 5 : 3)) ...[
          _ComplaintCard(complaint: complaint),
          const SizedBox(height: 10),
        ],
        if (!_expanded && complaints.length > 3)
          _ShowMoreLink(
            label: 'Papar 5 aduan terkini',
            onTap: () => setState(() => _expanded = true),
          ),
      ],
    );
  }
}

class _ComplaintCard extends StatelessWidget {
  const _ComplaintCard({required this.complaint});

  final Complaint complaint;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        if (complaint.id <= 0) {
          showAppSnack(
            context,
            'Butiran aduan tidak tersedia untuk rekod demo.',
          );
          return;
        }
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => AduanMobilePage(complaintId: complaint.id),
          ),
        );
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.line),
          boxShadow: AppShadows.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    complaint.ref,
                    style: T.micro.copyWith(fontSize: 9, letterSpacing: 0.8),
                  ),
                ),
                StatusChip(label: complaint.status),
              ],
            ),
            const SizedBox(height: 7),
            Text(
              complaint.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: T.h3.copyWith(fontSize: 13, height: 1.35),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.schedule_rounded,
                      size: 12,
                      color: AppColors.faint,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      complaint.date,
                      style: T.bodySm.copyWith(fontSize: 11),
                    ),
                  ],
                ),
                StatusChip(label: complaint.priority, showDot: false),
                if (complaint.daysInSystem != null)
                  StatusChip(
                    label: '${complaint.daysInSystem} hari di dalam sistem',
                    tone: complaint.daysInSystem! > 3
                        ? StatusTone.danger
                        : StatusTone.neutral,
                    showDot: complaint.daysInSystem! > 3,
                    blinkDot: complaint.daysInSystem! > 3,
                    fontSize: 9,
                  ),
                StatusChip(
                  label: complaint.type,
                  tone: aduanTypeTone(complaint.type),
                  showDot: false,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shared bits
// ---------------------------------------------------------------------------

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, this.action, this.onAction});

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: T.micro.copyWith(
              fontSize: 10,
              letterSpacing: 1.1,
              color: AppColors.ink,
            ),
          ),
        ),
        if (onAction != null)
          InkWell(
            onTap: onAction,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
              child: Row(
                children: [
                  Text(
                    action ?? '',
                    style: T.label.copyWith(
                      fontSize: 11,
                      color: AppColors.brandDeep,
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 15,
                    color: AppColors.brandDeep,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line, style: BorderStyle.solid),
      ),
      child: Column(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.bg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: AppColors.faint),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: T.h3.copyWith(fontSize: 12.5),
          ),
          const SizedBox(height: 4),
          Text(
            message,
            textAlign: TextAlign.center,
            style: T.bodySm.copyWith(fontSize: 11, height: 1.45),
          ),
        ],
      ),
    );
  }
}

class _ChangeLokalitiForm extends StatefulWidget {
  const _ChangeLokalitiForm({
    super.key,
    required this.userId,
    required this.currentName,
    this.currents = const [],
  });

  final int userId;
  final String currentName;
  final List<LokalitiMembership> currents;

  @override
  State<_ChangeLokalitiForm> createState() => _ChangeLokalitiFormState();
}

class _ChangeLokalitiFormState extends State<_ChangeLokalitiForm> {
  static const _levels = ['NASIONAL', 'NEGERI', 'KAWASAN', 'CAWANGAN'];

  final _password = TextEditingController();
  final _excuse = TextEditingController();
  List<LokalitiInfo>? _options;
  String? _loadError;
  final Map<String, String?> _selected = {};
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    for (final item in widget.currents) {
      final level = item.typeName.toUpperCase();
      if (_levels.contains(level) && !_selected.containsKey(level)) {
        _selected[level] = '${item.id}';
      }
    }
    _loadOptions();
  }

  int? _currentIdFor(String level) {
    for (final item in widget.currents) {
      if (item.typeName.toUpperCase() == level) return item.id;
    }
    return null;
  }

  List<int> get _changed {
    final ids = <int>[];
    for (final level in _levels) {
      final id = int.tryParse(_selected[level] ?? '') ?? 0;
      if (id > 0 && id != _currentIdFor(level)) ids.add(id);
    }
    return ids;
  }

  @override
  void dispose() {
    _password.dispose();
    _excuse.dispose();
    super.dispose();
  }

  Future<void> _loadOptions() async {
    try {
      final list = await Api.lokaliti();
      if (!mounted) return;
      setState(() => _options = list);
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadError = 'Senarai pertubuhan tidak dapat dimuatkan.');
    }
  }

  Future<void> submit() async {
    if (_busy) return;
    final errors = <String, String>{};
    final changed = _changed;
    if (_excuse.text.trim().isEmpty) {
      errors['excuse'] = 'Masukkan alasan pertukaran.';
    }
    if (_password.text.trim().isEmpty) {
      errors['password'] = 'Masukkan kata laluan anda.';
    }
    setState(() {
      _errors = errors;
      _error = changed.isEmpty
          ? 'Pilih pertubuhan baharu pada sekurang-kurangnya satu peringkat.'
          : null;
    });
    if (changed.isEmpty || errors.isNotEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
      _errors = const {};
    });
    try {
      final inserted = await Api.changeLokaliti(
        user: widget.userId,
        lokalitis: changed,
        excuse: _excuse.text.trim(),
        password: _password.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop(inserted);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error =
            error.errors['lokaliti'] ??
            (error.errors.isEmpty ? error.message : null);
        _errors = Map.of(error.errors)..remove('lokaliti');
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Ralat tidak dijangka. Sila cuba lagi.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final options = _options;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.bg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pertubuhan semasa',
                style: T.micro.copyWith(
                  fontSize: 8.5,
                  letterSpacing: 0.8,
                  color: AppColors.faint,
                ),
              ),
              const SizedBox(height: 5),
              if (widget.currents.isEmpty)
                Text(
                  widget.currentName,
                  style: T.label.copyWith(fontSize: 12.5, color: AppColors.ink),
                )
              else
                for (final item in widget.currents)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 1),
                          child: Icon(
                            Icons.location_on_outlined,
                            size: 13,
                            color: AppColors.faint,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            item.typeName.isEmpty
                                ? item.name
                                : '${item.name} · ${item.typeName}',
                            style: T.label.copyWith(
                              fontSize: 11.5,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (_error != null) ...[
          InfoBanner(
            text: _error!,
            icon: Icons.error_outline_rounded,
            tone: StatusTone.danger,
          ),
          const SizedBox(height: 14),
        ],
        if (options == null)
          if (_loadError == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else ...[
            Text(
              _loadError!,
              style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.danger),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: GhostButton(
                label: 'Cuba lagi',
                small: true,
                onTap: () {
                  setState(() => _loadError = null);
                  _loadOptions();
                },
              ),
            ),
          ]
        else ...[
          for (final level in _levels) ...[
            if (level != _levels.first) const SizedBox(height: 12),
            SearchPickerField(
              label: 'Pertubuhan $level baharu',
              hint: 'Pilih pertubuhan $level',
              searchHint: 'Cari pertubuhan...',
              value: _selected[level],
              options: [
                for (final item in options)
                  if (item.typeName.toUpperCase() == level)
                    PickerOption(
                      value: '${item.id}',
                      label: item.shortName,
                      detail: item.iso.isEmpty
                          ? item.typeName
                          : '${item.iso} · ${item.typeName}',
                    ),
              ],
              onChanged: (value) => setState(() {
                _selected[level] = value;
                _error = null;
              }),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            'Pertubuhan yang berbeza daripada pertubuhan semasa akan ditambah.',
            style: T.bodySm.copyWith(fontSize: 9.5, color: AppColors.faint),
          ),
        ],
        const SizedBox(height: 14),
        AppTextField(
          label: 'Alasan pertukaran',
          hint: 'Nyatakan sebab anda ingin bertukar pertubuhan',
          controller: _excuse,
          maxLines: 3,
          errorText: _errors['excuse'],
          onChanged: (_) {
            if (_errors.containsKey('excuse')) {
              setState(() => _errors = Map.of(_errors)..remove('excuse'));
            }
          },
        ),
        const SizedBox(height: 14),
        AppTextField(
          label: 'Kata laluan',
          hint: 'Kata laluan log masuk anda',
          controller: _password,
          obscure: true,
          errorText: _errors['password'],
          onChanged: (_) {
            if (_errors.containsKey('password')) {
              setState(() => _errors = Map.of(_errors)..remove('password'));
            }
          },
        ),
      ],
    );
  }
}
