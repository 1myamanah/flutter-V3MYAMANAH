import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../data/api.dart';
import '../../data/mock_data.dart';
import '../../theme/app_theme.dart';
import '../../utils/listing_export.dart';
import '../../widgets/common.dart';
import '../../widgets/member_avatar.dart';
import '../auth/bulk_register_page.dart';
import '../auth/register_page.dart';
import 'member_detail_page.dart';

class KeahlianPage extends StatefulWidget {
  const KeahlianPage({super.key, this.initialStatus = ''});

  final String initialStatus;

  @override
  State<KeahlianPage> createState() => _KeahlianPageState();
}

class _KeahlianPageState extends State<KeahlianPage> {
  final _search = TextEditingController();
  String _query = '';
  String _status = '';
  int _page = 1;
  static const _pageSize = 100;
  final Set<int> _selected = {};
  Member? _viewing;
  bool _registering = false;
  bool _bulkRegistering = false;

  bool get _live => AppSession.instance.isLive;
  List<LiveUser>? _liveUsers;
  int _total = 0;
  Map<String, int> _counts = const {};
  Timer? _searchDebounce;
  bool _loading = false;
  bool _failed = false;

  bool get _canManage {
    final type = AppSession.instance.user?.type ?? '';
    return const ['ADMIN', 'MANAGER', 'STAFF'].contains(type);
  }

  static const _liveStatuses = [
    MapEntry('', 'Semua'),
    MapEntry('ACTIVE', 'Aktif'),
    MapEntry('HOLD', 'Ditahan'),
    MapEntry('WAITING', 'TUNGGU LULUS - KEAHLIAN BARU'),
    MapEntry('TRANSFER', 'TUNGGU LULUS - TUKAR PERTUBUHAN'),
    MapEntry('BERHENTI', 'TUNGGU LULUS - BERHENTI KEAHLIAN'),
  ];

  static const _demoStatuses = [
    MapEntry('', 'Semua'),
    MapEntry('Aktif', 'Aktif'),
    MapEntry('Baru', 'Baru'),
    MapEntry('TRANSFER', 'TUNGGU LULUS - TUKAR PERTUBUHAN'),
    MapEntry('BERHENTI', 'TUNGGU LULUS - BERHENTI KEAHLIAN'),
  ];

  @override
  void initState() {
    super.initState();
    _status = widget.initialStatus;
    if (_live) _load();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final result = await Api.usersPage(
        q: _query,
        status: _status,
        page: _page,
        perPage: _pageSize,
      );
      if (!mounted) return;
      setState(() {
        _liveUsers = result.users;
        _total = result.total;
        _counts = result.counts;
        _loading = false;
        _selected.clear();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  List<LiveUser> get _filteredLive => _liveUsers ?? const <LiveUser>[];

  List<Member> get _queryDemo {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return members;
    return members.where((m) {
      return m.name.toLowerCase().contains(q) ||
          m.ic.toLowerCase().contains(q);
    }).toList();
  }

  List<Member> get _filteredDemo =>
      _queryDemo.where((m) => _status.isEmpty || m.status == _status).toList();

  List<List<String>> _exportRows() {
    if (_live) {
      return [
        for (final u in _filteredLive)
          [
            u.refNo,
            u.name.toUpperCase(),
            u.mykad,
            u.kawasanName.isEmpty ? (u.lokalitiName ?? '') : u.kawasanName,
            u.tel,
            u.email,
            u.statusLabel,
            u.hasFee ? '${u.feeLabel} (${u.feeDateLabel})' : '',
          ],
      ];
    }
    return [
      for (final m in _filteredDemo)
        [
          m.memberNo,
          m.name.toUpperCase(),
          m.ic,
          m.locality,
          m.phone,
          m.email,
          m.status,
          m.joined,
        ],
    ];
  }

  bool _allSelected(List<LiveUser> waiting) {
    return waiting.isNotEmpty &&
        waiting.every((u) => _selected.contains(u.id));
  }

  void _toggleAll(List<LiveUser> waiting, bool? value) {
    setState(() {
      if (value == true) {
        _selected.addAll(waiting.map((u) => u.id));
      } else {
        for (final u in waiting) {
          _selected.remove(u.id);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_bulkRegistering) {
      return BulkRegisterPage(
        onClose: () {
          setState(() => _bulkRegistering = false);
          if (_live) _load();
        },
      );
    }
    if (_registering) {
      return RegisterPage(
        embedded: true,
        onClose: () {
          setState(() => _registering = false);
          if (_live) _load();
        },
      );
    }
    final viewing = _viewing;
    if (viewing != null) {
      return MemberDetailPage(
        member: viewing,
        embedded: true,
        onClose: () => setState(() => _viewing = null),
        onUpdated: () {
          if (_live) _load();
        },
        onDeleted: () {
          setState(() => _viewing = null);
          if (_live) _load();
        },
      );
    }
    final demoRows = _filteredDemo;
    final total = _live ? _total : demoRows.length;
    final pages = total == 0 ? 1 : (total + _pageSize - 1) ~/ _pageSize;
    final page = _page.clamp(1, pages);
    final visibleRows = _live
        ? _filteredLive
        : demoRows
              .skip((page - 1) * _pageSize)
              .take(_pageSize)
              .toList();
    final pendingTab = _status == 'TRANSFER' || _status == 'BERHENTI';
    List<LiveUser> pageSelectable() => _live
        ? visibleRows
              .cast<LiveUser>()
              .where((u) => pendingTab || u.status == 'WAITING')
              .toList()
        : <LiveUser>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          eyebrow: 'Keahlian · Pendaftaran & Pengurusan',
          title: 'Keahlian',
          subtitle: 'Urus pendaftaran ahli, pengesahan permohonan dan status yuran di seluruh pertubuhan.',
          actions: [
            ListingExportButtons(
              title: 'Senarai Ahli',
              headers: () => const [
                'No. Ahli',
                'Nama Ahli',
                'No. Kad Pengenalan',
                'Pertubuhan',
                'No. Telefon',
                'E-mel',
                'Status',
                'Yuran',
              ],
              rows: _exportRows,
            ),
            PrimaryButton(
              label: 'Daftar Ahli Baru',
              icon: Icons.person_add_alt_1_rounded,
              onTap: () => setState(() => _registering = true),
            ),
            GhostButton(
              label: 'Daftar Ahli Pukal',
              icon: Icons.group_add_rounded,
              onTap: () => setState(() => _bulkRegistering = true),
            ),
          ],
        ),
        const SizedBox(height: 22),
        SectionCard(
          title: 'Senarai Ahli',
          trailing: Text(
            '$total dipaparkan',
            style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.faint),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _tabsBar(),
              if (total > 0) ...[
                const SizedBox(height: 12),
                _pager(total: total, page: page, pages: pages),
              ],
              const SizedBox(height: 12),
              if (_live && _canManage && pageSelectable().isNotEmpty) ...[
                _selectionBar(pageSelectable()),
                const SizedBox(height: 12),
              ],
              _content(visibleRows),
              if (total > 0) ...[
                const SizedBox(height: 18),
                Align(
                  alignment: Alignment.centerRight,
                  child: _pager(
                    total: total,
                    page: page,
                    pages: pages,
                    showInfo: false,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _tabsBar() {
    final entries = _live ? _liveStatuses : _demoStatuses;
    final demoBase = _queryDemo;
    int countFor(String key) {
      if (_live) return _counts[key.isEmpty ? 'ALL' : key] ?? 0;
      if (demoBase.isEmpty) return 0;
      if (key.isEmpty) return demoBase.length;
      return demoBase.where((m) => m.status == key).length;
    }

    final tabs = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < entries.length; i++) ...[
          if (i > 0) const SizedBox(width: 5),
          _statusTab(
            entries[i].key,
            entries[i].value,
            countFor(entries[i].key),
          ),
        ],
      ],
    );
    final search = SearchBox(
      hint: 'Cari nama atau MyKad...',
      controller: _search,
      onChanged: (value) {
        setState(() {
          _query = value;
          _selected.clear();
          _page = 1;
        });
        if (!_live) return;
        _searchDebounce?.cancel();
        _searchDebounce = Timer(const Duration(milliseconds: 350), _load);
      },
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 720) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: tabs,
              ),
              const SizedBox(height: 10),
              search,
            ],
          );
        }
        return Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: tabs,
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(width: 200, child: search),
          ],
        );
      },
    );
  }

  Widget _pager({
    required int total,
    required int page,
    required int pages,
    bool showInfo = true,
  }) {
    final start = (page - 1) * _pageSize + 1;
    final end = page * _pageSize;
    final to = end > total ? total : end;
    void go(int target) {
      if (target < 1 || target > pages || target == page) return;
      setState(() => _page = target);
      if (_live) _load();
    }

    Widget arrow(IconData icon, bool enabled, VoidCallback onTap) {
      return GestureDetector(
        onTap: enabled ? onTap : null,
        child: Container(
          width: 30,
          height: 30,
          margin: const EdgeInsets.only(left: 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: AppColors.line),
          ),
          child: Icon(
            icon,
            size: 16,
            color: enabled ? AppColors.muted : AppColors.faint,
          ),
        ),
      );
    }

    Widget pageButton(int n) {
      final active = n == page;
      return GestureDetector(
        onTap: () => go(n),
        child: Container(
          constraints: const BoxConstraints(minWidth: 30),
          height: 30,
          margin: const EdgeInsets.only(left: 6),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? AppColors.ink : Colors.white,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: active ? AppColors.ink : AppColors.line),
          ),
          child: Text(
            '$n',
            style: T.label.copyWith(
              fontSize: 11,
              color: active ? Colors.white : AppColors.muted,
            ),
          ),
        ),
      );
    }

    final numbers = <int?>[];
    if (pages <= 7) {
      for (var i = 1; i <= pages; i++) {
        numbers.add(i);
      }
    } else {
      final set = <int>{1, pages};
      for (var i = page - 1; i <= page + 1; i++) {
        if (i > 1 && i < pages) set.add(i);
      }
      final sorted = set.toList()..sort();
      int? prev;
      for (final n in sorted) {
        if (prev != null && n - prev > 1) numbers.add(null);
        numbers.add(n);
        prev = n;
      }
    }

    return Row(
      mainAxisSize: showInfo ? MainAxisSize.max : MainAxisSize.min,
      children: [
        if (showInfo)
          Expanded(
            child: Text(
              'Menunjukkan $start–$to daripada $total',
              style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.faint),
            ),
          ),
        arrow(Icons.chevron_left_rounded, page > 1, () => go(page - 1)),
        for (final n in numbers)
          if (n == null)
            Container(
              width: 22,
              alignment: Alignment.center,
              child: Text(
                '…',
                style: T.label.copyWith(fontSize: 11, color: AppColors.faint),
              ),
            )
          else
            pageButton(n),
        arrow(Icons.chevron_right_rounded, page < pages, () => go(page + 1)),
      ],
    );
  }

  Widget _statusTab(String key, String label, int count) {
    final active = _status == key;
    return GestureDetector(
      onTap: () {
        if (active) return;
        setState(() {
          _status = key;
          _selected.clear();
          _page = 1;
        });
        if (_live) _load();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: active ? AppColors.brand : AppColors.bg,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: active ? AppColors.brand : AppColors.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: T.label.copyWith(
                fontSize: 10,
                color: active ? Colors.white : AppColors.inkSoft,
              ),
            ),
            const SizedBox(width: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(
                color: active
                    ? Colors.white.withValues(alpha: 0.22)
                    : (count == 0
                          ? Colors.transparent
                          : AppColors.brand.withValues(alpha: 0.12)),
                borderRadius: BorderRadius.circular(99),
                border: !active && count == 0
                    ? Border.all(color: AppColors.line)
                    : null,
              ),
              child: Text(
                '$count',
                style: T.label.copyWith(
                  fontSize: 9.5,
                  color: active
                      ? Colors.white
                      : (count == 0 ? AppColors.faint : AppColors.brand),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _selectionBar(List<LiveUser> waiting) {
    final rows = _filteredLive;
    final allSelected = _allSelected(waiting);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.line),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tickAll = InkWell(
            onTap: waiting.isEmpty
                ? null
                : () => _toggleAll(waiting, !allSelected),
            borderRadius: BorderRadius.circular(8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 30,
                  height: 30,
                  child: Checkbox(
                    value: allSelected,
                    onChanged: waiting.isEmpty
                        ? null
                        : (v) => _toggleAll(waiting, v),
                    activeColor: AppColors.brand,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'Pilih semua',
                  style: T.label.copyWith(
                    fontSize: 11.5,
                    color: AppColors.inkSoft,
                  ),
                ),
              ],
            ),
          );
          final count = Text(
            _selected.isEmpty
                ? '${rows.length} ahli dipaparkan'
                : '${_selected.length} ahli dipilih',
            style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.muted),
          );
          final actions = _selected.isEmpty
              ? const SizedBox.shrink()
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GhostButton(
                      label: 'Tolak',
                      icon: Icons.close_rounded,
                      danger: true,
                      small: true,
                      onTap: () => _confirmStatus('DECLINE'),
                    ),
                    const SizedBox(width: 10),
                    PrimaryButton(
                      label: 'Lulus',
                      icon: Icons.check_rounded,
                      small: true,
                      onTap: () => _confirmStatus('APPROVE'),
                    ),
                  ],
                );
          if (constraints.maxWidth < 640) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    tickAll,
                    const SizedBox(width: 10),
                    Expanded(child: count),
                  ],
                ),
                if (_selected.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  actions,
                ],
              ],
            );
          }
          return Row(
            children: [
              tickAll,
              const SizedBox(width: 14),
              Expanded(child: count),
              actions,
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmStatus(String action) async {
    final ids = _selected.toList();
    if (ids.isEmpty) return;
    final approve = action == 'APPROVE';
    final pendingType = _status == 'TRANSFER' || _status == 'BERHENTI'
        ? _status
        : null;
    final String title;
    final String subtitle;
    final String doneMessage;
    if (pendingType == 'TRANSFER') {
      title = approve
          ? 'Lulus Permohonan Tukar Pertubuhan'
          : 'Tolak Permohonan Tukar Pertubuhan';
      subtitle = approve
          ? '${ids.length} ahli terpilih akan dipindahkan ke pertubuhan dipohon.'
          : '${ids.length} permohonan tukar pertubuhan terpilih akan ditolak.';
      doneMessage = approve
          ? '${ids.length} permohonan tukar pertubuhan diluluskan.'
          : '${ids.length} permohonan tukar pertubuhan ditolak.';
    } else if (pendingType == 'BERHENTI') {
      title = approve
          ? 'Lulus Permohonan Berhenti Keahlian'
          : 'Tolak Permohonan Berhenti Keahlian';
      subtitle = approve
          ? '${ids.length} ahli terpilih akan ditetapkan sebagai Tidak Aktif.'
          : '${ids.length} permohonan berhenti keahlian terpilih akan ditolak.';
      doneMessage = approve
          ? '${ids.length} permohonan berhenti keahlian diluluskan.'
          : '${ids.length} permohonan berhenti keahlian ditolak.';
    } else {
      title = approve
          ? 'Lulus Permohonan Keahlian'
          : 'Tolak Permohonan Keahlian';
      subtitle = approve
          ? '${ids.length} ahli terpilih akan diluluskan sebagai Aktif.'
          : '${ids.length} ahli terpilih akan ditolak dan ditetapkan sebagai Ditahan.';
      doneMessage = approve
          ? '${ids.length} permohonan keahlian diluluskan.'
          : '${ids.length} permohonan keahlian ditolak.';
    }
    final formKey = GlobalKey<_BulkStatusFormState>();
    final done = await showAppDialog<bool>(
      context,
      title: title,
      subtitle: subtitle,
      width: 480,
      actions: [
        GhostButton(
          label: 'Batal',
          onTap: () => Navigator.of(context).pop(false),
        ),
        PrimaryButton(
          label: approve ? 'Lulus' : 'Tolak',
          icon: approve ? Icons.check_rounded : Icons.close_rounded,
          color: approve ? AppColors.brand : AppColors.danger,
          onTap: () => formKey.currentState?.submit(),
        ),
      ],
      child: _BulkStatusForm(
        key: formKey,
        ids: ids,
        action: action,
        type: pendingType,
      ),
    );
    if (done == true && mounted) {
      showAppSnack(context, doneMessage);
      setState(() => _selected.clear());
      _load();
    }
  }

  Widget _content(List<dynamic> rows) {
    if (_live && _loading) {
      return const SizedBox(
        height: 160,
        child: Center(
          child: CircularProgressIndicator(
            strokeWidth: 2.5,
            color: AppColors.brand,
          ),
        ),
      );
    }
    if (_live && _failed) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 32),
        alignment: Alignment.center,
        child: Column(
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 32,
              color: AppColors.faint,
            ),
            const SizedBox(height: 8),
            Text(
              'Tidak dapat memuatkan senarai ahli daripada pelayan.',
              style: T.bodySm.copyWith(fontSize: 12, color: AppColors.faint),
            ),
            const SizedBox(height: 12),
            GhostButton(
              label: 'Cuba lagi',
              icon: Icons.refresh_rounded,
              small: true,
              onTap: _load,
            ),
          ],
        ),
      );
    }
    if (rows.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 40),
        alignment: Alignment.center,
        child: Column(
          children: [
            const Icon(
              Icons.search_off_rounded,
              size: 34,
              color: AppColors.faint,
            ),
            const SizedBox(height: 10),
            Text(
              _query.trim().isEmpty && _status == 'TRANSFER'
                  ? 'Tiada permohonan tukar pertubuhan menunggu kelulusan.'
                  : _query.trim().isEmpty && _status == 'BERHENTI'
                      ? 'Tiada permohonan berhenti keahlian menunggu kelulusan.'
                      : 'Tiada ahli sepadan dengan carian.',
              style: T.bodySm.copyWith(fontSize: 12, color: AppColors.faint),
            ),
          ],
        ),
      );
    }
    return _live
        ? _liveTable(rows.cast<LiveUser>())
        : _demoTable(rows.cast<Member>());
  }

  Widget _badge(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.line),
      ),
      child: Text(
        text,
        style: T.bodySm.copyWith(fontSize: 9.5, color: AppColors.inkSoft),
      ),
    );
  }

  Widget _liveTable(List<LiveUser> rows) {
    final transfer = _status == 'TRANSFER';
    final berhenti = _status == 'BERHENTI';
    final pending = transfer || berhenti;
    final selectable =
        _canManage && (pending || rows.any((u) => u.status == 'WAITING'));
    return SimpleTable(
      minWidth: selectable ? 1020 : (pending ? 1060 : 1080),
      columns: [
        if (selectable) const TableCol('', flex: 1),
        const TableCol('Ahli', flex: 5),
        TableCol(
          transfer ? 'Pertubuhan Dipohon' : 'Pertubuhan',
          flex: pending ? 4 : 5,
        ),
        const TableCol('Tel / E-mel', flex: 3),
        if (pending) const TableCol('Tarikh Mohon', flex: 4),
        if (!pending) const TableCol('Yuran', flex: 4),
        const TableCol('', flex: 1, align: TextAlign.right),
      ],
      rows: [
        for (final u in rows)
          [
            if (selectable)
              (pending || u.status == 'WAITING')
                  ? Align(
                      alignment: Alignment.centerLeft,
                      child: SizedBox(
                        width: 30,
                        height: 30,
                        child: Checkbox(
                          value: _selected.contains(u.id),
                          onChanged: (value) => setState(() {
                            if (value == true) {
                              _selected.add(u.id);
                            } else {
                              _selected.remove(u.id);
                            }
                          }),
                          activeColor: AppColors.brand,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                    )
                  : const SizedBox(width: 30, height: 30),
            Row(
              children: [
                MemberAvatar(
                  name: u.name.toUpperCase(),
                  size: 34,
                  photoUrl: facePhotoUrl(u.id, u.faceRegisteredAt),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      LinkText(
                        label: u.name.toUpperCase(),
                        color: AppColors.info,
                        underline: true,
                        onTap: () => _open(u.toMember()),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (u.mykad.isNotEmpty) _badge(u.mykad),
                          if (u.refNo.isNotEmpty) _badge('No. Ahli ${u.refNo}'),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  transfer
                      ? (u.transferName.isEmpty ? '—' : u.transferName)
                      : (u.kawasanName.isEmpty ? '—' : u.kawasanName),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.bodySm.copyWith(
                    fontSize: 11.5,
                    color: AppColors.muted,
                  ),
                ),
                if ((transfer ? u.transferType : u.kawasanType)
                    .isNotEmpty)
                  Text(
                    transfer ? u.transferType : u.kawasanType,
                    style: T.bodySm.copyWith(
                      fontSize: 9.5,
                      color: AppColors.faint,
                    ),
                  ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  u.tel.isEmpty ? '—' : u.tel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.bodySm.copyWith(
                    fontSize: 11.5,
                    color: AppColors.muted,
                  ),
                ),
                Text(
                  u.email.isEmpty ? '' : u.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.bodySm.copyWith(
                    fontSize: 10,
                    color: AppColors.faint,
                  ),
                ),
              ],
            ),
            if (pending)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (transfer ? u.transferDateLabel : u.berhentiDateLabel)
                            .isEmpty
                        ? '—'
                        : (transfer ? u.transferDateLabel : u.berhentiDateLabel),
                    style: T.bodySm.copyWith(
                      fontSize: 11.5,
                      color: AppColors.muted,
                    ),
                  ),
                  if ((transfer ? u.transferExcuse : u.berhentiExcuse)
                      .isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      transfer ? u.transferExcuse : u.berhentiExcuse,
                      style: T.bodySm.copyWith(
                        fontSize: 10,
                        color: AppColors.faint,
                      ),
                    ),
                  ],
                ],
              ),
            if (!pending)
              u.hasFee
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _badge(u.feeLabel),
                        if (u.feeDateLabel.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            u.feeDateLabel,
                            style: T.bodySm.copyWith(
                              fontSize: 10,
                              color: AppColors.faint,
                            ),
                          ),
                        ],
                      ],
                    )
                  : Text(
                      '—',
                      style: T.bodySm.copyWith(
                        fontSize: 11.5,
                        color: AppColors.faint,
                      ),
                    ),
            const Align(
              alignment: Alignment.centerRight,
              child: Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: AppColors.faint,
              ),
            ),
          ],
      ],
      onRowTap: (i) => _open(rows[i].toMember()),
    );
  }

  Widget _demoTable(List<Member> rows) {
    return SimpleTable(
      minWidth: 900,
      columns: const [
        TableCol('Ahli', flex: 5),
        TableCol('Pertubuhan', flex: 3),
        TableCol('Tel / E-mel', flex: 3),
        TableCol('Yuran', flex: 2),
        TableCol('Tarikh Sertai', flex: 2),
        TableCol('', flex: 1, align: TextAlign.right),
      ],
      rows: [
        for (final m in rows)
          [
            Row(
              children: [
                MemberAvatar(name: m.name.toUpperCase(), size: 34),
                const SizedBox(width: 10),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      LinkText(
                        label: m.name.toUpperCase(),
                        color: AppColors.info,
                        underline: true,
                        onTap: () => _open(m),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (m.ic.isNotEmpty) _badge(m.ic),
                          if (m.memberNo.isNotEmpty)
                            _badge('No. Ahli ${m.memberNo}'),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Text(
              m.state.isEmpty ? m.locality : '${m.locality}, ${m.state}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.muted),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  m.phone.isEmpty ? '—' : m.phone,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.bodySm.copyWith(
                    fontSize: 11.5,
                    color: AppColors.muted,
                  ),
                ),
                Text(
                  m.email.isEmpty ? '' : m.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.bodySm.copyWith(
                    fontSize: 10,
                    color: AppColors.faint,
                  ),
                ),
              ],
            ),
            StatusChip(label: m.feeStatus),
            Text(
              m.joined,
              style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.muted),
            ),
            const Align(
              alignment: Alignment.centerRight,
              child: Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: AppColors.faint,
              ),
            ),
          ],
      ],
      onRowTap: (i) => _open(rows[i]),
    );
  }

  void _open(Member member) {
    setState(() => _viewing = member);
  }
}

class _BulkStatusForm extends StatefulWidget {
  const _BulkStatusForm({
    super.key,
    required this.ids,
    required this.action,
    this.type,
  });

  final List<int> ids;
  final String action;
  final String? type;

  @override
  State<_BulkStatusForm> createState() => _BulkStatusFormState();
}

class _BulkStatusFormState extends State<_BulkStatusForm> {
  final _password = TextEditingController();
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (_busy) return;
    final errors = <String, String>{};
    if (_password.text.trim().isEmpty) {
      errors['password'] = 'Masukkan kata laluan anda.';
    }
    if (errors.isNotEmpty) {
      setState(() => _errors = errors);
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
      if (widget.type != null) {
        await Api.updatePendingApplication(
          user: user.id,
          ids: widget.ids,
          type: widget.type!,
          action: widget.action,
          password: _password.text,
        );
      } else {
        await Api.updateUserStatus(
          user: user.id,
          ids: widget.ids,
          action: widget.action,
          password: _password.text,
        );
      }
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

  @override
  Widget build(BuildContext context) {
    final approve = widget.action == 'APPROVE';
    final String banner;
    if (widget.type == 'TRANSFER') {
      banner = approve
          ? '${widget.ids.length} ahli terpilih akan dipindahkan ke pertubuhan dipohon.'
          : '${widget.ids.length} permohonan tukar pertubuhan akan ditolak.';
    } else if (widget.type == 'BERHENTI') {
      banner = approve
          ? '${widget.ids.length} ahli terpilih akan ditetapkan sebagai Tidak Aktif.'
          : '${widget.ids.length} permohonan berhenti keahlian akan ditolak.';
    } else {
      banner = approve
          ? '${widget.ids.length} ahli terpilih akan diluluskan sebagai Aktif.'
          : '${widget.ids.length} ahli terpilih akan ditolak dan ditetapkan sebagai Ditahan.';
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InfoBanner(
          text: banner,
          icon: approve
              ? Icons.verified_user_outlined
              : Icons.warning_amber_rounded,
          tone: approve ? StatusTone.info : StatusTone.danger,
        ),
        const SizedBox(height: 16),
        if (_error != null) ...[
          InfoBanner(
            text: _error!,
            icon: Icons.error_outline_rounded,
            tone: StatusTone.danger,
          ),
          const SizedBox(height: 14),
        ],
        AppTextField(
          label: 'Kata laluan anda',
          hint: 'Masukkan kata laluan',
          controller: _password,
          obscure: true,
          errorText: _errors['password'],
          onChanged: (_) {
            if (_errors.isNotEmpty) setState(() => _errors = const {});
          },
          onFieldSubmitted: (_) => submit(),
        ),
        const SizedBox(height: 12),
        Text(
          'Pengesahan kata laluan diperlukan untuk tindakan ini.',
          style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.faint),
        ),
      ],
    );
  }
}
