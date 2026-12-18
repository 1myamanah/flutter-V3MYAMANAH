import 'package:material_ui/material_ui.dart';

import '../../data/api.dart';
import '../../data/firebase_auth.dart';
import '../../theme/app_theme.dart';
import '../../widgets/brand.dart';
import '../../widgets/common.dart';
import 'login_page.dart';

class ConfirmPage extends StatefulWidget {
  const ConfirmPage({super.key, required this.token});

  final String token;

  @override
  State<ConfirmPage> createState() => _ConfirmPageState();
}

class _ConfirmPageState extends State<ConfirmPage> {
  final _password = TextEditingController();
  final _repeat = TextEditingController();

  ConfirmInfo? _info;
  FirebaseConfig? _firebase;
  String? _loadError;
  bool _loading = true;
  bool _busy = false;
  bool _done = false;
  bool _showPassword = false;
  bool _showRepeat = false;
  String? _error;
  String? _passwordError;
  String? _repeatError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _password.dispose();
    _repeat.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final info = await Api.confirmInfo(widget.token);
      FirebaseConfig? firebase;
      try {
        firebase = await Api.firebaseConfig();
        if (firebase.enabled) {
          await FirebaseBridge.configure(firebase.toBridgeConfig());
        }
      } catch (_) {
        firebase = null;
      }
      if (!mounted) return;
      setState(() {
        _info = info;
        _firebase = firebase;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadError =
            'Tidak dapat memuatkan maklumat pengesahan. Sila cuba lagi.';
        _loading = false;
      });
    }
  }

  int get _strengthPct {
    final text = _password.text;
    if (text.isEmpty) return 0;
    var score = 0;
    score += text.length > 12 ? 40 : text.length * 3;
    if (RegExp(r'[a-z]').hasMatch(text)) score += 10;
    if (RegExp(r'[A-Z]').hasMatch(text)) score += 12;
    if (RegExp(r'\d').hasMatch(text)) score += 14;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(text)) score += 14;
    if (text.length >= 8) score += 10;
    return score.clamp(0, 100);
  }

  String get _strengthLabel {
    final pct = _strengthPct;
    if (pct < 40) return 'Lemah';
    if (pct < 65) return 'Sederhana';
    if (pct < 85) return 'Kuat';
    return 'Sangat Kuat';
  }

  Color get _strengthColor {
    final pct = _strengthPct;
    if (pct < 40) return AppColors.danger;
    if (pct < 65) return AppColors.warning;
    return AppColors.success;
  }

  bool get _canSubmit {
    if (_busy || _info == null || _done) return false;
    final p = _password.text;
    if (p.length < 8) return false;
    if (!RegExp(r'[A-Za-z]').hasMatch(p) || !RegExp(r'\d').hasMatch(p)) {
      return false;
    }
    if (_repeat.text != p) return false;
    return true;
  }

  Future<void> _submit() async {
    final p = _password.text;
    setState(() {
      _error = null;
      _passwordError = p.length < 8
          ? 'Sekurang-kurangnya 8 aksara.'
          : (!RegExp(r'[A-Za-z]').hasMatch(p) || !RegExp(r'\d').hasMatch(p))
          ? 'Gabungkan huruf dan nombor.'
          : null;
      _repeatError = _repeat.text != p ? 'Kata laluan tidak sepadan.' : null;
    });
    if (_passwordError != null || _repeatError != null) return;
    setState(() => _busy = true);
    try {
      var idToken = '';
      if (_firebase?.enabled == true) {
        final email = (_info?.email ?? '').trim().toLowerCase();
        if (email.isNotEmpty) {
          FirebaseUserInfo fb;
          try {
            fb = await FirebaseBridge.createEmailAccount(email, p);
          } on FirebaseAuthException catch (e) {
            if (e.code != 'email-already-in-use') rethrow;
            fb = await FirebaseBridge.signInEmail(email, p);
            if (!fb.emailVerified) {
              try {
                await FirebaseBridge.sendVerificationEmail();
              } on FirebaseAuthException catch (_) {}
            }
          }
          idToken = fb.idToken;
        }
      }
      await Api.confirmPassword(
        token: widget.token,
        password: p,
        idToken: idToken,
      );
      if (!mounted) return;
      setState(() {
        _busy = false;
        _done = true;
      });
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      String message;
      switch (e.code) {
        case 'email-already-in-use':
          message = 'E-mel ini telah digunakan oleh akaun lain.';
        case 'invalid-credential' || 'wrong-password':
          message = 'Akaun Firebase untuk e-mel ini wujud dengan kata laluan berbeza. Sila gunakan "Lupa kata laluan?" di halaman log masuk.';
        case 'too-many-requests':
          message = 'Terlalu banyak cubaan. Sila cuba sebentar lagi.';
        case 'sdk-unavailable' || 'unavailable':
          message = 'Perkhidmatan Firebase tidak dapat dicapai. Semak sambungan internet anda.';
        default:
          message = 'Pendaftaran Firebase gagal (${e.code}). Sila cuba lagi.';
      }
      setState(() {
        _busy = false;
        _error = message;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
        _passwordError = e.errors['password'];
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
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  border: Border.all(color: AppColors.line),
                  boxShadow: AppShadows.card,
                ),
                padding: const EdgeInsets.fromLTRB(24, 22, 24, 28),
                child: _loading
                    ? const SizedBox(
                        height: 320,
                        child: Center(
                          child: CircularProgressIndicator(
                            color: AppColors.brand,
                          ),
                        ),
                      )
                    : _loadError != null
                    ? _errorView()
                    : _done
                    ? _doneView()
                    : _content(),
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
        GhostButton(
          label: 'Log masuk',
          small: true,
          onTap: () => Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const LoginPage()),
          ),
        ),
      ],
    );
  }

  Widget _errorView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _header(),
        const SizedBox(height: 32),
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: AppColors.dangerSoft,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(
            Icons.link_off_rounded,
            color: AppColors.danger,
            size: 26,
          ),
        ),
        const SizedBox(height: 16),
        Text('Pautan tidak sah', style: T.display.copyWith(fontSize: 24)),
        const SizedBox(height: 8),
        Text(
          _loadError!,
          style: T.bodySm.copyWith(fontSize: 12.5, height: 1.55),
        ),
        const SizedBox(height: 20),
        PrimaryButton(
          label: 'Kembali ke laman utama',
          icon: Icons.home_rounded,
          onTap: () => Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const LoginPage()),
          ),
        ),
      ],
    );
  }

  Widget _doneView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(),
        const SizedBox(height: 30),
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              color: AppColors.successSoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_rounded,
              color: AppColors.success,
              size: 34,
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Kata laluan ditetapkan',
          textAlign: TextAlign.center,
          style: T.display.copyWith(fontSize: 24),
        ),
        const SizedBox(height: 8),
        Text(
          'Kata laluan untuk ${_info?.name ?? 'akaun anda'} telah disimpan. '
          'Permohonan anda masih dalam semakan urus setia MYAMANAH.'
          '${_firebase?.enabled == true ? ' Pautan pengesahan e-mel telah dihantar ke ${_info?.email ?? 'e-mel anda'}. Semasa log masuk pertama, sahkan e-mel dan nombor telefon anda melalui notifikasi push.' : ''}',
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
          child: Row(
            children: [
              const Icon(
                Icons.confirmation_number_outlined,
                size: 18,
                color: AppColors.brandDeep,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'No. ahli ${_info?.refNo ?? '—'}',
                  style: T.body.copyWith(fontSize: 13),
                ),
              ),
              const StatusChip(
                label: 'Menunggu Semakan',
                tone: StatusTone.warning,
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        PrimaryButton(
          label: 'Pergi ke Log Masuk',
          icon: Icons.login_rounded,
          expand: true,
          onTap: () => Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const LoginPage()),
          ),
        ),
      ],
    );
  }

  Widget _content() {
    final info = _info!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _header(),
        const SizedBox(height: 26),
        Text(
          'PENGESAHAN KEAHLIAN',
          style: T.micro.copyWith(color: AppColors.brandDeep),
        ),
        const SizedBox(height: 8),
        Text(
          'Sahkan Pendaftaran Ahli',
          style: T.display.copyWith(fontSize: 26),
        ),
        const SizedBox(height: 6),
        Text(
          'Tetapkan kata laluan log masuk anda. Akaun akan didaftarkan dengan Firebase Authentication dan e-mel pengesahan akan dihantar. Permohonan masih akan disemak oleh urus setia sebelum akaun diaktifkan.',
          style: T.bodySm.copyWith(fontSize: 12.5, height: 1.55),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.brandTint,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.brand.withValues(alpha: 0.2)),
          ),
          child: Row(
            children: [
              const CircleAvatar(
                radius: 18,
                backgroundColor: AppColors.brand,
                child: Icon(
                  Icons.person_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(info.name, style: T.h3.copyWith(fontSize: 14)),
                    const SizedBox(height: 2),
                    Text(
                      '${info.refNo} · ${info.email}',
                      style: T.bodySm.copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ),
              const StatusChip(label: 'Menunggu', tone: StatusTone.warning),
            ],
          ),
        ),
        const SizedBox(height: 26),
        Text(
          'SETIAUSAHA PERTUBUHAN',
          style: T.micro.copyWith(color: AppColors.brandDeep),
        ),
        const SizedBox(height: 6),
        Text(
          'Hubungi setiausaha pertubuhan anda jika memerlukan bantuan pengesahan.',
          style: T.bodySm.copyWith(fontSize: 12),
        ),
        const SizedBox(height: 10),
        _secretaryTable(info.secretaries),
        const SizedBox(height: 26),
        Text(
          'KATA LALUAN BAHARU',
          style: T.micro.copyWith(color: AppColors.brandDeep),
        ),
        const SizedBox(height: 10),
        AppTextField(
          label: 'Kata laluan',
          hint: 'Sekurang-kurangnya 8 aksara',
          controller: _password,
          obscure: !_showPassword,
          errorText: _passwordError,
          textInputAction: TextInputAction.next,
          onChanged: (_) => setState(() {
            _error = null;
            _passwordError = null;
          }),
          suffix: IconButton(
            onPressed: () => setState(() => _showPassword = !_showPassword),
            icon: Icon(
              _showPassword
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              size: 18,
              color: AppColors.faint,
            ),
          ),
        ),
        const SizedBox(height: 8),
        _strengthMeter(),
        const SizedBox(height: 14),
        AppTextField(
          label: 'Ulang kata laluan',
          hint: 'Masukkan semula kata laluan',
          controller: _repeat,
          obscure: !_showRepeat,
          errorText: _repeatError,
          textInputAction: TextInputAction.done,
          onChanged: (_) => setState(() {
            _error = null;
            _repeatError = null;
          }),
          suffix: IconButton(
            onPressed: () => setState(() => _showRepeat = !_showRepeat),
            icon: Icon(
              _showRepeat
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              size: 18,
              color: AppColors.faint,
            ),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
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
        ],
        const SizedBox(height: 18),
        PrimaryButton(
          label: 'Simpan Kata Laluan',
          icon: Icons.lock_reset_rounded,
          expand: true,
          busy: _busy,
          onTap: _canSubmit ? _submit : null,
        ),
        const SizedBox(height: 8),
        Text(
          'Gunakan sekurang-kurangnya 8 aksara dengan gabungan huruf dan nombor.',
          textAlign: TextAlign.center,
          style: T.bodySm.copyWith(fontSize: 11, color: AppColors.faint),
        ),
      ],
    );
  }

  Widget _strengthMeter() {
    final pct = _strengthPct;
    final color = _strengthColor;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: pct / 100,
            minHeight: 6,
            backgroundColor: AppColors.line,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          pct == 0
              ? 'Kekuatan kata laluan: —'
              : 'Kekuatan kata laluan: $pct% · $_strengthLabel',
          style: T.bodySm.copyWith(
            fontSize: 10.5,
            color: pct == 0 ? AppColors.faint : color,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _secretaryTable(List<ConfirmSecretary> rows) {
    const levels = ['NEGERI', 'KAWASAN', 'CAWANGAN'];
    final ordered = <ConfirmSecretary>[
      for (final level in levels)
        ...rows.where((r) => r.level.toUpperCase() == level),
      ...rows.where((r) => !levels.contains(r.level.toUpperCase())),
    ];
    if (ordered.isEmpty) {
      ordered.addAll([
        for (final level in levels)
          ConfirmSecretary(level: level, lokaliti: ''),
      ]);
    }
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: 660,
          child: Column(
            children: [
              Container(
                color: AppColors.bg,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    _cell('PERTUBUHAN', flex: 5, header: true),
                    _cell('SETIAUSAHA', flex: 4, header: true),
                    _cell('E-MEL', flex: 5, header: true),
                    _cell('TEL', flex: 3, header: true),
                  ],
                ),
              ),
              for (var i = 0; i < ordered.length; i++) ...[
                if (i > 0) const Divider(height: 1, color: AppColors.line),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _cell(
                        _shortLokaliti(ordered[i].lokaliti),
                        flex: 5,
                        detail: _levelLabel(ordered[i].level),
                      ),
                      _cell(
                        ordered[i].name ?? 'Belum dilantik',
                        flex: 4,
                        muted: ordered[i].name == null,
                      ),
                      _cell(
                        ordered[i].email ?? '—',
                        flex: 5,
                        muted: ordered[i].email == null,
                      ),
                      _cell(
                        ordered[i].tel ?? '—',
                        flex: 3,
                        muted: ordered[i].tel == null,
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _cell(
    String text, {
    int flex = 1,
    bool header = false,
    bool muted = false,
    String? detail,
  }) {
    return Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              text.isEmpty ? '—' : text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: header
                  ? T.micro.copyWith(
                      fontSize: 9,
                      color: AppColors.faint,
                      fontWeight: FontWeight.w800,
                    )
                  : T.bodySm.copyWith(
                      fontSize: 11.5,
                      color: muted ? AppColors.faint : AppColors.ink,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                    ),
            ),
            if (detail != null) ...[
              const SizedBox(height: 2),
              Text(
                detail,
                style: T.micro.copyWith(
                  fontSize: 9,
                  color: AppColors.brandDeep,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _shortLokaliti(String name) {
    final trimmed = name.replaceFirst(
      RegExp(r'^PARTI AMANAH NEGARA\s+', caseSensitive: false),
      '',
    );
    return trimmed.isEmpty ? '—' : trimmed;
  }

  String _levelLabel(String level) {
    switch (level.toUpperCase()) {
      case 'NEGERI':
        return 'Pertubuhan Negeri';
      case 'KAWASAN':
        return 'Pertubuhan Kawasan';
      case 'CAWANGAN':
        return 'Pertubuhan Cawangan';
      default:
        return level;
    }
  }
}
