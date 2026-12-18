import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/api.dart';
import '../../theme/app_theme.dart';
import '../../utils/phone.dart';
import '../../widgets/common.dart';
import '../../widgets/loading.dart';

class BulkRegisterPage extends StatefulWidget {
  const BulkRegisterPage({super.key, this.onClose});

  final VoidCallback? onClose;

  @override
  State<BulkRegisterPage> createState() => _BulkRegisterPageState();
}

class _BulkRow {
  final ic = TextEditingController();
  final name = TextEditingController();
  final tel = TextEditingController();
  final email = TextEditingController();
  Map<String, String> errors = const {};

  bool get isEmpty =>
      ic.text.trim().isEmpty &&
      name.text.trim().isEmpty &&
      tel.text.trim().isEmpty &&
      email.text.trim().isEmpty;

  void dispose() {
    ic.dispose();
    name.dispose();
    tel.dispose();
    email.dispose();
  }
}

class _BulkRegisterPageState extends State<BulkRegisterPage> {
  static const _maxRows = 20;

  final List<_BulkRow> _rows = [_BulkRow()];
  List<StateInfo> _states = const [];
  List<LokalitiInfo> _lokaliti = const [];
  List<FeeInfo> _fees = const [];
  String? _stateCode;
  int? _lokalitiNegeriId;
  int? _lokalitiKawasanId;
  int? _cawanganId;
  int? _feeId;
  String? _stateError;
  String? _lokalitiError;
  String? _feeError;
  String? _membersError;
  String? _error;
  String? _notice;
  bool _refsLoading = true;
  bool _refsFailed = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadRefs();
  }

  @override
  void dispose() {
    for (final row in _rows) {
      row.dispose();
    }
    super.dispose();
  }

  Future<void> _loadRefs() async {
    setState(() {
      _refsLoading = true;
      _refsFailed = false;
    });
    try {
      final states = await Api.states();
      final lokaliti = await Api.lokaliti();
      final fees = await Api.fees();
      if (!mounted) return;
      setState(() {
        _states = states;
        _lokaliti = lokaliti;
        _fees = fees;
        _refsLoading = false;
        if (_feeId == null && fees.isNotEmpty) {
          FeeInfo? annual;
          for (final fee in fees) {
            if (fee.name.toUpperCase().contains('TAHUNAN')) {
              annual = fee;
              break;
            }
          }
          _feeId = (annual ?? fees.first).id;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _refsLoading = false;
        _refsFailed = true;
      });
    }
  }

  List<PickerOption> _lokalitiOptions(String type, {int? parentId}) => [
    for (final item in _lokaliti)
      if (item.typeName.toUpperCase() == type &&
          (parentId == null || item.parentId == parentId))
        PickerOption(
          value: '${item.id}',
          label: item.shortName,
          badge: item.iso.isEmpty ? null : item.iso,
        ),
  ];

  List<PickerOption> get _lokalitiNegeriOptions => _lokalitiOptions('NEGERI');

  List<PickerOption> get _lokalitiKawasanOptions =>
      _lokalitiOptions('KAWASAN', parentId: _lokalitiNegeriId);

  List<PickerOption> get _cawanganOptions =>
      _lokalitiOptions('CAWANGAN', parentId: _lokalitiKawasanId);

  List<PickerOption> get _stateOptions => [
    for (final state in _states)
      PickerOption(value: state.code, label: state.label, detail: state.name),
  ];

  List<PickerOption> get _feeOptions => [
    for (final fee in _fees)
      PickerOption(
        value: '${fee.id}',
        label: '${fee.name} (${fee.amountLabel})',
      ),
  ];

  void _selectState(String? value) {
    setState(() {
      _stateCode = value;
      _stateError = null;
      _error = null;
    });
  }

  void _selectLokalitiNegeri(String? value) {
    setState(() {
      _lokalitiNegeriId = int.tryParse(value ?? '');
      _lokalitiKawasanId = null;
      _cawanganId = null;
      _lokalitiError = null;
      _error = null;
    });
  }

  void _selectLokalitiKawasan(String? value) {
    setState(() {
      _lokalitiKawasanId = int.tryParse(value ?? '');
      _cawanganId = null;
      _lokalitiError = null;
      _error = null;
    });
  }

  void _selectCawangan(String? value) {
    setState(() {
      _cawanganId = int.tryParse(value ?? '');
      _lokalitiError = null;
      _error = null;
    });
  }

  void _selectFee(String? value) {
    setState(() {
      _feeId = int.tryParse(value ?? '');
      _feeError = null;
      _error = null;
    });
  }

  void _addRow() {
    if (_rows.length >= _maxRows) return;
    setState(() {
      _rows.add(_BulkRow());
      _membersError = null;
      _notice = null;
    });
  }

  void _removeRow(int index) {
    if (_rows.length <= 1) return;
    setState(() {
      _rows.removeAt(index).dispose();
      _membersError = null;
      _notice = null;
    });
  }

  bool get _canSubmit =>
      !_busy &&
      !_refsLoading &&
      !_refsFailed &&
      _stateCode != null &&
      _cawanganId != null &&
      _feeId != null;

  int get _filledCount => _rows.where((row) => !row.isEmpty).length;

  FeeInfo? get _selectedFee {
    for (final fee in _fees) {
      if (fee.id == _feeId) return fee;
    }
    return null;
  }

  double get _totalFee => (_selectedFee?.rm ?? 0) * _filledCount;

  Future<void> _submit() async {
    if (_busy) return;
    final filled = _rows.where((row) => !row.isEmpty).toList();
    setState(() {
      _stateError = _stateCode == null ? 'Pilih negeri.' : null;
      _lokalitiError = _cawanganId == null ? 'Sila pilih cawangan.' : null;
      _feeError = _feeId == null ? 'Pilih yuran keahlian.' : null;
      _membersError = filled.isEmpty
          ? 'Isi sekurang-kurangnya seorang ahli.'
          : null;
      _notice = null;
    });
    if (_stateError != null ||
        _lokalitiError != null ||
        _feeError != null ||
        _membersError != null) {
      return;
    }

    final user = AppSession.instance.user;
    if (user == null) return;
    setState(() {
      _busy = true;
      _error = null;
      for (final row in _rows) {
        row.errors = const {};
      }
    });
    final formKey = GlobalKey<_BulkPasswordFormState>();
    final result = await showAppDialog<BulkRegisterResult>(
      context,
      title: 'Pengesahan Kata Laluan',
      subtitle:
          '${filled.length} ahli akan didaftarkan ke pertubuhan pilihan. '
          'Masukkan kata laluan anda untuk meneruskan.',
      width: 480,
      actions: [
        GhostButton(
          label: 'Batal',
          onTap: () => Navigator.of(context).pop(),
        ),
        PrimaryButton(
          label: 'Hantar',
          icon: Icons.check_rounded,
          onTap: () => formKey.currentState?.submit(),
        ),
      ],
      child: _BulkPasswordForm(
        key: formKey,
        user: user.id,
        state: _stateCode!,
        lokaliti: _cawanganId!,
        fee: _feeId!,
        members: [
          for (final row in filled)
            {
              'mykad': row.ic.text.trim(),
              'name': row.name.text.trim().toUpperCase(),
              'tel': row.tel.text.trim(),
              'email': row.email.text.trim().toLowerCase(),
            },
        ],
      ),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (result != null) {
      _applyResult(filled, result);
    }
  }

  void _applyResult(List<_BulkRow> filled, BulkRegisterResult result) {
    final failedIndexes = result.errors.keys.toSet();
    final remaining = <_BulkRow>[];
    for (var i = 0; i < filled.length; i++) {
      if (failedIndexes.contains(i)) {
        filled[i].errors = result.errors[i] ?? const {};
        remaining.add(filled[i]);
      } else {
        filled[i].dispose();
      }
    }
    if (remaining.isEmpty) {
      remaining.add(_BulkRow());
    }
    setState(() {
      _busy = false;
      _rows
        ..clear()
        ..addAll(remaining);
      if (failedIndexes.isEmpty) {
        _notice = '${result.created.length} ahli berjaya didaftarkan.';
      } else {
        _error = result.message.isNotEmpty
            ? result.message
            : '${result.created.length} ahli berjaya, ${failedIndexes.length} perlu dibetulkan.';
      }
    });
    if (failedIndexes.isEmpty) {
      _showSummary(result);
    }
  }

  Future<void> _showSummary(BulkRegisterResult result) async {
    await showAppDialog<void>(
      context,
      title: 'Pendaftaran pukal selesai',
      subtitle: '${result.created.length} ahli telah didaftarkan.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.brandTint,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.brand.withValues(alpha: 0.2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final item in result.created) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: T.label.copyWith(fontSize: 12),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        item.refNo,
                        style: T.label.copyWith(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.brandDeep,
                        ),
                      ),
                    ],
                  ),
                  if (item != result.created.last) const SizedBox(height: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Setiap ahli akan menerima e-mel pengesahan pendaftaran. '
            'Permohonan disemak dalam tempoh 14 hari bekerja.',
            style: T.bodySm.copyWith(fontSize: 11.5),
          ),
        ],
      ),
      width: 520,
      actions: [
        PrimaryButton(
          label: 'Selesai',
          onTap: () {
            Navigator.of(context).pop();
            widget.onClose?.call();
          },
        ),
      ],
    );
  }

  Widget _rowCard(int index) {
    final row = _rows[index];
    void clear(String field) {
      setState(() {
        if (row.errors.containsKey(field)) {
          row.errors = Map.of(row.errors)..remove(field);
        }
        _error = null;
      });
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'AHLI ${index + 1}',
                style: T.micro.copyWith(fontSize: 9.5, color: AppColors.brandDeep),
              ),
              const Spacer(),
              if (_rows.length > 1)
                IconButton(
                  onPressed: () => _removeRow(index),
                  tooltip: 'Buang ahli',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 18,
                    color: AppColors.danger,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (context, c) {
              final mykad = AppTextField(
                label: 'No. MyKad',
                hint: '12 digit',
                controller: row.ic,
                fontSize: 12,
                labelFontSize: 11,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d{0,12}$')),
                ],
                errorText: row.errors['mykad'],
                onChanged: (_) => clear('mykad'),
              );
              final name = AppTextField(
                label: 'Nama penuh',
                hint: 'Contoh: AHMAD FAIZAL BIN ISMAIL',
                controller: row.name,
                fontSize: 12,
                labelFontSize: 11,
                inputFormatters: const [UpperCaseTextFormatter()],
                errorText: row.errors['name'],
                onChanged: (_) => clear('name'),
              );
              final tel = AppTextField(
                label: 'No. telefon',
                hint: '142060458',
                controller: row.tel,
                fontSize: 12,
                labelFontSize: 11,
                prefix: SizedBox(
                  width: 46,
                  height: 46,
                  child: Center(
                    child: Text(
                      '+60',
                      style: T.body.copyWith(
                        fontSize: 12,
                        color: AppColors.inkSoft,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                keyboardType: TextInputType.phone,
                inputFormatters: [PhoneMaskFormatter()],
                errorText: row.errors['tel'],
                onChanged: (_) => clear('tel'),
              );
              final email = AppTextField(
                label: 'E-mel',
                hint: 'youremail@gmail.com',
                controller: row.email,
                fontSize: 12,
                labelFontSize: 11,
                keyboardType: TextInputType.emailAddress,
                errorText: row.errors['email'],
                onChanged: (_) => clear('email'),
              );
              if (c.maxWidth < 480) {
                return Column(
                  children: [
                    mykad,
                    const SizedBox(height: 12),
                    name,
                    const SizedBox(height: 12),
                    tel,
                    const SizedBox(height: 12),
                    email,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 2, child: mykad),
                  const SizedBox(width: 12),
                  Expanded(flex: 4, child: name),
                  const SizedBox(width: 12),
                  Expanded(flex: 3, child: tel),
                  const SizedBox(width: 12),
                  Expanded(flex: 3, child: email),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _pertubuhanCard() {
    return SectionCard(
      title: 'Pertubuhan & Yuran',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SearchPickerField(
            label: 'Negeri',
            hint: _refsLoading ? 'Memuatkan...' : 'Pilih negeri',
            options: _stateOptions,
            value: _stateCode,
            onChanged: _selectState,
            enabled: !_refsLoading && _stateOptions.isNotEmpty,
            errorText: _stateError,
          ),
          const SizedBox(height: 12),
          SearchPickerField(
            label: 'Pertubuhan Negeri',
            hint: _refsLoading
                ? 'Memuatkan...'
                : _lokalitiNegeriOptions.isEmpty
                ? 'Tiada pertubuhan negeri'
                : 'Pilih pertubuhan negeri',
            options: _lokalitiNegeriOptions,
            value: _lokalitiNegeriId?.toString(),
            onChanged: _selectLokalitiNegeri,
            enabled: !_refsLoading && _lokalitiNegeriOptions.isNotEmpty,
          ),
          const SizedBox(height: 12),
          SearchPickerField(
            label: 'Pertubuhan Kawasan',
            hint: _refsLoading
                ? 'Memuatkan...'
                : _lokalitiKawasanOptions.isEmpty
                ? 'Tiada pertubuhan kawasan'
                : 'Pilih pertubuhan kawasan',
            options: _lokalitiKawasanOptions,
            value: _lokalitiKawasanId?.toString(),
            onChanged: _selectLokalitiKawasan,
            enabled: !_refsLoading && _lokalitiKawasanOptions.isNotEmpty,
          ),
          const SizedBox(height: 12),
          SearchPickerField(
            label: 'Pertubuhan Cawangan',
            hint: _refsLoading
                ? 'Memuatkan...'
                : _cawanganOptions.isEmpty
                ? 'Tiada cawangan'
                : 'Pilih cawangan',
            options: _cawanganOptions,
            value: _cawanganId?.toString(),
            onChanged: _selectCawangan,
            enabled: !_refsLoading && _cawanganOptions.isNotEmpty,
            errorText: _lokalitiError,
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 12),
          SearchPickerField(
            label: 'Yuran',
            hint: _refsLoading
                ? 'Memuatkan...'
                : _feeOptions.isEmpty
                ? 'Tiada yuran'
                : 'Pilih yuran',
            options: _feeOptions,
            value: _feeId?.toString(),
            onChanged: _selectFee,
            enabled: !_refsLoading && _feeOptions.isNotEmpty,
            errorText: _feeError,
          ),
          if (_refsFailed) ...[
            const SizedBox(height: 12),
            Text(
              'Senarai negeri, pertubuhan dan yuran belum dapat dimuatkan.',
              style: T.bodySm.copyWith(fontSize: 11, color: AppColors.danger),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: _loadRefs,
              child: Text(
                'Cuba lagi',
                style: T.label.copyWith(
                  fontSize: 11,
                  color: AppColors.brandDeep,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _submitCard() {
    return SectionCard(
      title: 'Hantar Pendaftaran',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '$_filledCount ahli akan didaftarkan '
            'ke pertubuhan pilihan. Setiap ahli menerima e-mel pengesahan.',
            style: T.bodySm.copyWith(fontSize: 11.5, height: 1.5),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              color: AppColors.brandTint,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: AppColors.brand.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Jumlah bayaran yuran',
                    style: T.label.copyWith(
                      fontSize: 11.5,
                      color: AppColors.inkSoft,
                    ),
                  ),
                ),
                Text(
                  'RM${_totalFee.toStringAsFixed(2)}',
                  style: T.label.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppColors.brandDeep,
                  ),
                ),
              ],
            ),
          ),
          if (_notice != null) ...[
            const SizedBox(height: 12),
            _banner(_notice!, AppColors.brand, AppColors.brandTint),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            _banner(_error!, AppColors.danger, AppColors.dangerSoft),
          ],
          const SizedBox(height: 14),
          PrimaryButton(
            label: 'Daftar Semua Ahli',
            icon: Icons.group_add_rounded,
            expand: true,
            busy: _busy,
            onTap: _canSubmit ? _submit : null,
          ),
          const SizedBox(height: 8),
          Text(
            'Pilih negeri, cawangan dan yuran sebelum menghantar',
            textAlign: TextAlign.center,
            style: T.bodySm.copyWith(fontSize: 11, color: AppColors.faint),
          ),
        ],
      ),
    );
  }

  Widget _banner(String message, Color color, Color background) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: T.bodySm.copyWith(
                fontSize: 11.5,
                color: color,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final first = SectionCard(
      title: 'Senarai Ahli Baharu',
      trailing: Text(
        '${_rows.length} ahli',
        style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.faint),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_membersError != null) ...[
            _banner(_membersError!, AppColors.danger, AppColors.dangerSoft),
            const SizedBox(height: 12),
          ],
          for (var i = 0; i < _rows.length; i++) _rowCard(i),
          GhostButton(
            label: 'Tambah Ahli',
            icon: Icons.add_rounded,
            onTap: _rows.length >= _maxRows ? null : _addRow,
            small: true,
          ),
        ],
      ),
    );
    final second = _pertubuhanCard();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          eyebrow: 'Keahlian · Pendaftaran',
          title: 'Daftar Ahli Pukal',
          subtitle:
              'Daftarkan beberapa ahli baharu serentak ke dalam pertubuhan yang sama.',
          actions: [
            GhostButton(
              label: 'Kembali',
              icon: Icons.arrow_back_rounded,
              onTap: widget.onClose,
            ),
          ],
        ),
        const SizedBox(height: 20),
        ResponsiveSplit(
          breakpoint: 900,
          firstFlex: 8,
          secondFlex: 4,
          first: first,
          second: second,
        ),
        const SizedBox(height: 16),
        _submitCard(),
      ],
    );
  }
}

class _BulkPasswordForm extends StatefulWidget {
  const _BulkPasswordForm({
    super.key,
    required this.user,
    required this.state,
    required this.lokaliti,
    required this.fee,
    required this.members,
  });

  final int user;
  final String state;
  final int lokaliti;
  final int fee;
  final List<Map<String, String>> members;

  @override
  State<_BulkPasswordForm> createState() => _BulkPasswordFormState();
}

class _BulkPasswordFormState extends State<_BulkPasswordForm> {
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
    if (_password.text.trim().isEmpty) {
      setState(() => _errors = {'password': 'Masukkan kata laluan anda.'});
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _errors = const {};
    });
    final loader = AppLoader.start(
      context,
      label: 'Mendaftarkan ${widget.members.length} ahli...',
    );
    try {
      final result = await Api.registerBulk(
        user: widget.user,
        password: _password.text,
        state: widget.state,
        lokaliti: widget.lokaliti,
        fee: widget.fee,
        members: widget.members,
      );
      loader.finish();
      if (!mounted) return;
      Navigator.of(context).pop(result);
    } on ApiException catch (e) {
      loader.finish();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.errors.isEmpty ? e.message : null;
        _errors = e.errors;
      });
    } catch (_) {
      loader.finish();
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
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(
            _error!,
            style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.danger),
          ),
        ],
        const SizedBox(height: 12),
        Text(
          'Pengesahan kata laluan diperlukan untuk menghantar pendaftaran pukal.',
          style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.faint),
        ),
      ],
    );
  }
}
