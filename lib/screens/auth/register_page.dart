import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/api.dart';
import '../../data/payment_bridge.dart';
import '../../theme/app_theme.dart';
import '../../utils/file_download.dart';
import '../../utils/phone.dart';
import '../../widgets/brand.dart';
import '../../widgets/common.dart';
import '../../widgets/loading.dart';
import '../../widgets/mykad_field.dart';
import 'login_page.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key, this.embedded = false, this.onClose});

  final bool embedded;
  final VoidCallback? onClose;

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _ic = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();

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
  String? _refsError;
  String? _error;
  Map<String, String> _fieldErrors = const {};
  bool _refsLoading = true;
  bool _agreed = false;
  bool _agreeError = false;
  bool _busy = false;
  bool _mykadChecking = false;
  int _mykadCheckSeq = 0;
  late final TapGestureRecognizer _termsTap = TapGestureRecognizer()
    ..onTap = downloadPerlembagaan;

  @override
  void initState() {
    super.initState();
    _loadRefs();
  }

  Future<void> _loadRefs() async {
    setState(() {
      _refsLoading = true;
      _refsError = null;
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
        if (_stateCode != null && !states.any((s) => s.code == _stateCode)) {
          _stateCode = null;
        }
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
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _refsLoading = false;
        _refsError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _refsLoading = false;
        _refsError =
            'Senarai negeri, pertubuhan dan yuran belum dapat dimuatkan.';
      });
    }
  }

  @override
  void dispose() {
    _termsTap.dispose();
    for (final c in [_name, _ic, _email, _phone, _address]) {
      c.dispose();
    }
    super.dispose();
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

  FeeInfo? get _selectedFee {
    for (final fee in _fees) {
      if (fee.id == _feeId) return fee;
    }
    return null;
  }

  bool get _isAnnualFee {
    final fee = _selectedFee;
    return fee != null && fee.name.toUpperCase().contains('KEAHLIAN TAHUNAN');
  }

  Widget _annualTotalBox() {
    const processFee = 5.0;
    final fee = _selectedFee!;
    final total = fee.rm + processFee;
    final feeAmount = fee.rm == fee.rm.roundToDouble()
        ? 'RM${fee.rm.toStringAsFixed(0)}'
        : 'RM${fee.rm.toStringAsFixed(2)}';
    final style = T.bodySm.copyWith(
      fontSize: 11.5,
      color: AppColors.danger,
      height: 1.5,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.dangerSoft,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.payments_outlined,
            size: 17,
            color: AppColors.danger,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: 'TOTAL BAYARAN RM${total.toStringAsFixed(2)}',
                    style: style.copyWith(fontWeight: FontWeight.w800),
                  ),
                  TextSpan(
                    text:
                        ' - $feeAmount Yuran Ahli Tahunan + RM${processFee.toStringAsFixed(0)} Bayaran proses (sekali sahaja)',
                    style: style,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  LokalitiInfo? _lokalitiById(int? id) {
    if (id == null) return null;
    for (final item in _lokaliti) {
      if (item.id == id) return item;
    }
    return null;
  }

  LokalitiInfo? get _nasionalRoot {
    for (final item in _lokaliti) {
      if (item.typeName.toUpperCase() == 'NASIONAL') return item;
    }
    return null;
  }

  StatusTone _lokalitiTone(String type) {
    switch (type.toUpperCase()) {
      case 'NASIONAL':
        return StatusTone.brand;
      case 'NEGERI':
        return StatusTone.violet;
      case 'KAWASAN':
        return StatusTone.info;
      default:
        return StatusTone.success;
    }
  }

  Widget _pertubuhanAhliCard() {
    final cawangan = _lokalitiById(_cawanganId);
    return SectionCard(
      title: 'Pertubuhan Ahli',
      trailing: cawangan == null
          ? null
          : Text(
              'Cawangan dipilih',
              style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.faint),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final entry in [
            ('NASIONAL', _nasionalRoot),
            ('NEGERI', _lokalitiById(_lokalitiNegeriId)),
            ('KAWASAN', _lokalitiById(_lokalitiKawasanId)),
            ('CAWANGAN', cawangan),
          ]) ...[
            if (entry.$1 != 'NASIONAL') const Divider(height: 1),
            _hierarchyRow(entry.$1, entry.$2),
          ],
          const SizedBox(height: 12),
          Text(
            'Ubah hierarki',
            style: T.micro.copyWith(fontSize: 9, color: AppColors.faint),
          ),
          const SizedBox(height: 10),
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
        ],
      ),
    );
  }

  Widget _hierarchyRow(String level, LokalitiInfo? item) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            item == null
                ? Icons.radio_button_unchecked_rounded
                : Icons.subdirectory_arrow_right_rounded,
            size: 15,
            color: item == null ? AppColors.faint : AppColors.brand,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  level,
                  style: T.micro.copyWith(
                    fontSize: 8.5,
                    color: AppColors.faint,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  item?.shortName ?? 'Belum dipilih',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: T.label.copyWith(
                    fontSize: 11.5,
                    color: item == null ? AppColors.faint : AppColors.ink,
                    height: 1.35,
                  ),
                ),
                if (item != null && item.rosRef.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    item.rosRef,
                    style: T.bodySm.copyWith(
                      fontSize: 9.5,
                      color: AppColors.faint,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          StatusChip(label: level, tone: _lokalitiTone(level), showDot: false),
        ],
      ),
    );
  }

  void _clearFieldError(String field) {
    if (_fieldErrors.containsKey(field) || _error != null) {
      setState(() {
        _fieldErrors = Map.of(_fieldErrors)..remove(field);
        _error = null;
      });
    }
  }

  bool get _canSubmit {
    if (_busy || _mykadChecking || _refsLoading || _refsError != null) {
      return false;
    }
    if (_error != null || _fieldErrors.isNotEmpty) return false;
    if (_stateError != null || _lokalitiError != null || _feeError != null) {
      return false;
    }
    if (!_agreed || _agreeError) return false;

    final mykad = _ic.text.replaceAll(RegExp(r'\D'), '');
    if (mykad.length != 12) return false;
    if (_name.text.trim().length < 3) return false;
    var tel = _phone.text.replaceAll(RegExp(r'\D'), '');
    if (tel.startsWith('0')) tel = tel.substring(1);
    if (tel.length < 9 || tel.length > 10) return false;
    if (!RegExp(
      r'^[\w.+-]+@gmail\.com$',
    ).hasMatch(_email.text.trim().toLowerCase())) {
      return false;
    }
    if (_address.text.trim().length < 5) return false;
    if (_stateCode == null) return false;
    if (_lokalitiNegeriId == null ||
        _lokalitiKawasanId == null ||
        _cawanganId == null) {
      return false;
    }
    if (_feeId == null) return false;
    return true;
  }

  void _onMyKadChanged(String _) {
    final digits = _ic.text.replaceAll(RegExp(r'\D'), '');
    final seq = ++_mykadCheckSeq;
    setState(() {
      _error = null;
      _fieldErrors = Map.of(_fieldErrors)..remove('mykad');
      _mykadChecking = digits.length == 12;
    });
    if (digits.length == 12) {
      _checkMyKad(digits, seq);
    }
  }

  Future<void> _checkMyKad(String digits, int seq) async {
    try {
      final exists = await Api.checkMyKad(digits);
      if (!mounted || seq != _mykadCheckSeq) return;
      setState(() {
        _mykadChecking = false;
        if (exists) {
          _fieldErrors = Map.of(_fieldErrors)
            ..['mykad'] =
                'MyKad ini telah didaftarkan. Sila log masuk atau gunakan MyKad lain.';
        }
      });
    } catch (_) {
      if (!mounted || seq != _mykadCheckSeq) return;
      setState(() => _mykadChecking = false);
    }
  }

  void _selectLokalitiNegeri(String? value) {
    setState(() {
      _lokalitiNegeriId = int.tryParse(value ?? '');
      _lokalitiKawasanId = null;
      _cawanganId = null;
      _lokalitiError = null;
      _error = null;
      _fieldErrors = const {};
    });
  }

  void _selectLokalitiKawasan(String? value) {
    setState(() {
      _lokalitiKawasanId = int.tryParse(value ?? '');
      _cawanganId = null;
      _lokalitiError = null;
      _error = null;
      _fieldErrors = const {};
    });
  }

  void _selectCawangan(String? value) {
    setState(() {
      _cawanganId = int.tryParse(value ?? '');
      _lokalitiError = null;
      _error = null;
      _fieldErrors = const {};
    });
  }

  void _selectState(String? value) {
    setState(() {
      _stateCode = value;
      _stateError = null;
      _error = null;
      _fieldErrors = const {};
    });
  }

  void _selectFee(String? value) {
    setState(() {
      _feeId = int.tryParse(value ?? '');
      _feeError = null;
      _error = null;
      _fieldErrors = const {};
    });
  }

  Future<void> _submit() async {
    StateInfo? state;
    for (final item in _states) {
      if (item.code == _stateCode) {
        state = item;
        break;
      }
    }
    final valid = _formKey.currentState!.validate();
    final cawanganComplete = _cawanganId != null;
    final feeComplete = _feeId != null;
    if (!_agreed) setState(() => _agreeError = true);
    setState(() {
      _lokalitiError = cawanganComplete ? null : 'Sila pilih cawangan.';
      _stateError = state == null ? 'Pilih negeri.' : null;
      _feeError = feeComplete ? null : 'Pilih yuran keahlian.';
    });
    if (!valid ||
        !_agreed ||
        !cawanganComplete ||
        !feeComplete ||
        state == null) {
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _fieldErrors = const {};
    });
    final loader = AppLoader.start(
      context,
      label: 'Menghantar permohonan keahlian anda...',
    );
    try {
      var digits = _phone.text.replaceAll(RegExp(r'\D'), '');
      if (digits.startsWith('0')) digits = digits.substring(1);
      final result = await Api.register(
        name: _name.text.trim().toUpperCase(),
        mykad: _ic.text.trim(),
        email: _email.text.trim().toLowerCase(),
        tel: '+60$digits',
        address: _address.text.trim(),
        state: state.code,
        lokaliti: _cawanganId!,
        fee: _feeId!,
      );
      loader.finish();
      if (!mounted) return;
      setState(() => _busy = false);
      if (result.paymentUrl.isNotEmpty) {
        await _showToyyibPayPrompt(result.paymentUrl);
      } else {
        await _showSuccess(result.refNo);
      }
    } on ApiException catch (e) {
      loader.finish();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
        _fieldErrors = e.errors;
        if (e.errors.containsKey('state')) _stateError = e.errors['state'];
        if (e.errors.containsKey('lokaliti')) {
          _lokalitiError = e.errors['lokaliti'];
        }
        if (e.errors.containsKey('fee')) _feeError = e.errors['fee'];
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

  Future<void> _showSuccess(String refNo) async {
    await showAppDialog<void>(
      context,
      title: 'Permohonan diterima',
      subtitle:
          'Permohonan keahlian anda telah dihantar kepada urus setia MYAMANAH.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.brandTint,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.brand.withValues(alpha: 0.2)),
            ),
            child: Row(
              children: [
                const LogoMark(size: 34),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('No. ahli', style: T.bodySm.copyWith(fontSize: 11)),
                      const SizedBox(height: 2),
                      Text(refNo, style: T.h3.copyWith(fontSize: 15)),
                    ],
                  ),
                ),
                const StatusChip(
                  label: 'Menunggu Pengesahan',
                  tone: StatusTone.warning,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Pasukan kami akan menyemak permohonan anda dalam tempoh 14 hari bekerja. '
            'Sila semak inbox/spam e-mel ${_email.text.trim()} untuk pengesahan pendaftaran ahli Parti Amanah Negara.',
            style: T.bodySm.copyWith(fontSize: 12),
          ),
        ],
      ),
      width: 500,
      actions: [
        PrimaryButton(
          label: widget.embedded ? 'Selesai' : 'Kembali ke log masuk',
          onTap: () {
            Navigator.of(context).pop();
            if (widget.embedded) {
              widget.onClose?.call();
            } else {
              Navigator.of(context).pop();
            }
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.embedded) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeader(
            eyebrow: 'Keahlian · Pendaftaran',
            title: 'Daftar Ahli Baru',
            subtitle:
                'Daftarkan ahli baharu ke dalam sistem keahlian MYAMANAH.',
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
            firstFlex: 7,
            secondFlex: 5,
            first: SectionCard(
              title: 'Maklumat Ahli',
              child: _formBody(withLokaliti: false),
            ),
            second: _pertubuhanAhliCard(),
          ),
        ],
      );
    }
    return Scaffold(
      backgroundColor: Colors.white,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 980;
          final form = _formPanel();
          if (!wide) {
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 40),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: form,
                  ),
                ),
              ),
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 11,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(48, 28, 48, 48),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: form,
                    ),
                  ),
                ),
              ),
              const Expanded(flex: 9, child: _RegisterBrandPanel()),
            ],
          );
        },
      ),
    );
  }

  Widget _formPanel() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _RoundIcon(
              icon: Icons.arrow_back_rounded,
              onTap: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(width: 14),
            const Wordmark(size: 18),
            const Spacer(),
            GhostButton(
              label: 'Log masuk',
              small: true,
              onTap: () => Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => const LoginPage()),
              ),
            ),
          ],
        ),
        const SizedBox(height: 34),
        Text(
          'PENDAFTARAN AHLI',
          style: T.micro.copyWith(color: AppColors.brandDeep),
        ),
        const SizedBox(height: 9),
        Text(
          'Sertai Parti Amanah Negara',
          style: T.display.copyWith(fontSize: 28),
        ),
        const SizedBox(height: 8),
        Text(
          'Lengkapkan maklumat di bawah. Permohonan akan disemak oleh urus setia dalam tempoh 14 hari bekerja.',
          style: T.bodySm.copyWith(fontSize: 12.5),
        ),
        const SizedBox(height: 26),
        _formBody(),
      ],
    );
  }

  Widget _formBody({bool withLokaliti = true}) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_refsError != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.warningSoft,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.warning.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.wifi_off_rounded,
                    size: 16,
                    color: AppColors.warning,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _refsError!,
                      style: T.bodySm.copyWith(
                        fontSize: 11.5,
                        color: AppColors.inkSoft,
                        height: 1.4,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _refsLoading ? null : _loadRefs,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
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
              ),
            ),
            const SizedBox(height: 15),
          ],
          MyKadField(
            controller: _ic,
            onChanged: _onMyKadChanged,
            checking: _mykadChecking,
            errorText: _fieldErrors['mykad'],
          ),
          const SizedBox(height: 15),
          AppTextField(
            label: 'Nama penuh (seperti dalam MyKad)',
            hint: 'Contoh: AHMAD FAIZAL BIN ISMAIL',
            controller: _name,
            inputFormatters: const [UpperCaseTextFormatter()],
            errorText: _fieldErrors['name'],
            onChanged: (_) => _clearFieldError('name'),
            validator: (v) => (v == null || v.trim().length < 3)
                ? 'Masukkan nama penuh.'
                : null,
          ),
          const SizedBox(height: 15),
          LayoutBuilder(
            builder: (context, c) {
              final two = c.maxWidth >= 520;
              final tel = AppTextField(
                label: 'No. telefon',
                hint: '142060458',
                controller: _phone,
                prefix: SizedBox(
                  width: 46,
                  height: 46,
                  child: Center(
                    child: Text(
                      '+60',
                      style: T.body.copyWith(
                        fontSize: 13,
                        color: AppColors.inkSoft,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                keyboardType: TextInputType.phone,
                inputFormatters: [PhoneMaskFormatter()],
                errorText: _fieldErrors['tel'],
                onChanged: (_) => _clearFieldError('tel'),
                validator: (v) {
                  var digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                  if (digits.startsWith('0')) digits = digits.substring(1);
                  if (digits.length < 9 || digits.length > 10) {
                    return 'Nombor telefon tidak sah.';
                  }
                  return null;
                },
              );
              final email = AppTextField(
                label: 'E-mel',
                hint: 'youremail@gmail.com',
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                errorText: _fieldErrors['email'],
                onChanged: (_) => _clearFieldError('email'),
                validator: (v) {
                  final value = v?.trim().toLowerCase() ?? '';
                  if (!RegExp(r'^[\w.+-]+@gmail\.com$').hasMatch(value)) {
                    return 'Terima e-mel @gmail.com sahaja.';
                  }
                  return null;
                },
              );
              if (!two) {
                return Column(
                  children: [tel, const SizedBox(height: 15), email],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: tel),
                  const SizedBox(width: 14),
                  Expanded(child: email),
                ],
              );
            },
          ),
          const SizedBox(height: 15),
          SearchPickerField(
            label: 'Negeri',
            hint: _refsLoading ? 'Memuatkan...' : 'Pilih negeri',
            options: _stateOptions,
            value: _stateCode,
            onChanged: _selectState,
            enabled: !_refsLoading && _stateOptions.isNotEmpty,
            errorText: _stateError,
          ),
          const SizedBox(height: 15),
          AppTextField(
            label: 'Alamat',
            hint: 'Alamat surat-menyurat',
            controller: _address,
            maxLines: 2,
            textInputAction: TextInputAction.newline,
            errorText: _fieldErrors['address'],
            onChanged: (_) => _clearFieldError('address'),
            validator: (v) =>
                (v == null || v.trim().length < 5) ? 'Masukkan alamat.' : null,
          ),
          if (withLokaliti) ...[
            const SizedBox(height: 15),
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
            const SizedBox(height: 15),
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
            const SizedBox(height: 15),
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
          ],
          const SizedBox(height: 15),
          const Divider(height: 1),
          const SizedBox(height: 15),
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
            errorText: _feeError ?? _fieldErrors['fee'],
          ),
          if (_isAnnualFee) ...[const SizedBox(height: 12), _annualTotalBox()],
          const SizedBox(height: 18),
          if (_error != null) ...[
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
            const SizedBox(height: 14),
          ],
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: AppColors.dangerSoft,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.danger.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  size: 18,
                  color: AppColors.danger,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'PERINGATAN',
                        style: T.micro.copyWith(
                          fontSize: 9.5,
                          color: AppColors.danger,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Sila semak email anda (inbox/spam) untuk pengesahan pendaftaran ahli Parti Amanah Negara',
                        style: T.bodySm.copyWith(
                          fontSize: 11.5,
                          color: AppColors.danger,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 18,
                height: 18,
                child: Checkbox(
                  value: _agreed,
                  onChanged: (v) => setState(() {
                    _agreed = v ?? false;
                    _error = null;
                    if (_agreed) _agreeError = false;
                  }),
                  activeColor: AppColors.brand,
                  side: BorderSide(
                    color: _agreeError ? AppColors.danger : AppColors.faint,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(4),
                  ),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: const VisualDensity(
                    horizontal: -4,
                    vertical: -4,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    style: T.bodySm.copyWith(
                      fontSize: 11.5,
                      color: _agreeError ? AppColors.danger : AppColors.muted,
                    ),
                    children: [
                      const TextSpan(text: 'Saya bersetuju dengan '),
                      TextSpan(
                        text: 'terma keahlian',
                        recognizer: _termsTap,
                        style: const TextStyle(
                          color: AppColors.info,
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.underline,
                          decorationColor: AppColors.info,
                        ),
                      ),
                      const TextSpan(
                        text: ' dan pemprosesan data peribadi MYAMANAH.',
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          PrimaryButton(
            label: 'Hantar Permohonan',
            icon: Icons.send_rounded,
            expand: true,
            busy: _busy,
            onTap: _canSubmit ? _submit : null,
          ),
          const SizedBox(height: 8),
          Text(
            'Isi semua medan dan tick kotak persetujuan',
            textAlign: TextAlign.center,
            style: T.bodySm.copyWith(fontSize: 11, color: AppColors.faint),
          ),
        ],
      ),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.icon, this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: AppColors.bg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.line),
        ),
        child: Icon(icon, size: 18, color: AppColors.inkSoft),
      ),
    );
  }
}

class _RegisterBrandPanel extends StatelessWidget {
  const _RegisterBrandPanel();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFAA45), AppColors.brand, AppColors.brandDeep],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -110,
            top: -70,
            child: const _AmanahWatermark(size: 470, opacity: 0.1),
          ),
          Positioned(
            left: -120,
            bottom: -100,
            child: const _AmanahWatermark(size: 430, opacity: 0.07),
          ),
          LayoutBuilder(
            builder: (context, panel) {
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(48, 44, 48, 44),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: panel.maxHeight - 88),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            'TENTANG KAMI',
                            style: T.micro.copyWith(
                              color: Colors.white,
                              fontSize: 9.5,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Amanah untuk semua.',
                          style: T.hero.copyWith(
                            fontSize: 34,
                            color: Colors.white,
                            height: 1.14,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Parti Amanah Negara memperjuangkan politik rahmah — tegas pada prinsip, '
                          'sederhana dalam pendekatan dan adil dalam pertimbangan.',
                          style: T.body.copyWith(
                            color: Colors.white.withValues(alpha: 0.92),
                            fontSize: 13,
                            height: 1.55,
                          ),
                        ),
                        const SizedBox(height: 20),
                        Container(
                          height: 172,
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.asset(
                                'assets/images/daftar_khidmat.png',
                                fit: BoxFit.cover,
                              ),
                              Positioned(
                                left: 12,
                                bottom: 12,
                                child: Container(
                                  padding: const EdgeInsets.fromLTRB(
                                    7,
                                    6,
                                    12,
                                    6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.95),
                                    borderRadius: BorderRadius.circular(12),
                                    boxShadow: AppShadows.card,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Image.asset(
                                        'assets/images/logo_amanah_src.png',
                                        width: 24,
                                        height: 24,
                                        fit: BoxFit.contain,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'PARTI AMANAH NEGARA',
                                        style: T.micro.copyWith(
                                          fontSize: 8.5,
                                          color: AppColors.ink,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 22),
                        Text(
                          'NILAI TERAS · R–A–H–M–A–H',
                          style: T.micro.copyWith(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontSize: 9.5,
                          ),
                        ),
                        const SizedBox(height: 12),
                        LayoutBuilder(
                          builder: (context, valueBox) {
                            const gap = 10.0;
                            final cols = valueBox.maxWidth >= 430 ? 2 : 1;
                            final width =
                                (valueBox.maxWidth - gap * (cols - 1)) / cols;
                            return Wrap(
                              spacing: gap,
                              runSpacing: gap,
                              children: [
                                for (final value in _panelValues)
                                  _PanelValue(
                                    width: width,
                                    letter: value.$1,
                                    name: value.$2,
                                    copy: value.$3,
                                  ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _AmanahWatermark extends StatelessWidget {
  const _AmanahWatermark({required this.size, required this.opacity});

  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: opacity,
      child: ColorFiltered(
        colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
        child: Image.asset(
          'assets/images/logo_amanah_src.png',
          width: size,
          height: size,
          fit: BoxFit.contain,
        ),
      ),
    );
  }
}

class _PanelValue extends StatelessWidget {
  const _PanelValue({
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
      height: 64,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: Text(
              letter,
              style: T.label.copyWith(
                fontSize: 10,
                color: AppColors.brandDeep,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: T.label.copyWith(
                    fontSize: 12,
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  copy,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: T.bodySm.copyWith(
                    fontSize: 9.5,
                    color: Colors.white.withValues(alpha: 0.82),
                    height: 1.3,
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

const _panelValues = <(String, String, String)>[
  ('R', 'Rahmah', 'Kasih sayang dan empati demi kebaikan orang lain.'),
  ('A', 'Amanah', 'Jujur, bertanggungjawab dan berintegriti.'),
  ('H', 'Hikmah', 'Bijaksana, rasional dan seimbang.'),
  ('M', 'Muafakat', 'Sepakat dan mengutamakan kepentingan bersama.'),
  ('A', 'Adil', 'Saksama dan tidak berat sebelah.'),
  ('H', 'Hormat', 'Menghargai maruah dan hak orang lain.'),
];
