import 'package:material_ui/material_ui.dart';

import '../../data/api.dart';
import '../../theme/app_theme.dart';
import '../../widgets/brand.dart';
import '../../widgets/common.dart';
import '../../widgets/member_avatar.dart';
import '../../utils/web_compat.dart';
import '../nav.dart';
import '../pages/aduan_form.dart';

class AppSidebar extends StatelessWidget {
  const AppSidebar({
    super.key,
    required this.current,
    required this.onSelect,
    this.drawer = false,
    this.onLogout,
  });

  final AppPage current;
  final ValueChanged<AppPage> onSelect;
  final bool drawer;
  final VoidCallback? onLogout;

  static const _navColors = {
    AppPage.utama: AppColors.brand,
    AppPage.pertubuhan: AppColors.violet,
    AppPage.keahlian: AppColors.info,
    AppPage.yuran: AppColors.teal,
    AppPage.mesyuarat: AppColors.sky,
    AppPage.aktiviti: AppColors.rose,
    AppPage.kewangan: AppColors.success,
    AppPage.aduan: AppColors.danger,
    AppPage.notifikasi: AppColors.warning,
    AppPage.tetapan: AppColors.warning,
  };

  @override
  Widget build(BuildContext context) {
    final management = AppSession.instance.user?.isTeamManagement ?? false;
    final pages = management
        ? sidebarPages
        : sidebarPages
              .where(
                (page) => page != AppPage.pertubuhan && page != AppPage.aduan,
              )
              .toList(growable: false);
    return Container(
      width: drawer ? 292 : 264,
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
              _brand(),
              const SizedBox(height: 26),
              Padding(
                padding: const EdgeInsets.fromLTRB(26, 0, 26, 10),
                child: Text(
                  'MENU UTAMA',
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
                    children: [for (final page in pages) _navItem(page)],
                  ),
                ),
              ),
              _userCard(),
              const SizedBox(height: 10),
              _utilityRow(context),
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

  Widget _brand() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: () => reloadPage(),
          behavior: HitTestBehavior.opaque,
          child: Row(
            children: [
              const LogoMark(size: 36, radius: 11),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Wordmark(size: 17, light: true, showMark: false),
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
    );
  }

  Widget _navItem(AppPage page) {
    final active = current == page;
    final color = _navColors[page] ?? AppColors.brand;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 3),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          hoverColor: Colors.white.withValues(alpha: 0.05),
          onTap: () => onSelect(page),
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
                    page.icon,
                    size: 17,
                    color: active ? Colors.white : color,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    page.label,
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

  Widget _userCard() {
    final user = AppSession.instance.user;
    final name = user?.name ?? 'Ahmad Faizal';
    final role = user?.typeLabel ?? 'Pentadbir';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: () => onSelect(AppPage.profil),
          behavior: HitTestBehavior.opaque,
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
                    name: name,
                    size: 33,
                    photoUrl: facePhotoUrl(
                      user?.id ?? 0,
                      user?.faceRegisteredAt,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.label.copyWith(
                          fontSize: 11.5,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Container(
                            width: 5,
                            height: 5,
                            decoration: const BoxDecoration(
                              color: Color(0xFF4ADE80),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            role,
                            style: T.bodySm.copyWith(
                              fontSize: 9.5,
                              color: Colors.white.withValues(alpha: 0.5),
                            ),
                          ),
                        ],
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
        ),
      ),
    );
  }

  Widget _utilityRow(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          Expanded(
            child: _utilityButton(
              icon: Icons.support_agent_rounded,
              label: 'Bantuan',
              tooltip: 'Bantuan urus setia',
              onTap: () async {
                final ref = await showNewComplaintDialog(
                  context,
                  live: AppSession.instance.isLive,
                  initialType: 'SYSTEM',
                );
                if (ref != null && context.mounted) {
                  showAppSnack(
                    context,
                    'Aduan $ref dihantar dan akan ditugaskan kepada urus setia.',
                  );
                }
              },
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
