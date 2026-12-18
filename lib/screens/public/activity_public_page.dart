import 'package:material_ui/material_ui.dart';

import '../../data/api.dart';
import '../../theme/app_theme.dart';
import '../../utils/web_compat.dart';
import '../../widgets/activity_status.dart';
import '../../widgets/brand.dart';
import '../../widgets/common.dart';
import '../auth/login_page.dart';

class ActivityPublicPage extends StatefulWidget {
  const ActivityPublicPage({super.key, required this.refNo});

  final String refNo;

  @override
  State<ActivityPublicPage> createState() => _ActivityPublicPageState();
}

class _ActivityPublicPageState extends State<ActivityPublicPage> {
  ActivityInfo? _activity;
  ProjectInfo? _project;
  String? _loadError;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final results = await Future.wait([
        Api.publicActivity(widget.refNo),
        Api.project().catchError((_) => ProjectInfo.demo),
      ]);
      if (!mounted) return;
      setState(() {
        _activity = results[0] as ActivityInfo;
        _project = results[1] as ProjectInfo;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadError = 'Tidak dapat memuatkan maklumat aktiviti. Sila cuba lagi.';
        _loading = false;
      });
    }
  }

  void _openPortal() {
    Navigator.of(context)
        .pushReplacement(MaterialPageRoute(builder: (_) => const LoginPage()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: _loading
                  ? const SizedBox(
                      height: 420,
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AppColors.brand,
                        ),
                      ),
                    )
                  : _loadError != null
                  ? _errorView()
                  : _content(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Row(
      children: [
        const Wordmark(size: 16),
        const Spacer(),
        GhostButton(label: 'Log Masuk', small: true, onTap: _openPortal),
      ],
    );
  }

  Widget _errorView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _header(),
        const SizedBox(height: 32),
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: AppColors.dangerSoft,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(
            Icons.link_off_rounded,
            color: AppColors.danger,
            size: 26,
          ),
        ),
        const SizedBox(height: 16),
        Text('Pautan tidak ditemui', style: T.display.copyWith(fontSize: 24)),
        const SizedBox(height: 8),
        Text(
          _loadError!,
          style: T.bodySm.copyWith(fontSize: 12.5, height: 1.55),
        ),
        const SizedBox(height: 20),
        PrimaryButton(
          label: 'Kembali ke portal',
          icon: Icons.home_rounded,
          onTap: _openPortal,
        ),
      ],
    );
  }

  Widget _content() {
    final activity = _activity!;
    final project = _project ?? ProjectInfo.demo;
    final mobile = Breakpoints.mobile(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(),
        const SizedBox(height: 20),
        _hero(activity, mobile: mobile),
        const SizedBox(height: 16),
        _details(activity),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: AppColors.line),
            boxShadow: AppShadows.card,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                project.ownerName.isEmpty
                    ? 'MYAMANAH'
                    : project.ownerName.toUpperCase(),
                textAlign: TextAlign.center,
                style: T.micro.copyWith(fontSize: 9.5),
              ),
              const SizedBox(height: 6),
              Text(
                'Dijana oleh portal MYAMANAH',
                textAlign: TextAlign.center,
                style: T.bodySm.copyWith(fontSize: 11, color: AppColors.faint),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _hero(ActivityInfo activity, {required bool mobile}) {
    final photo = activity.photo.trim();
    final fallback = Image.asset(
      'assets/images/aktiviti_default_banner.jpg',
      fit: BoxFit.cover,
    );
    final image = photo.isEmpty
        ? fallback
        : Image.network(
            '$kApiBase/upload/activity/$photo',
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => fallback,
          );
    final days = activity.daysToStart;
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: SizedBox(
        height: mobile ? 230 : 280,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            image,
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x1A000000),
                    Color(0x0D000000),
                    Color(0xCC000000),
                  ],
                  stops: [0, 0.45, 1],
                ),
              ),
            ),
            Positioned(
              left: 18,
              right: 18,
              bottom: 18,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'JEMPUTAN ${activity.typeLabel.isEmpty ? 'AKTIVITI' : activity.typeLabel.toUpperCase()}',
                    style: T.micro.copyWith(
                      fontSize: 8.5,
                      color: const Color(0xCCFFFFFF),
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    activity.name,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: T.display.copyWith(
                      fontSize: mobile ? 21 : 26,
                      color: Colors.white,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ActivityStatusChip(status: activity.status),
                      if (activity.typeLabel.isNotEmpty)
                        StatusChip(
                          label: activity.typeLabel,
                          tone: StatusTone.brand,
                        ),
                      if (days != null && days >= 0)
                        StatusChip(
                          label: days == 0 ? 'Hari ini' : '$days hari lagi',
                          tone: days < 3 ? StatusTone.danger : StatusTone.info,
                          showDot: days < 3,
                          fontSize: 9,
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    activity.refNo,
                    style: T.label.copyWith(
                      fontSize: 11,
                      color: const Color(0xB3FFFFFF),
                      letterSpacing: 1.0,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _details(ActivityInfo activity) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.line),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('MAKLUMAT AKTIVITI', style: T.micro),
          const SizedBox(height: 14),
          _infoRow(
            Icons.event_rounded,
            'Tarikh & masa',
            activity.fullScheduleLabel,
          ),
          _infoRow(
            Icons.place_outlined,
            'Tempat',
            activity.venue.trim().isEmpty
                ? 'Akan dimaklumkan'
                : activity.venue.trim(),
          ),
          if (activity.gmap.trim().isNotEmpty)
            _infoRow(
              Icons.map_outlined,
              'Google Maps',
              activity.gmap.trim(),
              valueWidget: InkWell(
                onTap: () => openExternal(activity.gmap.trim()),
                borderRadius: BorderRadius.circular(6),
                child: Text(
                  'Buka di Google Maps',
                  style: T.label.copyWith(
                    fontSize: 13,
                    color: AppColors.info,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ),
          _infoRow(
            Icons.account_balance_outlined,
            'Pertubuhan',
            activity.lokalitiShortName.trim().isEmpty
                ? '—'
                : activity.lokalitiShortName.trim(),
          ),
          _infoRow(
            Icons.payments_outlined,
            'Yuran',
            activity.fees <= 0
                ? 'Percuma'
                : 'RM ${activity.fees.toStringAsFixed(2)}',
          ),
          _infoRow(
            Icons.groups_2_outlined,
            'Kehadiran',
            '${activity.hadir} ahli direkod hadir',
          ),
          const SizedBox(height: 16),
          Container(height: 1, color: AppColors.line),
          const SizedBox(height: 16),
          PrimaryButton(
            label: 'Log Masuk Portal',
            icon: Icons.login_rounded,
            expand: true,
            onTap: _openPortal,
          ),
          const SizedBox(height: 8),
          Text(
            'Log masuk untuk menyertai aktiviti dan melihat maklumat keahlian anda.',
            textAlign: TextAlign.center,
            style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.faint),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(
    IconData icon,
    String label,
    String value, {
    Widget? valueWidget,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.brandSoft,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 18, color: AppColors.brandDeep),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: T.bodySm.copyWith(
                    fontSize: 10.5,
                    color: AppColors.faint,
                  ),
                ),
                const SizedBox(height: 1),
                valueWidget ??
                    Text(
                      value,
                      style: T.label.copyWith(fontSize: 13, color: AppColors.ink),
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
