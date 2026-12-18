import 'package:material_ui/material_ui.dart';

import '../../data/api.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

class AduanMobilePage extends StatefulWidget {
  const AduanMobilePage({super.key, required this.complaintId});

  final int complaintId;

  @override
  State<AduanMobilePage> createState() => _AduanMobilePageState();
}

class _AduanMobilePageState extends State<AduanMobilePage> {
  AduanInfo? _complaint;
  List<AduanReply> _replies = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final detail = await Api.complaintDetail(id: widget.complaintId);
      if (!mounted) return;
      setState(() {
        _complaint = detail.complaint;
        _replies = detail.replies;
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
        _error = 'Aduan tidak dapat dimuatkan. Sila cuba lagi.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final complaint = _complaint;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          _topBar(context),
          Expanded(
            child: _loading
                ? const Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.4),
                    ),
                  )
                : _error != null
                ? _errorState()
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _infoBox(complaint!),
                        const SizedBox(height: 12),
                        _recordsBox(),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _topBar(BuildContext context) {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 12),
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
              'BUTIRAN ADUAN',
              style: T.micro.copyWith(fontSize: 9.5, color: AppColors.ink),
            ),
          ),
        ],
      ),
    );
  }

  Widget _errorState() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            _error ?? 'Aduan tidak dapat dimuatkan.',
            textAlign: TextAlign.center,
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

  Widget _box({
    required String title,
    Widget? trailing,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: T.micro.copyWith(
                    fontSize: 10,
                    letterSpacing: 1.1,
                    color: AppColors.ink,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _infoBox(AduanInfo c) {
    return _box(
      title: 'MAKLUMAT ADUAN',
      trailing: StatusChip(label: c.statusLabel),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            c.refNo,
            style: T.label.copyWith(fontSize: 11, color: AppColors.muted),
          ),
          const SizedBox(height: 8),
          Text(c.title, style: T.h3.copyWith(fontSize: 15, height: 1.35)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              StatusChip(
                label: c.typeLabel,
                tone: aduanTypeTone(c.typeLabel),
                showDot: false,
              ),
              StatusChip(label: c.urgencyLabel, showDot: false),
              if (c.daysInSystem != null)
                StatusChip(
                  label: '${c.daysInSystem} hari di dalam sistem',
                  tone: c.daysInSystem! > 3
                      ? StatusTone.danger
                      : StatusTone.neutral,
                  showDot: c.daysInSystem! > 3,
                  blinkDot: c.daysInSystem! > 3,
                  fontSize: 9,
                ),
            ],
          ),
          const SizedBox(height: 14),
          _infoRow('Tarikh', c.dateLabel),
          _infoRow('Pengadu', c.complainant.isEmpty ? '—' : c.complainant),
          _infoRow(
            'Pegawai',
            c.officer.isEmpty ? 'Belum ditugaskan' : c.officer,
            last: true,
          ),
          if (c.note.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                c.note.trim(),
                style: T.body.copyWith(
                  fontSize: 12.5,
                  height: 1.6,
                  color: AppColors.inkSoft,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value, {bool last = false}) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 8 : 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 88,
            child: Text(
              label,
              style: T.bodySm.copyWith(fontSize: 11, color: AppColors.faint),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: T.label.copyWith(fontSize: 12, color: AppColors.inkSoft),
            ),
          ),
        ],
      ),
    );
  }

  Widget _recordsBox() {
    return _box(
      title: 'REKOD TINDAKAN',
      trailing: Text(
        '${_replies.length} rekod',
        style: T.bodySm.copyWith(fontSize: 10, color: AppColors.faint),
      ),
      child: _replies.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  'Belum ada tindakan direkodkan.',
                  style: T.bodySm.copyWith(
                    fontSize: 11.5,
                    color: AppColors.faint,
                  ),
                ),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < _replies.length; i++)
                  _replyTile(_replies[i], last: i == _replies.length - 1),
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
              width: 11,
              height: 11,
              margin: const EdgeInsets.only(top: 3),
              decoration: const BoxDecoration(
                color: AppColors.brand,
                shape: BoxShape.circle,
              ),
            ),
            if (!last) Container(width: 2, height: 42, color: AppColors.line),
          ],
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: last ? 0 : 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  reply.user.isEmpty ? 'Urus Setia' : reply.user,
                  style: T.label.copyWith(fontSize: 12, color: AppColors.ink),
                ),
                const SizedBox(height: 2),
                Text(
                  reply.dateLabel,
                  style: T.bodySm.copyWith(
                    fontSize: 10,
                    color: AppColors.faint,
                  ),
                ),
                if (reply.note.trim().isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    reply.note.trim(),
                    style: T.body.copyWith(
                      fontSize: 12,
                      height: 1.55,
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
