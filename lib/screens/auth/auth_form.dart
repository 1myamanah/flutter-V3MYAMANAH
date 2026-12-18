import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../data/api.dart';
import '../../data/face_engine.dart';
import '../../data/firebase_auth.dart';
import '../../data/google_identity.dart';
import '../../data/session_store.dart';
import '../../theme/app_theme.dart';
import '../../utils/web_compat.dart';
import '../../widgets/brand.dart';
import '../../widgets/common.dart';
import '../../widgets/face_capture.dart';
import '../../widgets/loading.dart';
import '../app_shell.dart';
import '../mobile/member_mobile_page.dart';
import 'login_page.dart';

class AuthPanel extends StatefulWidget {
  const AuthPanel({
    super.key,
    this.onShowLanding,
    this.showWordmark = true,
    this.maintenanceLock = false,
  });

  final VoidCallback? onShowLanding;
  final bool showWordmark;
  final bool maintenanceLock;

  @override
  State<AuthPanel> createState() => _AuthPanelState();
}

class _AuthPanelState extends State<AuthPanel> {
  GlobalKey<FormState> _passwordFormKey = GlobalKey<FormState>();
  GlobalKey<FormState> _otpFormKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _verifyEmailCtrl = TextEditingController();
  final _verifyPhoneCtrl = TextEditingController();
  final _faceEmailCtrl = TextEditingController();
  final _otpCtrls = List.generate(6, (_) => TextEditingController());
  final _otpFocus = List.generate(6, (_) => FocusNode());

  int _tab = 0;
  bool _obscure = true;
  bool _remember = true;
  bool _busy = false;
  bool _otpSent = false;
  String? _otpError;
  FirebaseConfig? _firebase;
  Map<String, dynamic>? _verify;
  bool _verifyBusy = false;
  bool _verifyOtpSent = false;
  bool _emailSent = false;
  String? _verifyError;
  String? _verifyNotice;
  String? _loginError;
  String? _faceError;
  Uint8List? _faceShot;
  FaceScan? _faceScan;
  bool _faceScanning = false;
  bool _faceEngineDown = false;
  bool _hasSavedEmail = false;
  int _resend = 0;
  Timer? _resendTimer;
  ProjectInfo? _project;

  @override
  void initState() {
    super.initState();
    _prefillLoginEmail();
    _loadProject();
    _loadFirebase();
    for (var i = 1; i < 6; i++) {
      _otpFocus[i].onKeyEvent = (node, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.backspace &&
            _otpCtrls[i].text.isEmpty) {
          _otpFocus[i - 1].requestFocus();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      };
    }
  }

  Future<void> _prefillLoginEmail() async {
    final saved = (await loginEmailRead())?.trim() ?? '';
    if (!mounted) return;
    if (saved.isEmpty) return;
    setState(() {
      _hasSavedEmail = true;
      _emailCtrl.text = saved;
      _faceEmailCtrl.text = saved;
    });
  }

  Future<void> _loadProject() async {
    try {
      final project = await Api.project();
      if (!mounted) return;
      setState(() => _project = project);
    } catch (_) {}
  }

  Future<void> _loadFirebase() async {
    try {
      final config = await Api.firebaseConfig();
      if (config.enabled) {
        await FirebaseBridge.configure(config.toBridgeConfig());
      }
      if (!mounted) return;
      setState(() => _firebase = config);
    } catch (_) {}
  }

  bool get _fbOn => _firebase?.enabled == true;

  String _phoneDigits(String raw) {
    var digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('60')) {
      digits = digits.substring(2);
    } else if (digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    return digits;
  }

  String _localPhoneDisplay(String e164) {
    final digits = _phoneDigits(e164);
    return digits.isEmpty ? '' : '0$digits';
  }

  String _fbErrorText(FirebaseAuthException error) {
    switch (error.code) {
      case 'invalid-email':
        return 'Alamat e-mel tidak sah.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
      case 'invalid-login-credentials':
        return 'E-mel atau kata laluan tidak sah.';
      case 'missing-password':
        return 'Kata laluan diperlukan.';
      case 'email-already-in-use':
        return 'E-mel ini telah digunakan oleh akaun lain.';
      case 'too-many-requests':
        return 'Terlalu banyak cubaan. Sila cuba sebentar lagi.';
      case 'requires-recent-login':
        return 'Sila log masuk semula untuk menukar e-mel.';
      case 'no-current-user':
        return 'Sesi Firebase telah tamat. Sila log masuk semula.';
      case 'provider-already-linked':
        return 'Nombor telefon ini sudah dipautkan.';
      case 'invalid-verification-code':
      case 'invalid-verification-id':
        return 'Kod OTP tidak sah. Sila semak kod yang dihantar.';
      case 'code-expired':
      case 'session-expired':
        return 'Kod OTP telah tamat tempoh. Sila hantar semula.';
      case 'vapid-missing':
        return 'Kunci VAPID FCM belum ditetapkan dalam Tetapan Sistem.';
      case 'permission-denied':
        return 'Kebenaran notifikasi push tidak diberikan. Sila benarkan notifikasi untuk laman ini.';
      case 'push-unsupported':
        return 'Pelayar ini tidak menyokong notifikasi push FCM.';
      case 'token-unavailable':
        return 'Token FCM tidak dapat dijana. Sila cuba lagi.';
      case 'popup-closed-by-user':
      case 'cancelled-popup-request':
        return 'Tiada akaun Google dipilih.';
      case 'popup-blocked':
        return 'Tetingkap Google disekat pelayar. Sila benarkan pop-up dan cuba lagi.';
      case 'operation-not-allowed':
      case 'unauthorized-domain':
        return 'Kaedah ini belum diaktifkan dalam Firebase Authentication.';
      case 'sdk-unavailable':
      case 'unavailable':
        return 'Perkhidmatan Firebase tidak dapat dicapai. Semak sambungan internet anda.';
      case 'unconfigured':
        return 'Firebase belum dikonfigurasi.';
      case 'captcha-check-failed':
      case 'invalid-app-credential':
        return 'Pengesahan reCAPTCHA gagal. Sila cuba lagi.';
      default:
        return 'Pengesahan Firebase gagal (${error.code}). Sila cuba lagi.';
    }
  }

  void _enterVerification(Map<String, dynamic> data) {
    if (!mounted) return;
    final email = ((data['email'] as String?) ?? _emailCtrl.text.trim())
        .toLowerCase();
    final phone = (data['phone'] as String?) ?? '';
    _verifyEmailCtrl.text = email;
    _verifyPhoneCtrl.text = _localPhoneDisplay(phone);
    _resendTimer?.cancel();
    for (final c in _otpCtrls) {
      c.clear();
    }
    setState(() {
      _verify = Map<String, dynamic>.from(data);
      _verifyBusy = false;
      _verifyError = null;
      _verifyNotice = null;
      _emailSent = false;
      _verifyOtpSent = false;
      _otpError = null;
    });
  }

  Future<bool> _firebaseServerLogin(
    FirebaseUserInfo info, {
    String emailHint = '',
  }) async {
    try {
      final result = await Api.firebaseLogin(info.idToken);
      AppSession.instance.start(result, remember: _remember);
      final email = emailHint.isNotEmpty ? emailHint : result.user.email;
      await loginEmailWrite(email.trim().toLowerCase());
      await Future<void>.delayed(const Duration(milliseconds: 350));
      return true;
    } on ApiException catch (error) {
      if (error.code == 'unverified') {
        _enterVerification(error.data);
        return false;
      }
      rethrow;
    }
  }

  Future<void> _establishFirebaseSession(String email, String password) async {
    try {
      final existing = await FirebaseBridge.currentUser();
      if (existing != null &&
          existing.email.toLowerCase() == email.trim().toLowerCase()) {
        return;
      }
      await FirebaseBridge.signInEmail(email.trim(), password);
    } on FirebaseAuthException catch (_) {
      // The verification panel will surface any follow-up error.
    }
  }

  Future<void> _forgetEmail() async {
    await loginEmailClear();
    if (!mounted) return;
    _resendTimer?.cancel();
    setState(() {
      _passwordFormKey = GlobalKey<FormState>();
      _otpFormKey = GlobalKey<FormState>();
      _hasSavedEmail = false;
      _emailCtrl.clear();
      _faceEmailCtrl.clear();
      _otpSent = false;
      _otpError = null;
      for (final c in _otpCtrls) {
        c.clear();
      }
    });
  }

  Widget? _clearEmailLink() {
    if (!_hasSavedEmail) return null;
    return LinkText(
      label: 'Kosongkan',
      color: AppColors.muted,
      onTap: _forgetEmail,
    );
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _phoneCtrl.dispose();
    _verifyEmailCtrl.dispose();
    _verifyPhoneCtrl.dispose();
    _faceEmailCtrl.dispose();
    for (final c in _otpCtrls) {
      c.dispose();
    }
    for (final f in _otpFocus) {
      f.dispose();
    }
    super.dispose();
  }

  bool _validEmail(String? value) {
    if (value == null || value.trim().isEmpty) return false;
    return RegExp(r'^[\w.+-]+@[\w-]+\.[\w.]+$').hasMatch(value.trim());
  }

  bool get _maintenance => _project != null && !_project!.isLive;

  String get _maintenanceMsg =>
      'SYSTEM SEDANG DALAM MODE NAIKTARAF DAN DOWN, SILA HUBUNGI ${_project?.ownerTel ?? ''} UNTUK MAKLUMAT LANJUT';

  Widget _maintenanceBox() {
    return InfoBanner(
      text: _maintenanceMsg,
      icon: Icons.dangerous_rounded,
      tone: StatusTone.danger,
    );
  }

  void _switchTab(int tab) {
    if (_busy) return;
    setState(() {
      _tab = tab;
      _otpError = null;
    });
  }

  Future<void> _goToShell() async {
    final user = AppSession.instance.user;
    final narrow = MediaQuery.sizeOf(context).width < 1024;

    if (user != null && user.type == 'AHLI') {
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 320),
          pageBuilder: (_, _, _) => const MemberMobilePage(),
          transitionsBuilder: (_, animation, _, child) => FadeTransition(
            opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
            child: child,
          ),
        ),
      );
      return;
    }

    if (user != null && narrow) {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        barrierColor: const Color(0x990D1526),
        builder: (dialogContext) =>
            _NonMemberDialog(onOk: () => Navigator.of(dialogContext).pop()),
      );
      if (!mounted) return;
      AppSession.instance.clear();
      Navigator.of(context).pushAndRemoveUntil(
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 280),
          pageBuilder: (_, _, _) => const LoginPage(),
          transitionsBuilder: (_, animation, _, child) =>
              FadeTransition(opacity: animation, child: child),
        ),
        (route) => false,
      );
      return;
    }

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 320),
        pageBuilder: (_, _, _) => const AppShell(),
        transitionsBuilder: (_, animation, _, child) => FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
          child: child,
        ),
      ),
    );
  }

  Future<void> _submitPassword() async {
    setState(() => _loginError = null);
    if (!_passwordFormKey.currentState!.validate()) return;
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;
    setState(() => _busy = true);
    final loader = AppLoader.start(context, label: 'Mengesahkan akaun anda...');
    try {
      if (_fbOn) {
        FirebaseUserInfo? info;
        try {
          info = await FirebaseBridge.signInEmail(email, password);
        } on FirebaseAuthException catch (error) {
          const fallbackCodes = {
            'user-not-found',
            'invalid-credential',
            'wrong-password',
            'invalid-login-credentials',
          };
          if (!fallbackCodes.contains(error.code)) rethrow;
        }
        if (info != null) {
          final ok = await _firebaseServerLogin(info, emailHint: email);
          loader.finish();
          if (!mounted) return;
          setState(() => _busy = false);
          if (ok) _goToShell();
          return;
        }
      }
      final result = await Api.login(email, password);
      AppSession.instance.start(result, remember: _remember);
      await loginEmailWrite(email.toLowerCase());
      await Future<void>.delayed(const Duration(milliseconds: 350));
      loader.finish();
      if (!mounted) return;
      setState(() => _busy = false);
      _goToShell();
    } on ApiException catch (error) {
      if (error.code == 'unverified') {
        await _establishFirebaseSession(email, password);
        loader.finish();
        if (!mounted) return;
        setState(() => _busy = false);
        _enterVerification(error.data);
        return;
      }
      loader.finish();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _loginError = error.message;
      });
    } on FirebaseAuthException catch (error) {
      loader.finish();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _loginError = _fbErrorText(error);
      });
    } catch (_) {
      loader.finish();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _loginError = 'Ralat tidak dijangka. Sila cuba lagi.';
      });
    }
  }

  Future<void> _forgotPassword() async {
    setState(() => _loginError = null);
    final email = _emailCtrl.text.trim();
    if (!_validEmail(email)) {
      setState(() => _loginError = 'Masukkan alamat e-mel anda dahulu.');
      return;
    }
    if (!_fbOn) {
      setState(
        () => _loginError =
            'Tetapan semula kata laluan memerlukan Firebase Authentication.',
      );
      return;
    }
    setState(() => _busy = true);
    try {
      await FirebaseBridge.sendPasswordReset(email);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _loginError = null;
      });
      showAppSnack(
        context,
        'Pautan tetapan semula kata laluan telah dihantar ke $email.',
      );
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _loginError = _fbErrorText(error);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _loginError = 'Ralat tidak dijangka. Sila cuba lagi.';
      });
    }
  }

  Future<void> _submitGoogle() async {
    setState(() => _loginError = null);
    if (_fbOn) {
      setState(() => _busy = true);
      final loader = AppLoader.start(
        context,
        label: 'Menyambung ke akaun Google...',
      );
      try {
        final info = await FirebaseBridge.signInGooglePopup();
        final ok = await _firebaseServerLogin(info, emailHint: info.email);
        loader.finish();
        if (!mounted) return;
        setState(() => _busy = false);
        if (ok) _goToShell();
      } on FirebaseAuthException catch (error) {
        loader.finish();
        if (!mounted) return;
        setState(() {
          _busy = false;
          _loginError = _fbErrorText(error);
        });
      } on ApiException catch (error) {
        loader.finish();
        if (!mounted) return;
        setState(() {
          _busy = false;
          _loginError = error.message;
        });
      } catch (_) {
        loader.finish();
        if (!mounted) return;
        setState(() {
          _busy = false;
          _loginError = 'Ralat tidak dijangka. Sila cuba lagi.';
        });
      }
      return;
    }
    GoogleStatus? status;
    try {
      status = await Api.googleStatus();
    } catch (_) {
      status = null;
    }
    if (status == null || !status.enabled) {
      setState(() {
        _loginError = 'Log masuk Google tidak diaktifkan. Sila log masuk dengan e-mel dan kata laluan.';
      });
      return;
    }
    setState(() => _busy = true);
    String credential = '';
    String? pickError;
    try {
      credential = await pickGoogleAccount(status.clientId);
    } on GooglePickerException catch (error) {
      pickError = error.code;
    }
    if (!mounted) return;
    if (credential.isEmpty) {
      setState(() {
        _busy = false;
        _loginError = pickError == 'cancelled' ? 'Tiada akaun Google dipilih.' : 'Pemilih akaun Google tidak tersedia. Sila gunakan e-mel dan kata laluan.';
      });
      return;
    }
    final picked = _emailFromGoogleCredential(credential);
    if (picked.isNotEmpty) _emailCtrl.text = picked;
    final loader = AppLoader.start(
      context,
      label: 'Menyambung ke akaun Google...',
    );
    try {
      final result = await Api.googleLogin(credential);
      AppSession.instance.start(result, remember: _remember);
      await loginEmailWrite(picked.isNotEmpty ? picked : result.user.email);
      await Future<void>.delayed(const Duration(milliseconds: 350));
      loader.finish();
      if (!mounted) return;
      setState(() => _busy = false);
      _goToShell();
    } on ApiException catch (error) {
      loader.finish();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _loginError = error.message;
      });
    } catch (_) {
      loader.finish();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _loginError = 'Ralat tidak dijangka. Sila cuba lagi.';
      });
    }
  }

  String _emailFromGoogleCredential(String credential) {
    final parts = credential.split('.');
    if (parts.length < 2) return '';
    var payload = parts[1].replaceAll('-', '+').replaceAll('_', '/');
    while (payload.length % 4 != 0) {
      payload += '=';
    }
    try {
      final decoded = jsonDecode(utf8.decode(base64Decode(payload)));
      if (decoded is Map && decoded['email'] is String) {
        return (decoded['email'] as String).trim().toLowerCase();
      }
    } catch (_) {
      // Ignore malformed credentials; fall back to the typed email.
    }
    return '';
  }

  void _startResendTimer() {
    _resendTimer?.cancel();
    setState(() => _resend = 60);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _resend = _resend > 0 ? _resend - 1 : 0;
        if (_resend == 0) timer.cancel();
      });
    });
  }

  Future<void> _sendOtp() async {
    if (_maintenance) {
      setState(
        () => _otpError =
            'Log masuk OTP tidak tersedia semasa sistem dalam mod naiktaraf.',
      );
      return;
    }
    if (!_fbOn) {
      setState(
        () => _otpError = 'Log masuk OTP Noti memerlukan konfigurasi Firebase.',
      );
      return;
    }
    if (!_otpFormKey.currentState!.validate()) return;
    final digits = _phoneDigits(_phoneCtrl.text);
    if (digits.length < 8 || digits.length > 11) {
      setState(() => _otpError = 'Masukkan nombor telefon yang sah.');
      return;
    }
    final e164 = '+60$digits';
    setState(() {
      _busy = true;
      _otpError = null;
    });
    final loader = AppLoader.start(
      context,
      label: 'Menghantar kod OTP melalui notifikasi push...',
    );
    try {
      await Api.sendLoginPhoneOtpPush(phone: e164);
      loader.finish();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _otpSent = true;
        _otpError = null;
        for (final c in _otpCtrls) {
          c.clear();
        }
      });
      _startResendTimer();
      _otpFocus.first.requestFocus();
    } on ApiException catch (error) {
      loader.finish();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _otpError = error.message;
      });
    } catch (_) {
      loader.finish();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _otpError = 'Kod OTP gagal dihantar. Sila cuba lagi.';
      });
    }
  }

  Future<void> _verifyOtp() async {
    if (_maintenance) {
      setState(
        () => _otpError =
            'Log masuk OTP tidak tersedia semasa sistem dalam mod naiktaraf.',
      );
      return;
    }
    if (!_fbOn) {
      setState(
        () => _otpError = 'Log masuk OTP Noti memerlukan konfigurasi Firebase.',
      );
      return;
    }
    final code = _otpCtrls.map((c) => c.text).join();
    if (code.length < 6) {
      setState(() => _otpError = 'Masukkan 6 digit kod OTP.');
      return;
    }
    final digits = _phoneDigits(_phoneCtrl.text);
    if (digits.length < 8 || digits.length > 11) {
      setState(() => _otpError = 'Nombor telefon tidak sah. Sila ubah nombor.');
      return;
    }
    setState(() {
      _otpError = null;
      _busy = true;
    });
    final loader = AppLoader.start(
      context,
      label: 'Mengesahkan kod keselamatan...',
    );
    try {
      final result = await Api.verifyLoginPhoneOtpPush(
        phone: '+60$digits',
        code: code,
      );
      AppSession.instance.start(result, remember: _remember);
      await loginEmailWrite(result.user.email.trim().toLowerCase());
      await Future<void>.delayed(const Duration(milliseconds: 350));
      loader.finish();
      if (!mounted) return;
      setState(() => _busy = false);
      _goToShell();
    } on ApiException catch (error) {
      loader.finish();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _otpError = error.message;
      });
    } catch (_) {
      loader.finish();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _otpError = 'Ralat tidak dijangka. Sila cuba lagi.';
      });
    }
  }

  Future<void> _verifySendEmail() async {
    final required = ((_verify?['email'] as String?) ?? '')
        .trim()
        .toLowerCase();
    final fbEmail = ((_verify?['firebase_email'] as String?) ?? '')
        .trim()
        .toLowerCase();
    final mismatch =
        fbEmail.isEmpty || (required.isNotEmpty && fbEmail != required);
    final target = _verifyEmailCtrl.text.trim().toLowerCase();
    if (mismatch) {
      if (!_validEmail(target)) {
        setState(() => _verifyError = 'Masukkan alamat e-mel yang sah.');
        return;
      }
      if (required.isNotEmpty && target != required) {
        setState(
          () => _verifyError =
              'E-mel mesti sama dengan e-mel berdaftar ($required).',
        );
        return;
      }
    }
    setState(() {
      _verifyBusy = true;
      _verifyError = null;
      _verifyNotice = null;
    });
    try {
      if (mismatch) {
        await FirebaseBridge.updateEmailAndVerify(target);
      } else {
        await FirebaseBridge.sendVerificationEmail();
      }
      if (!mounted) return;
      final sentTo = mismatch ? target : required;
      setState(() {
        _verifyBusy = false;
        _emailSent = true;
        _verifyNotice =
            'Pautan pengesahan telah dihantar ke $sentTo. Sila semak inbox/spam.';
      });
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _verifyBusy = false;
        _verifyError = _fbErrorText(error);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _verifyBusy = false;
        _verifyError = 'E-mel pengesahan gagal dihantar. Sila cuba lagi.';
      });
    }
  }

  Future<void> _verifySendPhoneOtp() async {
    final required = _phoneDigits((_verify?['phone'] as String?) ?? '');
    final typed = _phoneDigits(_verifyPhoneCtrl.text);
    if (typed.length < 8 || typed.length > 11) {
      setState(() => _verifyError = 'Masukkan nombor telefon yang sah.');
      return;
    }
    if (required.isNotEmpty && typed != required) {
      setState(
        () => _verifyError =
            'Nombor telefon mesti sama dengan nombor berdaftar (+60 $required).',
      );
      return;
    }
    setState(() {
      _verifyBusy = true;
      _verifyError = null;
      _verifyNotice = null;
    });
    final loader = AppLoader.start(
      context,
      label: 'Menghantar kod OTP melalui notifikasi push...',
    );
    try {
      final pushTokenFuture = FirebaseBridge.pushToken();
      final fcmToken = await pushTokenFuture;
      final fb = await FirebaseBridge.currentUser();
      if (fb == null || fb.idToken.isEmpty) {
        throw FirebaseAuthException('no-current-user');
      }
      await Api.sendPhoneOtpPush(
        idToken: fb.idToken,
        phone: '+60$typed',
        fcmToken: fcmToken,
      );
      loader.finish();
      if (!mounted) return;
      for (final c in _otpCtrls) {
        c.clear();
      }
      setState(() {
        _verifyBusy = false;
        _verifyOtpSent = true;
        _verifyNotice =
            'Kod OTP 6 digit telah dihantar melalui notifikasi push ke peranti ini.';
      });
      _otpFocus.first.requestFocus();
    } on FirebaseAuthException catch (error) {
      loader.finish();
      if (!mounted) return;
      setState(() {
        _verifyBusy = false;
        _verifyError = _fbErrorText(error);
      });
    } on ApiException catch (error) {
      loader.finish();
      if (!mounted) return;
      setState(() {
        _verifyBusy = false;
        _verifyError = error.message;
      });
    } catch (_) {
      loader.finish();
      if (!mounted) return;
      setState(() {
        _verifyBusy = false;
        _verifyError = 'Kod OTP push gagal dihantar. Sila cuba lagi.';
      });
    }
  }

  Future<void> _verifyPhoneCode() async {
    final code = _otpCtrls.map((c) => c.text).join();
    if (code.length < 6) {
      setState(() => _verifyError = 'Masukkan 6 digit kod OTP.');
      return;
    }
    final phoneDigits = _phoneDigits(
      (_verify?['phone'] as String?) ?? _verifyPhoneCtrl.text,
    );
    if (phoneDigits.isEmpty) {
      setState(() => _verifyError = 'Nombor telefon berdaftar tidak ditemui.');
      return;
    }
    setState(() {
      _verifyBusy = true;
      _verifyError = null;
      _verifyNotice = null;
    });
    try {
      final fb = await FirebaseBridge.currentUser();
      if (fb == null || fb.idToken.isEmpty) {
        throw FirebaseAuthException('no-current-user');
      }
      await Api.verifyPhoneOtpPush(
        idToken: fb.idToken,
        phone: '+60$phoneDigits',
        code: code,
      );
      if (!mounted) return;
      await _verifyCheck();
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _verifyBusy = false;
        _verifyError = _fbErrorText(error);
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _verifyBusy = false;
        _verifyError = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _verifyBusy = false;
        _verifyError = 'Ralat tidak dijangka. Sila cuba lagi.';
      });
    }
  }

  Future<void> _verifyCheck() async {
    setState(() {
      _verifyBusy = true;
      _verifyError = null;
      _verifyNotice = null;
    });
    final loader = AppLoader.start(
      context,
      label: 'Menyemak status pengesahan...',
    );
    try {
      final info = await FirebaseBridge.reloadAndGetToken();
      final result = await Api.firebaseLogin(info.idToken);
      AppSession.instance.start(result, remember: _remember);
      final email = info.email.isNotEmpty ? info.email : result.user.email;
      await loginEmailWrite(email.trim().toLowerCase());
      await Future<void>.delayed(const Duration(milliseconds: 300));
      loader.finish();
      if (!mounted) return;
      setState(() {
        _verifyBusy = false;
        _verify = null;
      });
      _goToShell();
    } on ApiException catch (error) {
      loader.finish();
      if (!mounted) return;
      if (error.code == 'unverified') {
        setState(() {
          _verifyBusy = false;
          _verify = Map<String, dynamic>.from(error.data);
          _verifyNotice = 'Status dikemas kini. Sila selesaikan langkah yang masih diperlukan.';
        });
        return;
      }
      setState(() {
        _verifyBusy = false;
        _verifyError = error.message;
      });
    } on FirebaseAuthException catch (error) {
      loader.finish();
      if (!mounted) return;
      setState(() {
        _verifyBusy = false;
        _verifyError = _fbErrorText(error);
      });
    } catch (_) {
      loader.finish();
      if (!mounted) return;
      setState(() {
        _verifyBusy = false;
        _verifyError = 'Ralat tidak dijangka. Sila cuba lagi.';
      });
    }
  }

  Future<void> _verifyCancel() async {
    try {
      await FirebaseBridge.signOut();
    } catch (_) {}
    if (!mounted) return;
    _resendTimer?.cancel();
    for (final c in _otpCtrls) {
      c.clear();
    }
    setState(() {
      _verify = null;
      _verifyBusy = false;
      _verifyError = null;
      _verifyNotice = null;
      _verifyOtpSent = false;
      _emailSent = false;
      _otpSent = false;
      _otpError = null;
    });
  }

  Future<void> _scanFace() async {
    final bytes = await pickFaceCapture(context);
    if (bytes == null || !mounted) return;
    setState(() {
      _faceShot = bytes;
      _faceScan = null;
      _faceError = null;
      _faceScanning = true;
    });
    try {
      final scan = await describeFace(bytes);
      if (!mounted) return;
      final issue = faceScanIssue(scan);
      setState(() {
        _faceScanning = false;
        _faceEngineDown = false;
        if (issue == null) {
          _faceScan = scan;
        } else {
          _faceError = issue;
        }
      });
    } on FaceScanException catch (error) {
      if (!mounted) return;
      setState(() {
        _faceScanning = false;
        _faceEngineDown = error.engineUnavailable;
        _faceError = faceScanError(error);
      });
    }
  }

  Future<void> _submitFace() async {
    if (_maintenance) {
      setState(
        () => _faceError = 'Log masuk Imbas Muka tidak tersedia semasa sistem dalam mod naiktaraf.',
      );
      return;
    }
    setState(() => _faceError = null);
    final shot = _faceShot;
    if (shot == null) {
      setState(() => _faceError = 'Imbas muka anda terlebih dahulu.');
      return;
    }
    final email = _faceEmailCtrl.text.trim();
    final scan = _faceScan;
    if (scan == null && !_faceEngineDown) {
      setState(() => _faceError = 'Sila imbas semula muka anda.');
      return;
    }
    if (email.isNotEmpty && !_validEmail(email)) {
      setState(() => _faceError = 'Alamat e-mel tidak sah.');
      return;
    }
    if (scan == null && email.isEmpty) {
      setState(
        () => _faceError =
            'Masukkan e-mel berdaftar untuk log masuk dengan foto muka.',
      );
      return;
    }
    setState(() => _busy = true);
    final loader = AppLoader.start(
      context,
      label: scan == null
          ? 'Mengesahkan imbasan muka anda...'
          : 'Mengenal pasti muka anda...',
    );
    try {
      final result = await Api.faceLogin(
        email: scan == null ? email : null,
        image: shot,
        descriptor: scan?.descriptor,
      );
      AppSession.instance.start(result);
      await loginEmailWrite(result.user.email.trim().toLowerCase());
      await Future<void>.delayed(const Duration(milliseconds: 350));
      loader.finish();
      if (!mounted) return;
      setState(() => _busy = false);
      _goToShell();
    } on ApiException catch (error) {
      loader.finish();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _faceError = error.message;
      });
    } catch (_) {
      loader.finish();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _faceError = 'Ralat tidak dijangka. Sila cuba lagi.';
      });
    }
  }

  void _onOtpChanged(int index, String value) {
    setState(() => _otpError = null);
    final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length > 1) {
      for (var i = 0; i < 6; i++) {
        _otpCtrls[i].text = i < digits.length ? digits[i] : '';
      }
      final target = digits.length >= 6 ? 5 : digits.length;
      _otpFocus[target].requestFocus();
      setState(() {});
      return;
    }
    if (digits.isNotEmpty && index < 5) {
      _otpFocus[index + 1].requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_maintenance && widget.maintenanceLock) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.showWordmark) ...[
            const Wordmark(size: 20),
            const SizedBox(height: 30),
          ],
          Text('Selamat kembali.', style: T.display.copyWith(fontSize: 30)),
          const SizedBox(height: 8),
          Text(
            'Log masuk ke portal MYAMANAH.',
            style: T.bodySm.copyWith(fontSize: 13),
          ),
          const SizedBox(height: 24),
          _maintenanceBox(),
        ],
      );
    }
    final verifying = _verify != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.showWordmark) ...[
          const Wordmark(size: 20),
          const SizedBox(height: 30),
        ],
        Text(
          verifying ? 'Sahkan akaun anda.' : 'Selamat kembali.',
          style: T.display.copyWith(fontSize: 30),
        ),
        const SizedBox(height: 8),
        Text(
          verifying
              ? 'Satu langkah lagi sebelum anda boleh log masuk.'
              : 'Log masuk ke portal MYAMANAH.',
          style: T.bodySm.copyWith(fontSize: 13),
        ),
        const SizedBox(height: 24),
        if (verifying)
          _verifyPanel(key: const ValueKey('verify'))
        else ...[
          _tabs(),
          const SizedBox(height: 22),
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOut,
              child: switch (_tab) {
                0 => _passwordForm(key: const ValueKey('password')),
                1 => _otpForm(key: const ValueKey('otp')),
                _ => _faceForm(key: const ValueKey('face')),
              },
            ),
          ),
        ],
        const SizedBox(height: 18),
        Row(
          children: [
            const SizedBox(width: 1),
            Flexible(
              child: Text(
                'Berminat menjadi Ahli Amanah?',
                style: T.bodySm.copyWith(fontSize: 12),
              ),
            ),
            const SizedBox(width: 6),
            LinkText(
              label: 'Daftar ahli',
              onTap: () => openExternal('https://amanahnegara.my/daftar'),
            ),
            if (widget.onShowLanding != null && !verifying) ...[
              const Spacer(),
              LinkText(
                label: 'Laman utama',
                color: AppColors.muted,
                onTap: widget.onShowLanding,
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _tabs() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F4F7),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          _tabButton('Kata Laluan', 0),
          _tabButton('OTP Noti', 1),
          _tabButton('Scan Muka', 2),
        ],
      ),
    );
  }

  Widget _tabButton(String label, int index) {
    final active = _tab == index;
    return Expanded(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: () => _switchTab(index),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active ? Colors.white : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
              boxShadow: active
                  ? const [
                      BoxShadow(
                        color: Color(0x0F101828),
                        blurRadius: 4,
                        offset: Offset(0, 1),
                      ),
                    ]
                  : const [],
            ),
            child: Text(
              label,
              style: T.label.copyWith(
                fontSize: 11.5,
                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                color: active ? AppColors.ink : AppColors.muted,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _passwordForm({Key? key}) {
    return Form(
      key: _passwordFormKey,
      child: Column(
        key: key,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_maintenance) ...[_maintenanceBox(), const SizedBox(height: 18)],
          AppTextField(
            label: 'E-mel',
            labelTrailing: _clearEmailLink(),
            hint: 'youremail@gmail.com',
            controller: _emailCtrl,
            prefixIcon: Icons.alternate_email_rounded,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            validator: (value) =>
                _validEmail(value) ? null : 'Masukkan alamat e-mel yang sah.',
          ),
          const SizedBox(height: 15),
          AppTextField(
            label: 'Kata laluan',
            labelTrailing: _rememberMe(),
            hint: 'Masukkan kata laluan',
            controller: _passwordCtrl,
            obscure: _obscure,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.password],
            onFieldSubmitted: (_) => _submitPassword(),
            suffix: IconButton(
              onPressed: () => setState(() => _obscure = !_obscure),
              tooltip: _obscure ? 'Tunjuk kata laluan' : 'Sembunyi kata laluan',
              icon: Icon(
                _obscure
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                size: 18,
                color: AppColors.faint,
              ),
            ),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Kata laluan diperlukan.';
              }
              if (value.length < 4) {
                return 'Kata laluan sekurang-kurangnya 4 aksara.';
              }
              return null;
            },
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: LinkText(
              label: 'Lupa kata laluan?',
              color: AppColors.brand,
              onTap: _busy ? null : _forgotPassword,
            ),
          ),
          if (_loginError != null) ...[
            const SizedBox(height: 14),
            _errorBox(_loginError!),
          ],
          const SizedBox(height: 26),
          PrimaryButton(
            label: 'Log Masuk',
            icon: Icons.arrow_forward_rounded,
            expand: true,
            busy: _busy,
            onTap: _submitPassword,
          ),
          const SizedBox(height: 20),
          _orDivider(),
          const SizedBox(height: 16),
          _GoogleButton(busy: _busy, onTap: _submitGoogle),
        ],
      ),
    );
  }

  Widget _otpFields({String? error}) {
    return Row(
      children: [
        for (var i = 0; i < 6; i++) ...[
          if (i > 0) const SizedBox(width: 7),
          Expanded(
            child: SizedBox(
              height: 54,
              child: TextField(
                controller: _otpCtrls[i],
                focusNode: _otpFocus[i],
                textAlign: TextAlign.center,
                textAlignVertical: TextAlignVertical.center,
                keyboardType: TextInputType.number,
                maxLength: 1,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: T.number.copyWith(fontSize: 18),
                onChanged: (value) => _onOtpChanged(i, value),
                decoration: InputDecoration(
                  counterText: '',
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: EdgeInsets.zero,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.line),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: error != null ? AppColors.danger : AppColors.line,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: error != null ? AppColors.danger : AppColors.brand,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _otpForm({Key? key}) {
    if (!_fbOn) {
      return Column(
        key: key,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_maintenance) ...[_maintenanceBox(), const SizedBox(height: 18)],
          const InfoBanner(
            text: 'Log masuk OTP Noti belum diaktifkan. Sila log masuk menggunakan kata laluan atau akaun Google.',
            icon: Icons.notifications_active_outlined,
            tone: StatusTone.info,
          ),
          const SizedBox(height: 16),
          Center(
            child: LinkText(
              label: 'Guna kata laluan',
              color: AppColors.muted,
              onTap: () => _switchTab(0),
            ),
          ),
        ],
      );
    }
    return Form(
      key: _otpFormKey,
      child: Column(
        key: key,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_maintenance) ...[_maintenanceBox(), const SizedBox(height: 18)],
          const InfoBanner(
            text: 'Masukkan nombor telefon berdaftar. Kod OTP 6 digit akan dihantar melalui notifikasi push ke peranti berdaftar anda.',
            icon: Icons.notifications_active_outlined,
            tone: StatusTone.info,
          ),
          const SizedBox(height: 16),
          AppTextField(
            label: 'Nombor telefon berdaftar',
            hint: '0123456789',
            controller: _phoneCtrl,
            prefixIcon: Icons.phone_iphone_rounded,
            prefix: Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Text(
                '+60 ',
                style: T.bodySm.copyWith(
                  fontSize: 13,
                  color: AppColors.inkSoft,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            keyboardType: TextInputType.phone,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            enabled: !_otpSent,
            textInputAction: _otpSent
                ? TextInputAction.done
                : TextInputAction.next,
            validator: (value) {
              final digits = _phoneDigits(value ?? '');
              if (digits.length < 8 || digits.length > 11) {
                return 'Masukkan nombor telefon yang sah.';
              }
              return null;
            },
          ),
          if (!_otpSent) ...[
            if (_otpError != null) ...[
              const SizedBox(height: 12),
              _errorBox(_otpError!),
            ],
            const SizedBox(height: 16),
            PrimaryButton(
              label: 'Hantar Kod OTP',
              icon: Icons.send_rounded,
              expand: true,
              busy: _busy,
              onTap: _maintenance ? null : _sendOtp,
            ),
          ] else ...[
            const SizedBox(height: 14),
            Row(
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  size: 15,
                  color: AppColors.success,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Kod OTP dihantar melalui notifikasi push ke peranti berdaftar',
                    style: T.bodySm.copyWith(
                      fontSize: 11.5,
                      color: AppColors.success,
                    ),
                  ),
                ),
                LinkText(
                  label: 'Ubah',
                  color: AppColors.muted,
                  onTap: _busy
                      ? null
                      : () {
                          setState(() {
                            _otpSent = false;
                            _otpError = null;
                          });
                          _resendTimer?.cancel();
                        },
                ),
              ],
            ),
            const SizedBox(height: 14),
            _otpFields(error: _otpError),
            if (_otpError != null) ...[
              const SizedBox(height: 8),
              Text(
                _otpError!,
                style: T.bodySm.copyWith(
                  fontSize: 11.5,
                  color: AppColors.danger,
                ),
              ),
            ],
            const SizedBox(height: 16),
            PrimaryButton(
              label: 'Sahkan & Masuk',
              icon: Icons.verified_user_outlined,
              expand: true,
              busy: _busy,
              onTap: _maintenance ? null : _verifyOtp,
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                LinkText(
                  label: _resend > 0
                      ? 'Hantar semula (${_resend}s)'
                      : 'Hantar semula kod',
                  color: _resend > 0 ? AppColors.faint : AppColors.brand,
                  onTap: _resend > 0 || _busy || _maintenance ? null : _sendOtp,
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          Center(
            child: LinkText(
              label: 'Guna kata laluan',
              color: AppColors.muted,
              onTap: () => _switchTab(0),
            ),
          ),
        ],
      ),
    );
  }

  Widget _verifyBox({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.line),
      ),
      child: child,
    );
  }

  Widget _verifyEmailSection(String email) {
    final fbEmail = ((_verify?['firebase_email'] as String?) ?? '')
        .trim()
        .toLowerCase();
    final mismatch = fbEmail.isEmpty || (email.isNotEmpty && fbEmail != email);
    return _verifyBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.mark_email_read_outlined,
                size: 18,
                color: AppColors.brand,
              ),
              const SizedBox(width: 8),
              Text(
                'Pengesahan e-mel',
                style: T.label.copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            mismatch
                ? 'E-mel Firebase perlu ditetapkan kepada ${email.isEmpty ? 'e-mel berdaftar anda' : email} dan disahkan.'
                : 'Pautan pengesahan akan dihantar ke ${email.isEmpty ? _verifyEmailCtrl.text.trim() : email}. Semak inbox/spam.',
            style: T.bodySm.copyWith(
              fontSize: 11.5,
              color: AppColors.inkSoft,
              height: 1.5,
            ),
          ),
          if (mismatch) ...[
            const SizedBox(height: 12),
            AppTextField(
              label: 'E-mel berdaftar',
              controller: _verifyEmailCtrl,
              prefixIcon: Icons.alternate_email_rounded,
              keyboardType: TextInputType.emailAddress,
              enabled: !_verifyBusy,
            ),
          ],
          const SizedBox(height: 12),
          GhostButton(
            label: _emailSent
                ? 'Hantar Semula E-mel Pengesahan'
                : 'Hantar E-mel Pengesahan',
            icon: Icons.send_rounded,
            expand: true,
            onTap: _verifyBusy ? null : _verifySendEmail,
          ),
        ],
      ),
    );
  }

  Widget _verifyPhoneSection(String phone) {
    final digits = _phoneDigits(phone);
    return _verifyBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.phone_iphone_rounded,
                size: 18,
                color: AppColors.brand,
              ),
              const SizedBox(width: 8),
              Text(
                'Pengesahan telefon',
                style: T.label.copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Kod OTP 6 digit akan dihantar melalui notifikasi push (FCM) ke peranti ini untuk +60 $digits.',
            style: T.bodySm.copyWith(
              fontSize: 11.5,
              color: AppColors.inkSoft,
              height: 1.5,
            ),
          ),
          if (!_verifyOtpSent) ...[
            const SizedBox(height: 12),
            AppTextField(
              label: 'Nombor telefon berdaftar',
              controller: _verifyPhoneCtrl,
              prefixIcon: Icons.phone_iphone_rounded,
              prefix: Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Text(
                  '+60 ',
                  style: T.bodySm.copyWith(
                    fontSize: 13,
                    color: AppColors.inkSoft,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              keyboardType: TextInputType.phone,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              enabled: !_verifyBusy,
            ),
            const SizedBox(height: 12),
            PrimaryButton(
              label: 'Hantar Kod OTP',
              icon: Icons.notifications_active_outlined,
              expand: true,
              busy: _verifyBusy,
              onTap: _verifySendPhoneOtp,
            ),
          ] else ...[
            const SizedBox(height: 12),
            _otpFields(error: _verifyError),
            const SizedBox(height: 12),
            PrimaryButton(
              label: 'Sahkan Kod OTP',
              icon: Icons.verified_user_outlined,
              expand: true,
              busy: _verifyBusy,
              onTap: _verifyPhoneCode,
            ),
            const SizedBox(height: 8),
            Center(
              child: LinkText(
                label: 'Hantar semula kod OTP',
                color: AppColors.brand,
                onTap: _verifyBusy ? null : _verifySendPhoneOtp,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _verifyPanel({Key? key}) {
    final v = _verify ?? const <String, dynamic>{};
    final needsEmail = v['needs_email'] == true;
    final needsPhone = v['needs_phone'] == true;
    final email = ((v['email'] as String?) ?? '').trim().toLowerCase();
    final phone = (v['phone'] as String?) ?? '';
    return Column(
      key: key,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_maintenance) ...[_maintenanceBox(), const SizedBox(height: 18)],
        const InfoBanner(
          text: 'Akaun anda perlu disahkan sebelum log masuk. Selesaikan langkah di bawah, kemudian tekan "Saya Sudah Sahkan".',
          icon: Icons.verified_user_outlined,
          tone: StatusTone.info,
        ),
        const SizedBox(height: 16),
        if (needsEmail) ...[
          _verifyEmailSection(email),
          const SizedBox(height: 14),
        ],
        if (needsPhone) ...[
          _verifyPhoneSection(phone),
          const SizedBox(height: 14),
        ],
        if (_verifyNotice != null) ...[
          InfoBanner(
            text: _verifyNotice!,
            icon: Icons.check_circle_outline_rounded,
            tone: StatusTone.success,
          ),
          const SizedBox(height: 14),
        ],
        if (_verifyError != null) ...[
          _errorBox(_verifyError!),
          const SizedBox(height: 14),
        ],
        PrimaryButton(
          label: 'Saya Sudah Sahkan',
          icon: Icons.refresh_rounded,
          expand: true,
          busy: _verifyBusy,
          onTap: _verifyCheck,
        ),
        const SizedBox(height: 14),
        Center(
          child: LinkText(
            label: 'Batal & log keluar',
            color: AppColors.muted,
            onTap: _verifyBusy ? null : _verifyCancel,
          ),
        ),
      ],
    );
  }

  Widget _rememberMe() {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => setState(() => _remember = !_remember),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 17,
              height: 17,
              child: Checkbox(
                value: _remember,
                onChanged: (v) => setState(() => _remember = v ?? false),
                activeColor: AppColors.brand,
                side: const BorderSide(color: AppColors.faint),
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
            const SizedBox(width: 6),
            Text('Ingat saya', style: T.bodySm.copyWith(fontSize: 11.5)),
          ],
        ),
      ),
    );
  }

  Widget _errorBox(String message) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.dangerSoft,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.35)),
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
              message,
              style: T.bodySm.copyWith(
                fontSize: 11.5,
                color: AppColors.danger,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _faceForm({Key? key}) {
    return Column(
      key: key,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_maintenance) ...[_maintenanceBox(), const SizedBox(height: 18)],
        const InfoBanner(
          text: 'Letakkan wajah anda di hadapan kamera — sistem akan mengenal pasti akaun anda secara automatik. E-mel hanya diperlukan jika muka tidak dapat dikenal pasti.',
          icon: Icons.face_retouching_natural_rounded,
          tone: StatusTone.info,
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'E-mel berdaftar (pilihan)',
          hint: 'youremail@gmail.com',
          controller: _faceEmailCtrl,
          prefixIcon: Icons.alternate_email_rounded,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => _submitFace(),
        ),
        const SizedBox(height: 14),
        _facePreview(),
        if (_faceScan != null) ...[
          const SizedBox(height: 10),
          _faceQualityNote(),
        ],
        if (_faceError != null) ...[
          const SizedBox(height: 12),
          _errorBox(_faceError!),
        ],
        const SizedBox(height: 16),
        PrimaryButton(
          label: 'Log Masuk dengan Muka',
          icon: Icons.face_rounded,
          expand: true,
          busy: _busy,
          onTap: _maintenance ? null : _submitFace,
        ),
        const SizedBox(height: 16),
        Center(
          child: LinkText(
            label: 'Guna kata laluan',
            color: AppColors.muted,
            onTap: () => _switchTab(0),
          ),
        ),
      ],
    );
  }

  Widget _facePreview() {
    final shot = _faceShot;
    return Container(
      height: 176,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFF0D1526),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: shot == null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.face_retouching_natural_rounded,
                    size: 30,
                    color: Colors.white.withValues(alpha: 0.45),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Wajah belum diimbas',
                    style: T.bodySm.copyWith(
                      fontSize: 11.5,
                      color: Colors.white70,
                    ),
                  ),
                  const SizedBox(height: 9),
                  GhostButton(
                    label: 'Buka Kamera',
                    icon: Icons.camera_front_rounded,
                    small: true,
                    onTap: _busy ? null : _scanFace,
                  ),
                ],
              ),
            )
          : Stack(
              fit: StackFit.expand,
              children: [
                Image.memory(shot, fit: BoxFit.cover),
                if (_faceScanning)
                  Container(
                    color: const Color(0x99000000),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.4,
                              color: Colors.white70,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Mengesan muka...',
                            style: T.bodySm.copyWith(
                              fontSize: 11.5,
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (_faceScan != null && !_faceScanning)
                  Positioned(
                    left: 10,
                    top: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.success.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.check_circle_rounded,
                            size: 13,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Muka dikesan',
                            style: T.bodySm.copyWith(
                              fontSize: 10.5,
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                Positioned(
                  right: 10,
                  bottom: 10,
                  child: GhostButton(
                    label: 'Imbas semula',
                    icon: Icons.refresh_rounded,
                    small: true,
                    onTap: _busy || _faceScanning ? null : _scanFace,
                  ),
                ),
              ],
            ),
    );
  }

  Widget _faceQualityNote() {
    final scan = _faceScan!;
    final notes = <String>[
      if (scan.glasses) 'cermin mata dikesan',
      if (scan.mask) 'pelitup muka dikesan',
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.successSoft,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.verified_rounded,
            size: 16,
            color: AppColors.success,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              notes.isEmpty
                  ? 'Kualiti imbasan baik — tekan Log Masuk dengan Muka.'
                  : 'Muka dikesan (${notes.join(' · ')}). Untuk ketepatan lebih baik, rekod sampel tambahan di Profil.',
              style: T.bodySm.copyWith(
                fontSize: 11,
                color: AppColors.success,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _orDivider() {
    return Row(
      children: [
        const Expanded(child: Divider(color: AppColors.line)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'atau teruskan dengan',
            style: T.bodySm.copyWith(fontSize: 11, color: AppColors.faint),
          ),
        ),
        const Expanded(child: Divider(color: AppColors.line)),
      ],
    );
  }
}

class _GoogleButton extends StatefulWidget {
  const _GoogleButton({required this.onTap, required this.busy});

  final VoidCallback onTap;
  final bool busy;

  @override
  State<_GoogleButton> createState() => _GoogleButtonState();
}

class _GoogleButtonState extends State<_GoogleButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        height: 46,
        decoration: BoxDecoration(
          color: _hover ? const Color(0xFFF9FAFC) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.line),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: widget.busy ? null : widget.onTap,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.busy)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.muted,
                    ),
                  )
                else
                  const GoogleGlyph(size: 18),
                const SizedBox(width: 10),
                Text(
                  'Teruskan dengan Google',
                  style: T.label.copyWith(
                    fontSize: 12.5,
                    color: AppColors.inkSoft,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NonMemberDialog extends StatelessWidget {
  const _NonMemberDialog({required this.onOk});

  final VoidCallback onOk;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.dangerSoft,
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(
                Icons.desktop_windows_rounded,
                size: 26,
                color: AppColors.danger,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'ANDA ADALAH PASUKAN PENGURUSAN MYAMANAH, SILA LOGIN MENGUNAKAN DEVICE SCREEN YANG LEBIH BESAR, SEKIAN DIMAKLUMKAN',
              textAlign: TextAlign.center,
              style: T.h3.copyWith(
                fontSize: 13,
                height: 1.55,
                letterSpacing: 0.1,
              ),
            ),
            const SizedBox(height: 20),
            PrimaryButton(label: 'OK', expand: true, onTap: onOk),
          ],
        ),
      ),
    );
  }
}
