import 'package:material_ui/material_ui.dart';

import '../../data/api.dart';
import '../../theme/app_theme.dart';
import '../../widgets/brand.dart';
import '../../widgets/common.dart';
import 'session_gate.dart';

class PaymentReturnPage extends StatefulWidget {
  const PaymentReturnPage({
    super.key,
    required this.billCode,
    this.orderId = '',
    this.statusId = '',
  });

  final String billCode;
  final String orderId;
  final String statusId;

  @override
  State<PaymentReturnPage> createState() => _PaymentReturnPageState();
}

class _PaymentReturnPageState extends State<PaymentReturnPage> {
  ToyyibPayStatus? _status;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final billCode = widget.billCode.trim();
    if (billCode.isEmpty) {
      setState(() {
        _loading = false;
        _error = 'Maklumat pembayaran tidak lengkap.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final status = await Api.toyyibPayStatus(billCode);
      if (!mounted) return;
      setState(() {
        _status = status;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Status pembayaran tidak dapat disemak. Sila cuba lagi.';
        _loading = false;
      });
    }
  }

  void _goHome() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const SessionGate()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  border: Border.all(color: AppColors.line),
                  boxShadow: AppShadows.card,
                ),
                padding: const EdgeInsets.fromLTRB(24, 22, 24, 28),
                child: _loading
                    ? _loadingView()
                    : _error != null
                    ? _errorView()
                    : _statusView(_status!),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Row(
      children: [
        const LogoMark(size: 34),
        const SizedBox(width: 10),
        const Wordmark(size: 17),
        const Spacer(),
        GhostButton(label: 'Laman utama', small: true, onTap: _goHome),
      ],
    );
  }

  Widget _loadingView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(),
        const SizedBox(height: 48),
        const Center(
          child: CircularProgressIndicator(color: AppColors.brand),
        ),
        const SizedBox(height: 18),
        Text(
          'Mengesahkan status pembayaran anda...',
          textAlign: TextAlign.center,
          style: T.bodySm.copyWith(fontSize: 13),
        ),
        const SizedBox(height: 42),
      ],
    );
  }

  Widget _errorView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _header(),
        const SizedBox(height: 30),
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: AppColors.dangerSoft,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(
            Icons.error_outline_rounded,
            color: AppColors.danger,
            size: 26,
          ),
        ),
        const SizedBox(height: 16),
        Text('Status tidak dapat disemak', style: T.display.copyWith(fontSize: 24)),
        const SizedBox(height: 8),
        Text(
          _error!,
          style: T.bodySm.copyWith(fontSize: 12.5, height: 1.55),
        ),
        const SizedBox(height: 20),
        if (widget.billCode.trim().isNotEmpty) ...[
          PrimaryButton(
            label: 'Cuba semak semula',
            icon: Icons.refresh_rounded,
            expand: true,
            onTap: _load,
          ),
          const SizedBox(height: 10),
        ],
        GhostButton(label: 'Kembali ke laman utama', icon: Icons.home_rounded, onTap: _goHome),
      ],
    );
  }

  Widget _statusView(ToyyibPayStatus status) {
    final paid = status.paid;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(),
        const SizedBox(height: 26),
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: paid ? AppColors.successSoft : AppColors.warningSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(
              paid ? Icons.check_rounded : Icons.hourglass_bottom_rounded,
              color: paid ? AppColors.success : AppColors.warning,
              size: 34,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          paid ? 'Pembayaran Berjaya' : 'Pembayaran Belum Berjaya',
          textAlign: TextAlign.center,
          style: T.display.copyWith(fontSize: 24),
        ),
        const SizedBox(height: 8),
        Text(
          paid
              ? 'Pembayaran FPX anda telah diterima. Rekod yuran keahlian telah dikemas kini dengan status PAID.'
              : 'Pembayaran belum selesai atau tidak berjaya. Rekod yuran keahlian disimpan dengan status WAITING.',
          textAlign: TextAlign.center,
          style: T.bodySm.copyWith(fontSize: 12.5, height: 1.55),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.brandTint,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.brand.withValues(alpha: 0.2)),
          ),
          child: Column(
            children: [
              _infoRow('No. ahli', status.refNo),
              const SizedBox(height: 10),
              _infoRow(
                'Yuran',
                status.feeName.isEmpty ? 'Yuran keahlian' : status.feeName,
              ),
              const SizedBox(height: 10),
              _infoRow('Jumlah', 'RM${status.rm.toStringAsFixed(2)}'),
              const SizedBox(height: 10),
              _infoRow('Kod bil', status.billCode),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text(
                    'Status yuran',
                    style: T.bodySm.copyWith(fontSize: 12),
                  ),
                  const Spacer(),
                  StatusChip(
                    label: status.status,
                    tone: paid ? StatusTone.success : StatusTone.warning,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        if (!paid) ...[
          PrimaryButton(
            label: 'Semak status semula',
            icon: Icons.refresh_rounded,
            expand: true,
            onTap: _load,
          ),
          const SizedBox(height: 10),
        ],
        GhostButton(
          label: 'Kembali ke laman utama',
          icon: Icons.home_rounded,
          onTap: _goHome,
        ),
      ],
    );
  }

  Widget _infoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 92,
          child: Text(label, style: T.bodySm.copyWith(fontSize: 12)),
        ),
        Expanded(
          child: Text(
            value.isEmpty ? '—' : value,
            textAlign: TextAlign.right,
            style: T.body.copyWith(fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}
