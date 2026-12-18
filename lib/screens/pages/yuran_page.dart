import 'package:material_ui/material_ui.dart';

import '../../data/api.dart';
import '../../data/payment_bridge.dart';
import '../../theme/app_theme.dart';
import '../../utils/listing_export.dart';
import '../../widgets/brand.dart';
import '../../widgets/common.dart';
import '../../widgets/member_avatar.dart';

class YuranPage extends StatefulWidget {
  const YuranPage({super.key});

  @override
  State<YuranPage> createState() => _YuranPageState();
}

class _YuranPageState extends State<YuranPage> {
  List<UserFeeRow>? _rows;
  bool _canManage = false;
  bool _loading = false;
  bool _failed = false;
  final Set<int> _selected = {};

  String _statusTab = '';
  String? _methodFilter = 'ALL';
  String? _memberFilter = 'ALL';
  String? _lokalitiFilter = 'ALL';
  final _search = TextEditingController();
  String _query = '';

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
    final user = AppSession.instance.user;
    if (user == null) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final result = await Api.userFeeList(user: user.id);
      if (!mounted) return;
      setState(() {
        _rows = result.rows;
        _canManage = result.canManage;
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

  List<UserFeeRow> get _baseRows {
    return (_rows ?? const <UserFeeRow>[]).where((row) {
      if (_methodFilter != 'ALL' && row.method != _methodFilter) return false;
      if (_memberFilter != 'ALL' && '${row.userId}' != _memberFilter) {
        return false;
      }
      if (_lokalitiFilter != 'ALL' && '${row.lokalitiId}' != _lokalitiFilter) {
        return false;
      }
      return true;
    }).toList();
  }

  List<UserFeeRow> get _queryRows {
    final rows = _baseRows;
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return rows;
    bool hit(UserFeeRow row) =>
        row.userName.toLowerCase().contains(q) ||
        row.mykad.toLowerCase().contains(q) ||
        row.refNo.toLowerCase().contains(q) ||
        row.payRef.toLowerCase().contains(q) ||
        row.feeName.toLowerCase().contains(q) ||
        row.methodLabel.toLowerCase().contains(q) ||
        row.lokalitiShortName.toLowerCase().contains(q);
    return rows.where(hit).toList();
  }

  List<UserFeeRow> get _filtered {
    final rows = _queryRows;
    if (_statusTab.isEmpty) return rows;
    return rows.where((row) => row.status == _statusTab).toList();
  }

  List<PickerOption> get _memberOptions {
    final seen = <int, UserFeeRow>{};
    for (final row in _rows ?? const <UserFeeRow>[]) {
      seen.putIfAbsent(row.userId, () => row);
    }
    final rows = seen.values.toList()
      ..sort((a, b) => a.userName.compareTo(b.userName));
    return [
      const PickerOption(value: 'ALL', label: 'Semua ahli'),
      for (final row in rows)
        PickerOption(
          value: '${row.userId}',
          label: row.userName,
          detail: row.mykad,
        ),
    ];
  }

  List<PickerOption> get _lokalitiOptions {
    final seen = <int, UserFeeRow>{};
    for (final row in _rows ?? const <UserFeeRow>[]) {
      if (row.lokalitiId <= 0) continue;
      seen.putIfAbsent(row.lokalitiId, () => row);
    }
    final rows = seen.values.toList()
      ..sort((a, b) => a.lokalitiShortName.compareTo(b.lokalitiShortName));
    return [
      const PickerOption(value: 'ALL', label: 'Semua pertubuhan'),
      for (final row in rows)
        PickerOption(
          value: '${row.lokalitiId}',
          label: row.lokalitiShortName,
          detail: row.lokalitiType,
        ),
    ];
  }

  static const _methodOptions = [
    PickerOption(value: 'ALL', label: 'Semua kaedah'),
    PickerOption(value: 'CASH', label: 'Tunai'),
    PickerOption(value: 'FPX', label: 'FPX'),
    PickerOption(value: 'CARD', label: 'Kad'),
    PickerOption(value: 'E-WALLET', label: 'E-Wallet'),
  ];

  bool get _allSelected {
    final rows = _filtered;
    return rows.isNotEmpty && rows.every((row) => _selected.contains(row.id));
  }

  double get _selectedTotal {
    var total = 0.0;
    for (final row in _filtered) {
      if (_selected.contains(row.id)) total += row.rm;
    }
    return total;
  }

  String get _selectedPayRef {
    String? ref;
    for (final row in _rows ?? const <UserFeeRow>[]) {
      if (!_selected.contains(row.id)) continue;
      final value = row.payRef.trim();
      if (value.isEmpty) continue;
      if (ref == null) {
        ref = value;
      } else if (ref != value) {
        return '';
      }
    }
    return ref ?? '';
  }

  void _toggleAll(bool? value) {
    setState(() {
      if (value == true) {
        _selected.addAll(_filtered.map((row) => row.id));
      } else {
        _selected.clear();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final rows = _filtered;
    final user = AppSession.instance.user;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          eyebrow: 'Yuran · Kutipan & Tunggakan',
          title: 'Yuran',
          subtitle: 'Pantau rekod yuran ahli bagi pertubuhan anda, rekod bayaran dan padam rekod yang tidak sah.',
          actions: [
            ListingExportButtons(
              title: 'Senarai Yuran',
              headers: () => const [
                'Ahli',
                'No. Ahli',
                'No. Kad Pengenalan',
                'Pertubuhan',
                'Yuran',
                'Tarikh',
                'Kaedah',
                'Jumlah (RM)',
                'Status',
              ],
              rows: () => [
                for (final row in _filtered)
                  [
                    row.userName,
                    row.refNo,
                    row.mykad,
                    row.lokalitiName,
                    row.feeName,
                    row.dateLabel,
                    row.methodLabel,
                    row.rm.toStringAsFixed(2),
                    row.statusLabel,
                  ],
              ],
            ),
            if (_canManage)
              PrimaryButton(
                label: 'Tambah Yuran',
                icon: Icons.add_rounded,
                onTap: _openCreateDialog,
              ),
          ],
        ),
        const SizedBox(height: 22),
        SectionCard(
          title: 'Rekod Yuran',
          trailing: Text(
            '${rows.length} rekod',
            style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.faint),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _statusTabs(),
              const SizedBox(height: 14),
              _filterBar(),
              const SizedBox(height: 16),
              if (_canManage) ...[
                _selectionBar(rows),
                const SizedBox(height: 12),
              ],
              _content(rows, user),
            ],
          ),
        ),
      ],
    );
  }

  Widget _statusTabs() {
    final base = _queryRows;
    double totalFor(String status) {
      var total = 0.0;
      for (final row in base) {
        if (status.isEmpty || row.status == status) total += row.rm;
      }
      return total;
    }

    final entries = [
      const MapEntry('', 'Semua'),
      const MapEntry('WAITING', 'Menunggu'),
      const MapEntry('PAID', 'Dibayar'),
      const MapEntry('HOLD', 'Ditahan'),
    ];
    final tabs = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final entry in entries)
          _statusTabChip(entry.key, entry.value, totalFor(entry.key)),
      ],
    );
    final search = SearchBox(
      hint: 'Cari nama, rujukan...',
      controller: _search,
      onChanged: (value) => setState(() {
        _query = value;
        _selected.clear();
      }),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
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
    );
  }

  Widget _statusTabChip(String key, String label, double total) {
    final active = _statusTab == key;
    return GestureDetector(
      onTap: () {
        if (active) return;
        setState(() {
          _statusTab = key;
          _selected.clear();
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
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
                fontSize: 11.5,
                color: active ? Colors.white : AppColors.inkSoft,
              ),
            ),
            const SizedBox(width: 7),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: active
                    ? Colors.white.withValues(alpha: 0.22)
                    : (total == 0
                          ? Colors.transparent
                          : AppColors.brand.withValues(alpha: 0.12)),
                borderRadius: BorderRadius.circular(99),
                border: !active && total == 0
                    ? Border.all(color: AppColors.line)
                    : null,
              ),
              child: Text(
                'RM ${total.toStringAsFixed(2)}',
                style: T.label.copyWith(
                  fontSize: 10,
                  color: active
                      ? Colors.white
                      : (total == 0 ? AppColors.faint : AppColors.brand),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterBar() {
    final method = SearchPickerField(
      label: 'Kaedah bayaran',
      hint: 'Semua kaedah',
      searchHint: 'Cari kaedah...',
      value: _methodFilter,
      options: _methodOptions,
      onChanged: (v) => setState(() {
        _methodFilter = v ?? 'ALL';
        _selected.clear();
      }),
    );
    final member = SearchPickerField(
      label: 'Ahli',
      hint: 'Semua ahli',
      searchHint: 'Cari nama atau MyKad...',
      value: _memberFilter,
      options: _memberOptions,
      onChanged: (v) => setState(() {
        _memberFilter = v ?? 'ALL';
        _selected.clear();
      }),
    );
    final lokaliti = SearchPickerField(
      label: 'Pertubuhan',
      hint: 'Semua pertubuhan',
      searchHint: 'Cari pertubuhan...',
      value: _lokalitiFilter,
      options: _lokalitiOptions,
      onChanged: (v) => setState(() {
        _lokalitiFilter = v ?? 'ALL';
        _selected.clear();
      }),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 780) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 4, child: method),
                  const SizedBox(width: 12),
                  Expanded(flex: 4, child: member),
                ],
              ),
              const SizedBox(height: 12),
              lokaliti,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 4, child: method),
            const SizedBox(width: 12),
            Expanded(flex: 4, child: member),
            const SizedBox(width: 12),
            Expanded(flex: 4, child: lokaliti),
          ],
        );
      },
    );
  }

  Widget _selectionBar(List<UserFeeRow> rows) {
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
            onTap: rows.isEmpty ? null : () => _toggleAll(!_allSelected),
            borderRadius: BorderRadius.circular(8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 30,
                  height: 30,
                  child: Checkbox(
                    value: _allSelected,
                    onChanged: rows.isEmpty ? null : _toggleAll,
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
                ? '${rows.length} rekod dipaparkan'
                : '${_selected.length} dipilih · RM ${_selectedTotal.toStringAsFixed(2)}',
            style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.muted),
          );
          final actions = _selected.isEmpty
              ? const SizedBox.shrink()
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GhostButton(
                      label: 'Padam',
                      icon: Icons.delete_outline_rounded,
                      danger: true,
                      small: true,
                      onTap: _confirmDelete,
                    ),
                    const SizedBox(width: 10),
                    PrimaryButton(
                      label: 'Daftar Bayaran',
                      icon: Icons.price_check_rounded,
                      small: true,
                      onTap: _openPayDialog,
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

  Widget _content(List<UserFeeRow> rows, LiveUser? user) {
    if (user == null) {
      return _emptyState('Sesi log masuk tidak sah. Sila log masuk semula.');
    }
    if (_loading) {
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
    if (_failed) {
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
              'Tidak dapat memuatkan rekod yuran daripada pelayan.',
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
      return _emptyState(
        _rows == null || _rows!.isEmpty
            ? 'Tiada rekod yuran untuk dipaparkan.'
            : 'Tiada rekod sepadan dengan penapis.',
      );
    }

    final columns = <TableCol>[
      if (_canManage) const TableCol('', flex: 1),
      const TableCol('Ahli', flex: 5),
      const TableCol('Pertubuhan', flex: 3),
      const TableCol('Yuran', flex: 3),
      const TableCol('Tarikh', flex: 2),
      const TableCol('Kaedah', flex: 2),
      const TableCol('Jumlah', flex: 2, align: TextAlign.right),
      const TableCol('Status', flex: 2, align: TextAlign.right),
    ];

    return SimpleTable(
      minWidth: 960,
      columns: columns,
      rows: [
        for (final row in rows)
          [
            if (_canManage)
              Align(
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: 30,
                  height: 30,
                  child: Checkbox(
                    value: _selected.contains(row.id),
                    onChanged: (value) => setState(() {
                      if (value == true) {
                        _selected.add(row.id);
                      } else {
                        _selected.remove(row.id);
                      }
                    }),
                    activeColor: AppColors.brand,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ),
            Row(
              children: [
                MemberAvatar(name: row.userName, size: 32),
                const SizedBox(width: 10),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        row.userName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.label.copyWith(
                          fontSize: 11.5,
                          color: AppColors.ink,
                        ),
                      ),
                      Text(
                        row.refNo,
                        style: T.bodySm.copyWith(
                          fontSize: 10,
                          color: AppColors.faint,
                        ),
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
                  row.lokalitiName.isEmpty ? '—' : row.lokalitiName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.bodySm.copyWith(
                    fontSize: 11.5,
                    color: AppColors.muted,
                  ),
                ),
                if (row.lokalitiType.isNotEmpty)
                  Text(
                    row.lokalitiType,
                    style: T.bodySm.copyWith(
                      fontSize: 9.5,
                      color: AppColors.faint,
                    ),
                  ),
              ],
            ),
            Text(
              row.feeName,
              style: T.bodySm.copyWith(
                fontSize: 11.5,
                color: AppColors.inkSoft,
              ),
            ),
            Text(
              row.dateLabel,
              style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.muted),
            ),
            Text(
              row.methodLabel,
              style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.muted),
            ),
            Text(
              'RM ${row.rm.toStringAsFixed(2)}',
              style: T.label.copyWith(fontSize: 11.5, color: AppColors.ink),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: StatusChip(
                label: row.statusLabel,
                tone: _statusTone(row.status),
              ),
            ),
          ],
      ],
    );
  }

  Widget _emptyState(String message) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 40),
      alignment: Alignment.center,
      child: Column(
        children: [
          const Icon(
            Icons.receipt_long_rounded,
            size: 34,
            color: AppColors.faint,
          ),
          const SizedBox(height: 10),
          Text(
            message,
            style: T.bodySm.copyWith(fontSize: 12, color: AppColors.faint),
          ),
        ],
      ),
    );
  }

  StatusTone _statusTone(String status) {
    switch (status) {
      case 'PAID':
        return StatusTone.success;
      case 'WAITING':
        return StatusTone.warning;
      case 'HOLD':
        return StatusTone.danger;
      default:
        return StatusTone.neutral;
    }
  }

  Future<void> _confirmDelete() async {
    final ids = _selected.toList();
    final formKey = GlobalKey<_DeleteFormState>();
    final done = await showAppDialog<bool>(
      context,
      title: 'Padam Rekod Yuran',
      subtitle: '${ids.length} rekod terpilih akan dipadam secara kekal.',
      width: 480,
      actions: [
        GhostButton(
          label: 'Batal',
          onTap: () => Navigator.of(context).pop(false),
        ),
        PrimaryButton(
          label: 'Padam',
          icon: Icons.delete_outline_rounded,
          color: AppColors.danger,
          onTap: () => formKey.currentState?.submit(),
        ),
      ],
      child: _DeleteForm(key: formKey, ids: ids),
    );
    if (done == true && mounted) {
      showAppSnack(context, '${ids.length} rekod yuran dipadam.');
      _load();
    }
  }

  Future<void> _openPayDialog() async {
    final ids = _selected.toList();
    final total = _selectedTotal;
    final initialPayRef = _selectedPayRef;
    final formKey = GlobalKey<_PayFormState>();
    final done = await showAppDialog<FeePayResult>(
      context,
      title: 'Daftar Bayaran Yuran',
      subtitle: 'Rekod bayaran bagi ${ids.length} rekod terpilih.',
      width: 520,
      actions: [
        GhostButton(
          label: 'Batal',
          onTap: () => Navigator.of(context).pop(),
        ),
        PrimaryButton(
          label: 'Simpan Bayaran',
          icon: Icons.check_rounded,
          onTap: () => formKey.currentState?.submit(),
        ),
      ],
      child: _PayForm(
        key: formKey,
        ids: ids,
        total: total,
        initialPayRef: initialPayRef,
      ),
    );
    if (done == null || !mounted) return;
    if (done.paymentUrl.isNotEmpty) {
      await _showToyyibPayPrompt(done.paymentUrl);
      if (mounted) _load();
      return;
    }
    showAppSnack(context, 'Bayaran ${ids.length} rekod yuran direkodkan.');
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

  Future<void> _openCreateDialog() async {
    final formKey = GlobalKey<_CreateFeeFormState>();
    final done = await showAppDialog<bool>(
      context,
      title: 'Daftar Yuran',
      subtitle: 'Rekod yuran baharu akan ditetapkan sebagai Dibayar.',
      width: 520,
      actions: [
        GhostButton(
          label: 'Batal',
          onTap: () => Navigator.of(context).pop(false),
        ),
        PrimaryButton(
          label: 'Simpan Yuran',
          icon: Icons.check_rounded,
          onTap: () => formKey.currentState?.submit(),
        ),
      ],
      child: _CreateFeeForm(
        key: formKey,
        actorId: AppSession.instance.user?.id ?? 0,
      ),
    );
    if (done == true && mounted) {
      showAppSnack(context, 'Rekod yuran baharu direkodkan sebagai Dibayar.');
      _load();
    }
  }
}

class _DeleteForm extends StatefulWidget {
  const _DeleteForm({super.key, required this.ids});

  final List<int> ids;

  @override
  State<_DeleteForm> createState() => _DeleteFormState();
}

class _DeleteFormState extends State<_DeleteForm> {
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
      await Api.deleteUserFees(
        user: user.id,
        ids: widget.ids,
        password: _password.text,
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

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InfoBanner(
          text:
              '${widget.ids.length} rekod yuran akan dipadam secara kekal dan tidak boleh dikembalikan.',
          icon: Icons.warning_amber_rounded,
          tone: StatusTone.danger,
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
          'Pengesahan kata laluan diperlukan untuk tindakan pemadaman.',
          style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.faint),
        ),
      ],
    );
  }
}

class _PayForm extends StatefulWidget {
  const _PayForm({
    super.key,
    required this.ids,
    required this.total,
    this.initialPayRef = '',
  });

  final List<int> ids;
  final double total;
  final String initialPayRef;

  @override
  State<_PayForm> createState() => _PayFormState();
}

class _PayFormState extends State<_PayForm> {
  final _payRef = TextEditingController();
  final _password = TextEditingController();
  String _method = 'CASH';
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _payRef.dispose();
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
      final result = await Api.payUserFees(
        user: user.id,
        ids: widget.ids,
        method: _method,
        payRef: _payRef.text.trim(),
        password: _password.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop(result);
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.brandTint,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.brand.withValues(alpha: 0.25)),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.payments_rounded,
                size: 18,
                color: AppColors.brandDeep,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  '${widget.ids.length} rekod · Jumlah RM ${widget.total.toStringAsFixed(2)}',
                  style: T.label.copyWith(fontSize: 12, color: AppColors.ink),
                ),
              ),
            ],
          ),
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
        Text(
          'Kaedah bayaran',
          style: T.label.copyWith(fontSize: 12, color: AppColors.inkSoft),
        ),
        const SizedBox(height: 8),
        SearchPickerField(
          hint: 'Pilih kaedah',
          searchHint: 'Cari kaedah...',
          value: _method,
          errorText: _errors['method'],
          options: const [
            PickerOption(value: 'CASH', label: 'Tunai'),
            PickerOption(value: 'FPX', label: 'FPX'),
            PickerOption(value: 'CARD', label: 'Kad'),
            PickerOption(value: 'E-WALLET', label: 'E-Wallet'),
          ],
          onChanged: (v) => setState(() {
            _method = v ?? _method;
            if (_method == 'FPX' && widget.initialPayRef.isNotEmpty) {
              _payRef.text = widget.initialPayRef;
            }
          }),
        ),
        const SizedBox(height: 14),
        AppTextField(
          label: 'No. rujukan bayaran (pilihan)',
          hint: 'Contoh: FPX123456',
          controller: _payRef,
          errorText: _errors['pay_ref'],
        ),
        const SizedBox(height: 14),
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
          _method == 'FPX'
              ? 'Anda akan dibawa ke ToyyibPay untuk pembayaran FPX. Status rekod kekal Menunggu sehingga pembayaran berjaya.'
              : 'Status rekod terpilih akan ditukar kepada Dibayar.',
          style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.faint),
        ),
      ],
    );
  }
}

class _CreateFeeForm extends StatefulWidget {
  const _CreateFeeForm({super.key, required this.actorId});

  final int actorId;

  @override
  State<_CreateFeeForm> createState() => _CreateFeeFormState();
}

class _CreateFeeFormState extends State<_CreateFeeForm> {
  final _payRef = TextEditingController();
  final _password = TextEditingController();
  List<FeeInfo>? _fees;
  List<FeeMemberInfo>? _members;
  String? _loadError;
  String? _feeId;
  String? _memberId;
  String _method = 'CASH';
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadOptions();
  }

  @override
  void dispose() {
    _payRef.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _loadOptions() async {
    try {
      final fees = await Api.fees();
      final members = await Api.feeMembers(user: widget.actorId);
      if (!mounted) return;
      setState(() {
        _fees = fees;
        _members = members;
      });
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _loadError = 'Senarai yuran dan ahli tidak dapat dimuatkan.',
      );
    }
  }

  FeeInfo? get _selectedFee {
    final id = int.tryParse(_feeId ?? '');
    if (id == null) return null;
    for (final fee in _fees ?? const <FeeInfo>[]) {
      if (fee.id == id) return fee;
    }
    return null;
  }

  void _clearError(String key) {
    if (_errors.containsKey(key)) {
      setState(() => _errors = Map.of(_errors)..remove(key));
    }
  }

  Future<void> submit() async {
    if (_busy) return;
    final errors = <String, String>{};
    final fee = int.tryParse(_feeId ?? '') ?? 0;
    final member = int.tryParse(_memberId ?? '') ?? 0;
    if (fee <= 0) errors['fees'] = 'Pilih jenis yuran.';
    if (member <= 0) errors['member'] = 'Pilih ahli.';
    if (_password.text.trim().isEmpty) {
      errors['password'] = 'Masukkan kata laluan anda.';
    }
    if (errors.isNotEmpty) {
      setState(() => _errors = errors);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _errors = const {};
    });
    try {
      await Api.createUserFee(
        user: widget.actorId,
        member: member,
        fees: fee,
        method: _method,
        payRef: _payRef.text.trim(),
        password: _password.text,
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

  @override
  Widget build(BuildContext context) {
    if (_fees == null || _members == null) {
      if (_loadError == null) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _loadError!,
            style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.danger),
          ),
          const SizedBox(height: 10),
          GhostButton(
            label: 'Cuba lagi',
            small: true,
            onTap: () {
              setState(() => _loadError = null);
              _loadOptions();
            },
          ),
        ],
      );
    }

    final fee = _selectedFee;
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
        SearchPickerField(
          label: 'Jenis yuran',
          hint: 'Pilih jenis yuran',
          searchHint: 'Cari jenis yuran...',
          value: _feeId,
          errorText: _errors['fees'],
          options: [
            for (final item in _fees!)
              PickerOption(
                value: '${item.id}',
                label: item.name,
                detail: '${item.iso} · ${item.amountLabel}',
              ),
          ],
          onChanged: (v) {
            setState(() {
              _feeId = v;
              _errors = Map.of(_errors)..remove('fees');
            });
          },
        ),
        const SizedBox(height: 14),
        SearchPickerField(
          label: 'Ahli',
          hint: 'Pilih ahli',
          searchHint: 'Cari nama atau MyKad...',
          value: _memberId,
          errorText: _errors['member'],
          options: [
            for (final item in _members!)
              PickerOption(
                value: '${item.id}',
                label: item.name,
                detail: item.mykad.isEmpty ? item.lokalitiName : item.mykad,
              ),
          ],
          onChanged: (v) {
            setState(() {
              _memberId = v;
              _errors = Map.of(_errors)..remove('member');
            });
          },
        ),
        const SizedBox(height: 14),
        Text(
          'Kaedah bayaran',
          style: T.label.copyWith(fontSize: 12, color: AppColors.inkSoft),
        ),
        const SizedBox(height: 8),
        SearchPickerField(
          hint: 'Pilih kaedah',
          searchHint: 'Cari kaedah...',
          value: _method,
          errorText: _errors['method'],
          options: const [
            PickerOption(value: 'CASH', label: 'Tunai'),
            PickerOption(value: 'FPX', label: 'FPX'),
            PickerOption(value: 'CARD', label: 'Kad'),
            PickerOption(value: 'E-WALLET', label: 'E-Wallet'),
          ],
          onChanged: (v) => setState(() => _method = v ?? _method),
        ),
        const SizedBox(height: 14),
        AppTextField(
          label: 'No. rujukan bayaran (pilihan)',
          hint: 'Contoh: FPX123456',
          controller: _payRef,
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.brandTint,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.brand.withValues(alpha: 0.25)),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.payments_rounded,
                size: 18,
                color: AppColors.brandDeep,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  'Jumlah yuran',
                  style: T.bodySm.copyWith(
                    fontSize: 11.5,
                    color: AppColors.inkSoft,
                  ),
                ),
              ),
              Text(
                fee == null ? '—' : 'RM ${fee.rm.toStringAsFixed(2)}',
                style: T.label.copyWith(
                  fontSize: 15,
                  color: AppColors.brandDeep,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AppTextField(
          label: 'Kata laluan anda',
          hint: 'Masukkan kata laluan',
          controller: _password,
          obscure: true,
          errorText: _errors['password'],
          onChanged: (_) => _clearError('password'),
          onFieldSubmitted: (_) => submit(),
        ),
        const SizedBox(height: 12),
        Text(
          'Status rekod baharu ditetapkan sebagai Dibayar.',
          style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.faint),
        ),
      ],
    );
  }
}
