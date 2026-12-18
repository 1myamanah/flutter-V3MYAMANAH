import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../data/api.dart';
import '../../theme/app_theme.dart';
import '../../widgets/activity_image.dart';
import '../../widgets/brand.dart';
import '../../widgets/common.dart';
import '../../widgets/map_embed.dart';
import '../../widgets/member_avatar.dart';
import '../../utils/web_compat.dart';

class LandingPanel extends StatefulWidget {
  const LandingPanel({
    super.key,
    this.showTopLogin = false,
    this.showLoginItem = false,
    this.onLogin,
  });

  final bool showTopLogin;
  final bool showLoginItem;
  final VoidCallback? onLogin;

  @override
  State<LandingPanel> createState() => _LandingPanelState();
}

class _LandingPanelState extends State<LandingPanel> {
  final _sectionKeys = List.generate(5, (_) => GlobalKey());
  final _scroll = ScrollController();
  int _selected = 0;
  ProjectInfo? _project;
  List<ActivityInfo> _programs = const [];
  bool _programsLoading = true;

  static const _menu = [
    'Utama',
    'Tentang Kami',
    'Keahlian',
    'Aktiviti',
    'Hubungi Kami',
  ];

  ProjectInfo get _org => _project ?? ProjectInfo.demo;

  @override
  void initState() {
    super.initState();
    _loadProject();
    _loadPrograms();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _toTop() {
    if (_selected != 0) setState(() => _selected = 0);
    if (!_scroll.hasClients) return;
    _scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 550),
      curve: Curves.easeInOutCubic,
    );
  }

  Future<void> _loadProject() async {
    try {
      final project = await Api.project();
      if (!mounted) return;
      setState(() => _project = project);
    } on ApiException {
      // Keep demo fallback when the API is unreachable.
    }
  }

  Future<void> _loadPrograms() async {
    try {
      final list = await Api.publicActivities();
      if (!mounted) return;
      setState(() {
        _programs = list.take(2).toList(growable: false);
        _programsLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _programsLoading = false);
    }
  }

  void _goTo(int index) {
    setState(() => _selected = index);
    final ctx = _sectionKeys[index].currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOutCubic,
        alignment: 0.0,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 680;
        return Stack(
          children: [
            const Positioned.fill(child: _LandingBackdrop()),
            SafeArea(
              child: Column(
                children: [
                  _topBar(showNav: !compact),
                  Expanded(
                    child: SingleChildScrollView(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(28, 10, 28, 48),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 880),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _hero(),
                              const SizedBox(height: 48),
                              _about(),
                              const SizedBox(height: 44),
                              _membership(),
                              const SizedBox(height: 44),
                              _activities(),
                              const SizedBox(height: 44),
                              _contact(),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              right: 20,
              bottom: 20,
              child: SafeArea(
                top: false,
                left: false,
                child: _BackToTopButton(onTap: _toTop),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _topBar({required bool showNav}) {
    return Padding(
      padding: showNav
          ? const EdgeInsets.fromLTRB(28, 22, 28, 8)
          : const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 560;
          final showEmail = constraints.maxWidth >= 1080;
          return Row(
            children: [
              Wordmark(size: compact ? 15 : 18),
              if (showNav) ...[
                const SizedBox(width: 26),
                Expanded(
                  child: _TopNav(
                    items: _menu,
                    selected: _selected,
                    onSelected: _goTo,
                    onLogin: widget.showLoginItem ? widget.onLogin : null,
                  ),
                ),
              ] else ...[
                const SizedBox(width: 6),
                Expanded(
                  child: _MenuSelect(
                    items: _menu,
                    selected: _selected,
                    onSelected: _goTo,
                  ),
                ),
                if (widget.showLoginItem) ...[
                  const SizedBox(width: 6),
                  _LoginCta(onTap: widget.onLogin!, compact: true),
                ],
              ],
              if (showNav && widget.showTopLogin) ...[
                const SizedBox(width: 8),
                GhostButton(
                  label: 'Log Masuk',
                  small: true,
                  icon: Icons.login_rounded,
                  onTap: widget.onLogin,
                ),
                if (!compact) const SizedBox(width: 10),
              ],
              if (showNav && !compact && showEmail)
                InkWell(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: _org.ownerEmail));
                    showAppSnack(context, 'E-mel urus setia disalin.');
                  },
                  borderRadius: BorderRadius.circular(99),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: AppColors.line),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: AppColors.success,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          _org.ownerEmail,
                          style: T.label.copyWith(
                            fontSize: 10.5,
                            color: AppColors.inkSoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _hero() {
    return Padding(
      key: _sectionKeys[0],
      padding: const EdgeInsets.only(top: 30),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 780;
          final copy = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(
                    color: AppColors.brand.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const LogoMark(size: 15),
                    const SizedBox(width: 7),
                    Text(
                      'PARTI AMANAH NEGARA',
                      style: T.micro.copyWith(
                        fontSize: 9,
                        color: AppColors.brandDeep,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Text(
                'Politik Rahmah,\nNegara Madani',
                style: T.hero.copyWith(
                  fontSize: wide ? 46 : 36,
                  letterSpacing: -1.6,
                ),
              ),
              const SizedBox(height: 14),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: Text(
                  'Platform pengurusan ahli yang menghubungkan pimpinan, pertubuhan dan '
                  'ahli MYAMANAH — telus, teratur dan berintegriti.',
                  style: T.body.copyWith(
                    fontSize: 13.5,
                    height: 1.65,
                    color: AppColors.inkSoft,
                  ),
                ),
              ),
              const SizedBox(height: 26),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  PrimaryButton(
                    label: 'Daftar sebagai ahli',
                    icon: Icons.arrow_forward_rounded,
                    onTap: () => openExternal('https://amanahnegara.my/daftar'),
                  ),
                  GhostButton(label: 'Kenali kami', onTap: () => _goTo(1)),
                ],
              ),
            ],
          );

          if (!wide) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                copy,
                const SizedBox(height: 26),
                const _HeroMedia(height: 250),
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: copy),
              const SizedBox(width: 30),
              const SizedBox(width: 320, child: _HeroMedia()),
            ],
          );
        },
      ),
    );
  }

  Widget _about() {
    return Column(
      key: _sectionKeys[1],
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeading(
          eyebrow: 'Tentang kami',
          title: 'Amanah untuk semua.',
          copy:
              'Parti Amanah Negara memperjuangkan politik rahmah — tegas pada prinsip, '
              'sederhana dalam pendekatan dan adil dalam pertimbangan.',
        ),
        const SizedBox(height: 22),
        const _AboutBanner(),
        const SizedBox(height: 14),
        const _PresidentWelcome(),
        const SizedBox(height: 26),
        const _SubHeading(
          eyebrow: 'Nilai teras',
          title: 'R–A–H–M–A–H',
          copy: 'Enam nilai yang membentuk cara kami berkhidmat kepada parti, negara dan rakyat.',
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 640 ? 3 : 2;
            final gap = 12.0;
            final width = (constraints.maxWidth - gap * (cols - 1)) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final value in _rahmahValues)
                  _RahmahTile(
                    width: width,
                    letter: value.$1,
                    name: value.$2,
                    copy: value.$3,
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 26),
        const _SubHeading(
          eyebrow: 'Prinsip perjuangan',
          title: 'Empat pendirian asas.',
          copy: 'Pendekatan kami berpaksi pada rahmah, maruah dan keadilan untuk seluruh rakyat.',
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 640 ? 2 : 1;
            final gap = 14.0;
            final width = (constraints.maxWidth - gap * (cols - 1)) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final principle in _principles)
                  _PrincipleCard(
                    width: width,
                    icon: principle.$1,
                    title: principle.$2,
                    points: principle.$3,
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 26),
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 720) {
              return const Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [_GoalCard(), SizedBox(height: 14), _AgendaCard()],
              );
            }
            return const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _GoalCard()),
                SizedBox(width: 14),
                Expanded(child: _AgendaCard()),
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        const _GlobalStanceCard(),
      ],
    );
  }

  Widget _membership() {
    return Container(
      key: _sectionKeys[2],
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.line),
        boxShadow: AppShadows.card,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 660;
          final details = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _Eyebrow('Keahlian'),
              const SizedBox(height: 10),
              Text(
                'Keahlian yang bermakna.',
                style: T.h2.copyWith(fontSize: 21),
              ),
              const SizedBox(height: 8),
              Text(
                'Kad keahlian digital, akses program pertubuhan dan kelayakan bantuan kebajikan.',
                style: T.bodySm.copyWith(fontSize: 12.5),
              ),
              const SizedBox(height: 16),
              const _CheckLine('Kad keahlian digital & portal ahli'),
              const _CheckLine('Akses penuh program pertubuhan'),
              const _CheckLine('Kelayakan bantuan kebajikan ahli'),
            ],
          );
          final price = Container(
            width: wide ? 220 : double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.brandTint,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.brand.withValues(alpha: 0.2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'YURAN TAHUNAN',
                  style: T.micro.copyWith(color: AppColors.brandDeep),
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'RM 5',
                      style: T.number.copyWith(
                        fontSize: 30,
                        color: AppColors.brandDeep,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5, left: 4),
                      child: Text(
                        '/ tahun',
                        style: T.bodySm.copyWith(
                          fontSize: 10.5,
                          color: AppColors.brandDeep,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Pendaftaran sekali: RM 5',
                  style: T.bodySm.copyWith(fontSize: 10.5),
                ),
                const SizedBox(height: 14),
                PrimaryButton(
                  label: 'Daftar sekarang',
                  small: true,
                  expand: true,
                  onTap: () => openExternal('https://amanahnegara.my/daftar'),
                ),
              ],
            ),
          );
          if (!wide) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [details, const SizedBox(height: 18), price],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: details),
              const SizedBox(width: 28),
              price,
            ],
          );
        },
      ),
    );
  }

  Widget _activities() {
    final cards = _programs
        .take(2)
        .map(
          (a) => _ActivityMiniCard(
            activity: a,
            onTap: () => _showActivity(a),
          ),
        )
        .toList(growable: false);
    return Column(
      key: _sectionKeys[3],
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeading(
          eyebrow: 'Aktiviti',
          title: 'Program terdekat.',
          copy: 'Sertai aktiviti komuniti yang dianjurkan bersama pertubuhan MYAMANAH.',
          trailing: LinkText(label: 'Semua aktiviti', onTap: () => _goTo(3)),
        ),
        const SizedBox(height: 18),
        if (_programsLoading)
          const _ProgramNotice(
            message: 'Memuatkan program terdekat...',
            loading: true,
          )
        else if (cards.isEmpty)
          const _ProgramNotice(message: 'Tiada program terdekat buat masa ini.')
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 640;
              if (!wide) {
                return Column(
                  children: [
                    for (var i = 0; i < cards.length; i++) ...[
                      if (i > 0) const SizedBox(height: 14),
                      cards[i],
                    ],
                  ],
                );
              }
              if (cards.length == 1) return cards.first;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: cards[0]),
                  const SizedBox(width: 14),
                  Expanded(child: cards[1]),
                ],
              );
            },
          ),
      ],
    );
  }

  Widget _contact() {
    return Container(
      key: _sectionKeys[4],
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(22),
        boxShadow: AppShadows.card,
      ),
      child: Stack(
        children: [
          Positioned(
            right: -60,
            bottom: -80,
            child: SizedBox(
              width: 260,
              height: 260,
              child: const LogoWatermark(color: Colors.white, opacity: 0.06),
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 760;
              final info = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'HUBUNGI KAMI',
                    style: T.micro.copyWith(color: AppColors.brand),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Perlu bantuan?',
                    style: T.h1.copyWith(color: Colors.white, fontSize: 22),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Hantar pertanyaan atau maklum balas anda. Urus setia negeri akan membalas dalam masa 24 jam pada hari bekerja.',
                    style: T.bodySm.copyWith(
                      fontSize: 12,
                      color: Colors.white.withValues(alpha: 0.7),
                    ),
                  ),
                  const SizedBox(height: 18),
                  _ContactRow(
                    icon: Icons.alternate_email_rounded,
                    text: _org.ownerEmail.isEmpty ? '—' : _org.ownerEmail,
                  ),
                  _ContactRow(
                    icon: Icons.call_outlined,
                    text: _org.ownerTel.isEmpty ? '—' : _org.ownerTel,
                  ),
                  _ContactRow(
                    icon: Icons.location_on_outlined,
                    text: _org.ownerAddress.isEmpty ? '—' : _org.ownerAddress,
                  ),
                  if (_org.ownerWeb.isNotEmpty)
                    _ContactRow(
                      icon: Icons.language_rounded,
                      text: _org.ownerWeb,
                    ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      GhostButton(
                        label: 'Daftar sebagai ahli',
                        small: true,
                        onTap: () =>
                            openExternal('https://amanahnegara.my/daftar'),
                      ),
                    ],
                  ),
                  if (_org.ownerAddress.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    addressMap(_org.ownerAddress),
                    const SizedBox(height: 8),
                    MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        onTap: () => openMaps(_org.ownerAddress),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.open_in_new_rounded,
                              size: 13,
                              color: AppColors.brand,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Buka di Google Maps',
                              style: T.label.copyWith(
                                fontSize: 11,
                                color: AppColors.brand,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              );
              final form = _SupportForm(onLogin: widget.onLogin);
              if (!wide) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [info, const SizedBox(height: 22), form],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: info),
                  const SizedBox(width: 28),
                  SizedBox(width: 380, child: form),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  void _showActivity(ActivityInfo activity) {
    showAppDialog<void>(
      context,
      title: activity.name,
      subtitle: activity.refNo,
      width: 480,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 128,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(14)),
            child: Stack(
              fit: StackFit.expand,
              children: [
                _activityImage(activity),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x1A0D1526), Color(0xB30D1526)],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      StatusChip(
                        label: activity.typeLabel,
                        tone: StatusTone.brand,
                      ),
                      const Spacer(),
                      Text(
                        _activityFeeLabel(activity),
                        style: T.h2.copyWith(color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          KeyValue(label: 'Tarikh', value: activity.scheduleLabel),
          KeyValue(label: 'Lokasi', value: _activityVenue(activity)),
          KeyValue(
            label: 'Peserta',
            value: '${activity.hadir} ahli direkodkan',
          ),
          const SizedBox(height: 8),
          InfoBanner(
            text: 'Pendaftaran dibuka kepada semua ahli MYAMANAH yang aktif.',
            icon: Icons.event_available_outlined,
            tone: StatusTone.info,
          ),
        ],
      ),
      actions: [
        PrimaryButton(
          label: 'Daftar minat',
          onTap: () {
            Navigator.of(context).pop();
            showAppSnack(
              context,
              'Minat penyertaan direkodkan. Urus setia akan menghubungi anda.',
            );
          },
        ),
      ],
    );
  }
}

Widget _activityImage(ActivityInfo activity) {
  final fallback = Image.asset(
    activityImageFor(activity.refNo),
    fit: BoxFit.cover,
  );
  if (activity.photo.isEmpty) return fallback;
  return Image.network(
    '$kApiBase/upload/activity/${activity.photo}',
    fit: BoxFit.cover,
    errorBuilder: (_, _, _) => fallback,
  );
}

String _activityVenue(ActivityInfo activity) {
  if (activity.venue.isNotEmpty) return activity.venue;
  return activity.lokalitiShortName.isEmpty
      ? '—'
      : activity.lokalitiShortName;
}

String _activityFeeLabel(ActivityInfo activity) {
  if (activity.fees <= 0) return 'Percuma';
  if (activity.fees == activity.fees.roundToDouble()) {
    return 'RM ${activity.fees.toStringAsFixed(0)}';
  }
  return activity.feesLabel;
}

String _activityDateShort(ActivityInfo activity) {
  return formatApiDate(
    activity.dateStart,
  ).replaceFirst(RegExp(r'\s\d{4}$'), '');
}

class _ProgramNotice extends StatelessWidget {
  const _ProgramNotice({required this.message, this.loading = false});

  final String message;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          if (loading)
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            const Icon(
              Icons.event_busy_rounded,
              size: 18,
              color: AppColors.faint,
            ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: T.bodySm.copyWith(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _BackToTopButton extends StatelessWidget {
  const _BackToTopButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Kembali ke atas',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFFFB35C), AppColors.brand],
              ),
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.85),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.brand.withValues(alpha: 0.35),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: const Icon(
              Icons.keyboard_arrow_up_rounded,
              size: 26,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

class _LandingBackdrop extends StatelessWidget {
  const _LandingBackdrop();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFCF8), Color(0xFFFFF3E1), Color(0xFFFFF8EE)],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -160,
            top: -100,
            child: Container(
              width: 480,
              height: 480,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.brand.withValues(alpha: 0.16),
                    AppColors.brand.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: -140,
            bottom: -160,
            child: Container(
              width: 520,
              height: 520,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFFFFC46B).withValues(alpha: 0.2),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            right: -120,
            bottom: 120,
            child: SizedBox(
              width: 420,
              height: 420,
              child: LogoWatermark(opacity: 0.05),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroMedia extends StatelessWidget {
  const _HeroMedia({this.height = 430});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        boxShadow: const [
          BoxShadow(
            color: Color(0x26101828),
            blurRadius: 34,
            offset: Offset(0, 18),
          ),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/login_hero.png', fit: BoxFit.cover),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x000D1526), Color(0xD10D1526)],
                stops: [0.42, 1],
              ),
            ),
          ),
          Positioned(
            top: 14,
            left: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: Color(0xFF4ADE80),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'KOMUNITI · MELAKA',
                    style: T.micro.copyWith(
                      fontSize: 7.5,
                      letterSpacing: 1.3,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 15,
            right: 15,
            bottom: 15,
            child: Row(
              children: [
                const MemberAvatar(name: 'Mohamad Sabu', size: 42, ring: true),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Mohamad Sabu',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.label.copyWith(
                          fontSize: 12.5,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Presiden Parti Amanah Negara',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.bodySm.copyWith(
                          fontSize: 10,
                          color: Colors.white.withValues(alpha: 0.65),
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.verified_rounded,
                  size: 18,
                  color: AppColors.brand,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.eyebrow,
    required this.title,
    this.copy,
    this.trailing,
  });

  final String eyebrow;
  final String title;
  final String? copy;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eyebrow.toUpperCase(),
                style: T.micro.copyWith(color: AppColors.brandDeep),
              ),
              const SizedBox(height: 8),
              Text(title, style: T.h1.copyWith(fontSize: 24)),
              if (copy != null) ...[
                const SizedBox(height: 6),
                Text(copy!, style: T.bodySm.copyWith(fontSize: 12)),
              ],
            ],
          ),
        ),
        if (trailing != null)
          Padding(padding: const EdgeInsets.only(bottom: 3), child: trailing!),
      ],
    );
  }
}

/// President's welcome message shown at the top of the About section.
class _PresidentWelcome extends StatelessWidget {
  const _PresidentWelcome();

  @override
  Widget build(BuildContext context) {
    const name = 'Mohamad Sabu';
    const role = 'Presiden Parti Amanah Negara';
    const message =
        'Assalamualaikum dan salam sejahtera. Terima kasih kerana bersama MYAMANAH. '
        'Perjuangan kami berpaksi pada Politik Rahmah — membawa kasih sayang, keadilan dan maruah '
        'kepada setiap rakyat demi membina Negara Madani yang aman, adil dan sejahtera. '
        'Setiap ahli adalah amanah; marilah kita berganding bahu berkhidmat kepada komuniti '
        'dengan penuh integriti. Bersama, kita lebih kuat.';

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.line),
        boxShadow: AppShadows.card,
      ),
      child: Stack(
        children: [
          Positioned(
            right: 6,
            top: 2,
            child: Icon(
              Icons.format_quote_rounded,
              size: 78,
              color: AppColors.brand.withValues(alpha: 0.1),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 560;
                    if (!wide) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              _avatar(48),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      style: T.h3.copyWith(fontSize: 14.5),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      role,
                                      style: T.bodySm.copyWith(
                                        fontSize: 10.5,
                                        color: AppColors.brandDeep,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          _quote(message),
                        ],
                      );
                    }
                    return IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            width: 150,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _avatar(80),
                                const SizedBox(height: 12),
                                Text(
                                  name,
                                  textAlign: TextAlign.center,
                                  style: T.h3.copyWith(fontSize: 15),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  role,
                                  textAlign: TextAlign.center,
                                  style: T.bodySm.copyWith(
                                    fontSize: 10.5,
                                    color: AppColors.brandDeep,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 22),
                          Container(width: 1, color: AppColors.line),
                          const SizedBox(width: 22),
                          Expanded(child: _quote(message)),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 18),
                const _MottoBanner(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _avatar(double size) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: const BoxDecoration(
        color: AppColors.brandSoft,
        shape: BoxShape.circle,
      ),
      child: MemberAvatar(name: 'Mohamad Sabu', size: size),
    );
  }

  Widget _quote(String message) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'UCAPAN ALUAN',
          style: T.micro.copyWith(color: AppColors.brandDeep),
        ),
        const SizedBox(height: 10),
        Text(
          '“$message”',
          style: T.body.copyWith(
            fontSize: 13.5,
            height: 1.7,
            fontStyle: FontStyle.italic,
            color: AppColors.inkSoft,
          ),
        ),
      ],
    );
  }
}

/// Party motto lockup shown beneath the president's welcome message.
class _MottoBanner extends StatelessWidget {
  const _MottoBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: AppColors.brandTint,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.brand.withValues(alpha: 0.25)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 380;
          final size = compact ? 44.0 : 54.0;
          return Row(
            children: [
              Image.asset(
                'assets/images/logo_amanah_src.png',
                width: size,
                height: size,
                fit: BoxFit.contain,
              ),
              SizedBox(width: compact ? 10 : 14),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Politik Rahmah, Negara Madani',
                    maxLines: 1,
                    softWrap: false,
                    style: T.h1.copyWith(
                      fontSize: compact ? 17 : 20,
                      height: 1.18,
                      letterSpacing: -0.5,
                      color: AppColors.brandDeep,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Eyebrow extends StatelessWidget {
  const _Eyebrow(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: T.micro.copyWith(color: AppColors.brandDeep),
    );
  }
}

const _rahmahValues = <(String, String, String)>[
  (
    'R',
    'Rahmah',
    'Kasih sayang dan empati yang mendorong tindakan demi kebaikan orang lain.',
  ),
  (
    'A',
    'Amanah',
    'Jujur, bertanggungjawab dan berintegriti dalam memegang kuasa.',
  ),
  ('H', 'Hikmah', 'Bijaksana, rasional dan seimbang dalam membuat keputusan.'),
  (
    'M',
    'Muafakat',
    'Sepakat dan bekerjasama, mengutamakan kepentingan bersama.',
  ),
  (
    'A',
    'Adil',
    'Saksama, tidak berat sebelah dan meletakkan sesuatu pada tempatnya.',
  ),
  ('H', 'Hormat', 'Menghargai maruah, pandangan dan hak orang lain.'),
];

const _principles = <(IconData, String, List<String>)>[
  (
    Icons.favorite_border_rounded,
    'Rahmah Wasatiyyah',
    [
      'Islam sebagai rahmat untuk seluruh alam.',
      'Tegas pada prinsip, sederhana dalam pendekatan.',
      'Menolak fahaman melampau dan ekstremisme.',
    ],
  ),
  (
    Icons.flag_outlined,
    'Melayu Bermaruah',
    [
      'Bangsa berilmu, berintegriti dan berdaya saing.',
      'Pembelaan hak secara bermaruah dan berperlembagaan.',
      'Keadilan dan kesejahteraan untuk semua.',
    ],
  ),
  (
    Icons.account_balance_outlined,
    'Negara Madani & Demokrasi',
    [
      'Kestabilan politik dan reformasi institusi.',
      'Ekonomi inklusif serta pembasmian kemiskinan.',
      'Perpaduan nasional dalam masyarakat majmuk.',
    ],
  ),
  (
    Icons.groups_outlined,
    'Rakyat & Keadilan Sosial',
    [
      'Setiap dasar berpaksikan kesejahteraan rakyat.',
      'Peluang adil dan agihan sumber yang saksama.',
      'Pendidikan, kesihatan dan pekerjaan bermaruah.',
    ],
  ),
];

const _goals = <String>[
  'Memartabatkan Islam sebagai dasar perjuangan.',
  'Membina negara dan masyarakat madani — Islam sebagai rahmat untuk semua.',
  'Tadbir urus baik: amanah, keadilan, kesaksamaan, kecekapan dan ketelusan.',
  'Pendekatan berhikmah dan wasatiyyah dalam kerangka Perlembagaan Persekutuan.',
  'Wadah perjuangan inklusif merentasi kaum, budaya dan agama.',
  'Menghormati Perlembagaan, kebebasan asasi dan kedaulatan undang-undang.',
];

const _agenda = <String>[
  'Memperkukuh kestabilan politik negara.',
  'Reformasi institusi dan tadbir urus.',
  'Pemulihan dan pengukuhan ekonomi negara.',
  'Pembasmian kemiskinan dan pembangunan inklusif.',
  'Mengurangkan beban kos sara hidup.',
  'Memperkukuh perpaduan nasional.',
  'Memperkasa peranan Malaysia di persada antarabangsa.',
  'Memperkukuh pendidikan dan generasi masa depan.',
  'Pembangunan berteraskan nilai dan integriti.',
];

const _stances = <(IconData, String)>[
  (Icons.public_rounded, 'Solidariti terhadap Palestin'),
  (Icons.gavel_rounded, 'Menentang penindasan global'),
  (Icons.volunteer_activism_outlined, 'Diplomasi kemanusiaan'),
  (Icons.travel_explore, 'Malaysia di pentas antarabangsa'),
  (Icons.handshake_outlined, 'Kerjasama global untuk keamanan'),
];

/// Full-width community photo carrying the official party mark.
class _AboutBanner extends StatelessWidget {
  const _AboutBanner();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 560;
        return Container(
          height: compact ? 185 : 230,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.line),
            boxShadow: AppShadows.card,
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                'assets/images/tentang_banner.png',
                fit: BoxFit.cover,
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [Color(0xE63A1E00), Color(0x003A1E00)],
                    stops: [0.0, 0.68],
                  ),
                ),
              ),
              Positioned(
                left: compact ? 14 : 20,
                right: compact ? 14 : 20,
                bottom: compact ? 13 : 17,
                child: Row(
                  children: [
                    Container(
                      width: compact ? 38 : 44,
                      height: compact ? 38 : 44,
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Image.asset(
                        'assets/images/logo_amanah_src.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'PARTI AMANAH NEGARA',
                            style: T.micro.copyWith(
                              fontSize: 8.5,
                              color: Colors.white.withValues(alpha: 0.8),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Bersama rakyat, membina negara madani.',
                            style: T.h3.copyWith(
                              fontSize: compact ? 14.5 : 18,
                              height: 1.25,
                              color: Colors.white,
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
      },
    );
  }
}

class _SubHeading extends StatelessWidget {
  const _SubHeading({
    required this.eyebrow,
    required this.title,
    required this.copy,
  });

  final String eyebrow;
  final String title;
  final String copy;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Eyebrow(eyebrow),
        const SizedBox(height: 8),
        Text(title, style: T.h2.copyWith(fontSize: 19)),
        const SizedBox(height: 6),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Text(
            copy,
            style: T.bodySm.copyWith(fontSize: 12, height: 1.55),
          ),
        ),
      ],
    );
  }
}

class _RahmahTile extends StatelessWidget {
  const _RahmahTile({
    required this.width,
    required this.letter,
    required this.name,
    required this.copy,
  });

  final double width;
  final String letter;
  final String name;
  final String copy;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(14),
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
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: AppColors.brandSoft,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  letter,
                  style: T.h3.copyWith(
                    fontSize: 14,
                    color: AppColors.brandDeep,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(child: Text(name, style: T.h3.copyWith(fontSize: 13.5))),
            ],
          ),
          const SizedBox(height: 9),
          Text(copy, style: T.bodySm.copyWith(fontSize: 10.5, height: 1.55)),
        ],
      ),
    );
  }
}

class _PrincipleCard extends StatelessWidget {
  const _PrincipleCard({
    required this.width,
    required this.icon,
    required this.title,
    required this.points,
  });

  final double width;
  final IconData icon;
  final String title;
  final List<String> points;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.brandSoft,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 18, color: AppColors.brandDeep),
              ),
              const SizedBox(width: 11),
              Expanded(child: Text(title, style: T.h3.copyWith(fontSize: 14))),
            ],
          ),
          const SizedBox(height: 12),
          for (final point in points) _CheckLine(point),
        ],
      ),
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Eyebrow('Matlamat penubuhan'),
          const SizedBox(height: 8),
          Text('Enam matlamat perjuangan.', style: T.h3.copyWith(fontSize: 15)),
          const SizedBox(height: 14),
          for (final (index, goal) in _goals.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: AppColors.brandSoft,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${index + 1}'.padLeft(2, '0'),
                      style: T.micro.copyWith(
                        fontSize: 8.5,
                        color: AppColors.brandDeep,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      goal,
                      style: T.bodySm.copyWith(fontSize: 10.8, height: 1.5),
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

class _AgendaCard extends StatelessWidget {
  const _AgendaCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.brandTint,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.brand.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Eyebrow('Agenda negara'),
          const SizedBox(height: 8),
          Text('Sembilan agenda utama.', style: T.h3.copyWith(fontSize: 15)),
          const SizedBox(height: 14),
          for (final (index, item) in _agenda.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.brand.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Text(
                      '${index + 1}',
                      style: T.micro.copyWith(
                        fontSize: 8.5,
                        color: AppColors.brandDeep,
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      item,
                      style: T.bodySm.copyWith(fontSize: 10.8, height: 1.5),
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

class _GlobalStanceCard extends StatelessWidget {
  const _GlobalStanceCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.brandTint,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.brand.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Eyebrow('Pendirian antarabangsa'),
          const SizedBox(height: 8),
          Text(
            'Malaysia di persada dunia.',
            style: T.h3.copyWith(fontSize: 15),
          ),
          const SizedBox(height: 6),
          Text(
            'Suara yang berprinsip, berlandaskan kemanusiaan dan keadilan sejagat.',
            style: T.bodySm.copyWith(fontSize: 12, height: 1.55),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (icon, label) in _stances)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 14, color: AppColors.brandDeep),
                      const SizedBox(width: 7),
                      Text(
                        label,
                        style: T.label.copyWith(
                          fontSize: 10.5,
                          color: AppColors.inkSoft,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CheckLine extends StatelessWidget {
  const _CheckLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        children: [
          Container(
            width: 18,
            height: 18,
            decoration: const BoxDecoration(
              color: AppColors.successSoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_rounded,
              size: 12,
              color: AppColors.success,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: T.label.copyWith(fontSize: 11.5, color: AppColors.inkSoft),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityMiniCard extends StatelessWidget {
  const _ActivityMiniCard({required this.activity, required this.onTap});

  final ActivityInfo activity;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.line),
          boxShadow: AppShadows.card,
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 96,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _activityImage(activity),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x260D1526), Color(0xA60D1526)],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(11),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.94),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            activity.typeIso.isNotEmpty
                                ? activity.typeIso
                                : activity.typeLabel,
                            style: T.label.copyWith(
                              fontSize: 9,
                              color: AppColors.brandDeep,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            _activityDateShort(activity),
                            style: T.label.copyWith(
                              fontSize: 9.5,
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
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    activity.name,
                    style: T.h3.copyWith(fontSize: 13.5),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 13,
                        color: AppColors.faint,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          _activityVenue(activity),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: T.bodySm.copyWith(fontSize: 10.5),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${activity.hadir} peserta',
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
          ],
        ),
      ),
    );
  }
}

class _SupportForm extends StatefulWidget {
  const _SupportForm({this.onLogin});

  final VoidCallback? onLogin;

  @override
  State<_SupportForm> createState() => _SupportFormState();
}

class _SupportFormState extends State<_SupportForm> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _messageCtrl = TextEditingController();
  bool _busy = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _messageCtrl.dispose();
    super.dispose();
  }

  bool _validEmail(String? value) {
    if (value == null || value.trim().isEmpty) return false;
    return RegExp(r'^[\w.+-]+@[\w-]+\.[\w.]+$').hasMatch(value.trim());
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await Api.support(
        name: _nameCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        message: _messageCtrl.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _busy = false;
        _sent = true;
      });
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
        _error = 'E-mel tidak dapat dihantar. Sila cuba lagi.';
      });
    }
  }

  void _reset() {
    for (final c in [_nameCtrl, _emailCtrl, _messageCtrl]) {
      c.clear();
    }
    setState(() {
      _sent = false;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: _sent ? _success() : Form(key: _formKey, child: _form()),
    );
  }

  Widget _success() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: AppColors.successSoft,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.mark_email_read_outlined,
            size: 22,
            color: AppColors.success,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'E-mel anda telah dihantar',
          style: T.h2.copyWith(fontSize: 16, color: AppColors.ink),
        ),
        const SizedBox(height: 6),
        Text(
          'Urus setia negeri akan membalas dalam masa 24 jam pada hari bekerja.',
          style: T.bodySm.copyWith(
            fontSize: 12,
            color: AppColors.muted,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 14),
        LinkText(label: 'Hantar mesej baharu', onTap: _reset),
      ],
    );
  }

  Widget _form() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Hubungi kami',
          style: T.h2.copyWith(fontSize: 16, color: AppColors.ink),
        ),
        const SizedBox(height: 4),
        Text(
          'Urus setia membalas dalam masa 24 jam pada hari bekerja.',
          style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.muted),
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Nama',
          hint: 'Nama penuh anda',
          controller: _nameCtrl,
          textInputAction: TextInputAction.next,
          validator: (value) => value == null || value.trim().isEmpty
              ? 'Masukkan nama anda.'
              : null,
        ),
        const SizedBox(height: 13),
        AppTextField(
          label: 'E-mel',
          hint: 'nama@e-mel.com',
          controller: _emailCtrl,
          prefixIcon: Icons.alternate_email_rounded,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          validator: (value) =>
              _validEmail(value) ? null : 'Masukkan alamat e-mel yang sah.',
        ),
        const SizedBox(height: 13),
        AppTextField(
          label: 'Mesej',
          hint: 'Tulis mesej anda di sini...',
          controller: _messageCtrl,
          maxLines: 4,
          textInputAction: TextInputAction.newline,
          validator: (value) => value == null || value.trim().isEmpty
              ? 'Masukkan mesej anda.'
              : null,
        ),
        if (_error != null) ...[
          const SizedBox(height: 13),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            decoration: BoxDecoration(
              color: AppColors.dangerSoft,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: AppColors.danger.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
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
                    _error!,
                    style: T.bodySm.copyWith(
                      fontSize: 11.5,
                      color: AppColors.danger,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        PrimaryButton(
          label: 'Hantar e-mel',
          icon: Icons.send_rounded,
          expand: true,
          busy: _busy,
          onTap: _submit,
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          decoration: BoxDecoration(
            color: AppColors.brandTint,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.verified_user_outlined,
                size: 15,
                color: AppColors.brandDeep,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: RichText(
                  text: TextSpan(
                    style: T.bodySm.copyWith(
                      fontSize: 11,
                      color: AppColors.inkSoft,
                      height: 1.45,
                    ),
                    children: [
                      const TextSpan(text: 'Ahli MYAMANAH? '),
                      if (widget.onLogin != null)
                        WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: LinkText(
                            label: 'Log masuk',
                            onTap: widget.onLogin,
                          ),
                        )
                      else
                        const TextSpan(text: 'Log masuk'),
                      const TextSpan(text: ' untuk mencipta aduan rasmi.'),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 14, color: AppColors.brand),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: T.label.copyWith(
                fontSize: 11.5,
                color: Colors.white.withValues(alpha: 0.85),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoginCta extends StatelessWidget {
  const _LoginCta({required this.onTap, this.compact = false});

  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(99),
        child: Container(
          height: compact ? 36 : 38,
          padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 13),
          decoration: BoxDecoration(
            color: AppColors.brand,
            borderRadius: BorderRadius.circular(99),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33F7921F),
                blurRadius: 14,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.login_rounded,
                size: compact ? 12 : 13,
                color: Colors.white,
              ),
              SizedBox(width: compact ? 5 : 6),
              Text(
                'LOGIN AHLI',
                style: T.micro.copyWith(
                  fontSize: compact ? 7.5 : 8,
                  letterSpacing: compact ? 0.8 : 1.1,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuSelect extends StatelessWidget {
  const _MenuSelect({
    required this.items,
    required this.selected,
    required this.onSelected,
  });

  final List<String> items;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<int>(
      tooltip: 'Menu',
      initialValue: selected,
      onSelected: onSelected,
      position: PopupMenuPosition.under,
      color: Colors.white,
      elevation: 8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      itemBuilder: (context) => [
        for (var i = 0; i < items.length; i++)
          PopupMenuItem<int>(
            value: i,
            child: Row(
              children: [
                SizedBox(
                  width: 18,
                  child: i == selected
                      ? const Icon(
                          Icons.check_rounded,
                          size: 15,
                          color: AppColors.brand,
                        )
                      : null,
                ),
                const SizedBox(width: 8),
                Text(
                  items[i],
                  style: T.label.copyWith(
                    fontSize: 12.5,
                    color: i == selected
                        ? AppColors.brandDeep
                        : AppColors.inkSoft,
                    fontWeight: i == selected
                        ? FontWeight.w600
                        : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
      ],
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.82),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.menu_rounded,
              size: 14,
              color: AppColors.brandDeep,
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                items[selected].toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: T.micro.copyWith(
                  fontSize: 8.5,
                  letterSpacing: 0.9,
                  color: AppColors.ink,
                ),
              ),
            ),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 16,
              color: AppColors.muted,
            ),
          ],
        ),
      ),
    );
  }
}

class _TopNav extends StatelessWidget {
  const _TopNav({
    required this.items,
    required this.selected,
    required this.onSelected,
    this.onLogin,
  });

  final List<String> items;
  final int selected;
  final ValueChanged<int> onSelected;
  final VoidCallback? onLogin;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < items.length; i++)
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: () => onSelected(i),
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        items[i].toUpperCase(),
                        style: T.micro.copyWith(
                          fontSize: 9,
                          letterSpacing: 1.1,
                          color: selected == i
                              ? AppColors.brandDeep
                              : AppColors.muted,
                        ),
                      ),
                      const SizedBox(height: 5),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        height: 2.5,
                        width: selected == i ? 18 : 0,
                        decoration: BoxDecoration(
                          color: AppColors.brand,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (onLogin != null) ...[
            const SizedBox(width: 6),
            Padding(
              padding: const EdgeInsets.only(left: 10),
              child: _LoginCta(onTap: onLogin!),
            ),
          ],
        ],
      ),
    );
  }
}
