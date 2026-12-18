import 'package:material_ui/material_ui.dart';

import '../../data/api.dart';
import '../../theme/app_theme.dart';
import '../../utils/web_compat.dart';
import '../../widgets/activity_status.dart';
import '../../widgets/common.dart';
import '../../widgets/member_avatar.dart';
import 'activity_edit_page.dart';

class ActivityViewPage extends StatefulWidget {
  const ActivityViewPage({super.key, required this.activityId, this.initial});

  final int activityId;
  final ActivityInfo? initial;

  @override
  State<ActivityViewPage> createState() => _ActivityViewPageState();
}

class _ActivityViewPageState extends State<ActivityViewPage> {
  ActivityInfo? _activity;
  String? _error;
  bool _loading = false;
  bool _attending = false;

  bool get _isManagement {
    final type = AppSession.instance.user?.type ?? '';
    return const ['ADMIN', 'MANAGER', 'STAFF'].contains(type);
  }

  @override
  void initState() {
    super.initState();
    _activity = widget.initial;
    _load();
  }

  Future<void> _load() async {
    final user = AppSession.instance.user;
    if (user == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final activity = await Api.activity(widget.activityId, user: user.id);
      if (!mounted) return;
      setState(() {
        _activity = activity;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Aktiviti tidak dapat dimuatkan. Sila cuba lagi.';
        _loading = false;
      });
    }
  }

  Future<void> _attend() async {
    final user = AppSession.instance.user;
    final activity = _activity;
    if (user == null || activity == null || activity.attended || _attending) {
      return;
    }
    setState(() => _attending = true);
    try {
      final hadir = await Api.attendActivity(
        activity: activity.id,
        user: user.id,
      );
      if (!mounted) return;
      setState(() {
        _activity = activity.withAttended(hadir);
        _attending = false;
      });
      showAppSnack(context, 'Kehadiran anda telah direkodkan.');
      await _load();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _attending = false);
      showAppSnack(context, error.message, error: true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _attending = false);
      showAppSnack(
        context,
        'Ralat tidak dijangka. Sila cuba lagi.',
        error: true,
      );
    }
  }

  Future<void> _edit() async {
    final activity = _activity;
    if (activity == null) return;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ActivityEditPage(
          activity: activity,
          group: activity.typeGroup.isNotEmpty
              ? activity.typeGroup
              : 'AKTIVITI',
        ),
      ),
    );
    if (saved == true) _load();
  }

  String _attendeeDate(String raw) {
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return formatApiDate(raw);
    String two(int value) => value.toString().padLeft(2, '0');
    return '${formatApiDate(raw)} · ${two(parsed.hour)}:${two(parsed.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.mobile(context);
    final activity = _activity;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          _topBar(context),
          Expanded(
            child: activity == null
                ? _placeholder(context)
                : SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      mobile ? 16 : 30,
                      24,
                      mobile ? 16 : 30,
                      40,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1340),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _bannerCard(activity),
                            const SizedBox(height: 16),
                            PageHeader(
                              eyebrow: 'Aktiviti · Butiran Program',
                              title: activity.refNo,
                              subtitle: activity.name,
                              actions: [
                                if (_isManagement)
                                  GhostButton(
                                    label: 'Sunting',
                                    icon: Icons.edit_outlined,
                                    onTap: _edit,
                                  ),
                                PrimaryButton(
                                  label: activity.attended
                                      ? 'Kehadiran Direkodkan'
                                      : 'Hadir',
                                  icon: activity.attended
                                      ? Icons.check_circle_rounded
                                      : Icons.how_to_reg_rounded,
                                  busy: _attending,
                                  onTap: activity.attended ? null : _attend,
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),
                            if (_error != null) ...[
                              InfoBanner(
                                text: _error!,
                                icon: Icons.error_outline_rounded,
                                tone: StatusTone.danger,
                              ),
                              const SizedBox(height: 16),
                            ],
                            if (_loading)
                              const LinearProgressIndicator(minHeight: 2),
                            if (_loading) const SizedBox(height: 14),
                            _detailsCard(activity),
                            if (activity.agendaEnabled &&
                                activity.typeGroup.toUpperCase() ==
                                    'MESYUARAT') ...[
                              const SizedBox(height: 16),
                              _agendaCard(activity),
                            ],
                            if (activity.typeGroup.toUpperCase() ==
                                    'MESYUARAT' &&
                                activity.perwakilan.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              _perwakilanCard(activity),
                            ],
                            if (activity.documents.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              _documentsCard(activity),
                            ],
                            const SizedBox(height: 16),
                            _attendanceCard(activity),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _placeholder(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_loading) const CircularProgressIndicator(strokeWidth: 2.5),
            if (_error != null) ...[
              InfoBanner(
                text: _error!,
                icon: Icons.error_outline_rounded,
                tone: StatusTone.danger,
              ),
              const SizedBox(height: 16),
              GhostButton(
                label: 'Cuba lagi',
                icon: Icons.refresh_rounded,
                onTap: _load,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _bannerCard(ActivityInfo activity) {
    final fallback = Image.asset(
      'assets/images/aktiviti_default_banner.jpg',
      fit: BoxFit.cover,
    );
    final image = activity.photo.isEmpty
        ? fallback
        : Image.network(
            '$kApiBase/upload/activity/${activity.photo}',
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => fallback,
          );
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: SizedBox(
        height: Breakpoints.mobile(context) ? 150 : 200,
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
                  colors: [Color(0x00000000), Color(0x73000000)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailsCard(ActivityInfo activity) {
    return SectionCard(
      title: 'Maklumat Aktiviti',
      trailing: ActivityStatusChip(status: activity.status),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KeyValue(label: 'Nama aktiviti', value: activity.name),
          KeyValue(label: 'Jenis', value: activity.typeLabel),
          KeyValue(
            label: 'Pertubuhan',
            value: activity.lokalitiName.isEmpty ? '—' : activity.lokalitiName,
          ),
          KeyValue(label: 'Tarikh', value: activity.fullScheduleLabel),
          KeyValue(
            label: 'Tempat',
            value: activity.venue.isEmpty ? '—' : activity.venue,
          ),
          if (activity.gmap.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 150,
                    child: Text(
                      'Google Maps',
                      style: T.bodySm.copyWith(
                        fontSize: 11.5,
                        color: AppColors.faint,
                      ),
                    ),
                  ),
                  Expanded(
                    child: InkWell(
                      onTap: () => openExternal(activity.gmap.trim()),
                      borderRadius: BorderRadius.circular(6),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.map_outlined,
                            size: 15,
                            color: AppColors.info,
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              'Buka di Google Maps',
                              style: T.label.copyWith(
                                fontSize: 12.5,
                                color: AppColors.info,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          KeyValue(label: 'Yuran penyertaan', value: activity.feesLabel),
          KeyValue(
            label: 'Kehadiran',
            value: '${activity.hadir} ahli direkodkan',
          ),
        ],
      ),
    );
  }

  Widget _agendaCard(ActivityInfo activity) {
    final agendas = activity.agendas;
    return SectionCard(
      title: 'Agenda Mesyuarat',
      trailing: StatusChip(
        label: '${agendas.length} agenda',
        tone: StatusTone.violet,
        showDot: false,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (agendas.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Tiada agenda direkodkan.',
                style: T.bodySm.copyWith(
                  fontSize: 11.5,
                  color: AppColors.faint,
                ),
              ),
            )
          else
            for (var i = 0; i < agendas.length; i++) ...[
              if (i > 0) const Divider(height: 1),
              _agendaRow(agendas[i]),
            ],
        ],
      ),
    );
  }

  Widget _agendaRow(ActivityAgendaInfo agenda) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.brandSoft,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '${agenda.sort}',
              style: T.label.copyWith(
                fontSize: 10.5,
                color: AppColors.brandDeep,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  agenda.title,
                  style: T.label.copyWith(
                    fontSize: 12.5,
                    color: AppColors.ink,
                    height: 1.4,
                  ),
                ),
                if (agenda.result.trim().isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    agenda.result.trim(),
                    style: T.bodySm.copyWith(
                      fontSize: 11.5,
                      color: AppColors.muted,
                      height: 1.45,
                    ),
                  ),
                ],
                if (agenda.pencadangName.isNotEmpty ||
                    agenda.penyokongName.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Pencadang: ${agenda.pencadangName.isEmpty ? '—' : agenda.pencadangName}'
                    ' · Penyokong: ${agenda.penyokongName.isEmpty ? '—' : agenda.penyokongName}',
                    style: T.bodySm.copyWith(
                      fontSize: 10.5,
                      color: AppColors.faint,
                    ),
                  ),
                ],
                if ((agenda.wajibPerwakilan ?? 0) > 0) ...[
                  const SizedBox(height: 5),
                  Text(
                    agenda.perwakilan.isEmpty
                        ? 'Perwakilan: tiada'
                        : 'Perwakilan (${agenda.perwakilan.length}/${agenda.wajibPerwakilan}): '
                              '${agenda.perwakilan.map((rep) => rep.name).join(', ')}',
                    style: T.bodySm.copyWith(
                      fontSize: 10.5,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _perwakilanCard(ActivityInfo activity) {
    final reps = activity.perwakilan;
    return SectionCard(
      title: 'Perwakilan Mesyuarat',
      trailing: StatusChip(
        label: '${reps.length} perwakilan',
        tone: StatusTone.violet,
        showDot: false,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < reps.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MemberAvatar(
                    name: reps[i].name,
                    size: 38,
                    photoUrl: reps[i].photoUrl,
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                reps[i].name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: T.label.copyWith(
                                  fontSize: 12,
                                  color: AppColors.ink,
                                ),
                              ),
                            ),
                            if (reps[i].roleName.isNotEmpty) ...[
                              const SizedBox(width: 6),
                              StatusChip(
                                label: reps[i].roleName,
                                tone: reps[i].isPimpinan
                                    ? StatusTone.violet
                                    : StatusTone.neutral,
                                showDot: false,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          reps[i].lokalitiName.isEmpty
                              ? '—'
                              : reps[i].lokalitiName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: T.bodySm.copyWith(
                            fontSize: 11,
                            color: AppColors.inkSoft,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          [
                            if (reps[i].tel.isNotEmpty) reps[i].tel,
                            if (reps[i].email.isNotEmpty) reps[i].email,
                          ].join(' · '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: T.bodySm.copyWith(
                            fontSize: 10.5,
                            color: AppColors.faint,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _documentsCard(ActivityInfo activity) {
    final docs = activity.documents;
    return SectionCard(
      title: 'Lampiran Dokumen',
      trailing: StatusChip(
        label: '${docs.length} fail',
        tone: StatusTone.brand,
        showDot: false,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < docs.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.brandSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.insert_drive_file_outlined,
                      size: 18,
                      color: AppColors.brandDeep,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          docs[i].name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: T.label.copyWith(
                            fontSize: 12,
                            color: AppColors.ink,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          [
                            docs[i].sizeLabel,
                            docs[i].date,
                          ].where((item) => item.isNotEmpty).join(' · '),
                          style: T.bodySm.copyWith(
                            fontSize: 10.5,
                            color: AppColors.faint,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Tooltip(
                    message: 'Lihat dokumen',
                    child: InkWell(
                      onTap: () => openExternal(docs[i].viewUrl),
                      borderRadius: BorderRadius.circular(8),
                      child: const Padding(
                        padding: EdgeInsets.all(6),
                        child: Icon(
                          Icons.visibility_outlined,
                          size: 18,
                          color: AppColors.inkSoft,
                        ),
                      ),
                    ),
                  ),
                  Tooltip(
                    message: 'Muat turun',
                    child: InkWell(
                      onTap: () => openExternal(docs[i].downloadUrl),
                      borderRadius: BorderRadius.circular(8),
                      child: const Padding(
                        padding: EdgeInsets.all(6),
                        child: Icon(
                          Icons.download_rounded,
                          size: 18,
                          color: AppColors.brandDeep,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _attendanceCard(ActivityInfo activity) {
    return SectionCard(
      title: 'Kehadiran',
      trailing: Text(
        '${activity.attendees.length} rekod dipaparkan',
        style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.faint),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (activity.attended)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: InfoBanner(
                text: 'Kehadiran anda telah direkodkan untuk aktiviti ini.',
                icon: Icons.check_circle_outline_rounded,
                tone: StatusTone.success,
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Sahkan kehadiran anda semasa aktiviti berlangsung.',
                      style: T.bodySm.copyWith(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  PrimaryButton(
                    label: 'Hadir',
                    icon: Icons.how_to_reg_rounded,
                    small: true,
                    busy: _attending,
                    onTap: _attend,
                  ),
                ],
              ),
            ),
          if (activity.attendees.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 26),
              child: Center(
                child: Text(
                  'Belum ada rekod kehadiran.',
                  style: T.bodySm.copyWith(
                    fontSize: 12,
                    color: AppColors.faint,
                  ),
                ),
              ),
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Ahli',
                    style: T.micro.copyWith(
                      fontSize: 8.5,
                      color: AppColors.faint,
                    ),
                  ),
                ),
                if (!Breakpoints.mobile(context)) ...[
                  SizedBox(
                    width: 96,
                    child: Text(
                      'Bayaran',
                      textAlign: TextAlign.center,
                      style: T.micro.copyWith(
                        fontSize: 8.5,
                        color: AppColors.faint,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                SizedBox(
                  width: 84,
                  child: Text(
                    'Yuran (RM)',
                    textAlign: TextAlign.right,
                    style: T.micro.copyWith(
                      fontSize: 8.5,
                      color: AppColors.faint,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            for (final attendee in activity.attendees) _attendeeRow(attendee),
          ],
        ],
      ),
    );
  }

  Widget _attendeeRow(ActivityAttendee attendee) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  attendee.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.label.copyWith(fontSize: 12.5, color: AppColors.ink),
                ),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: StatusChip(
                    label: attendee.statusLabel,
                    tone: _attendeeTone(attendee.status),
                    showDot: false,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Hadir ${_attendeeDate(attendee.date)}',
                  style: T.bodySm.copyWith(
                    fontSize: 10.5,
                    color: AppColors.faint,
                  ),
                ),
                if (attendee.excuse.trim().isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Alasan: ${attendee.excuse.trim()}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: T.bodySm.copyWith(
                      fontSize: 10.5,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (!Breakpoints.mobile(context)) ...[
            SizedBox(
              width: 96,
              child: Center(
                child: StatusChip(
                  label: attendee.payMethodLabel,
                  tone: _payTone(attendee.payMethod),
                  showDot: false,
                ),
              ),
            ),
            const SizedBox(width: 12),
          ],
          SizedBox(
            width: 84,
            child: Text(
              'RM ${attendee.fees.toStringAsFixed(2)}',
              textAlign: TextAlign.right,
              style: T.label.copyWith(fontSize: 12, color: AppColors.inkSoft),
            ),
          ),
        ],
      ),
    );
  }

  StatusTone _attendeeTone(String status) {
    switch (status) {
      case 'HADIR':
        return StatusTone.success;
      case 'TIDAK HADIR':
        return StatusTone.danger;
      case 'MAYBE':
        return StatusTone.warning;
      default:
        return StatusTone.neutral;
    }
  }

  StatusTone _payTone(String method) {
    switch (method) {
      case 'CASH':
        return StatusTone.success;
      case 'FPX':
        return StatusTone.info;
      case 'TRANSFER':
        return StatusTone.violet;
      default:
        return StatusTone.neutral;
    }
  }

  Widget _topBar(BuildContext context) {
    return Container(
      height: 64,
      padding: EdgeInsets.symmetric(
        horizontal: Breakpoints.mobile(context) ? 12 : 22,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: [
          InkWell(
            onTap: () => Navigator.of(context).maybePop(),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.line),
              ),
              child: const Icon(
                Icons.arrow_back_rounded,
                size: 19,
                color: AppColors.inkSoft,
              ),
            ),
          ),
          const SizedBox(width: 12),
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
          Expanded(
            child: Text(
              'BUTIRAN AKTIVITI',
              style: T.micro.copyWith(fontSize: 9.5, color: AppColors.ink),
            ),
          ),
          if (!Breakpoints.mobile(context))
            GhostButton(
              label: 'Kembali ke senarai',
              icon: Icons.arrow_back_rounded,
              small: true,
              onTap: () => Navigator.of(context).maybePop(),
            ),
        ],
      ),
    );
  }
}
