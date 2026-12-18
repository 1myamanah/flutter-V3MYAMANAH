import 'package:material_ui/material_ui.dart';

import '../../data/api.dart';
import '../../theme/app_theme.dart';
import '../../utils/listing_export.dart';
import '../../utils/web_compat.dart';
import '../../widgets/common.dart';
import '../../widgets/date_field.dart';

class KewanganPage extends StatefulWidget {
  const KewanganPage({super.key});

  @override
  State<KewanganPage> createState() => _KewanganPageState();
}

class _KewanganPageState extends State<KewanganPage> {
  FinanceTransList? _data;
  List<FinanceAccInfo> _accs = const [];
  List<FinanceTypeInfo> _types = const [];
  List<BankInfo> _banks = const [];
  bool _loading = false;
  bool _failed = false;

  String _tab = 'ALL';
  String _start = '${DateTime.now().year}-01-01';
  String _end = '${DateTime.now().year}-12-31';
  String? _typeFilter = 'ALL';
  String? _accFilter = 'ALL';
  final _search = TextEditingController();
  String _query = '';

  bool get _live => AppSession.instance.isLive;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (_live) _load();
  }

  Future<void> _load() async {
    if (!_live) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final data = await Api.financeTrans(
        start: _start,
        end: _end,
        type: _typeFilter == null || _typeFilter == 'ALL'
            ? null
            : int.tryParse(_typeFilter!),
        acc: _accFilter == null || _accFilter == 'ALL'
            ? null
            : int.tryParse(_accFilter!),
      );
      final accs = await Api.financeAccs();
      final banks = await Api.banks();
      var types = _types;
      if (types.isEmpty) types = await Api.financeTypes();
      if (!mounted) return;
      setState(() {
        _data = data;
        _accs = accs;
        _banks = banks;
        _types = types;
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

  List<FinanceTransInfo> get _rows => _data?.rows ?? const [];

  List<FinanceTransInfo> get _visible {
    Iterable<FinanceTransInfo> rows = _rows;
    if (_tab == 'IN') rows = rows.where((t) => t.isIncome);
    if (_tab == 'OUT') rows = rows.where((t) => !t.isIncome);
    if (_query.isNotEmpty) {
      rows = rows.where(
        (t) =>
            t.transNo.toLowerCase().contains(_query) ||
            t.note.toLowerCase().contains(_query) ||
            t.bank.toLowerCase().contains(_query) ||
            t.accNo.toLowerCase().contains(_query) ||
            t.typeName.toLowerCase().contains(_query),
      );
    }
    return rows.toList();
  }

  double get _openingBalance {
    final base = _data?.openingBalance ?? 0;
    final visibleIds = _visible.map((t) => t.id).toSet();
    var hiddenNet = 0.0;
    for (final t in _rows) {
      if (!visibleIds.contains(t.id)) {
        hiddenNet += t.isIncome ? t.amount : -t.amount;
      }
    }
    return base + hiddenNet;
  }

  List<PickerOption> get _typeOptions => [
    const PickerOption(value: 'ALL', label: 'Semua jenis transaksi'),
    for (final type in _types)
      PickerOption(
        value: '${type.id}',
        label: type.name,
        detail: type.isIncome ? 'Pendapatan' : 'Perbelanjaan',
      ),
  ];

  List<FinanceAccInfo> get _scopedAccs {
    final scopeId = AppSession.instance.scopeId;
    if (scopeId <= 0) return _accs;
    return _accs.where((acc) => acc.locality == scopeId).toList();
  }

  List<PickerOption> get _accOptions {
    return [
      const PickerOption(value: 'ALL', label: 'Semua akaun bank'),
      for (final acc in _scopedAccs)
        PickerOption(
          value: '${acc.id}',
          label: acc.bank.isEmpty ? 'Akaun Bank' : acc.bank,
          detail: acc.accNo.isEmpty ? 'Tunai di tangan' : acc.accNo,
        ),
    ];
  }

  String _formatted(double value) {
    final negative = value < 0;
    final fixed = value.abs().toStringAsFixed(2);
    final parts = fixed.split('.');
    final whole = parts[0];
    final buffer = StringBuffer();
    for (var i = 0; i < whole.length; i++) {
      if (i > 0 && (whole.length - i) % 3 == 0) buffer.write(',');
      buffer.write(whole[i]);
    }
    return '${negative ? '-' : ''}${buffer.toString()}.${parts[1]}';
  }

  String _money(double value) => 'RM ${_formatted(value)}';

  Future<void> _addAcc() async {
    final formKey = GlobalKey<_FinanceAccFormState>();
    final done = await showAppDialog<bool>(
      context,
      title: 'Akaun Bank Baharu',
      subtitle: 'Daftar akaun bank untuk modul kewangan.',
      width: 520,
      actions: [
        GhostButton(
          label: 'Batal',
          onTap: () => Navigator.of(context).pop(false),
        ),
        PrimaryButton(
          label: 'Simpan Akaun',
          icon: Icons.check_rounded,
          onTap: () => formKey.currentState?.submit(),
        ),
      ],
      child: _FinanceAccForm(key: formKey, banks: _banks),
    );
    if (done == true && mounted) {
      showAppSnack(context, 'Akaun bank berjaya didaftarkan.');
      _load();
    }
  }

  Future<void> _addTrans() async {
    if (_scopedAccs.isEmpty) {
      showAppSnack(
        context,
        'Daftar akaun bank terlebih dahulu melalui butang + Acc.',
      );
      return;
    }
    final formKey = GlobalKey<_FinanceTransFormState>();
    final done = await showAppDialog<bool>(
      context,
      title: 'Transaksi Baharu',
      subtitle: 'Rekod transaksi pendapatan atau perbelanjaan.',
      width: 620,
      actions: [
        GhostButton(
          label: 'Batal',
          onTap: () => Navigator.of(context).pop(false),
        ),
        PrimaryButton(
          label: 'Simpan Transaksi',
          icon: Icons.check_rounded,
          onTap: () => formKey.currentState?.submit(),
        ),
      ],
      child: _FinanceTransForm(key: formKey, accs: _scopedAccs, types: _types),
    );
    if (done == true && mounted) {
      showAppSnack(context, 'Transaksi berjaya direkodkan.');
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          eyebrow: 'Kewangan · Akaun & Transaksi',
          title: 'Kewangan',
          subtitle: 'Rekod aliran tunai pertubuhan, bantuan kebajikan dan perbelanjaan operasi secara telus.',
          actions: [
            ListingExportButtons(
              title: 'Transaksi Kewangan',
              pdfExport: (context, title) => exportFinanceLedgerPdf(
                context: context,
                title: title,
                rows: _visible,
                openingBalance: _openingBalance,
                accounts: _scopedAccs,
              ),
              headers: () => const [
                'Rujukan',
                'Keterangan',
                'Bank',
                'Tarikh',
                'Trans Type',
                'Ope',
                'Jumlah (RM)',
              ],
              rows: () => [
                for (final t in _visible)
                  [
                    t.transNo,
                    t.note,
                    t.bankAcc,
                    t.dateLabel,
                    t.typeName,
                    t.isIncome ? 'Pendapatan' : 'Perbelanjaan',
                    '${t.isIncome ? '+' : '-'}${t.amount.toStringAsFixed(2)}',
                  ],
              ],
            ),
            GhostButton(
              label: '+ Acc',
              icon: Icons.account_balance_outlined,
              onTap: _addAcc,
            ),
            PrimaryButton(
              label: 'Trans',
              icon: Icons.add_rounded,
              onTap: _addTrans,
            ),
          ],
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 900
                ? 4
                : (constraints.maxWidth >= 560 ? 2 : 1);
            return StatGrid(
              gap: 12,
              columns: columns,
              children: _summaryTiles(),
            );
          },
        ),
        const SizedBox(height: 16),
        FilterPills(
          options: const ['Semua', 'Pendapatan', 'Perbelanjaan'],
          selected: _tab == 'IN'
              ? 'Pendapatan'
              : _tab == 'OUT'
              ? 'Perbelanjaan'
              : 'Semua',
          counts: {
            'Semua': _rows.length,
            'Pendapatan': _rows.where((t) => t.isIncome).length,
            'Perbelanjaan': _rows.where((t) => !t.isIncome).length,
          },
          onSelected: (value) => setState(() {
            _tab = value == 'Pendapatan'
                ? 'IN'
                : value == 'Perbelanjaan'
                ? 'OUT'
                : 'ALL';
          }),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Transaksi Kewangan',
          trailing: _summaryBadges(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final startField = DatePickerField(
                    label: 'Tarikh Mula',
                    value: _start,
                    onChanged: (value) {
                      setState(() => _start = value ?? '');
                      _load();
                    },
                  );
                  final endField = DatePickerField(
                    label: 'Tarikh Akhir',
                    value: _end,
                    onChanged: (value) {
                      setState(() => _end = value ?? '');
                      _load();
                    },
                  );
                  final accField = SearchPickerField(
                    label: 'Akaun Bank',
                    hint: 'Semua akaun bank',
                    options: _accOptions,
                    value: _accFilter,
                    onChanged: (value) {
                      setState(() => _accFilter = value ?? 'ALL');
                      _load();
                    },
                  );
                  final typeField = SearchPickerField(
                    label: 'Trans Type',
                    hint: 'Semua jenis transaksi',
                    options: _typeOptions,
                    value: _typeFilter,
                    onChanged: (value) {
                      setState(() => _typeFilter = value ?? 'ALL');
                      _load();
                    },
                  );
                  final search = Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Cari',
                        style: T.label.copyWith(
                          fontSize: 12,
                          color: AppColors.inkSoft,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SearchBox(
                        hint: 'Cari transaksi...',
                        controller: _search,
                        onChanged: (value) =>
                            setState(() => _query = value.trim().toLowerCase()),
                      ),
                    ],
                  );
                  if (constraints.maxWidth < 1000) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            SizedBox(width: 180, child: startField),
                            SizedBox(width: 180, child: endField),
                            SizedBox(width: 300, child: accField),
                            SizedBox(width: 340, child: typeField),
                          ],
                        ),
                        const SizedBox(height: 12),
                        search,
                      ],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 3, child: startField),
                      const SizedBox(width: 12),
                      Expanded(flex: 3, child: endField),
                      const SizedBox(width: 12),
                      Expanded(flex: 4, child: accField),
                      const SizedBox(width: 12),
                      Expanded(flex: 5, child: typeField),
                      const SizedBox(width: 12),
                      SizedBox(width: 240, child: search),
                    ],
                  );
                },
              ),
              const SizedBox(height: 18),
              _content(),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _summaryTiles() {
    final accs = _scopedAccs;
    if (accs.isEmpty) {
      return const [
        MiniStat(
          label: 'BAKI AKAUN',
          value: 'RM 0.00',
          caption: 'Tiada akaun bagi pertubuhan ini',
          icon: Icons.account_balance_wallet_outlined,
        ),
      ];
    }
    return [
      for (final acc in accs)
        MiniStat(
          label: acc.isCash
              ? 'BAKI TUNAI DI TANGAN'
              : (acc.bank.isEmpty ? 'AKAUN BANK' : acc.bank.toUpperCase()),
          value: _money(acc.balance),
          caption: acc.isCash
              ? (acc.accNo.isEmpty ? 'Tunai di tangan' : acc.accNo)
              : (acc.accNo.isEmpty ? 'Belum berdaftar' : acc.accNo),
          icon: acc.isCash
              ? Icons.payments_outlined
              : Icons.account_balance_rounded,
          tint: acc.isCash ? AppColors.successSoft : AppColors.infoSoft,
          iconColor: acc.isCash ? AppColors.success : AppColors.info,
          valueColor: acc.balance < 0 ? AppColors.danger : null,
        ),
    ];
  }

  Widget _summaryBadges() {
    var income = 0.0;
    var expense = 0.0;
    for (final t in _visible) {
      if (t.isIncome) {
        income += t.amount;
      } else {
        expense += t.amount;
      }
    }
    if (_tab == 'IN') return _sumBadge(true, income);
    if (_tab == 'OUT') return _sumBadge(false, expense);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _sumBadge(true, income),
        const SizedBox(width: 8),
        _sumBadge(false, expense),
      ],
    );
  }

  Widget _sumBadge(bool income, double value) {
    final color = income ? AppColors.success : AppColors.danger;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: income ? AppColors.successSoft : AppColors.dangerSoft,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            income ? Icons.south_west_rounded : Icons.north_east_rounded,
            size: 12,
            color: color,
          ),
          const SizedBox(width: 4),
          Text(
            '${income ? '+' : '−'} RM ${_formatted(value)}',
            style: T.label.copyWith(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _content() {
    if (!_live) {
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
              'Tidak dapat memuatkan transaksi daripada pelayan.',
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
    final rows = _visible;
    if (rows.isEmpty) {
      return _emptyState(
        _rows.isEmpty
            ? 'Tiada transaksi untuk dipaparkan.'
            : 'Tiada transaksi sepadan dengan penapis.',
      );
    }
    return SimpleTable(
      minWidth: 900,
      columns: const [
        TableCol('Rujukan', flex: 2),
        TableCol('Keterangan', flex: 4),
        TableCol('Bank', flex: 3),
        TableCol('Tarikh', flex: 2),
        TableCol('Trans Type', flex: 3),
        TableCol('Jumlah', flex: 2, align: TextAlign.right),
      ],
      rows: [
        for (final t in rows)
          [
            Text(
              t.transNo,
              style: T.label.copyWith(fontSize: 11, color: AppColors.muted),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    t.note,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: T.label.copyWith(
                      fontSize: 11.5,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                if (t.attach.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Tooltip(
                    message: 'Lihat lampiran',
                    child: InkWell(
                      onTap: () => openExternal(t.attachUrl),
                      borderRadius: BorderRadius.circular(6),
                      child: const Padding(
                        padding: EdgeInsets.all(3),
                        child: Icon(
                          Icons.attach_file_rounded,
                          size: 14,
                          color: AppColors.brand,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            Text(
              t.bankAcc,
              style: T.bodySm.copyWith(fontSize: 11, color: AppColors.muted),
            ),
            Text(
              t.dateLabel,
              style: T.bodySm.copyWith(fontSize: 11, color: AppColors.muted),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.typeName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.label.copyWith(
                    fontSize: 11,
                    color: AppColors.inkSoft,
                  ),
                ),
                const SizedBox(height: 3),
                _opeChip(t),
              ],
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                '${t.isIncome ? '+' : '−'} RM ${_formatted(t.amount)}',
                style: T.label.copyWith(
                  fontSize: 11.5,
                  color: t.isIncome ? AppColors.success : AppColors.danger,
                ),
              ),
            ),
          ],
      ],
    );
  }

  Widget _opeChip(FinanceTransInfo t) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: t.isIncome ? AppColors.successSoft : AppColors.dangerSoft,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        t.isIncome ? 'PENDAPATAN' : 'PERBELANJAAN',
        style: T.label.copyWith(
          fontSize: 8.5,
          fontWeight: FontWeight.w800,
          color: t.isIncome ? AppColors.success : AppColors.danger,
        ),
      ),
    );
  }

  Widget _emptyState(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 30),
      alignment: Alignment.center,
      child: Column(
        children: [
          const Icon(
            Icons.receipt_long_outlined,
            size: 30,
            color: AppColors.faint,
          ),
          const SizedBox(height: 8),
          Text(
            text,
            style: T.bodySm.copyWith(fontSize: 12, color: AppColors.faint),
          ),
        ],
      ),
    );
  }
}

class _FinanceAccForm extends StatefulWidget {
  const _FinanceAccForm({super.key, required this.banks});

  final List<BankInfo> banks;

  @override
  State<_FinanceAccForm> createState() => _FinanceAccFormState();
}

class _FinanceAccFormState extends State<_FinanceAccForm> {
  String? _bank;
  final _accNo = TextEditingController();
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _accNo.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (_busy) return;
    final user = AppSession.instance.user;
    if (user == null) return;
    setState(() {
      _busy = true;
      _error = null;
      _errors = const {};
    });
    try {
      await Api.createFinanceAcc(
        user: user.id,
        bank: _bank ?? '',
        accNo: _accNo.text.trim(),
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
        if (_error != null) ...[
          InfoBanner(
            text: _error!,
            icon: Icons.error_outline_rounded,
            tone: StatusTone.danger,
          ),
          const SizedBox(height: 14),
        ],
        SearchPickerField(
          label: 'Nama Bank',
          hint: 'Pilih bank',
          searchHint: 'Cari bank...',
          options: [
            for (final bank in widget.banks)
              if (!bank.isCash)
                PickerOption(
                  value: bank.name,
                  label: bank.name,
                  detail: bank.iso,
                ),
          ],
          value: _bank,
          errorText: _errors['bank'],
          onChanged: (value) {
            setState(() {
              _bank = value;
              if (_errors.isNotEmpty) _errors = const {};
            });
          },
        ),
        const SizedBox(height: 14),
        AppTextField(
          label: 'No. Akaun',
          hint: '5142 7788 001',
          controller: _accNo,
          errorText: _errors['acc_no'],
          onChanged: (_) {
            if (_errors.isNotEmpty) setState(() => _errors = const {});
          },
        ),
        const SizedBox(height: 14),
        const InfoBanner(
          text: 'Akaun baharu akan digunakan untuk rekod transaksi kewangan.',
          icon: Icons.account_balance_outlined,
        ),
      ],
    );
  }
}

class _FinanceTransForm extends StatefulWidget {
  const _FinanceTransForm({super.key, required this.accs, required this.types});

  final List<FinanceAccInfo> accs;
  final List<FinanceTypeInfo> types;

  @override
  State<_FinanceTransForm> createState() => _FinanceTransFormState();
}

class _FinanceTransFormState extends State<_FinanceTransForm> {
  late String _date = _isoDate(DateTime.now());
  String? _acc;
  String? _type;
  final _note = TextEditingController();
  final _amount = TextEditingController();
  String _attachName = '';
  String _attachData = '';
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

  static String _isoDate(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  FinanceTypeInfo? get _selectedType {
    for (final type in widget.types) {
      if ('${type.id}' == _type) return type;
    }
    return null;
  }

  @override
  void dispose() {
    _note.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _pickAttachment() async {
    final picked = await pickFileData(
      accept: '.pdf,.jpg,.jpeg,.png,.webp,.doc,.docx,.xls,.xlsx,.csv,.txt',
      maxBytes: 8 * 1024 * 1024,
    );
    if (!mounted) return;
    if (picked.tooLarge) {
      showAppSnack(context, 'Saiz lampiran melebihi 8MB.', error: true);
      return;
    }
    final file = picked.file;
    if (file == null) return;
    setState(() {
      _attachName = file.name;
      _attachData = file.dataUrl;
      if (_errors['attachment'] != null) _errors = const {};
    });
  }

  Future<void> submit() async {
    if (_busy) return;
    final user = AppSession.instance.user;
    if (user == null) return;
    setState(() {
      _busy = true;
      _error = null;
      _errors = const {};
    });
    try {
      await Api.createFinanceTrans(
        user: user.id,
        date: _date,
        acc: int.tryParse(_acc ?? '') ?? 0,
        type: int.tryParse(_type ?? '') ?? 0,
        note: _note.text.trim(),
        amount: double.tryParse(_amount.text.trim().replaceAll(',', '')) ?? 0,
        attachmentName: _attachData.isEmpty ? null : _attachName,
        attachmentData: _attachData.isEmpty ? null : _attachData,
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
    final selected = _selectedType;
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
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: DatePickerField(
                label: 'Tarikh',
                value: _date,
                allowClear: false,
                errorText: _errors['date'],
                onChanged: (value) {
                  if (value != null) setState(() => _date = value);
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AppTextField(
                label: 'Jumlah (RM)',
                hint: '0.00',
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                errorText: _errors['amount'],
                onChanged: (_) {
                  if (_errors.isNotEmpty) setState(() => _errors = const {});
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        SearchPickerField(
          label: 'Akaun Bank',
          hint: 'Pilih akaun bank',
          options: [
            for (final acc in widget.accs)
              PickerOption(
                value: '${acc.id}',
                label: acc.bank,
                detail: acc.accNo,
              ),
          ],
          value: _acc,
          errorText: _errors['acc'],
          onChanged: (value) {
            setState(() {
              _acc = value;
              if (_errors['acc'] != null) _errors = const {};
            });
          },
        ),
        const SizedBox(height: 14),
        SearchPickerField(
          label: 'Trans Type',
          hint: 'Pilih jenis transaksi',
          options: [
            for (final type in widget.types)
              PickerOption(
                value: '${type.id}',
                label: type.name,
                detail: type.isIncome ? 'Pendapatan' : 'Perbelanjaan',
              ),
          ],
          value: _type,
          errorText: _errors['type'],
          onChanged: (value) {
            setState(() {
              _type = value;
              if (_errors['type'] != null) _errors = const {};
            });
          },
        ),
        const SizedBox(height: 14),
        AppTextField(
          label: 'Keterangan',
          hint: 'Contoh: Bayaran sewa pejabat Disember',
          controller: _note,
          errorText: _errors['note'],
          onChanged: (_) {
            if (_errors.isNotEmpty) setState(() => _errors = const {});
          },
        ),
        const SizedBox(height: 14),
        Text(
          'Lampiran (pilihan)',
          style: T.label.copyWith(fontSize: 12, color: AppColors.inkSoft),
        ),
        const SizedBox(height: 8),
        if (_attachData.isEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: GhostButton(
              label: 'Pilih Fail',
              icon: Icons.upload_file_rounded,
              small: true,
              onTap: _pickAttachment,
            ),
          )
        else
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF9FAFC),
              borderRadius: BorderRadius.circular(AppRadius.button),
              border: Border.all(color: AppColors.line),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.attach_file_rounded,
                  size: 15,
                  color: AppColors.brand,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _attachName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.label.copyWith(
                      fontSize: 11.5,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                InkWell(
                  onTap: () => setState(() {
                    _attachName = '';
                    _attachData = '';
                  }),
                  child: const Padding(
                    padding: EdgeInsets.all(3),
                    child: Icon(
                      Icons.close_rounded,
                      size: 15,
                      color: AppColors.muted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (_errors['attachment'] != null) ...[
          const SizedBox(height: 6),
          Text(
            _errors['attachment']!,
            style: T.label.copyWith(fontSize: 11, color: AppColors.danger),
          ),
        ],
        if (selected != null) ...[
          const SizedBox(height: 14),
          InfoBanner(
            text: selected.isIncome
                ? 'Transaksi ini akan direkod sebagai pendapatan (masuk).'
                : 'Transaksi ini akan direkod sebagai perbelanjaan (keluar).',
            icon: selected.isIncome
                ? Icons.south_west_rounded
                : Icons.north_east_rounded,
            tone: selected.isIncome ? StatusTone.success : StatusTone.danger,
          ),
        ],
      ],
    );
  }
}
