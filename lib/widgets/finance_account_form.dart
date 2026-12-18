import 'package:material_ui/material_ui.dart';

import '../data/api.dart';
import '../theme/app_theme.dart';
import 'common.dart';

class FinanceAccountForm extends StatefulWidget {
  const FinanceAccountForm({
    super.key,
    this.existing = const [],
    this.includeCash = true,
    this.errorText,
    this.onChanged,
  });

  final List<FinanceAccInfo> existing;
  final bool includeCash;
  final String? errorText;
  final VoidCallback? onChanged;

  @override
  State<FinanceAccountForm> createState() => FinanceAccountFormState();
}

class FinanceAccountFormState extends State<FinanceAccountForm> {
  final List<_BankRow> _rows = [];
  List<BankInfo> _banks = const [];

  bool get _hasExistingCash => widget.existing.any((row) => row.isCash);

  @override
  void initState() {
    super.initState();
    _loadBanks();
  }

  Future<void> _loadBanks() async {
    try {
      final banks = await Api.banks();
      if (!mounted) return;
      setState(() => _banks = banks);
    } catch (_) {}
  }

  String? validate() {
    for (final row in _rows) {
      if (row.isEmpty) continue;
      if ((row.bank ?? '').trim().length < 2 ||
          row.accNo.text.trim().length < 4) {
        return 'Lengkapkan nama bank dan no. akaun untuk setiap akaun bank.';
      }
    }
    final seen = <String>{};
    for (final row in _rows) {
      if (row.isEmpty) continue;
      final accNo = row.accNo.text.trim().toUpperCase();
      if (!seen.add(accNo)) {
        return 'Nombor akaun bank tidak boleh berulang.';
      }
    }
    return null;
  }

  List<FinanceAccountInput> accounts() {
    return [
      if (widget.includeCash && !_hasExistingCash)
        const FinanceAccountInput(type: 'TUNAI DI TANGAN', accNo: 'TUNAI'),
      for (final row in _rows)
        if (!row.isEmpty)
          FinanceAccountInput(
            type: 'BANK',
            bank: (row.bank ?? '').trim(),
            accNo: row.accNo.text.trim(),
          ),
    ];
  }

  void _notifyChanged() {
    setState(() {});
    widget.onChanged?.call();
  }

  void _addRow() {
    _rows.add(_BankRow());
    _notifyChanged();
  }

  void _removeRow(int index) {
    final row = _rows.removeAt(index);
    row.dispose();
    _notifyChanged();
  }

  @override
  void dispose() {
    for (final row in _rows) {
      row.dispose();
    }
    super.dispose();
  }

  Widget _accountRow(FinanceAccInfo account) {
    final cash = account.isCash;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: cash ? AppColors.brandTint : AppColors.infoSoft,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(
            cash ? Icons.payments_outlined : Icons.account_balance_outlined,
            size: 16,
            color: cash ? AppColors.brandDeep : AppColors.info,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  cash
                      ? 'Tunai di Tangan'
                      : (account.bank.isEmpty ? 'Akaun Bank' : account.bank),
                  style: T.bodySm.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  cash
                      ? 'Akaun wajib'
                      : (account.accNo.isEmpty ? '-' : account.accNo),
                  style: T.bodySm.copyWith(
                    fontSize: 10.5,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
          Text(
            'RM ${account.balance.toStringAsFixed(2)}',
            style: T.bodySm.copyWith(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: AppColors.muted,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final account in widget.existing) _accountRow(account),
        if (widget.includeCash && !_hasExistingCash)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.brandTint,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.payments_outlined,
                  size: 16,
                  color: AppColors.brandDeep,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tunai di Tangan',
                        style: T.bodySm.copyWith(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        'Akaun wajib · baki bawa ke hadapan',
                        style: T.bodySm.copyWith(
                          fontSize: 10.5,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const StatusChip(
                  label: 'Wajib',
                  tone: StatusTone.brand,
                  showDot: false,
                ),
              ],
            ),
          ),
        for (var i = 0; i < _rows.length; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.line),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.account_balance_outlined,
                      size: 15,
                      color: AppColors.info,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Akaun Bank',
                        style: T.bodySm.copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => _removeRow(i),
                      icon: const Icon(Icons.close_rounded, size: 16),
                      color: AppColors.muted,
                      tooltip: 'Buang akaun bank',
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                SearchPickerField(
                  label: 'Nama bank',
                  hint: 'Pilih bank',
                  searchHint: 'Cari bank...',
                  options: [
                    for (final bank in _banks)
                      if (!bank.isCash)
                        PickerOption(
                          value: bank.name,
                          label: bank.name,
                          detail: bank.iso,
                        ),
                  ],
                  value: _rows[i].bank,
                  onChanged: (value) {
                    _rows[i].bank = value;
                    _notifyChanged();
                  },
                ),
                const SizedBox(height: 10),
                AppTextField(
                  label: 'No. akaun',
                  hint: 'Masukkan no. akaun bank',
                  controller: _rows[i].accNo,
                  onChanged: (_) => _notifyChanged(),
                ),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: GhostButton(
            label: 'Tambah Akaun Bank',
            icon: Icons.add_rounded,
            onTap: _addRow,
          ),
        ),
        if (widget.errorText != null) ...[
          const SizedBox(height: 8),
          Text(
            widget.errorText!,
            style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.danger),
          ),
        ],
      ],
    );
  }
}

class _BankRow {
  String? bank;
  final TextEditingController accNo = TextEditingController();

  bool get isEmpty => (bank ?? '').trim().isEmpty && accNo.text.trim().isEmpty;

  void dispose() {
    accNo.dispose();
  }
}
