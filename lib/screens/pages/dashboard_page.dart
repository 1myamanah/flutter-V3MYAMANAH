import 'package:material_ui/material_ui.dart';

import '../../data/api.dart';
import '../../theme/app_theme.dart';
import '../../utils/pwa_install.dart';
import '../../widgets/activity_status.dart';
import '../../widgets/common.dart';
import '../../widgets/ivoter_card.dart';
import '../auth/register_page.dart';
import '../nav.dart';
import 'activity_view_page.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({
    super.key,
    required this.onNavigate,
    required this.onOpenFiltered,
  });

  final ValueChanged<AppPage> onNavigate;
  final void Function(AppPage page, {String? status, String? start, String? end})
  onOpenFiltered;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  OrgStats? _stats;
  List<ActivityInfo> _upcoming = const [];
  Map<String, String> _typeGroups = const {};
  String _kegiatanTab = 'MESYUARAT';
  bool _activitiesLoading = true;

  String _groupOf(ActivityInfo activity) {
    final group = _typeGroups[activity.type];
    if (group != null && group.isNotEmpty) return group;
    return activity.typeLabel.toUpperCase().contains('MESYUARAT')
        ? 'MESYUARAT'
        : 'AKTIVITI';
  }

  List<ActivityInfo> get _kegiatanItems {
    final items = _upcoming
        .where((activity) => _groupOf(activity) == _kegiatanTab)
        .take(3)
        .toList(growable: false);
    return items;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    var stats = AppSession.instance.scopeId > 0
        ? null
        : AppSession.instance.stats;
    if (stats == null) {
      try {
        stats = await Api.stats();
      } catch (_) {}
    }
    List<ActivityInfo> upcoming = const [];
    Map<String, String> typeGroups = const {};
    try {
      Set<String>? allowedTypes;
      final groups = <String, String>{};
      try {
        final types = await Api.activityTypes();
        if (types.any((item) => item.group.isNotEmpty)) {
          for (final item in types) {
            final group = item.group.toUpperCase();
            groups['${item.id}'] = group;
            if (const ['AKTIVITI', 'MESYUARAT'].contains(group)) {
              (allowedTypes ??= <String>{}).add('${item.id}');
            }
          }
        }
      } catch (_) {}
      typeGroups = groups;
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final until = today.add(const Duration(days: 7));
      String iso(DateTime date) =>
          '${date.year.toString().padLeft(4, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';
      final list = await Api.activities(
        user: AppSession.instance.user?.id,
        start: iso(today),
        end: iso(until),
      );
      final filtered = allowedTypes == null
          ? list
          : list
                .where((activity) => allowedTypes!.contains(activity.type))
                .toList();
      filtered.sort((a, b) => a.dateStart.compareTo(b.dateStart));
      upcoming = filtered;
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _stats = stats;
      _upcoming = upcoming;
      _typeGroups = typeGroups;
      _activitiesLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _greetingHero(context),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 900;
            if (!wide) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _summaryCard(columns: constraints.maxWidth >= 640 ? 2 : 1),
                  const SizedBox(height: 16),
                  _ivotersCard(),
                  const SizedBox(height: 16),
                  _demographicsCard(),
                  const SizedBox(height: 16),
                  _kegiatanCard(),
                  const SizedBox(height: 16),
                  _reportCard(),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 7,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _summaryCard(),
                          const SizedBox(height: 16),
                          _ivotersCard(),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 5,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _kegiatanCard(),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 5, child: _demographicsCard()),
                    const SizedBox(width: 16),
                    Expanded(flex: 7, child: _reportCard()),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _summaryCard({int columns = 2}) {
    final s = _stats;
    final statsYear = s?.year ?? 0;
    final year = statsYear > 0 ? statsYear : DateTime.now().year;
    final left = [
      MiniStat(
        label: 'PERTUBUHAN DALAM KAWALAN',
        value: '${s?.pertubuhanTotal ?? 0}',
        icon: Icons.account_balance_rounded,
        tint: AppColors.infoSoft,
        iconColor: AppColors.info,
        onTap: () => widget.onNavigate(AppPage.pertubuhan),
      ),
      MiniStat(
        label: 'AHLI BERDAFTAR',
        value: '${s?.membersRegistered ?? s?.usersTotal ?? 0}',
        icon: Icons.groups_rounded,
        onTap: () => widget.onOpenFiltered(AppPage.keahlian),
      ),
      MiniStat(
        label: statsYear > 0 ? 'AKTIVITI $statsYear' : 'AKTIVITI',
        value: '${s?.aktivitiTotal ?? 0}',
        icon: Icons.local_activity_rounded,
        tint: AppColors.successSoft,
        iconColor: AppColors.success,
        onTap: () => widget.onOpenFiltered(
          AppPage.aktiviti,
          start: '$year-01-01',
          end: '$year-12-31',
        ),
      ),
    ];
    final right = [
      MiniStat(
        label: 'TUNGGU LULUS KEAHLIAN',
        value: '${s?.waiting ?? 0}',
        icon: Icons.hourglass_top_rounded,
        tint: AppColors.warningSoft,
        iconColor: AppColors.warning,
        onTap: () =>
            widget.onOpenFiltered(AppPage.keahlian, status: 'WAITING'),
      ),
      MiniStat(
        label: 'TUNGGU LULUS TUKAR PERTUBUHAN',
        value: '${s?.pendingTransfer ?? 0}',
        icon: Icons.swap_horiz_rounded,
        tint: AppColors.violetSoft,
        iconColor: AppColors.violet,
        onTap: () =>
            widget.onOpenFiltered(AppPage.keahlian, status: 'TRANSFER'),
      ),
      MiniStat(
        label: 'TUNGGU LULUS BERHENTI KEAHLIAN',
        value: '${s?.pendingBerhenti ?? 0}',
        icon: Icons.person_off_outlined,
        tint: AppColors.dangerSoft,
        iconColor: AppColors.danger,
        onTap: () =>
            widget.onOpenFiltered(AppPage.keahlian, status: 'BERHENTI'),
      ),
    ];
    return SectionCard(
      title: 'Ringkasan Keseluruhan',
      child: columns == 1
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < left.length + right.length; i++) ...[
                  if (i > 0) const SizedBox(height: 12),
                  i < left.length ? left[i] : right[i - left.length],
                ],
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      left[0],
                      const SizedBox(height: 12),
                      left[1],
                      const SizedBox(height: 12),
                      left[2],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      right[0],
                      const SizedBox(height: 12),
                      right[1],
                      const SizedBox(height: 12),
                      right[2],
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _demographicsCard() {
    final s = _stats;
    final total = s?.demographicsTotal ?? 0;
    final charts = <Widget>[
      _DemographicChart(
        title: 'JANTINA',
        total: total,
        counts: s?.genderCounts ?? const {},
        order: const ['LELAKI', 'PEREMPUAN'],
        colors: const {
          'LELAKI': AppColors.info,
          'PEREMPUAN': AppColors.rose,
        },
      ),
      _DemographicChart(
        title: 'UMUR',
        total: total,
        counts: s?.ageCounts ?? const {},
        order: const ['18-25', '26-40', '41-60', '61+'],
        colors: const {
          '18-25': AppColors.brand,
          '26-40': AppColors.info,
          '41-60': AppColors.violet,
          '61+': AppColors.success,
        },
      ),
    ];
    return SectionCard(
      title: 'Demografi Ahli',
      trailing: Text(
        '$total ahli aktif',
        style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.faint),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= 360) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < charts.length; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(child: charts[i]),
                ],
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < charts.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                charts[i],
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _reportCard() {
    const months = [
      'Jan',
      'Feb',
      'Mac',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Ogos',
      'Sep',
      'Okt',
      'Nov',
      'Dis',
    ];
    final s = _stats;
    final year = (s?.reportYear ?? 0) > 0
        ? s!.reportYear
        : DateTime.now().year;
    final newValues = List<double>.generate(12, (i) {
      final rows = s?.reportNew ?? const <int>[];
      return i < rows.length ? rows[i].toDouble() : 0;
    });
    final existingValues = List<double>.generate(12, (i) {
      final rows = s?.reportExisting ?? const <int>[];
      return i < rows.length ? rows[i].toDouble() : 0;
    });
    return SectionCard(
      title: 'LAPORAN KEAHLIAN $year',
      trailing: Wrap(
        spacing: 14,
        runSpacing: 6,
        children: const [
          _ChartLegend(label: 'Ahli Baru', color: AppColors.brand),
          _ChartLegend(label: 'Ahli Sedia Ada', color: AppColors.info),
        ],
      ),
      child: BarsChart(
        labels: months,
        series: [
          ChartSeries(newValues, AppColors.brand),
          ChartSeries(existingValues, AppColors.info),
        ],
        height: 220,
      ),
    );
  }

  String? get _facePhotoUrl {
    final user = AppSession.instance.user;
    if (user == null) return null;
    final stamp =
        AppSession.instance.faceStampFor(user.id) ?? user.faceRegisteredAt;
    if (stamp == null || stamp.isEmpty) return null;
    return signedApiUrl(
      '$kApiBase/face-photo?user=${user.id}&v=${Uri.encodeQueryComponent(stamp)}',
    );
  }

  Widget _ivotersCard() {
    final user = AppSession.instance.user;
    if (user == null) return const SizedBox.shrink();
    return IvoterCard(
      userId: user.id,
      fallbackName: user.name,
      fallbackMykad: user.mykad,
      photoUrl: _facePhotoUrl,
      sectionCard: true,
    );
  }

  Widget _kegiatanCard() {
    final items = _kegiatanItems;
    return SectionCard(
      title: 'KEGIATAN 7 HARI KE DEPAN',
      trailing: _activitiesLoading
          ? null
          : Text(
              '${items.length} kegiatan',
              style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.faint),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.line)),
            ),
            child: Row(
              children: [
                for (final tab in const ['MESYUARAT', 'AKTIVITI']) _kegiatanTabButton(tab),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (_activitiesLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.4),
                ),
              ),
            )
          else if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(
                _kegiatanTab == 'MESYUARAT'
                    ? 'Tiada mesyuarat dalam 7 hari akan datang.'
                    : 'Tiada aktiviti dalam 7 hari akan datang.',
                textAlign: TextAlign.center,
                style: T.bodySm.copyWith(
                  fontSize: 11.5,
                  color: AppColors.faint,
                ),
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  _activityCard(items[i]),
                ],
              ],
            ),
        ],
      ),
    );
  }

  Widget _kegiatanTabButton(String tab) {
    final active = _kegiatanTab == tab;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => setState(() => _kegiatanTab = tab),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: active ? AppColors.brand : Colors.transparent,
                width: 2.5,
              ),
            ),
          ),
          child: Text(
            tab,
            style: T.micro.copyWith(
              fontSize: 9.5,
              letterSpacing: 1.0,
              color: active ? AppColors.brandDeep : AppColors.faint,
            ),
          ),
        ),
      ),
    );
  }

  Widget _activityCard(ActivityInfo activity) {
    final isMesyuarat = activity.typeLabel.toUpperCase().contains('MESYUARAT');
    final daysToStart = activity.daysToStart;
    final tint = isMesyuarat ? AppColors.infoSoft : AppColors.brandSoft;
    final accent = isMesyuarat ? AppColors.info : AppColors.brandDeep;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                ActivityViewPage(activityId: activity.id, initial: activity),
          ),
        ),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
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
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: tint,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(
                      isMesyuarat
                          ? Icons.groups_rounded
                          : Icons.local_activity_rounded,
                      size: 16,
                      color: accent,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          activity.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: T.h3.copyWith(fontSize: 12.5, height: 1.3),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          activity.typeLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: T.micro.copyWith(
                            fontSize: 8.5,
                            letterSpacing: 0.8,
                            color: AppColors.faint,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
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
                      size: 11,
                      color: AppColors.faint,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      activity.fullScheduleLabel,
                      maxLines: 2,
                      style: T.bodySm.copyWith(fontSize: 10.5, height: 1.35),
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
              if (activity.venue.trim().isNotEmpty) ...[
                const SizedBox(height: 5),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 1),
                      child: Icon(
                        Icons.place_outlined,
                        size: 11,
                        color: AppColors.faint,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        activity.venue,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.bodySm.copyWith(
                          fontSize: 10.5,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 5),
              Row(
                children: [
                  const Icon(
                    Icons.account_balance_outlined,
                    size: 11,
                    color: AppColors.faint,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      activity.lokalitiShortName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.bodySm.copyWith(
                        fontSize: 10,
                        color: AppColors.faint,
                      ),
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

  Widget _greetingHero(BuildContext context) {
    final rawName = AppSession.instance.user?.name ?? 'Ahmad Faizal';
    final name = rawName.length > 20 ? '${rawName.substring(0, 19)}…' : rawName;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: AppShadows.lifted,
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/images/dash_hero.png',
              fit: BoxFit.cover,
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    AppColors.ink.withValues(alpha: 0.93),
                    AppColors.ink.withValues(alpha: 0.68),
                    AppColors.ink.withValues(alpha: 0.06),
                  ],
                  stops: const [0, 0.55, 1],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(26, 24, 26, 24),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 560;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.22),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: AppColors.brand,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'PAPAN PEMUKA · DISEMBER 2026',
                            style: T.micro.copyWith(
                              fontSize: 8,
                              letterSpacing: 1.3,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Selamat kembali, $name.',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: T.hero.copyWith(
                        fontSize: compact ? 23 : 30,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 540),
                      child: Text(
                        'Ringkasan prestasi keahlian, kewangan dan aktiviti MYAMANAH bagi bulan semasa.',
                        style: T.bodySm.copyWith(
                          fontSize: 12.5,
                          color: Colors.white.withValues(alpha: 0.72),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        PrimaryButton(
                          label: 'Daftar Ahli',
                          icon: Icons.person_add_alt_1_rounded,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const RegisterPage(),
                            ),
                          ),
                        ),
                        _GlassButton(
                          label: 'Laporan Bulanan',
                          icon: Icons.download_outlined,
                          onTap: () => showAppSnack(
                            context,
                            'Laporan Disember 2026 sedang disediakan...',
                          ),
                        ),
                        const _InstallAppButton(),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _DemographicChart extends StatelessWidget {
  const _DemographicChart({
    required this.title,
    required this.total,
    required this.counts,
    required this.order,
    required this.colors,
  });

  final String title;
  final int total;
  final Map<String, int> counts;
  final List<String> order;
  final Map<String, Color> colors;

  String _percent(int value) {
    if (total <= 0 || value <= 0) return '0%';
    final pct = value * 100 / total;
    return pct < 1 ? '${pct.toStringAsFixed(1)}%' : '${pct.round()}%';
  }

  @override
  Widget build(BuildContext context) {
    final labels = <String>[...order];
    for (final entry in counts.entries) {
      if (entry.value > 0 && !labels.contains(entry.key)) {
        labels.add(entry.key);
      }
    }
    final slices = <DonutSlice>[
      for (final label in labels)
        DonutSlice(
          (counts[label] ?? 0).toDouble(),
          colors[label] ?? AppColors.faint,
          label,
        ),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 11, 10, 10),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: T.micro.copyWith(
              fontSize: 9.5,
              letterSpacing: 1.0,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: DonutChart(
              slices: slices,
              size: 132,
              strokeWidth: 22,
              centerTitle: '$total',
              centerSub: 'AHLI',
            ),
          ),
          const SizedBox(height: 10),
          for (final label in labels)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: colors[label] ?? AppColors.faint,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.bodySm.copyWith(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.inkSoft,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${counts[label] ?? 0}',
                    style: T.bodySm.copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(width: 4),
                  SizedBox(
                    width: 36,
                    child: Text(
                      _percent(counts[label] ?? 0),
                      textAlign: TextAlign.right,
                      style: T.bodySm.copyWith(
                        fontSize: 9.5,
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

class _ChartLegend extends StatelessWidget {
  const _ChartLegend({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.muted),
        ),
      ],
    );
  }
}

class _InstallAppButton extends StatelessWidget {
  const _InstallAppButton();

  @override
  Widget build(BuildContext context) {
    if (!pwaCanInstall || pwaIsStandalone) return const SizedBox.shrink();
    return _GlassButton(
      label: 'Install App',
      icon: Icons.install_mobile_rounded,
      onTap: () async {
        final accepted = await promptPwaInstall();
        if (!context.mounted) return;
        if (accepted) {
          showAppSnack(context, 'MYAMANAH telah dipasang sebagai aplikasi.');
        }
      },
    );
  }
}

class _GlassButton extends StatelessWidget {
  const _GlassButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.button),
        child: Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(AppRadius.button),
            border: Border.all(color: Colors.white.withValues(alpha: 0.26)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 17, color: Colors.white),
              const SizedBox(width: 8),
              Text(
                label,
                style: T.label.copyWith(
                  fontSize: 12.5,
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
