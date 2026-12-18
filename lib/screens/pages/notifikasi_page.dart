import 'package:material_ui/material_ui.dart';

import '../../data/api.dart';
import '../../theme/app_theme.dart';
import '../../utils/listing_export.dart';
import '../../widgets/common.dart';

class NotifikasiPage extends StatefulWidget {
  const NotifikasiPage({super.key});

  @override
  State<NotifikasiPage> createState() => _NotifikasiPageState();
}

class _NotifikasiPageState extends State<NotifikasiPage> {
  final _search = TextEditingController();
  String _query = '';
  String _filter = 'Semua';
  bool _loading = true;
  bool _error = false;
  List<NotiInfo> _items = const [];

  static const _types = ['ANN', 'SYSTEM', 'TINDAKAN', 'PENA PIMPINAN'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final user = AppSession.instance.user?.id ?? 0;
      final items = user > 0
          ? await Api.myNotifications(user: user)
          : const <NotiInfo>[];
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = true;
        _loading = false;
      });
    }
  }

  List<NotiInfo> get _filtered {
    final q = _query.trim().toLowerCase();
    return _items.where((n) {
      final matchesType = _filter == 'Semua' || n.type == _filter;
      final matchesQuery =
          q.isEmpty ||
          n.title.toLowerCase().contains(q) ||
          n.refNo.toLowerCase().contains(q) ||
          n.note.toLowerCase().contains(q) ||
          n.sender.toLowerCase().contains(q);
      return matchesType && matchesQuery;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final rows = _filtered;
    final read = _items.where((n) => n.read).length;
    final unread = _items.length - read;

    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 720;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageHeader(
              eyebrow: 'Sistem · Notifikasi',
              title: 'Notifikasi',
              subtitle: 'Senarai notifikasi yang dihantar kepada anda dan status pembacaan.',
              actions: narrow
                  ? const []
                  : [
                      ListingExportButtons(
                        title: 'Senarai Notifikasi',
                        headers: () => const [
                          'Rujukan',
                          'Tajuk',
                          'Jenis',
                          'Tarikh',
                          'Status',
                        ],
                        rows: () => [
                          for (final n in rows)
                            [
                              n.refNo,
                              n.title,
                              n.typeLabel,
                              n.dateLabel,
                              n.read ? 'Dibaca' : 'Belum',
                            ],
                        ],
                      ),
                    ],
            ),
            const SizedBox(height: 22),
            if (!narrow) ...[
              StatGrid(
                gap: 12,
                children: [
                  MiniStat(
                    label: 'JUMLAH NOTIFIKASI',
                    value: '${_items.length}',
                    icon: Icons.notifications_none_rounded,
                  ),
                  MiniStat(
                    label: 'SUDAH DIBACA',
                    value: '$read',
                    icon: Icons.mark_email_read_outlined,
                    tint: AppColors.successSoft,
                    iconColor: AppColors.success,
                  ),
                  MiniStat(
                    label: 'BELUM DIBACA',
                    value: '$unread',
                    icon: Icons.mark_email_unread_outlined,
                    tint: AppColors.dangerSoft,
                    iconColor: AppColors.danger,
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],
            SectionCard(
              title: 'Senarai Notifikasi',
              trailing: Text(
                '${rows.length} notifikasi',
                style: T.bodySm.copyWith(
                  fontSize: 10.5,
                  color: AppColors.faint,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 44),
                      child: Center(
                        child: SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.4),
                        ),
                      ),
                    )
                  else if (_error)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32),
                      child: Column(
                        children: [
                          Text(
                            'Gagal memuatkan senarai notifikasi.',
                            style: T.bodySm.copyWith(
                              fontSize: 12,
                              color: AppColors.faint,
                            ),
                          ),
                          const SizedBox(height: 10),
                          GhostButton(
                            label: 'Cuba lagi',
                            icon: Icons.refresh_rounded,
                            small: true,
                            onTap: _load,
                          ),
                        ],
                      ),
                    )
                  else ...[
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final tabs = FilterPills(
                          options: const ['Semua', ..._types],
                          selected: _filter,
                          counts: {
                            'Semua': _items.length,
                            for (final type in _types)
                              type: _items.where((n) => n.type == type).length,
                          },
                          onSelected: (v) => setState(() => _filter = v),
                        );
                        final search = SearchBox(
                          hint: 'Cari tajuk, rujukan atau nota...',
                          controller: _search,
                          onChanged: (v) => setState(() => _query = v),
                        );
                        if (constraints.maxWidth < 720) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              tabs,
                              const SizedBox(height: 10),
                              search,
                            ],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(child: tabs),
                            const SizedBox(width: 16),
                            SizedBox(width: 260, child: search),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    if (rows.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Center(
                          child: Text(
                            'Tiada notifikasi sepadan.',
                            style: T.bodySm.copyWith(
                              fontSize: 12,
                              color: AppColors.faint,
                            ),
                          ),
                        ),
                      )
                    else if (narrow)
                      Column(
                        children: [
                          for (var i = 0; i < rows.length; i++) ...[
                            if (i > 0) const Divider(height: 1),
                            _mobileRow(rows[i]),
                          ],
                        ],
                      )
                    else
                      SimpleTable(
                        minWidth: 640,
                        columns: const [
                          TableCol('Rujukan', flex: 3),
                          TableCol('Tajuk', flex: 5),
                          TableCol('Tarikh', flex: 2),
                          TableCol('Status', flex: 2, align: TextAlign.right),
                        ],
                        rows: [
                          for (final n in rows)
                            [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  LinkText(
                                    label: n.refNo,
                                    underline: true,
                                    color: AppColors.info,
                                    onTap: () => _openDetail(n),
                                  ),
                                  const SizedBox(height: 4),
                                  StatusChip(
                                    label: notiTypeLabel(n.type),
                                    tone: notiTypeTone(n.type),
                                    showDot: false,
                                  ),
                                ],
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    n.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: T.label.copyWith(
                                      fontSize: 11.5,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    n.note,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: T.bodySm.copyWith(
                                      fontSize: 9.5,
                                      color: AppColors.faint,
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                n.dateLabel,
                                style: T.bodySm.copyWith(
                                  fontSize: 11,
                                  color: AppColors.muted,
                                ),
                              ),
                              Align(
                                alignment: Alignment.centerRight,
                                child: StatusChip(
                                  label: n.read ? 'Dibaca' : 'Belum',
                                  tone: n.read
                                      ? StatusTone.success
                                      : StatusTone.warning,
                                  showDot: false,
                                ),
                              ),
                            ],
                        ],
                        onRowTap: (i) => _openDetail(rows[i]),
                      ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _mobileRow(NotiInfo n) {
    return InkWell(
      onTap: () => _openDetail(n),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: LinkText(
                    label: n.refNo,
                    underline: true,
                    color: AppColors.info,
                    onTap: () => _openDetail(n),
                  ),
                ),
                StatusChip(
                  label: n.read ? 'Dibaca' : 'Belum',
                  tone: n.read ? StatusTone.success : StatusTone.warning,
                  showDot: false,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              n.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: T.label.copyWith(fontSize: 11.5, color: AppColors.ink),
            ),
            if (n.note.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                n.note,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: T.bodySm.copyWith(fontSize: 9.5, color: AppColors.faint),
              ),
            ],
            const SizedBox(height: 7),
            Row(
              children: [
                StatusChip(
                  label: notiTypeLabel(n.type),
                  tone: notiTypeTone(n.type),
                  showDot: false,
                ),
                const Spacer(),
                Text(
                  n.dateLabel,
                  style: T.bodySm.copyWith(
                    fontSize: 10.5,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openDetail(NotiInfo n) async {
    await showNotiDetailDialog(context, n);
    if (mounted) _load();
  }
}

Future<void> showNotiDetailDialog(
  BuildContext context,
  NotiInfo notification,
) async {
  final session = AppSession.instance.user;
  if (session != null) {
    try {
      await Api.markNotificationRead(user: session.id, id: notification.id);
    } catch (_) {
      // Reading the notification must not block the detail dialog.
    }
  }
  NotiDetail? detail;
  try {
    detail = await Api.notificationDetail(id: notification.id);
  } catch (_) {
    detail = null;
  }
  if (!context.mounted) return;
  await showAppDialog<void>(
    context,
    title: notification.title,
    subtitle: '${notification.refNo} · ${notification.dateLabel}',
    width: 560,
    actions: [
      GhostButton(label: 'Tutup', onTap: () => Navigator.of(context).pop()),
    ],
    child: NotiDetailBody(notification: notification, detail: detail),
  );
}

String notiTypeLabel(String type) {
  switch (type) {
    case 'ANN':
      return 'Pengumuman';
    case 'SYSTEM':
      return 'Sistem';
    case 'TINDAKAN':
      return 'Tindakan';
    case 'PENA PIMPINAN':
      return 'Pena Pimpinan';
    default:
      return type;
  }
}

StatusTone notiTypeTone(String type) {
  switch (type) {
    case 'SYSTEM':
      return StatusTone.info;
    case 'TINDAKAN':
      return StatusTone.warning;
    case 'PENA PIMPINAN':
      return StatusTone.violet;
    default:
      return StatusTone.brand;
  }
}

class NotiDetailBody extends StatelessWidget {
  const NotiDetailBody({super.key, required this.notification, this.detail});

  final NotiInfo notification;
  final NotiDetail? detail;

  @override
  Widget build(BuildContext context) {
    final user = AppSession.instance.user?.id ?? 0;
    NotiSendInfo? mine;
    for (final send in detail?.sends ?? const <NotiSendInfo>[]) {
      if (send.userId == user) {
        mine = send;
        break;
      }
    }
    final sender = detail?.notification.sender ?? notification.sender;

    String statusText;
    if (detail == null) {
      statusText = 'Gagal memuatkan status penerimaan.';
    } else if (mine == null) {
      statusText = 'Tiada rekod penerimaan.';
    } else {
      final status = mine.read
          ? 'Dibaca ${formatApiDate(mine.readAt)}'
          : 'Belum dibaca';
      statusText = mine.sent.isEmpty
          ? status
          : '$status · Dihantar ${formatApiDate(mine.sent)}';
    }

    final (statusIcon, statusTint, statusColor) = mine == null
        ? (Icons.notifications_none_rounded, AppColors.bg, AppColors.muted)
        : mine.read
        ? (
            Icons.mark_email_read_outlined,
            AppColors.successSoft,
            AppColors.success,
          )
        : (
            Icons.mark_email_unread_outlined,
            AppColors.warningSoft,
            AppColors.warning,
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFF9FAFC),
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: AppColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _field(
                'Rujukan',
                Text(
                  notification.refNo,
                  style: T.label.copyWith(fontSize: 12, color: AppColors.ink),
                ),
              ),
              _field(
                'Tarikh',
                Text(
                  notification.dateLabel,
                  style: T.label.copyWith(fontSize: 12, color: AppColors.ink),
                ),
              ),
              _field(
                'Jenis',
                Align(
                  alignment: Alignment.centerLeft,
                  child: StatusChip(
                    label: notiTypeLabel(notification.type),
                    tone: notiTypeTone(notification.type),
                    showDot: false,
                  ),
                ),
              ),
              _field(
                'Penghantar',
                Text(
                  sender.isEmpty ? '—' : sender,
                  style: T.label.copyWith(fontSize: 12, color: AppColors.ink),
                ),
              ),
              const Divider(height: 22),
              Text(
                notification.note,
                style: T.body.copyWith(fontSize: 12.5, height: 1.7),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: AppColors.line),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: statusTint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(statusIcon, size: 18, color: statusColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Status anda',
                      style: T.label.copyWith(
                        fontSize: 12,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      statusText,
                      style: T.bodySm.copyWith(
                        fontSize: 11,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              if (mine != null) ...[
                const SizedBox(width: 10),
                StatusChip(
                  label: mine.read ? 'Dibaca' : 'Belum',
                  tone: mine.read ? StatusTone.success : StatusTone.warning,
                  showDot: false,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _field(String label, Widget value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.faint),
            ),
          ),
          Expanded(child: value),
        ],
      ),
    );
  }
}
