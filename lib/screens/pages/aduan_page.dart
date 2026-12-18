import 'package:material_ui/material_ui.dart';

import '../../data/api.dart';
import '../../data/mock_data.dart';
import '../../theme/app_theme.dart';
import '../../utils/listing_export.dart';
import '../../utils/web_compat.dart';
import '../../widgets/common.dart';
import 'aduan_form.dart';

class AduanPage extends StatefulWidget {
  const AduanPage({super.key});

  @override
  State<AduanPage> createState() => _AduanPageState();
}

class _AduanPageState extends State<AduanPage> {
  final _search = TextEditingController();
  String _query = '';
  String _filter = 'Semua';
  bool _loading = false;
  bool _error = false;
  List<Complaint>? _liveComplaints;

  bool get _live => AppSession.instance.isLive;

  @override
  void initState() {
    super.initState();
    if (_live) _load();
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
      final items = await Api.complaints();
      if (!mounted) return;
      setState(() {
        _liveComplaints = items.map((a) => a.toComplaint()).toList();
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

  List<Complaint> get _base =>
      _live ? (_liveComplaints ?? const <Complaint>[]) : complaints;

  List<Complaint> get _filtered {
    final q = _query.trim().toLowerCase();
    return _base.where((c) {
      final matchesStatus = _filter == 'Semua' || c.status == _filter;
      final matchesQuery =
          q.isEmpty ||
          c.title.toLowerCase().contains(q) ||
          c.ref.toLowerCase().contains(q) ||
          c.complainant.toLowerCase().contains(q) ||
          c.type.toLowerCase().contains(q);
      return matchesStatus && matchesQuery;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final rows = _filtered;
    final base = _base;
    final total = _live ? base.length : 31;
    final baru = _live ? base.where((c) => c.status == 'Baharu').length : 2;
    final tindakan = _live
        ? base.where((c) => c.status == 'Dalam Tindakan').length
        : 2;
    final selesai = _live
        ? base.where((c) => c.status == 'Selesai').length
        : 27;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          eyebrow: 'Aduan · Sokongan & Tindakan',
          title: 'Aduan',
          subtitle: 'Terima, tugaskan dan pantau penyelesaian aduan ahli berkaitan kebajikan, kemudahan dan sistem.',
          actions: [
            ListingExportButtons(
              title: 'Senarai Aduan',
              headers: () => const [
                'Rujukan',
                'Aduan',
                'Pengadu',
                'Kategori',
                'Tarikh',
                'Keutamaan',
                'Pegawai',
                'Status',
              ],
              rows: () => [
                for (final c in _filtered)
                  [
                    c.ref,
                    c.title,
                    c.complainant,
                    c.type,
                    c.date,
                    c.priority,
                    c.officer,
                    c.status,
                  ],
              ],
            ),
            PrimaryButton(
              label: 'Aduan Baharu',
              icon: Icons.add_rounded,
              onTap: () => _newComplaint(context),
            ),
          ],
        ),
        const SizedBox(height: 22),
        StatGrid(
          gap: 12,
          children: [
            MiniStat(
              label: 'JUMLAH ADUAN',
              value: '$total',
              icon: Icons.forum_outlined,
            ),
            MiniStat(
              label: 'ADUAN BAHARU',
              value: '$baru',
              icon: Icons.mark_chat_unread_outlined,
              tint: AppColors.infoSoft,
              iconColor: AppColors.info,
            ),
            MiniStat(
              label: 'DALAM TINDAKAN',
              value: '$tindakan',
              icon: Icons.pending_actions_outlined,
              tint: AppColors.warningSoft,
              iconColor: AppColors.warning,
            ),
            MiniStat(
              label: 'SELESAI',
              value: '$selesai',
              icon: Icons.task_alt_rounded,
              tint: AppColors.successSoft,
              iconColor: AppColors.success,
            ),
          ],
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Senarai Aduan',
          trailing: Text(
            '${rows.length} aduan',
            style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.faint),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_live && _loading)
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
              else if (_live && _error)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Column(
                    children: [
                      Text(
                        'Gagal memuatkan senarai aduan.',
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
                      options: const [
                        'Semua',
                        'Baharu',
                        'Dalam Tindakan',
                        'Selesai',
                      ],
                      selected: _filter,
                      counts: {
                        'Semua': base.length,
                        'Baharu': base
                            .where((c) => c.status == 'Baharu')
                            .length,
                        'Dalam Tindakan': base
                            .where((c) => c.status == 'Dalam Tindakan')
                            .length,
                        'Selesai': base
                            .where((c) => c.status == 'Selesai')
                            .length,
                      },
                      onSelected: (v) => setState(() => _filter = v),
                    );
                    final search = SearchBox(
                      hint: 'Cari aduan, rujukan atau pengadu...',
                      controller: _search,
                      onChanged: (v) => setState(() => _query = v),
                    );
                    if (constraints.maxWidth < 720) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [tabs, const SizedBox(height: 10), search],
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
                        'Tiada aduan sepadan.',
                        style: T.bodySm.copyWith(
                          fontSize: 12,
                          color: AppColors.faint,
                        ),
                      ),
                    ),
                  )
                else
                  SimpleTable(
                    minWidth: 900,
                    columns: const [
                      TableCol('Rujukan', flex: 3),
                      TableCol('Aduan', flex: 5),
                      TableCol('Tarikh', flex: 2),
                      TableCol('Keutamaan', flex: 2),
                      TableCol('Pegawai', flex: 3),
                      TableCol('Status', flex: 2, align: TextAlign.right),
                    ],
                    rows: [
                      for (final c in rows)
                        [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              LinkText(
                                label: c.ref,
                                underline: true,
                                color: AppColors.info,
                                onTap: () => _complaintDetail(context, c),
                              ),
                              const SizedBox(height: 4),
                              StatusChip(
                                label: c.type,
                                tone: aduanTypeTone(c.type),
                                showDot: false,
                              ),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                c.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: T.label.copyWith(
                                  fontSize: 11.5,
                                  color: AppColors.ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                c.complainant,
                                style: T.bodySm.copyWith(
                                  fontSize: 9.5,
                                  color: AppColors.faint,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            c.date,
                            style: T.bodySm.copyWith(
                              fontSize: 11,
                              color: AppColors.muted,
                            ),
                          ),
                          StatusChip(label: c.priority, showDot: false),
                          Text(
                            c.officer.length > 15
                                ? '${c.officer.substring(0, 15)}…'
                                : c.officer,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: T.bodySm.copyWith(
                              fontSize: 11,
                              color: AppColors.muted,
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: StatusChip(label: c.status),
                          ),
                        ],
                    ],
                    onRowTap: (i) => _complaintDetail(context, rows[i]),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _complaintDetail(BuildContext context, Complaint c) async {
    final bodyKey = GlobalKey<_AduanDetailBodyState>();
    final saved = await showAppDialog<bool>(
      context,
      title: c.title,
      subtitle: '${c.ref} · ${c.date}',
      width: 780,
      actions: [
        GhostButton(
          label: 'Tutup',
          onTap: () => Navigator.of(context).pop(false),
        ),
        PrimaryButton(
          label: 'Simpan Perubahan',
          icon: Icons.check_rounded,
          onTap: () => bodyKey.currentState?.submit(),
        ),
      ],
      child: _AduanDetailBody(key: bodyKey, complaint: c, live: _live),
    );
    if (saved == true && context.mounted) {
      showAppSnack(context, 'Maklumat aduan dikemas kini.');
      if (_live) _load();
    }
  }

  Future<void> _newComplaint(BuildContext context) async {
    final ref = await showNewComplaintDialog(context, live: _live);
    if (ref != null && context.mounted) {
      showAppSnack(
        context,
        'Aduan $ref dihantar dan akan ditugaskan kepada urus setia.',
      );
      if (_live) _load();
    }
  }
}

class _AduanDetailBody extends StatefulWidget {
  const _AduanDetailBody({
    super.key,
    required this.complaint,
    required this.live,
  });

  final Complaint complaint;
  final bool live;

  @override
  State<_AduanDetailBody> createState() => _AduanDetailBodyState();
}

class _AduanDetailBodyState extends State<_AduanDetailBody> {
  static const _typeOptions = [
    PickerOption(value: 'TERBUKA', label: 'Terbuka'),
    PickerOption(value: 'SYSTEM', label: 'Sistem'),
    PickerOption(value: 'DISPLIN', label: 'Disiplin'),
    PickerOption(value: 'ORGANISASI', label: 'Organisasi'),
  ];
  static const _urgencyOptions = [
    PickerOption(value: 'NORMAL', label: 'Sederhana'),
    PickerOption(value: 'URGENT', label: 'Tinggi'),
    PickerOption(value: 'EMERGENCY', label: 'Mendesak'),
  ];
  static const _statusOptions = [
    PickerOption(value: 'NEW', label: 'Baharu'),
    PickerOption(value: 'ON PROGRESS', label: 'Dalam Tindakan'),
    PickerOption(value: 'COMPLETED', label: 'Selesai'),
    PickerOption(value: 'HOLD', label: 'Ditahan'),
  ];

  List<AduanReply> _replies = const [];
  List<LiveUser> _officers = const [];
  bool _loading = false;
  bool _failed = false;
  bool _busy = false;
  bool _replyBusy = false;
  String? _error;
  Map<String, String> _errors = const {};
  Map<String, String> _replyErrors = const {};
  String _type = 'TERBUKA';
  String _urgency = 'NORMAL';
  String _status = 'NEW';
  String _pic = '0';
  final _note = TextEditingController();

  static String _matchValue(
    List<PickerOption> options,
    String label,
    String fallback,
  ) {
    for (final option in options) {
      if (option.label == label) return option.value;
    }
    return fallback;
  }

  @override
  void initState() {
    super.initState();
    _type = _matchValue(_typeOptions, widget.complaint.type, 'TERBUKA');
    _urgency = _matchValue(
      _urgencyOptions,
      widget.complaint.priority,
      'NORMAL',
    );
    _status = _matchValue(_statusOptions, widget.complaint.status, 'NEW');
    _pic = '${widget.complaint.pic}';
    if (widget.live && widget.complaint.id > 0) {
      _load();
      _loadOfficers();
    }
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final detail = await Api.complaintDetail(id: widget.complaint.id);
      if (!mounted) return;
      final a = detail.complaint;
      setState(() {
        _replies = detail.replies;
        if (a.type.isNotEmpty) _type = a.type;
        _urgency = a.urgency;
        if (a.status.isNotEmpty) _status = a.status;
        _pic = '${a.pic}';
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  Future<void> _loadOfficers() async {
    try {
      final users = await Api.users();
      if (!mounted) return;
      setState(() {
        _officers = users
            .where((u) => u.status == 'ACTIVE' && u.isTeamManagement)
            .toList();
      });
    } catch (_) {
      // Officer picker stays limited to the current selection.
    }
  }

  List<PickerOption> get _officerOptions {
    final options = <PickerOption>[
      const PickerOption(value: '0', label: 'Belum ditugaskan'),
    ];
    var found = _pic == '0';
    for (final u in _officers) {
      options.add(
        PickerOption(value: '${u.id}', label: u.name, detail: u.typeLabel),
      );
      if ('${u.id}' == _pic) found = true;
    }
    if (!found) {
      options.add(PickerOption(value: _pic, label: widget.complaint.officer));
    }
    return options;
  }

  Future<void> _reloadReplies() async {
    try {
      final detail = await Api.complaintDetail(id: widget.complaint.id);
      if (!mounted) return;
      setState(() => _replies = detail.replies);
    } catch (_) {
      // Timeline keeps the previous records.
    }
  }

  Future<void> submit() async {
    if (_busy) return;
    if (!widget.live) {
      Navigator.of(context).pop(true);
      return;
    }
    final user = AppSession.instance.user;
    if (user == null) return;
    setState(() {
      _busy = true;
      _error = null;
      _errors = const {};
    });
    try {
      await Api.updateComplaint(
        user: user.id,
        id: widget.complaint.id,
        pic: int.tryParse(_pic) ?? 0,
        type: _type,
        urgency: _urgency,
        status: _status,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.errors.isEmpty ? error.message : null;
        _errors = error.errors;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Ralat tidak dijangka. Sila cuba lagi.';
      });
    }
  }

  Future<void> _addReply() async {
    if (_replyBusy) return;
    final note = _note.text.trim();
    if (!widget.live) {
      if (note.length < 3) {
        setState(() {
          _replyErrors = const {
            'note': 'Masukkan catatan tindakan sekurang-kurangnya 3 aksara.',
          };
        });
        return;
      }
      _note.clear();
      setState(() => _replyErrors = const {});
      showAppSnack(context, 'Tindakan direkodkan.');
      return;
    }
    final user = AppSession.instance.user;
    if (user == null) return;
    setState(() {
      _replyBusy = true;
      _replyErrors = const {};
    });
    try {
      await Api.addComplaintReply(
        user: user.id,
        id: widget.complaint.id,
        note: note,
      );
      if (!mounted) return;
      _note.clear();
      setState(() => _replyBusy = false);
      showAppSnack(context, 'Tindakan direkodkan.');
      _reloadReplies();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _replyBusy = false;
        _replyErrors = error.errors;
      });
      if (error.errors.isEmpty) {
        showAppSnack(context, error.message, error: true);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _replyBusy = false);
      showAppSnack(
        context,
        'Tindakan gagal direkodkan. Sila cuba lagi.',
        error: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.complaint;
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
        _box(
          title: 'MAKLUMAT ADUAN',
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: KeyValue(label: 'Rujukan', value: c.ref),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: KeyValue(label: 'Tarikh', value: c.date),
                  ),
                ],
              ),
              KeyValue(label: 'Pengadu', value: c.complainant),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: SearchPickerField(
                      label: 'Pegawai bertugas',
                      hint: 'Pilih pegawai',
                      options: _officerOptions,
                      value: _pic,
                      errorText: _errors['pic'],
                      onChanged: (value) => setState(() {
                        _pic = value ?? '0';
                        if (_errors['pic'] != null) _errors = const {};
                      }),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SearchPickerField(
                      label: 'Kategori',
                      hint: 'Pilih kategori',
                      options: _typeOptions,
                      value: _type,
                      errorText: _errors['type'],
                      onChanged: (value) => setState(() {
                        _type = value ?? 'TERBUKA';
                        if (_errors['type'] != null) _errors = const {};
                      }),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: SearchPickerField(
                      label: 'Keutamaan',
                      hint: 'Pilih keutamaan',
                      options: _urgencyOptions,
                      value: _urgency,
                      errorText: _errors['urgency'],
                      onChanged: (value) => setState(() {
                        _urgency = value ?? 'NORMAL';
                        if (_errors['urgency'] != null) _errors = const {};
                      }),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SearchPickerField(
                      label: 'Status',
                      hint: 'Pilih status',
                      options: _statusOptions,
                      value: _status,
                      errorText: _errors['status'],
                      onChanged: (value) => setState(() {
                        _status = value ?? 'NEW';
                        if (_errors['status'] != null) _errors = const {};
                      }),
                    ),
                  ),
                ],
              ),
              if (c.attach.isNotEmpty) ...[
                const SizedBox(height: 12),
                KeyValue(
                  label: 'Lampiran',
                  value: 'Terlampir',
                  trailing: LinkText(
                    label: 'Buka fail',
                    underline: true,
                    color: AppColors.info,
                    onTap: () => openExternal(
                      signedApiUrl('$kApiBase/upload/aduan/${c.attach}'),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        _box(
          title: 'TINDAKAN',
          trailing: _loading || _failed
              ? null
              : Text(
                  '${_replies.length} rekod',
                  style: T.bodySm.copyWith(
                    fontSize: 10,
                    color: AppColors.faint,
                  ),
                ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.2),
                    ),
                  ),
                )
              else if (_failed)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Gagal memuatkan tindakan.',
                        style: T.bodySm.copyWith(
                          fontSize: 11.5,
                          color: AppColors.faint,
                        ),
                      ),
                    ),
                    GhostButton(
                      label: 'Cuba lagi',
                      icon: Icons.refresh_rounded,
                      small: true,
                      onTap: _load,
                    ),
                  ],
                )
              else if (_replies.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'Belum ada tindakan direkodkan.',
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
                    for (var i = 0; i < _replies.length; i++)
                      _replyTile(_replies[i], last: i == _replies.length - 1),
                  ],
                ),
              const SizedBox(height: 12),
              Container(height: 1, color: AppColors.line),
              const SizedBox(height: 12),
              AppTextField(
                label: 'Tambah tindakan',
                hint: 'Catatan tindakan urus setia...',
                maxLines: 3,
                controller: _note,
                errorText: _replyErrors['note'],
                onChanged: (_) {
                  if (_replyErrors.isNotEmpty) {
                    setState(() => _replyErrors = const {});
                  }
                },
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: PrimaryButton(
                  label: 'Rekod Tindakan',
                  icon: Icons.add_comment_outlined,
                  small: true,
                  busy: _replyBusy,
                  onTap: _addReply,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _box({
    required String title,
    Widget? trailing,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: T.micro.copyWith(fontSize: 9.5, color: AppColors.ink),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }

  Widget _replyTile(AduanReply reply, {required bool last}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 10,
              height: 10,
              margin: const EdgeInsets.only(top: 3),
              decoration: const BoxDecoration(
                color: AppColors.brand,
                shape: BoxShape.circle,
              ),
            ),
            if (!last) Container(width: 2, height: 34, color: AppColors.line),
          ],
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: last ? 0 : 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  reply.user.isEmpty ? 'Urus Setia' : reply.user,
                  style: T.label.copyWith(fontSize: 11.5, color: AppColors.ink),
                ),
                const SizedBox(height: 1),
                Text(
                  reply.dateLabel,
                  style: T.bodySm.copyWith(
                    fontSize: 9.5,
                    color: AppColors.faint,
                  ),
                ),
                if (reply.note.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    reply.note.trim(),
                    style: T.body.copyWith(
                      fontSize: 12,
                      height: 1.5,
                      color: AppColors.inkSoft,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
